import 'package:fbooks/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widget_previews.dart';

class ReaderAppearanceOption extends StatelessWidget {
  const ReaderAppearanceOption({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        backgroundColor: backgroundColor,
        foregroundColor: foregroundColor,
        side: BorderSide(
          color: selected
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.outlineVariant,
          width: selected ? 2 : 1,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ExcludeSemantics(
              child: Text('Aa', style: TextStyle(fontSize: 24)),
            ),
            const SizedBox(height: 4),
            Text(label, textAlign: TextAlign.center),
          ],
        ),
      ),
    ),
  );
}

@Preview(name: 'Reading appearance', size: Size(360, 120))
Widget readerAppearancePreview() {
  var darkSelected = false;
  return MaterialApp(
    theme: buildFbooksTheme(Brightness.light),
    home: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: StatefulBuilder(
          builder: (context, setState) {
            return Row(
              children: [
                Expanded(
                  child: ReaderAppearanceOption(
                    label: 'Light',
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    selected: !darkSelected,
                    onPressed: () => setState(() => darkSelected = false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ReaderAppearanceOption(
                    label: 'Dark',
                    backgroundColor: const Color(0xFF242424),
                    foregroundColor: const Color(0xFFE0E0E0),
                    selected: darkSelected,
                    onPressed: () => setState(() => darkSelected = true),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}
