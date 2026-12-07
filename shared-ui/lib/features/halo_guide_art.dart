import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

const haloGuideSteps = [
  (
    1.0,
    'When powered off, hold the center recording button for 2–3 seconds',
    'Hold the round button in the center',
  ),
  (4.5, 'Keep holding until the device responds', 'Hold for about 2–3 seconds'),
  (
    6.5,
    'A steady green light means the device is on standby',
    'If the light is already green, you can release the button',
  ),
  (
    8.5,
    'If the device still does not respond, charge it first',
    'Connect the charging cable directly below the Teno logo',
  ),
  (
    10.5,
    'Plug the charging cable into the bottom port',
    'Use a compatible 5 V charger',
  ),
  (
    15.0,
    'A flashing green light means the device is charging',
    'Unplug before using the device',
  ),
  (
    16.5,
    'After charging, unplug the cable and try again',
    'This shows how to unplug the cable at any charge level',
  ),
  (
    18.0,
    'After unplugging, try turning the device on again',
    'Hold the center recording button for 2–3 seconds',
  ),
];

Widget _layer(String name) => Image.asset(
  'assets/device-media/halo-$name.webp',
  package: kIsWeb ? 'teno_mobile' : null,
  fit: BoxFit.fill,
  gaplessPlayback: true,
  excludeFromSemantics: true,
);

/// The 252 px face is inset in a transparent image to retain the real shadow.
class HaloIllustration extends StatelessWidget {
  const HaloIllustration({super.key, required this.height});
  final double height;

  @override
  Widget build(BuildContext context) {
    final scale = height / 252;
    return Center(
      child: SizedBox.square(
        dimension: height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -24 * scale,
              top: -20 * scale,
              width: 300 * scale,
              height: 304 * scale,
              child: _layer('device'),
            ),
          ],
        ),
      ),
    );
  }
}

/// All moving parts share the same clock as the captions and pause control.
class HaloGuideArt extends StatelessWidget {
  const HaloGuideArt(this.time, {super.key});
  final double time;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    double transition(double since, double duration) => reduced
        ? (time >= since ? 1 : 0)
        : Curves.ease.transform(((time - since) / duration).clamp(0, 1));
    final press = transition(1, .75) * (1 - transition(4.5, .75));
    final fingerOpacity = transition(1, .5) * (1 - transition(4.5, .5));
    final cable = transition(8.5, 1.2) * (1 - transition(15, 1.2));
    final cableOpacity = transition(8.5, .5) * (1 - transition(15.65, .5));
    final ready = time >= 4.5 && time < 6.5;
    final charging = time >= 10.5 && time < 15;
    final led = charging && !reduced
        ? .6 - .4 * math.cos((time - 10.5) * math.pi * 2 / 1.2)
        : 1.0;
    final shake = ready && !reduced && time < 4.86
        ? 2 * math.sin((time - 4.5) * math.pi * 2 / .18)
        : 0.0;
    return SizedBox(
      height: 360,
      child: LayoutBuilder(
        builder: (context, box) {
          final x = (box.maxWidth - 252) / 2 + shake, y = 18.0;
          return ClipRect(
            child: Stack(
              children: [
                Positioned(
                  left: x,
                  top: y,
                  child: const HaloIllustration(height: 252),
                ),
                if (ready || charging)
                  Positioned(
                    left: x + 88,
                    top: y + 51,
                    width: 76,
                    height: 39,
                    child: _layer(charging ? 'oled-charge' : 'oled-ready'),
                  ),
                Positioned(
                  left: x + 181,
                  top: y + 92,
                  width: 5,
                  height: 5,
                  child: Opacity(
                    opacity: led,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: ready || charging
                            ? const Color(0xff69d681)
                            : const Color(0xff202824),
                        boxShadow: ready || charging
                            ? const [
                                BoxShadow(
                                  color: Color(0x9969d681),
                                  blurRadius: 5,
                                ),
                              ]
                            : null,
                      ),
                    ),
                  ),
                ),
                if (time >= 1 && time < 4.5)
                  Positioned(
                    left: x + 90,
                    top: y + 113,
                    width: 72,
                    height: 72,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xff97bf9a),
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                if (fingerOpacity > 0)
                  Positioned(
                    left: x + 88 + 130 * (1 - press),
                    top: y + 82 + 22 * (1 - press),
                    width: 400,
                    height: 400 / 3,
                    child: Opacity(
                      opacity: fingerOpacity,
                      child: _layer('finger'),
                    ),
                  ),
                if (cableOpacity > 0)
                  Positioned(
                    left: x + 110,
                    top: y + 252 + 78 * (1 - cable),
                    width: 32,
                    height: 144,
                    child: Opacity(
                      opacity: cableOpacity,
                      child: const _ChargingCable(),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ChargingCable extends StatelessWidget {
  const _ChargingCable();
  @override
  Widget build(BuildContext context) => const Stack(
    children: [
      Positioned(
        left: 11,
        top: 33,
        width: 10,
        height: 100,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xff242a30), Color(0xff616a74), Color(0xff272d32)],
            ),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(5)),
          ),
        ),
      ),
      Positioned(
        top: 0,
        left: 0,
        width: 32,
        height: 35,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xff252a30), Color(0xff626b74), Color(0xff262c32)],
            ),
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(5),
              bottom: Radius.circular(9),
            ),
          ),
        ),
      ),
    ],
  );
}
