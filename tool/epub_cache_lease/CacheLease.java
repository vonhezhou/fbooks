import java.nio.channels.FileChannel;
import java.nio.channels.FileLock;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.nio.file.StandardOpenOption;

// Android 显式验收辅助进程；只使用传入的隔离应用缓存目录。
public final class CacheLease {
  public static void main(String[] arguments) throws Exception {
    if (arguments.length < 1 || arguments.length > 2) throw new IllegalArgumentException("Expected cache directory and optional gate mode");
    Path cache = Paths.get(arguments[0]);
    Path root = cache.getParent();
    if (arguments.length == 2) {
      if (!arguments[1].equals("gate")) throw new IllegalArgumentException("Unknown mode");
      try (FileChannel gate = FileChannel.open(cache.resolve(".maintenance-lock"),
          StandardOpenOption.CREATE, StandardOpenOption.WRITE);
          FileLock ignored = gate.lock()) {
        awaitRelease(root, "gate");
      }
      Files.write(root.resolve("gate-done"), new byte[]{1});
      return;
    }
    Path lease;
    FileChannel held;
    FileLock lock;
    try (FileChannel gate = FileChannel.open(cache.resolve(".maintenance-lock"),
        StandardOpenOption.CREATE, StandardOpenOption.WRITE);
        FileLock ignored = gate.lock()) {
      lease = Files.createTempDirectory(cache, ".lease-");
      held = FileChannel.open(lease.resolve("lock"), StandardOpenOption.CREATE, StandardOpenOption.WRITE);
      lock = held.lock();
    }
    try {
      awaitRelease(root, "external");
    } finally {
      lock.release();
      held.close();
      Files.delete(lease.resolve("lock"));
      Files.delete(lease);
    }
    Files.write(root.resolve("external-done"), new byte[]{1});
  }

  private static void awaitRelease(Path root, String prefix) throws Exception {
    Files.write(root.resolve(prefix + "-ready"), new byte[]{1});
    long deadline = System.nanoTime() + 30_000_000_000L;
    while (!Files.exists(root.resolve(prefix + "-release"))) {
      if (System.nanoTime() > deadline) throw new IllegalStateException("Release deadline exceeded");
      Thread.sleep(25);
    }
  }
}
