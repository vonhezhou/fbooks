import 'package:fbooks/l10n/app_localizations.dart';
import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:flutter/material.dart';

Color annotationColor(AnnotationColor color) => switch (color) {
  AnnotationColor.yellow => const Color(0xffffc83d),
  AnnotationColor.green => const Color(0xff70c989),
  AnnotationColor.blue => const Color(0xff70b5ef),
  AnnotationColor.pink => const Color(0xfff28bb4),
};

String annotationColorName(AppLocalizations l10n, AnnotationColor color) =>
    switch (color) {
      AnnotationColor.yellow => l10n.highlightYellow,
      AnnotationColor.green => l10n.highlightGreen,
      AnnotationColor.blue => l10n.highlightBlue,
      AnnotationColor.pink => l10n.highlightPink,
    };
