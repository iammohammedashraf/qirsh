// lib/widgets/analysis_figure.dart
//
// The one figure the Analysis screen draws, on every tab.
//
// The screen's ruling is that no number is a dead end, so [onTap] is required:
// a figure that opens nothing is not drawn as a figure, it is a sentence. Before
// this widget the month tab had `_StatCard` (tinted, tappable) and the year tab
// had `_SummaryCard` (neutral, not tappable) drawing the same kind of thing two
// different ways, which is the shape the rulings call out.
import 'package:flutter/material.dart';

class AnalysisFigure extends StatelessWidget {
  /// What the figure is: "Income", "Savings rate", "Spent on food".
  final String label;

  /// The figure itself, already formatted and in the app's numeral set.
  final String value;

  /// The currency, written in the app's language - «جنيه مصري» in Arabic, the
  /// code in English. A tile a third of the screen wide has no room for the
  /// unit beside the figure, and writing it into the figure is what cut the
  /// year's totals to "...11,525.00 E". The unit gets its own line.
  final String? unit;

  /// The colour that carries the meaning, the way every card in the app does.
  final Color color;

  /// Where the number leads. Required: a figure with no destination is not a
  /// figure.
  final VoidCallback onTap;

  const AnalysisFigure({
    super.key,
    required this.label,
    required this.value,
    this.unit,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: isDark ? 0.16 : 0.08),
          borderRadius: BorderRadius.circular(16),
          border:
              Border.all(color: color.withValues(alpha: isDark ? 0.35 : 0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 11, color: color, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            // A figure is never cut: it shrinks to the width it has. An
            // ellipsized total is a wrong number, not a narrow one.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(value,
                  maxLines: 1,
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w800, color: color)),
            ),
            if (unit != null)
              Text(unit!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 10,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                      color: color.withValues(alpha: 0.8))),
          ],
        ),
      ),
    );
  }
}
