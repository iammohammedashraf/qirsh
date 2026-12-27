import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../services/lab_features.dart';
import '../theme/ember.dart';

/// The Lab: everything experimental or incomplete, each behind its own switch.
///
/// Two rules the page is built around. A feature that has not been turned on
/// is off, so nothing experimental reaches anyone by default. And the master
/// switch is a gate, not an eraser: it silences the page without touching the
/// individual choices, so turning it back on restores exactly what the person
/// had.
class LabScreen extends StatelessWidget {
  /// The features this page lists. Injectable so a frame can show the empty
  /// page and the one-item page without pretending the app ships that way.
  final List<LabFeature> features;

  const LabScreen({super.key, this.features = kLabFeatures});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final s = app.settings;
    final cs = Theme.of(context).colorScheme;
    final lang = Localizations.localeOf(context).languageCode;
    final arabic = lang.toLowerCase().startsWith('ar');

    return Scaffold(
      appBar: AppBar(
        title: Text(arabic ? 'المختبر (تجريبي)' : 'Lab (experimental)'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          // The master switch, and what it does not do.
          EmberGroup(
            children: [
              EmberRow(
                icon: Icons.science_outlined,
                label: arabic ? 'تفعيل كل شيء' : 'Enable everything',
                // The switch is the state; a word beside it only took the
                // width the label needed and cut it to "تفعي...".
                value: '',
                trailing: Switch(
                  key: const Key('labMasterSwitch'),
                  value: s.labMaster,
                  onChanged: (v) => app.updateSetting('labMaster', v),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(4, 10, 4, 14),
            child: Text(
              arabic
                  ? 'إيقاف هذا المفتاح يوقف كل شيء هنا، ولا يمحو اختياراتك - '
                      'إعادته ترجعها كما كانت.'
                  : 'Turning this off silences everything here without erasing '
                      'your choices - turning it back on restores them.',
              style: TextStyle(
                fontSize: 11.5,
                height: 1.45,
                color: cs.onSurface.withValues(alpha: 0.55),
              ),
            ),
          ),

          if (features.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  arabic
                      ? 'لا يوجد شيء تجريبي الآن.'
                      : 'Nothing experimental right now.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface.withValues(alpha: 0.5),
                  ),
                ),
              ),
            )
          else
            EmberGroup(
              children: [
                for (final f in features)
                  EmberRow(
                    key: Key('labItem-${f.id}'),
                    icon: Icons.tune_rounded,
                    label: f.nameIn(lang),
                    // What the feature does, when it has something to say.
                    // A feature with no description is the row it was: the
                    // caption never adds an empty line.
                    caption: f.blurbIn(lang),
                    captionColor: s.labMaster
                        ? null
                        : Ember.faint.withValues(alpha: 0.5),
                    value: '',
                    // The row goes through to the feature's own settings. It
                    // stays open with the master switch off: silencing a
                    // feature should not lock a person out of its settings.
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: f.settings),
                    ),
                    // The switch turns the feature on and off; the chevron
                    // at the row's end is the same one every settings row in
                    // the app carries when it opens a page, in the same place.
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          key: Key('labSwitch-${f.id}'),
                          value: labSwitchValue(s, f.id),
                          onChanged: s.labMaster
                              ? (v) => app.updateSetting('labSwitches',
                                  labSwitchesWith(s.labSwitches, f.id, v))
                              : null,
                        ),
                        const SizedBox(width: 2),
                        const Icon(Icons.chevron_right_rounded,
                            size: 20, color: Ember.faint),
                      ],
                    ),
                  ),
              ],
            ),

          if (features.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(4, 12, 4, 0),
              child: Text(
                arabic
                    ? 'ما يبقى هنا قيد التطوير. الميزات المكتملة تُخرج من المختبر.'
                    : 'What sits here is still being built. Finished features '
                        'leave the Lab.',
                style: TextStyle(
                  fontSize: 11,
                  color: cs.onSurface.withValues(alpha: 0.45),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
