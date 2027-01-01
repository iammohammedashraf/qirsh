// lib/widgets/analysis_centre_block.dart
//
// One of the four blocks the Analysis centre answers with. Every block states
// one figure, says what it means underneath, and opens the list behind it - the
// rule the whole screen follows: no number without an action.
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'motion.dart';

class AnalysisCentreBlock extends StatelessWidget {
  /// What the block answers: "This month vs last", "A day costs".
  final String label;

  /// The figure, already formatted in the app's numerals.
  final String value;

  /// The line that makes the figure mean something. Never empty: a figure with
  /// no sentence under it is the thing this screen was rebuilt to stop.
  final String meaning;

  /// The colour that carries the meaning, the way every card in the app does.
  final Color color;

  /// Where the block leads. Required for the same reason.
  final VoidCallback onTap;

  const AnalysisCentreBlock({
    super.key,
    required this.label,
    required this.value,
    required this.meaning,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PressLift(
      borderRadius: BorderRadius.circular(18),
      child: Material(
        color: cs.surfaceContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: hairlineBorderColor(cs)),
            ),
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: cs.onSurfaceVariant)),
                      const SizedBox(height: 4),
                      Text(value,
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      Text(meaning,
                          style: TextStyle(
                              fontSize: 12, color: cs.onSurfaceVariant)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded,
                    size: 18, color: cs.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
