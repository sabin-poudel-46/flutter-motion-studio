// Records one GIF per component from the showcase's own preview stage.
//
//   flutter test tool/record_gifs.dart
//   ONLY=like-button,otp-input flutter test tool/record_gifs.dart
//
// See docs/guides/recording.md.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motion_studio_showcase/catalog/catalog.dart';
import 'package:motion_studio_showcase/widgets/motion_stage.dart';

import 'harness.dart';

const _pixelRatio = 1.5;

/// Full-canvas gradients and particles change every pixel of every frame.
/// Half the frame rate keeps those files at a size a README can carry.
const _halfRate = {
  'page-curl',
  'pull-lamp',
  'spoiler-veil',
  'voice-orb',
  'weather-scene',
  'wind-field',
  'aurora-background',
  'glass-panel',
  'particle-background',
  'skeleton-shimmer',
  'tilt-parallax',
};

void main() {
  final only = env('ONLY').split(',').where((s) => s.isNotEmpty).toSet();
  final shards = int.parse(env('SHARDS', '1'));
  final shard = int.parse(env('SHARD', '0'));
  final root = env('OUT', '..');

  setUpAll(loadFonts);

  for (final (index, entry) in catalog.indexed) {
    if (only.isNotEmpty && !only.contains(entry.id)) continue;
    if (index % shards != shard) continue;

    testWidgets(entry.id, timeout: const Timeout(Duration(minutes: 5)), (
      tester,
    ) async {
      debugDisableShadows = false;
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      tester.view
        ..physicalSize = stageSize
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final width = (stageSize.width * _pixelRatio).round();
      final height = (stageSize.height * _pixelRatio).round();
      final output = File('$root/${entry.gifPath}');
      final ffmpeg = (await tester.runAsync(() async {
        await output.parent.create(recursive: true);
        return Process.start('ffmpeg', [
          '-y', '-loglevel', 'error', //
          '-f', 'rawvideo', '-pix_fmt', 'rgba',
          '-s', '${width}x$height', '-r', '50', '-i', '-',
          '-filter_complex',
          // One palette for the whole clip keeps colours from flickering.
          '[0:v]fps=${_halfRate.contains(entry.id) ? 25 : 50},split[a][b];'
              '[a]palettegen=max_colors=255:stats_mode=full[p];'
              '[b][p]paletteuse=dither=bayer:bayer_scale=${_halfRate.contains(entry.id) ? 3 : 4}:diff_mode=rectangle',
          '-loop', '0', output.path,
        ]);
      }))!;
      final errors = <int>[];
      ffmpeg.stderr.listen(errors.addAll);

      final canvasKey = GlobalKey();
      final boundaryKey = GlobalKey();
      final script = PumpedScript(
        tester,
        canvasKey,
        onFrame: () async {
          final boundary =
              boundaryKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: _pixelRatio);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            );
            image.dispose();
            ffmpeg.stdin.add(bytes!.buffer.asUint8List());
            await ffmpeg.stdin.flush();
          });
        },
      );

      try {
        await tester.pumpWidget(
          StageHost(
            entry: entry,
            canvasKey: canvasKey,
            boundaryKey: boundaryKey,
            script: script,
          ),
        );
        await entry.script(script);
      } finally {
        await tester.runAsync(() async {
          await ffmpeg.stdin.close();
          final code = await ffmpeg.exitCode;
          if (code != 0) fail('ffmpeg: ${String.fromCharCodes(errors)}');
        });
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 6));
        debugDefaultTargetPlatformOverride = null;
        debugDisableShadows = true;
      }
    });
  }
}
