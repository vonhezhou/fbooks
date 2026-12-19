package com.github.vonhezhou.fbooks

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.KeyEvent
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.android.FlutterView
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private var documentFolders: DocumentFolderBridge? = null
    private var documentFolderChannel: MethodChannel? = null
    private var publicationFiles: PublicationFileShareBridge? = null
    private var publicationFileChannel: MethodChannel? = null
    private var volumeChannel: MethodChannel? = null
    private var volumeKeysEnabled = false
    private var volumeSession = 0
    private var readerResumed = false
    private val capturedVolumeKeys = mutableSetOf<Int>()
    private val readerEngineListener = object : FlutterEngine.EngineLifecycleListener {
        override fun onPreEngineRestart() { resetVolumeKeys() }
        override fun onEngineWillDestroy() { resetVolumeKeys() }
    }

    private fun resetVolumeKeys() {
        volumeKeysEnabled = false
        capturedVolumeKeys.clear()
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        val volumeKey = when (event.keyCode) {
            KeyEvent.KEYCODE_VOLUME_UP -> "up"
            KeyEvent.KEYCODE_VOLUME_DOWN -> "down"
            else -> return super.dispatchKeyEvent(event)
        }
        if (event.action == KeyEvent.ACTION_UP && capturedVolumeKeys.remove(event.keyCode)) return true
        if (event.action == KeyEvent.ACTION_DOWN) {
            // 一次按下只翻一页，长按重复与对应抬起由同一轮按键消费。
            if (capturedVolumeKeys.contains(event.keyCode)) return true
            if (volumeKeysEnabled && readerResumed && hasWindowFocus() && event.repeatCount == 0 && !event.isCanceled) {
                capturedVolumeKeys.add(event.keyCode)
                volumeChannel?.invokeMethod("volumeKey", mapOf("key" to volumeKey, "session" to volumeSession))
                return true
            }
        }
        return super.dispatchKeyEvent(event)
    }

    override fun onPause() {
        readerResumed = false
        resetVolumeKeys()
        super.onPause()
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        resetVolumeKeys()
        documentFolderChannel?.setMethodCallHandler(null)
        documentFolderChannel = null
        documentFolders?.close()
        documentFolders = null
        publicationFileChannel?.setMethodCallHandler(null)
        publicationFileChannel = null
        publicationFiles?.close()
        publicationFiles = null
        flutterEngine.removeEngineLifecycleListener(readerEngineListener)
        volumeChannel?.setMethodCallHandler(null)
        volumeChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // 启动时建立原生焦点，避免 Android 用首个翻页键恢复焦点而吞掉按下事件。
        findViewById<FlutterView>(FLUTTER_VIEW_ID)?.requestFocus()
        if (savedInstanceState == null) receive(intent)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        // 系统选择器返回后可能没有原生焦点；保留已有子视图焦点，避免首个翻页键被吞掉。
        if (hasFocus && currentFocus == null) {
            findViewById<FlutterView>(FLUTTER_VIEW_ID)?.requestFocus()
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine.platformViewsController.registry.registerViewFactory(
            EpubOriginalFactory.NAME, EpubOriginalFactory(flutterEngine.dartExecutor.binaryMessenger)
        )
        flutterEngine.addEngineLifecycleListener(readerEngineListener)
        documentFolders = DocumentFolderBridge(this)
        documentFolderChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fbooks/document_folder").apply {
            setMethodCallHandler(documentFolders)
        }
        publicationFiles = PublicationFileShareBridge(this)
        publicationFileChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fbooks/file_actions").apply {
            setMethodCallHandler(publicationFiles)
        }
        volumeChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fbooks/reader_hardware_keys").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "setVolumeKeys") {
                    val enabled = call.argument<Boolean>("enabled")
                    val session = call.argument<Number>("session")
                    if (enabled == null || session == null) {
                        result.error("invalid_arguments", "Expected enabled and session", null)
                    } else {
                        volumeSession = session.toInt()
                        volumeKeysEnabled = enabled
                        result.success(null)
                    }
                } else result.notImplemented()
            }
        }
        ShareInbox.get(this).attach(MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fbooks/system_file_open"))
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (publicationFiles?.onActivityResult(requestCode) == true) return
        if (documentFolders?.onActivityResult(requestCode, resultCode, data) == true) return
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        receive(intent)
    }

    override fun onResume() {
        super.onResume()
        readerResumed = true
        ShareInbox.get(this).retryPending()
    }

    @Suppress("DEPRECATION")
    private fun receive(intent: Intent) {
        var files: List<Uri> = when (intent.action) {
            Intent.ACTION_SEND -> {
                val file = if (Build.VERSION.SDK_INT >= 33)
                    intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                else intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
                listOfNotNull(file)
            }
            Intent.ACTION_SEND_MULTIPLE -> {
                if (Build.VERSION.SDK_INT >= 33)
                    intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java) ?: emptyList()
                else intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM) ?: emptyList()
            }
            Intent.ACTION_VIEW -> listOfNotNull(intent.data)
            else -> return
        }
        if (files.isEmpty()) {
            val clip = intent.clipData
            if (clip != null) files = (0 until clip.itemCount).mapNotNull { clip.getItemAt(it).uri }
        }
        ShareInbox.get(this).enqueue(files)
    }
}
