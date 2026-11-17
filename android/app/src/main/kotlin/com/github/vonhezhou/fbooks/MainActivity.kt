package com.github.vonhezhou.fbooks

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) receive(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ShareInbox.get(this).attach(MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fbooks/system_file_open"))
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        receive(intent)
    }

    override fun onResume() {
        super.onResume()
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
