// The meter is off until it is asked, records nothing while off, and reports
// the same shape the emulator's probe reports so the two can be read together.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/utils/frame_metrics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await FrameMetrics.setEnabled(false);
    FrameMetrics.clear();
  });

  test('off, it records nothing at all', () async {
    FrameMetrics.record(const FrameCost(2, 20));
    expect(FrameMetrics.recorded, 0);
    expect(FrameMetrics.report().isEmpty, isTrue);
    expect(FrameMetrics.report().line, contains('frames=0'));
  });

  test('on, it keeps a window and reports the percentiles', () async {
    await FrameMetrics.setEnabled(true);
    // Nine frames at 10ms and one at 100ms: the average hides the one that
    // hurts, which is why the p90 and the worst are both reported.
    for (var i = 0; i < 9; i++) {
      FrameMetrics.record(const FrameCost(2, 10));
    }
    FrameMetrics.record(const FrameCost(4, 100));
    final r = FrameMetrics.report();
    expect(r.frames, 10);
    expect(r.rasterAvg, closeTo(19, 0.01));
    // Nine of the ten frames are 10ms, so the ninetieth percentile is still
    // 10: the average and the p90 both hide the one frame that hurts, which is
    // why the worst is reported beside them.
    expect(r.rasterP90, 10);
    expect(r.rasterWorst, 100);
    expect(r.over16, 1);
    expect(r.over32, 1);
    expect(r.line, contains('frames=10'));
    expect(r.line, contains('over16=1(10%)'));
  });

  test('the window drops the oldest frames rather than growing', () async {
    await FrameMetrics.setEnabled(true);
    for (var i = 0; i < FrameMetrics.window + 25; i++) {
      FrameMetrics.record(FrameCost(1, i.isEven ? 8 : 9));
    }
    expect(FrameMetrics.recorded, FrameMetrics.window);
  });

  test('the timings callback comes off when the meter goes off', () async {
    // A callback left registered asks the engine to keep collecting timings
    // for numbers nobody reads.
    expect(FrameMetrics.listening, isFalse);
    await FrameMetrics.setEnabled(true);
    expect(FrameMetrics.listening, isTrue);
    await FrameMetrics.setEnabled(false);
    expect(FrameMetrics.listening, isFalse);
  });

  test('switching it off forgets what it had', () async {
    await FrameMetrics.setEnabled(true);
    FrameMetrics.record(const FrameCost(1, 12));
    await FrameMetrics.setEnabled(false);
    expect(FrameMetrics.recorded, 0);
    expect(FrameMetrics.enabled, isFalse);
  });

  test('the switch is remembered', () async {
    await FrameMetrics.setEnabled(true);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(FrameMetrics.prefKey), isTrue);
  });
}
