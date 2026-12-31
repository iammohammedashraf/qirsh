// lib/utils/frame_metrics.dart
// note: what the app's own frames cost, measured on the phone it is running on.
//
// The emulator renders in software, so it can rank screens and show a delta but
// it cannot say what his device does. This records the phone's own frame
// timings - build and raster - and keeps a short window of them, so the answer
// to "is it slow, and where" comes from the hardware that feels slow.
//
// Off by default and invisible when off: nothing is recorded, nothing is drawn
// and no frame is spent. It is turned on from the version sheet by a long
// press on the version line, which is a gesture nobody makes by accident.
import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One frame's cost, in milliseconds.
class FrameCost {
  final double build;
  final double raster;
  const FrameCost(this.build, this.raster);
}

/// The numbers over the window that was kept, in the shape the perf probe uses
/// so a phone's report and the emulator's can be read side by side.
class FrameReport {
  final int frames;
  final double buildAvg;
  final double rasterAvg;
  final double rasterP90;
  final double rasterWorst;
  final int over16;
  final int over32;
  const FrameReport({
    required this.frames,
    required this.buildAvg,
    required this.rasterAvg,
    required this.rasterP90,
    required this.rasterWorst,
    required this.over16,
    required this.over32,
  });

  bool get isEmpty => frames == 0;

  /// The line a person can copy into a message. Plain, no jargon beyond the
  /// words the numbers need.
  String get line => isEmpty
      ? 'frames=0 (nothing recorded yet)'
      : 'frames=$frames build_avg=${buildAvg.toStringAsFixed(2)}ms '
          'raster_avg=${rasterAvg.toStringAsFixed(2)}ms '
          'raster_p90=${rasterP90.toStringAsFixed(2)}ms '
          'raster_worst=${rasterWorst.toStringAsFixed(2)}ms '
          'over16=$over16(${_pct(over16)}) over32=$over32(${_pct(over32)})';

  String _pct(int n) => frames == 0 ? '0%' : '${(n * 100 / frames).round()}%';
}

/// Records this device's frame timings while it is switched on.
class FrameMetrics {
  FrameMetrics._();

  /// How many frames are kept. At 60 frames a second this is about ten
  /// seconds, which is longer than any gesture a person makes and short enough
  /// that the numbers are about now rather than about the whole session.
  static const int window = 600;

  static const String prefKey = 'frame_metrics_enabled';

  static final List<FrameCost> _frames = <FrameCost>[];
  static bool _enabled = false;
  static bool _listening = false;

  static bool get enabled => _enabled;
  static int get recorded => _frames.length;

  /// Whether a timings callback is registered right now. Off, there is none:
  /// the engine then does not collect timings for an app that is not reading
  /// them.
  static bool get listening => _listening;

  /// Reads the saved switch. Called once at startup; cheap when it is off.
  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final on = prefs.getBool(prefKey) ?? false;
    if (on) {
      await setEnabled(true, persist: false);
    }
  }

  /// Turns recording on or off, and remembers the choice.
  static Future<void> setEnabled(bool on, {bool persist = true}) async {
    _enabled = on;
    if (on) {
      _listen();
    } else {
      _stop();
      _frames.clear();
    }
    if (persist) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefKey, on);
    }
  }

  static Future<bool> toggle() async {
    await setEnabled(!_enabled);
    return _enabled;
  }

  static void _listen() {
    if (_listening) return;
    _listening = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  /// Takes the callback off again. A callback left registered on a meter that
  /// is switched off asks the engine to keep collecting timings for numbers
  /// nobody is reading.
  static void _stop() {
    if (!_listening) return;
    _listening = false;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  }

  /// Test seam: records a frame without a running engine.
  static void record(FrameCost cost) {
    if (!_enabled) return;
    _frames.add(cost);
    if (_frames.length > window) _frames.removeAt(0);
  }

  static void _onTimings(List<FrameTiming> timings) {
    if (!_enabled) return;
    for (final t in timings) {
      record(FrameCost(
        t.buildDuration.inMicroseconds / 1000.0,
        t.rasterDuration.inMicroseconds / 1000.0,
      ));
    }
  }

  static void clear() => _frames.clear();

  /// The report over what was kept, newest window only.
  static FrameReport report() {
    if (_frames.isEmpty) {
      return const FrameReport(
        frames: 0,
        buildAvg: 0,
        rasterAvg: 0,
        rasterP90: 0,
        rasterWorst: 0,
        over16: 0,
        over32: 0,
      );
    }
    var build = 0.0, raster = 0.0, worst = 0.0;
    var over16 = 0, over32 = 0;
    final rasters = <double>[];
    for (final f in _frames) {
      build += f.build;
      raster += f.raster;
      rasters.add(f.raster);
      if (f.raster > worst) worst = f.raster;
      if (f.raster > 16) over16++;
      if (f.raster > 32) over32++;
    }
    rasters.sort();
    final p90 = rasters[((rasters.length - 1) * 0.9).round()];
    return FrameReport(
      frames: _frames.length,
      buildAvg: build / _frames.length,
      rasterAvg: raster / _frames.length,
      rasterP90: p90,
      rasterWorst: worst,
      over16: over16,
      over32: over32,
    );
  }
}
