package com.github.vonhezhou.fbooks

import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors

/** 文件先流式复制到私有目录，再原子发布批次。导入失败时保留整批供重试。 */
class ShareInbox private constructor(private val context: Context) {
    private val root = File(context.filesDir, "share-inbox")
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val delivered = mutableSetOf<String>()
    private val deferred = mutableSetOf<String>()
    private var channel: MethodChannel? = null
    private var receiveError: String? = null

    init {
        // 单进程串行工作队列先清理上一次进程中断留下的未提交复制。
        worker.execute { File(root, "staging").deleteRecursively() }
    }

    fun attach(next: MethodChannel) {
        channel = next
        next.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "connect" -> { delivered.clear(); result.success(null) }
                    "takePending" -> {
                        receiveError?.let { message ->
                            receiveError = null
                            throw IllegalStateException(message)
                        }
                        val requests = pending().filter { !delivered.contains(it["id"]) }
                        requests.forEach { delivered.add(it["id"] as String) }
                        result.success(requests)
                    }
                    "finish", "defer" -> {
                        val id = call.arguments as? String ?: error("Missing request ID")
                        require(id.startsWith("share-"))
                        val name = id.removePrefix("share-")
                        UUID.fromString(name)
                        if (call.method == "defer") {
                            deferred.add(id)
                        } else {
                            val batch = File(File(root, "requests"), name)
                            check(!batch.exists() || batch.deleteRecursively())
                            delivered.remove(id)
                            deferred.remove(id)
                        }
                        result.success(null)
                    }
                    "retryPending" -> { retryPending(); result.success(null) }
                    else -> result.notImplemented()
                }
            } catch (error: Exception) {
                result.error("share_queue", error.localizedMessage, null)
            }
        }
    }

    fun retryPending() {
        delivered.removeAll(deferred)
        deferred.clear()
        channel?.invokeMethod("filesAvailable", null)
    }

    fun enqueue(uris: List<Uri>) {
        if (uris.isEmpty()) {
            receiveError = "Share a supported book file. Text and web links are not supported yet."
            channel?.invokeMethod("filesAvailable", null)
            return
        }
        worker.execute {
            val id = UUID.randomUUID().toString()
            val staging = File(File(root, "staging"), id)
            try {
                check(staging.mkdirs())
                val files = JSONArray()
                uris.forEachIndexed { index, uri ->
                    require(uri.scheme == "content" || uri.scheme == "file")
                    val name = fileName(uri)
                    val folder = File(staging, index.toString())
                    check(folder.mkdir())
                    context.contentResolver.openInputStream(uri).use { input ->
                        requireNotNull(input) { "Shared file is unavailable" }
                        File(folder, name).outputStream().use { input.copyTo(it) }
                    }
                    files.put("$index/$name")
                }
                File(staging, "request.json").writeText(
                    JSONObject().put("version", 1).put("files", files).toString()
                )
                val requests = File(root, "requests")
                check(requests.isDirectory || requests.mkdirs())
                check(staging.renameTo(File(requests, id)))
                main.post { channel?.invokeMethod("filesAvailable", null) }
            } catch (error: Exception) {
                staging.deleteRecursively()
                main.post {
                    receiveError = error.localizedMessage ?: "Unable to copy shared files"
                    channel?.invokeMethod("filesAvailable", null)
                }
            }
        }
    }

    private fun fileName(uri: Uri): String {
        val original = if (uri.scheme == "content") {
            context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor -> if (cursor.moveToFirst()) cursor.getString(0) else null }
        } else uri.lastPathSegment
        val name = original?.substringAfterLast('/')?.substringAfterLast('\\')
        val extension = MimeTypeMap.getSingleton().getExtensionFromMimeType(context.contentResolver.getType(uri))
        if (!name.isNullOrBlank() && name != "." && name != ".." && !name.contains('\u0000')) {
            return if (extension != null && !name.contains('.')) "$name.$extension" else name
        }
        return if (extension == null) "shared-file" else "shared-file.$extension"
    }

    private fun pending(): List<Map<String, Any>> =
        File(root, "requests").listFiles()?.sortedBy { File(it, "request.json").lastModified() }?.map { batch ->
            UUID.fromString(batch.name)
            val manifest = JSONObject(File(batch, "request.json").readText())
            require(manifest.getInt("version") == 1)
            val files = manifest.getJSONArray("files")
            require(files.length() > 0)
            val urls = (0 until files.length()).map { index ->
                val relative = files.getString(index)
                val parts = relative.split('/')
                require(parts.size == 2 && parts[0].toIntOrNull() != null &&
                    parts[1].isNotEmpty() && parts[1] != "." && parts[1] != "..")
                val file = File(batch, relative)
                require(file.isFile && file.canonicalFile.path.startsWith(batch.canonicalPath + File.separator))
                Uri.fromFile(file).toString()
            }
            mapOf("id" to "share-${batch.name}", "urls" to urls, "persistent" to true)
        } ?: emptyList()

    companion object {
        private var instance: ShareInbox? = null
        fun get(context: Context): ShareInbox = instance ?: ShareInbox(context.applicationContext).also { instance = it }
    }
}
