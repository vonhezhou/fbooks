import 'package:disk_usage/disk_usage.dart';

/// 查询实际收件目录所在卷，不能用系统根卷容量替代。
Future<int?> availableStorageBytes(String path) => DiskUsage.freeSpace(path);
