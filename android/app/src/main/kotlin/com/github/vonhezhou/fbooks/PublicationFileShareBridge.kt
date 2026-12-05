package com.github.vonhezhou.fbooks

import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ClipData
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

class PublicationShareFileProvider : FileProvider()

/** 只有显式 PendingIntent 可回传本轮选中结果；不接收外部广播。 */
class PublicationShareSelectionReceiver : BroadcastReceiver() {
    companion object {
        internal val callbacks = mutableMapOf<String, (String) -> Unit>()
        internal const val TOKEN = "publication_share_token"
    }

    override fun onReceive(context: Context, intent: Intent) {
        val token = intent.getStringExtra(TOKEN) ?: return
        val selected = if (Build.VERSION.SDK_INT >= 33) {
            intent.getParcelableExtra(Intent.EXTRA_CHOSEN_COMPONENT, ComponentName::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra<ComponentName>(Intent.EXTRA_CHOSEN_COMPONENT)
        }
        callbacks[token]?.invoke(if (selected == null) "unknown" else "selected")
    }
}

/** URI 指向独立导出快照，后续分享不会删除或覆盖前一次交接文件。 */
class PublicationFileShareBridge(private val activity: Activity) : MethodChannel.MethodCallHandler {
    companion object { const val SHARE = 43173 }
    private var pending: MethodChannel.Result? = null
    private var token: String? = null
    private var sender: PendingIntent? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "share") { result.notImplemented(); return }
        if (pending != null) {
            result.error("share_busy", "A publication share is already active", null)
            return
        }
        try {
            val file = publicationShareFile(activity.cacheDir,
                requireNotNull(call.argument<String>("path")))
            val mime = requireNotNull(call.argument<String>("mimeType"))
            require(mime.isNotBlank() && '/' in mime && mime.none { it.isISOControl() })
            val uri = FileProvider.getUriForFile(activity,
                activity.packageName + ".publication_share", file)
            val id = UUID.randomUUID().toString()
            val callback = Intent(activity, PublicationShareSelectionReceiver::class.java)
                .setAction(activity.packageName + ".PUBLICATION_SHARE." + id)
                .putExtra(PublicationShareSelectionReceiver.TOKEN, id)
            val mutable = if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0
            sender = PendingIntent.getBroadcast(activity, SHARE, callback,
                PendingIntent.FLAG_CANCEL_CURRENT or mutable)
            pending = result
            token = id
            PublicationShareSelectionReceiver.callbacks[id] = { finish(it) }
            val share = Intent(Intent.ACTION_SEND).apply {
                type = mime
                putExtra(Intent.EXTRA_STREAM, uri)
                clipData = ClipData.newRawUri("Publication", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            activity.startActivityForResult(Intent.createChooser(share, null,
                requireNotNull(sender).intentSender), SHARE)
        } catch (error: Exception) {
            clear()
            result.error("publication_share", "Unable to share the prepared publication", null)
        }
    }

    fun onActivityResult(request: Int): Boolean {
        if (request != SHARE) return false
        // 选中回调先完成；只在没有选中结果时将关闭面板视为取消。
        finish("cancelled")
        return true
    }

    private fun clear() {
        token?.let { PublicationShareSelectionReceiver.callbacks.remove(it) }
        token = null
        sender?.cancel()
        sender = null
        pending = null
    }

    private fun finish(outcome: String) {
        val result = pending ?: return
        clear()
        result.success(outcome)
    }

    fun close() { finish("unknown") }
}
