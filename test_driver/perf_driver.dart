// Host side of the speed probe: prints what each report key measured.
//
// The summaries arrive as the driver's response data, one entry per
// `binding.traceAction(..., reportKey: ...)` in the probe. Printing them as one
// line each keeps the numbers in the job log, where they can be quoted in a
// report, instead of inside a JSON file nobody opens.
import 'dart:convert';

import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver(
      responseDataCallback: (data) async {
        if (data == null) {
          print('PERF: the probe returned no data');
          return;
        }
        for (final entry in data.entries) {
          print('PERF ${entry.key}: ${jsonEncode(entry.value)}');
        }
      },
    );
