import 'dart:convert';

import 'package:flutter/material.dart';

import '../providers/app_provider.dart';
import '../screens/bank_reader_screen.dart';

/// One experimental feature, and the words it is drawn with.
///
/// Nothing finished lives here: the Lab is where a feature sits while it is
/// still being built, and it leaves when it is done.
class LabFeature {
  final String id;

  /// The name in both languages. The app's other settings copy lives in ARB,
  /// but a Lab entry is expected to be removed again, and a string that comes
  /// and goes from the ARB files leaves a trail of dead keys behind it.
  final String name;
  final String nameAr;
  final String blurb;
  final String blurbAr;

  /// The feature's own settings screen, opened by tapping its row. The Lab
  /// owns the list, the master switch and the routing; what a feature lets a
  /// person change is the feature's business, so it supplies the page itself.
  final WidgetBuilder settings;

  const LabFeature({
    required this.id,
    required this.name,
    required this.nameAr,
    required this.blurb,
    required this.blurbAr,
    required this.settings,
  });

  String nameIn(String languageCode) =>
      languageCode.toLowerCase().startsWith('ar') ? nameAr : name;

  String blurbIn(String languageCode) =>
      languageCode.toLowerCase().startsWith('ar') ? blurbAr : blurb;
}

/// What the Lab lists. A feature joins this list in the same round its real
/// settings page exists behind its row: a row that opens a page saying only
/// "nothing to set yet" is scaffolding, and scaffolding does not ship.
final List<LabFeature> kLabFeatures = <LabFeature>[kBankReaderFeature];

/// The bank reader, and its first tenant row.
///
/// The reader's settings - senders, sender to account, the transfer gap, how
/// far back the first read goes, the default category - live on
/// [BankReaderScreen] itself, which is one screen holding the list and its
/// settings. So the row opens that screen: the honest wiring, rather than a
/// page invented to give the row somewhere to go. Extracting the settings half
/// into a page of its own is worth doing on its own merits, with its own
/// frames, and not inside the round whose job is to stop the Lab slipping.
final LabFeature kBankReaderFeature = LabFeature(
  id: 'bank_reader',
  name: 'Bank message reader',
  nameAr: 'قارئ رسائل البنك',
  blurb: 'Reads a bank message and offers the transaction it describes.',
  blurbAr: 'يقرأ رسالة البنك ويقترح المعاملة التي تصفها.',
  settings: (context) => const BankReaderScreen(),
);

/// Whether [id] is on right now: the master switch is a gate over the whole
/// page, and a feature the person never touched is off.
bool labFeatureOn(AppSettings settings, String id) {
  if (!settings.labMaster) return false;
  return labSwitchValue(settings, id);
}

/// The person's own choice for [id], whatever the master switch says. This is
/// what the master switch must not erase.
bool labSwitchValue(AppSettings settings, String id) {
  final raw = settings.labSwitches;
  if (raw.isEmpty) return false;
  try {
    final map = jsonDecode(raw);
    if (map is Map && map[id] is bool) return map[id] as bool;
  } catch (_) {}
  return false;
}

/// Records one feature's switch. [on] false is stored as false rather than
/// removed, so a feature the person turned off stays off after the master
/// switch goes off and on again.
String labSwitchesWith(String current, String id, bool on) {
  Map<String, dynamic> map = {};
  if (current.isNotEmpty) {
    try {
      final decoded = jsonDecode(current);
      if (decoded is Map) map = Map<String, dynamic>.from(decoded);
    } catch (_) {}
  }
  map[id] = on;
  return jsonEncode(map);
}
