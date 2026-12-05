package com.github.vonhezhou.fbooks

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.DocumentsContract
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.UUID
import java.util.concurrent.Executors

/** SAF 授权只活到本次打包完成；按正文引用读取，不复制整棵目录。 */
class DocumentFolderBridge(private val activity: Activity) : MethodChannel.MethodCallHandler {
    companion object { const val TREE = 43171; const val ENTRY = 43172 }
    private var pending: MethodChannel.Result? = null
    private var root: Uri? = null
    private var pickerPackage: String? = null
    private var extensions = emptyList<String>()
    private var imageFolder = false
    private val leases = mutableMapOf<String, Uri>()
    private val worker = Executors.newSingleThreadExecutor()

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pick" -> {
                if (pending != null) { result.error("folder_busy", "A folder selection is already active", null); return }
                pending = result
                imageFolder = call.argument<String>("mode") == "imageFolder"
                extensions = call.argument<List<String>>("extensions") ?: emptyList()
                try {
                    val picker = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
                        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    // 两阶段沿用同一选择器，避免 OEM 默认文件管理器改用另一提供方。
                    pickerPackage = activity.packageManager.resolveActivity(picker,
                        PackageManager.MATCH_DEFAULT_ONLY)?.activityInfo?.packageName
                        ?.takeUnless { it == "android" }
                    activity.startActivityForResult(picker, TREE)
                } catch (error: Exception) { finish(error = error) }
            }
            "release" -> { leases.remove(call.arguments as? String); result.success(null) }
            "list" -> {
                val tree = leases[call.argument<String>("token")]
                val relative = call.argument<String>("path") ?: ""
                if (tree == null || (relative.isNotEmpty() && relative.split('/').any { it.isEmpty() || it == "." || it == ".." || it.contains('\\') })) {
                    result.error("document_folder", "Invalid authorized directory", null); return
                }
                worker.execute {
                    try {
                        val directory = resolve(tree, relative) ?: throw IllegalArgumentException("Missing directory")
                        val rows = mutableListOf<Map<String, Any>>()
                        activity.contentResolver.query(DocumentsContract.buildChildDocumentsUriUsingTree(tree, directory), arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME, DocumentsContract.Document.COLUMN_MIME_TYPE), null, null, null)?.use { cursor ->
                            while (cursor.moveToNext()) rows.add(mapOf("name" to cursor.getString(0), "directory" to (cursor.getString(1) == DocumentsContract.Document.MIME_TYPE_DIR)))
                        } ?: throw IllegalArgumentException("Unavailable directory")
                        activity.runOnUiThread { result.success(rows) }
                    } catch (error: Exception) { activity.runOnUiThread { result.error("document_folder", "Unable to list authorized directory", null) } }
                }
            }
            "read" -> {
                val tree = leases[call.argument<String>("token")]
                val relative = call.argument<String>("path")
                if (tree == null || relative.isNullOrEmpty() || relative.split('/').any { it.isEmpty() || it == "." || it == ".." || it.contains('\\') }) {
                    result.error("document_folder", "Invalid authorized resource path", null); return
                }
                worker.execute {
                    try {
                        val bytes = read(tree, relative)
                        activity.runOnUiThread { result.success(bytes) }
                    } catch (error: Exception) {
                        activity.runOnUiThread { result.error("document_folder", "Unable to read authorized resource", null) }
                    }
                }
            }
            else -> result.notImplemented()
        }
    }

    fun onActivityResult(request: Int, code: Int, data: Intent?): Boolean {
        if (request != TREE && request != ENTRY) return false
        if (pending == null) return true
        if (code != Activity.RESULT_OK || data?.data == null) { finish(); return true }
        try {
            val selected = data.data!!
            if (request == TREE) {
                root = selected
                if (imageFolder) {
                    val token = UUID.randomUUID().toString()
                    var name = "Images"
                    activity.contentResolver.query(DocumentsContract.buildDocumentUriUsingTree(selected, DocumentsContract.getTreeDocumentId(selected)), arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME), null, null, null)?.use { cursor -> if (cursor.moveToFirst()) name = cursor.getString(0) }
                    leases[token] = selected
                    finish(mapOf("token" to token, "directory" to selected.toString(), "name" to name))
                    return true
                }
                activity.startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    pickerPackage?.let { setPackage(it) }
                    type = "*/*"
                    addCategory(Intent.CATEGORY_OPENABLE)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    putExtra(DocumentsContract.EXTRA_INITIAL_URI,
                        DocumentsContract.buildDocumentUriUsingTree(selected, DocumentsContract.getTreeDocumentId(selected)))
                }, ENTRY)
            } else {
                val tree = requireNotNull(root)
                val base = DocumentsContract.getTreeDocumentId(tree)
                val document = DocumentsContract.getDocumentId(selected)
                // 本地文件提供方的文档身份保留层次；不能证明归属的提供方明确拒绝。
                require(tree.authority == selected.authority && document.startsWith("$base/"))
                val relative = document.removePrefix("$base/")
                require(relative.split('/').none { it.isEmpty() || it == "." || it == ".." || it.contains('\\') })
                require(extensions.contains(relative.substringAfterLast('.', "").lowercase()))
                val token = UUID.randomUUID().toString()
                leases[token] = tree
                finish(mapOf("token" to token, "entry" to relative, "source" to selected.toString()))
            }
        } catch (error: Exception) { finish(error = error) }
        return true
    }

    private fun resolve(tree: Uri, relative: String): String? {
        var document = DocumentsContract.getTreeDocumentId(tree)
        for (part in if (relative.isEmpty()) emptyList() else relative.split('/')) {
            val children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, document)
            var found: String? = null
            activity.contentResolver.query(children, arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                DocumentsContract.Document.COLUMN_DISPLAY_NAME), null, null, null)?.use { cursor ->
                while (cursor.moveToNext()) {
                    if (cursor.getString(1) == part) { found = cursor.getString(0); break }
                }
            }
            document = found ?: return null
        }
        return document
    }

    private fun read(tree: Uri, relative: String): ByteArray? {
        val document = resolve(tree, relative) ?: return null
        val target = DocumentsContract.buildDocumentUriUsingTree(tree, document)
        return activity.contentResolver.openInputStream(target)?.use { it.readBytes() }
    }

    private fun finish(value: Any? = null, error: Exception? = null) {
        val callback = pending
        pending = null; root = null; pickerPackage = null; imageFolder = false
        if (error == null) callback?.success(value)
        else callback?.error("document_folder", "Choose an entry document within the selected directory", null)
    }

    fun close() {
        finish(); leases.clear(); worker.shutdown()
    }
}
