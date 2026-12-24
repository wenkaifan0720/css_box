import 'package:css_box/runtime.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child, {bool disableAnimations = false, Size size = const Size(800, 600)}) {
  return MediaQuery(
    data: MediaQueryData(size: size, disableAnimations: disableAnimations),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: child),
    ),
  );
}

void main() {
  group('Interact multi-pointer :active', () {
    testWidgets('stays pressed while a second pointer remains down until both release', (tester) async {
      var hovered = false;
      var pressed = false;
      var builds = 0;

      await tester.pumpWidget(
        _host(
          Interact(
            builder: (context, h, p) {
              hovered = h;
              pressed = p;
              builds++;
              return const SizedBox(width: 120, height: 60);
            },
          ),
        ),
      );

      final center = tester.getCenter(find.byType(Interact));
      expect(hovered, isFalse);
      expect(pressed, isFalse);
      expect(builds, 1);

      final p1 = await tester.startGesture(center - const Offset(20, 0), pointer: 1);
      await tester.pump();
      expect(pressed, isTrue);
      expect(builds, 2);

      // Second pointer down must keep pressed true without redundant rebuild.
      final p2 = await tester.startGesture(center + const Offset(20, 0), pointer: 2);
      await tester.pump();
      expect(pressed, isTrue);
      expect(builds, 2);

      // Releasing the first pointer must NOT clear pressed while pointer 2 is still down.
      await p1.up();
      await tester.pump();
      expect(pressed, isTrue);
      expect(builds, 2);

      // Releasing the second pointer clears pressed.
      await p2.up();
      await tester.pump();
      expect(pressed, isFalse);
      expect(builds, 3);
    });

    testWidgets('stays pressed when one pointer cancels and clears when the remaining pointer cancels or lifts', (
      tester,
    ) async {
      var pressed = false;

      await tester.pumpWidget(
        _host(
          Interact(
            builder: (context, _, p) {
              pressed = p;
              return const SizedBox(width: 120, height: 60);
            },
          ),
        ),
      );

      final center = tester.getCenter(find.byType(Interact));
      final p1 = await tester.startGesture(center - const Offset(10, 0), pointer: 10);
      final p2 = await tester.startGesture(center + const Offset(10, 0), pointer: 11);
      await tester.pump();
      expect(pressed, isTrue);

      await p2.cancel();
      await tester.pump();
      expect(pressed, isTrue);

      await p1.cancel();
      await tester.pump();
      expect(pressed, isFalse);
    });

    testWidgets('keeps hovered true when two mouse devices enter and only one exits', (tester) async {
      var hovered = false;

      await tester.pumpWidget(
        _host(
          Interact(
            builder: (context, h, _) {
              hovered = h;
              return const SizedBox(width: 120, height: 60);
            },
          ),
        ),
      );

      final center = tester.getCenter(find.byType(Interact));
      final m1 = TestPointer(1, PointerDeviceKind.mouse, 1);
      final m2 = TestPointer(2, PointerDeviceKind.mouse, 2);
      tester.binding.handlePointerEvent(m1.addPointer(location: Offset.zero));
      tester.binding.handlePointerEvent(m2.addPointer(location: Offset.zero));
      addTearDown(() {
        tester.binding.handlePointerEvent(m1.removePointer());
        tester.binding.handlePointerEvent(m2.removePointer());
      });
      await tester.pump();

      tester.binding.handlePointerEvent(m1.hover(center));
      await tester.pump();
      expect(hovered, isTrue);

      tester.binding.handlePointerEvent(m2.hover(center));
      await tester.pump();
      expect(hovered, isTrue);

      tester.binding.handlePointerEvent(m1.hover(Offset.zero));
      await tester.pump();
      expect(hovered, isTrue);

      tester.binding.handlePointerEvent(m2.hover(Offset.zero));
      await tester.pump();
      expect(hovered, isFalse);
    });
  });

  group('KeyframeDriver reduced-motion & didUpdateWidget lifecycle', () {
    testWidgets('toggling disableAnimations off -> on -> off restarts playback cleanly', (tester) async {
      late Animation<double> anim;

      Widget buildTree({required bool disableAnimations}) {
        return _host(
          disableAnimations: disableAnimations,
          KeyframeDriver(
            duration: const Duration(milliseconds: 1000),
            iterations: -1,
            restValue: 0.75,
            builder: (_, a, _) {
              anim = a;
              return const SizedBox(width: 20, height: 20);
            },
          ),
        );
      }

      // Off: starts animating from 0.0.
      await tester.pumpWidget(buildTree(disableAnimations: false));
      expect(anim.value, closeTo(0.0, 1e-6));
      await tester.pump(const Duration(milliseconds: 400));
      expect(anim.value, closeTo(0.4, 0.02));

      // On: stops immediately and snaps to restValue.
      await tester.pumpWidget(buildTree(disableAnimations: true));
      expect(anim.value, closeTo(0.75, 1e-6));
      await tester.pump(const Duration(milliseconds: 400));
      expect(anim.value, closeTo(0.75, 1e-6));

      // Off again: must NOT be locked out by stale _started; restarts from 0.0 and advances.
      await tester.pumpWidget(buildTree(disableAnimations: false));
      expect(anim.value, closeTo(0.0, 1e-6));
      await tester.pump(const Duration(milliseconds: 300));
      expect(anim.value, closeTo(0.3, 0.02));
    });

    testWidgets('mounting with disableAnimations on updates restValue and starts when turned off', (tester) async {
      late Animation<double> anim;

      Widget buildTree({required bool disableAnimations, required double restValue}) {
        return _host(
          disableAnimations: disableAnimations,
          KeyframeDriver(
            duration: const Duration(milliseconds: 500),
            iterations: 1,
            restValue: restValue,
            builder: (_, a, _) {
              anim = a;
              return const SizedBox(width: 20, height: 20);
            },
          ),
        );
      }

      await tester.pumpWidget(buildTree(disableAnimations: true, restValue: 0.25));
      expect(anim.value, closeTo(0.25, 1e-6));

      await tester.pumpWidget(buildTree(disableAnimations: true, restValue: 0.8));
      expect(anim.value, closeTo(0.8, 1e-6));
      await tester.pump(const Duration(milliseconds: 250));
      expect(anim.value, closeTo(0.8, 1e-6));

      // Turn reduced motion off: starts from 0.0 and runs to 1.0 over 500ms.
      await tester.pumpWidget(buildTree(disableAnimations: false, restValue: 0.8));
      expect(anim.value, closeTo(0.0, 1e-6));
      await tester.pump(const Duration(milliseconds: 250));
      expect(anim.value, closeTo(0.5, 0.02));
      await tester.pump(const Duration(milliseconds: 250));
      expect(anim.value, closeTo(1.0, 1e-6));
    });

    testWidgets('reduced motion cancels pending delay timer and does not trigger spurious status restarts', (
      tester,
    ) async {
      late Animation<double> anim;

      Widget buildTree({required bool disableAnimations}) {
        return _host(
          disableAnimations: disableAnimations,
          KeyframeDriver(
            duration: const Duration(milliseconds: 400),
            delay: const Duration(milliseconds: 200),
            iterations: 3,
            restValue: 0.0,
            builder: (_, a, _) {
              anim = a;
              return const SizedBox(width: 20, height: 20);
            },
          ),
        );
      }

      await tester.pumpWidget(buildTree(disableAnimations: false));
      await tester.pump(const Duration(milliseconds: 100));
      expect(anim.value, closeTo(0.0, 1e-6));

      // Enable reduced motion mid-delay; timer must cancel and stay at restValue = 0.0.
      await tester.pumpWidget(buildTree(disableAnimations: true));
      await tester.pump(const Duration(milliseconds: 300));
      expect(anim.value, closeTo(0.0, 1e-6));

      // Disable reduced motion: schedules fresh 200ms delay, then animates.
      await tester.pumpWidget(buildTree(disableAnimations: false));
      await tester.pump(const Duration(milliseconds: 100));
      expect(anim.value, closeTo(0.0, 1e-6));
      await tester.pump(const Duration(milliseconds: 100));
      // Delay expired at 200ms; advance 200ms into 400ms cycle.
      await tester.pump(const Duration(milliseconds: 200));
      expect(anim.value, closeTo(0.5, 0.02));
    });

    testWidgets('didUpdateWidget updates duration immediately mid-flight', (tester) async {
      late Animation<double> anim;

      Widget buildTree(Duration duration) {
        return _host(
          KeyframeDriver(
            duration: duration,
            iterations: -1,
            builder: (_, a, _) {
              anim = a;
              return const SizedBox(width: 20, height: 20);
            },
          ),
        );
      }

      await tester.pumpWidget(buildTree(const Duration(milliseconds: 1000)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(anim.value, closeTo(0.2, 0.02));

      // Speed up duration from 1000ms to 400ms; +200ms advances by +0.5 (0.2 -> 0.7).
      await tester.pumpWidget(buildTree(const Duration(milliseconds: 400)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(anim.value, closeTo(0.7, 0.02));
    });

    testWidgets('didUpdateWidget updates iterations and runs exact finite count without double-decrement', (
      tester,
    ) async {
      late Animation<double> anim;
      var completions = 0;

      Widget buildTree(int iterations) {
        return _host(
          KeyframeDriver(
            duration: const Duration(milliseconds: 200),
            iterations: iterations,
            builder: (_, a, _) {
              anim = a;
              return const SizedBox(width: 20, height: 20);
            },
          ),
        );
      }

      // Start with iterations: 1 (previously never registered a status listener!).
      await tester.pumpWidget(buildTree(1));
      anim.addStatusListener((s) {
        if (s == AnimationStatus.completed) completions++;
      });

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 16));
      expect(anim.value, closeTo(1.0, 1e-6));
      expect(completions, 1);

      // Update to iterations: 3 -> must run exactly 3 full cycles!
      completions = 0;
      await tester.pumpWidget(buildTree(3));
      expect(anim.value, closeTo(0.0, 1e-6));

      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        expect(anim.value, closeTo(0.5, 0.05), reason: 'midway through iteration ${i + 1}');
        await tester.pump(const Duration(milliseconds: 120));
      }
      expect(completions, 3);
      expect(anim.value, closeTo(1.0, 1e-6));

      // Extra time must not trigger a 4th iteration.
      await tester.pump(const Duration(milliseconds: 300));
      expect(completions, 3);
      expect(anim.value, closeTo(1.0, 1e-6));
    });

    testWidgets('didUpdateWidget updates reverse and supports infinite reverse', (tester) async {
      late Animation<double> anim;

      Widget buildTree({required bool reverse, int iterations = -1, bool alternate = false}) {
        return _host(
          KeyframeDriver(
            duration: const Duration(milliseconds: 400),
            iterations: iterations,
            reverse: reverse,
            alternate: alternate,
            builder: (_, a, _) {
              anim = a;
              return const SizedBox(width: 20, height: 20);
            },
          ),
        );
      }

      await tester.pumpWidget(buildTree(reverse: false));
      await tester.pump(const Duration(milliseconds: 100));
      expect(anim.value, closeTo(0.25, 0.02));

      // Switch to reverse: starts at 1.0 and moves down toward 0.0.
      await tester.pumpWidget(buildTree(reverse: true));
      expect(anim.value, closeTo(1.0, 1e-6));
      await tester.pump(const Duration(milliseconds: 100));
      expect(anim.value, closeTo(0.75, 0.02));

      // Finish first reverse cycle and verify it repeats in reverse (infinite).
      await tester.pump(const Duration(milliseconds: 320));
      await tester.pump(const Duration(milliseconds: 100));
      expect(anim.value, closeTo(0.75, 0.05));

      // Switch to alternate: true with reverse: false.
      await tester.pumpWidget(buildTree(reverse: false, alternate: true));
      expect(anim.value, closeTo(0.0, 1e-6));
      await tester.pump(const Duration(milliseconds: 500));
      // 400ms forward (0 -> 1) + 100ms reverse (1 -> 0.75).
      expect(anim.value, closeTo(0.75, 0.02));
    });

    testWidgets('didUpdateWidget pause and resume preserves progress and direction without jumping', (tester) async {
      late Animation<double> anim;

      Widget buildTree({required bool paused, bool reverse = true, int iterations = 1}) {
        return _host(
          KeyframeDriver(
            duration: const Duration(milliseconds: 400),
            iterations: iterations,
            reverse: reverse,
            paused: paused,
            builder: (_, a, _) {
              anim = a;
              return const SizedBox(width: 20, height: 20);
            },
          ),
        );
      }

      await tester.pumpWidget(buildTree(paused: false));
      await tester.pump(const Duration(milliseconds: 200));
      expect(anim.value, closeTo(0.5, 0.02));

      // Pause freezes at 0.5.
      await tester.pumpWidget(buildTree(paused: true));
      await tester.pump(const Duration(milliseconds: 300));
      expect(anim.value, closeTo(0.5, 0.02));

      // Resume continues from 0.5 -> 0.0 (does NOT jump back to 1.0!).
      await tester.pumpWidget(buildTree(paused: false));
      await tester.pump(const Duration(milliseconds: 100));
      expect(anim.value, closeTo(0.25, 0.03));
      await tester.pump(const Duration(milliseconds: 120));
      expect(anim.value, closeTo(0.0, 1e-6));
    });

    testWidgets('pausing and resuming on the reverse leg of infinite alternating animation preserves direction', (
      tester,
    ) async {
      late Animation<double> anim;

      Widget buildTree({required bool paused}) {
        return _host(
          KeyframeDriver(
            duration: const Duration(milliseconds: 400),
            iterations: -1,
            alternate: true,
            paused: paused,
            builder: (_, a, _) {
              anim = a;
              return const SizedBox(width: 20, height: 20);
            },
          ),
        );
      }

      await tester.pumpWidget(buildTree(paused: false));
      // 400ms forward (0 -> 1) + 100ms reverse (1 -> 0.75).
      await tester.pump(const Duration(milliseconds: 500));
      expect(anim.value, closeTo(0.75, 0.02));

      // Pause on reverse leg at 0.75.
      await tester.pumpWidget(buildTree(paused: true));
      await tester.pump(const Duration(milliseconds: 200));
      expect(anim.value, closeTo(0.75, 0.02));

      // Resume continues reverse (0.75 -> 0.50), not forward (0.75 -> 1.0).
      await tester.pumpWidget(buildTree(paused: false));
      await tester.pump(const Duration(milliseconds: 100));
      expect(anim.value, closeTo(0.50, 0.03));

      // Finish reverse leg to 0.0 and verify infinite alternation hands back to forward.
      await tester.pump(const Duration(milliseconds: 220));
      await tester.pump(const Duration(milliseconds: 100));
      expect(anim.value, closeTo(0.25, 0.05));
    });

    testWidgets('unrelated MediaQuery size change does not restart running animation', (tester) async {
      late Animation<double> anim;

      Widget buildTree(Size size) {
        return _host(
          size: size,
          KeyframeDriver(
            duration: const Duration(milliseconds: 1000),
            iterations: -1,
            builder: (_, a, _) {
              anim = a;
              return const SizedBox(width: 20, height: 20);
            },
          ),
        );
      }

      await tester.pumpWidget(buildTree(const Size(800, 600)));
      await tester.pump(const Duration(milliseconds: 400));
      expect(anim.value, closeTo(0.4, 0.02));

      await tester.pumpWidget(buildTree(const Size(1024, 768)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(anim.value, closeTo(0.6, 0.02));
    });

    testWidgets('handles iterations == 0 and Duration.zero cleanly without asserting', (tester) async {
      late Animation<double> anim;

      await tester.pumpWidget(
        _host(
          KeyframeDriver(
            duration: const Duration(milliseconds: 200),
            iterations: 0,
            builder: (_, a, _) {
              anim = a;
              return const SizedBox(width: 20, height: 20);
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(anim.value, closeTo(0.0, 1e-6));

      await tester.pumpWidget(
        _host(
          KeyframeDriver(
            duration: Duration.zero,
            iterations: -1,
            builder: (_, a, _) {
              anim = a;
              return const SizedBox(width: 20, height: 20);
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(anim.value, closeTo(1.0, 1e-6));
    });
  });
}
