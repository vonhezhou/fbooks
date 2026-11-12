import 'package:fbooks/domain/reading/reading_annotation.dart';
import 'package:flutter/material.dart';

Color annotationColor(AnnotationColor color) => switch (color) {
  AnnotationColor.yellow => const Color(0xffffc83d),
  AnnotationColor.green => const Color(0xff70c989),
  AnnotationColor.blue => const Color(0xff70b5ef),
  AnnotationColor.pink => const Color(0xfff28bb4),
};
