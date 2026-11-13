import 'package:flutter_riverpod/flutter_riverpod.dart';

class LibraryNavigationController extends Notifier<int> {
  @override
  int build() => 0;

  void showLibrary() => state++;
}
