import 'package:fbooks/domain/settings/app_settings.dart';
import 'package:flutter/widgets.dart';

/// 在整棵导航树共享默认封面选择，真实封面的加载不依赖此设置。
class DefaultCoverScope extends InheritedWidget {
  const DefaultCoverScope({
    super.key,
    required this.bookStyle,
    required this.audiobookStyle,
    required super.child,
  });

  final DefaultCoverStyle bookStyle;
  final DefaultCoverStyle audiobookStyle;

  static String asset(DefaultCoverStyle style, {required bool audio}) =>
      switch ((audio, style)) {
        (false, DefaultCoverStyle.ink) =>
          'assets/images/default_book_cover.png',
        (false, DefaultCoverStyle.color) =>
          'assets/images/default_book_cover_color.jpg',
        (true, DefaultCoverStyle.ink) =>
          'assets/images/default_audiobook_cover_ink.jpg',
        (true, DefaultCoverStyle.color) =>
          'assets/images/default_audiobook_cover.jpg',
      };

  static String assetOf(BuildContext context, {required bool audio}) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<DefaultCoverScope>();
    return asset(
      audio
          ? scope?.audiobookStyle ?? DefaultCoverStyle.color
          : scope?.bookStyle ?? DefaultCoverStyle.ink,
      audio: audio,
    );
  }

  @override
  bool updateShouldNotify(DefaultCoverScope oldWidget) =>
      bookStyle != oldWidget.bookStyle ||
      audiobookStyle != oldWidget.audiobookStyle;
}
