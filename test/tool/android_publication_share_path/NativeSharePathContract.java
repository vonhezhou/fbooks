package com.fbooks.acceptance;

import java.io.File;
import java.io.FileOutputStream;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;
import java.nio.file.Files;
import java.util.ArrayList;
import java.util.List;
import org.json.JSONArray;
import org.json.JSONObject;

/** 在 Android ART 上调用产物中的真实路径规则，不替代规则或读取用户书库。 */
public final class NativeSharePathContract {
  private static Method rule;
  private static File cache;
  private static final List<String> passed = new ArrayList<>();

  private static File file(File parent, String name) throws Exception {
    parent.mkdirs();
    File target = new File(parent, name);
    try (FileOutputStream out = new FileOutputStream(target)) { out.write(new byte[] {1,2,3}); }
    return target;
  }
  private static void allowed(String name, File candidate) throws Exception {
    Object actual = rule.invoke(null, cache, candidate.getAbsolutePath());
    if (!candidate.getCanonicalFile().equals(actual)) throw new AssertionError(name);
    passed.add(name);
  }
  private static void rejected(String name, String path) throws Exception {
    try { rule.invoke(null, cache, path); }
    catch (InvocationTargetException error) {
      if (error.getCause() instanceof IllegalArgumentException) { passed.add(name); return; }
      throw error;
    }
    throw new AssertionError("Accepted forbidden export: " + name);
  }
  public static void main(String[] args) throws Exception {
    File root = new File(args[0]);
    if (!root.getAbsolutePath().startsWith("/data/local/tmp/fbooks-share-path-20261204/") || root.exists()) throw new AssertionError("Fresh own fixture directory required");
    cache = new File(root, "cache");
    File exports = new File(cache, "fbooks-publication-share");
    File request = new File(exports, "request-first");
    rule = Class.forName("com.github.vonhezhou.fbooks.PublicationSharePathKt")
      .getDeclaredMethod("publicationShareFile", File.class, String.class);
    allowed("prepared_book_snapshot", file(request, "book-title.cbz"));
    allowed("unicode_and_spaces", file(request, "book-标题 与 作者.metadata.json"));
    allowed("same_name_in_independent_request", file(new File(exports, "request-second"), "book-title.cbz"));
    rejected("managed_library_is_not_shareable_directly", file(new File(root, "files/library"), "book-private.cbz").getAbsolutePath());
    rejected("other_cache_is_not_shareable", file(new File(cache, "other"), "book-private.cbz").getAbsolutePath());
    rejected("request_marker_is_not_content", file(request, "created.txt").getAbsolutePath());
    File directory = new File(request, "book-directory");
    directory.mkdirs();
    rejected("directory_is_not_content", directory.getAbsolutePath());
    File outside = file(new File(root, "outside"), "book-private.cbz");
    File link = new File(request, "book-link.cbz");
    Files.createSymbolicLink(link.toPath(), outside.toPath());
    rejected("symlink_cannot_escape_export_root", link.getAbsolutePath());
    rejected("relative_path_is_not_a_snapshot", "book-relative.cbz");
    File backups = new File(cache, "fbooks-backup-share");
    File backupRequest = new File(backups, "request-backup");
    allowed("prepared_backup_snapshot", file(backupRequest, "backup.zip"));
    rejected("backup_marker_is_not_content", file(backupRequest, "created.txt").getAbsolutePath());
    rejected("backup_root_is_not_a_request", file(backups, "backup.zip").getAbsolutePath());
    rejected("book_name_cannot_expand_backup_scope", file(backupRequest, "book-private.cbz").getAbsolutePath());
    File backupLink = new File(new File(backups, "request-link"), "backup.zip");
    backupLink.getParentFile().mkdirs();
    Files.createSymbolicLink(backupLink.toPath(), outside.toPath());
    rejected("backup_symlink_cannot_escape", backupLink.getAbsolutePath());
    System.out.print(new JSONObject().put("status", "passed")
      .put("cases", new JSONArray(passed)).put("count", passed.size()).toString());
  }
}
