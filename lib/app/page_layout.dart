import 'package:flutter/widgets.dart';

double pageHorizontalPadding(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 1200 ? 24 : 16;
