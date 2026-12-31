// lib/theme/ember_motion.dart
// note: The motion half of the presentation system. Every duration, curve and
// travel distance the app uses lives here, so a screen cannot invent its own
// feel. Screens read these; they never write a Duration or a Curve of their
// own.
//
// Two rules decide the values:
//  - A sheet keeps the platform's own feel. It is the gesture people already
//    know from every other app on the phone, so we only set its speed.
//  - Nothing a person taps repeatedly in a row animates on the tap: a tab, a
//    chip or a filter changes at once. Motion is for arriving somewhere, not
//    for answering a tap.
import 'package:flutter/material.dart';

class EmberMotion {
  EmberMotion._();

  /// The shortest move: a colour or a tint answering a state change.
  static const Duration fast = Duration(milliseconds: 160);

  /// The standard move: a page arriving, a row settling, a figure changing.
  static const Duration base = Duration(milliseconds: 240);

  /// The long move: a sheet, or a screen that carries a hero figure.
  static const Duration slow = Duration(milliseconds: 320);

  /// The curve most moves use: quick to leave, gentle to arrive.
  static const Curve standard = Curves.easeOutCubic;

  /// The curve for the one thing a screen is about.
  static const Curve emphasized = Curves.easeOutQuint;

  /// The curve of something that lands rather than slides.
  static const Curve settle = Curves.easeOutBack;

  /// How far a page or a row travels as it arrives, in logical pixels.
  ///
  /// Twenty-two rather than fourteen: at fourteen a full screen read as a
  /// cross-fade, because the travel was under a fortieth of the height and the
  /// eye never saw it. The travel is the same work to draw - it is a transform
  /// on a layer the screen already paints.
  static const double rise = 22;

  /// The glass sheet's rise and fall. One number each, named here, because
  /// this is the most-seen transition in the app and the owner judges it by
  /// feel: the rise was 260ms before the motion pass, and it is 320 now. Put
  /// it back by changing this line, not by hunting for a literal.
  static const Duration sheetRise = Duration(milliseconds: 320);
  static const Duration sheetFall = Duration(milliseconds: 160);

  /// A bottom sheet's own animation. The platform draws it; we set the pace.
  static final AnimationStyle sheet = AnimationStyle(
    duration: slow,
    curve: standard,
    reverseDuration: fast,
    reverseCurve: Curves.easeInCubic,
  );

  /// The app's page transition: the new screen fades in over a short rise.
  /// Reduced motion drops both and shows the screen.
  static Route<T> page<T>(WidgetBuilder builder, {RouteSettings? settings}) {
    return PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: base,
      reverseTransitionDuration: fast,
      pageBuilder: (context, animation, secondary) => builder(context),
      transitionsBuilder: (context, animation, secondary, child) {
        if (MediaQuery.of(context).disableAnimations) return child;
        final curved = CurvedAnimation(
          parent: animation,
          curve: emphasized,
          reverseCurve: Curves.easeInCubic,
        );
        // The screen underneath gives way a little as the new one comes over
        // it. Without this the old page sat perfectly still and the push read
        // as a picture fading in over a picture, which is the flatness the
        // owner called weak. It is a translation of a layer already painted,
        // so it costs the frame nothing.
        final leaving = CurvedAnimation(
          parent: secondary,
          curve: standard,
          reverseCurve: standard,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: Offset.zero,
            end: const Offset(-rise / 900, 0),
          ).animate(leaving),
          child: FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, rise / 600),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          ),
        );
      },
    );
  }

  /// Whether a widget should animate at all on this device.
  static bool allowed(BuildContext context) =>
      !MediaQuery.of(context).disableAnimations;
}
