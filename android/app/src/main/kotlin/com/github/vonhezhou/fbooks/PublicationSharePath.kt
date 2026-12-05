package com.github.vonhezhou.fbooks

import java.io.File

/** 仅向系统分享准备好的单次快照，不暴露书库、其他缓存或目录。 */
internal fun publicationShareFile(cacheDirectory: File, path: String): File {
    require(File(path).isAbsolute)
    val file = File(path).canonicalFile
    val request = requireNotNull(file.parentFile)
    require(request.name.startsWith("request-") && file.isFile)
    val publicationRoot = File(cacheDirectory, "fbooks-publication-share").canonicalFile
    val backupRoot = File(cacheDirectory, "fbooks-backup-share").canonicalFile
    require((request.parentFile == publicationRoot && file.name.startsWith("book-")) ||
        (request.parentFile == backupRoot && file.name == "backup.zip"))
    return file
}
