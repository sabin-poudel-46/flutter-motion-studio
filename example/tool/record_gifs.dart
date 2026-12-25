// Records one GIF per component from the showcase's own preview stage.
//
//   flutter test tool/record_gifs.dart
//   ONLY=like-button,otp-input flutter test tool/record_gifs.dart
//
// See docs/guides/recording.md.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motion_studio_showcase/catalog/catalog.dart';
import 'package:motion_studio_showcase/widgets/motion_stage.dart';

import 'harness.dart';

const _pixelRatio = 1.5;

/// Motion graphics change every pixel, so theirs are a little smaller.
const _artRatio = 1.25;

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

/// Line art and crisp points: blending two moments would show both, so these
/// loop with a cut, and their flat colours need no dithering.
const _crisp = {'living-contours'};

/// Thousands of small moving points: fewer colours keep the file manageable.
const _busy = {'genesis', 'deep-field'};

/// Frames over which the end of an endless scene is blended into its start.
const _blend = 30;

/// Keeps pixels that have hardly changed since the last frame as they were.
///
/// A drifting gradient changes every pixel by one step out of 255. Nobody sees
/// it, but it doubles the size of the file.
void _steady(Uint8List now, Uint8List? before) {
  if (before == null) return;
  const slack = 2;
  for (var i = 0; i < now.length; i += 4) {
    if ((now[i] - before[i]).abs() <= slack &&
        (now[i + 1] - before[i + 1]).abs() <= slack &&
        (now[i + 2] - before[i + 2]).abs() <= slack) {
      now[i] = before[i];
      now[i + 1] = before[i + 1];
      now[i + 2] = before[i + 2];
    }
  }
}

/// Turns the lossless recording of a motion graphic into a GIF.
Future<void> _finish(MotionEntry e, File raw, File output, int frames) async {
  final crisp = _crisp.contains(e.id);
  final palette =
      'fps=25,split[a][b];'
      '[a]palettegen=max_colors=${crisp
          ? 40
          : _busy.contains(e.id)
          ? 96
          : 240}:stats_mode=full[p];'
      '[b][p]paletteuse=dither=${crisp ? 'none' : 'bayer:bayer_scale=3'}:diff_mode=rectangle';
  final loop = e.loops && !crisp
      ? '[0:v]split[h][t];'
            '[h]trim=end_frame=$_blend,setpts=PTS-STARTPTS,fps=50[head];'
            '[t]trim=start_frame=$_blend,setpts=PTS-STARTPTS,fps=50[tail];'
            '[tail][head]xfade=duration=${_blend / 50}:'
            'offset=${(frames - 2 * _blend) / 50},'
      : '[0:v]';
  final result = await Process.run('ffmpeg', [
    '-y', '-loglevel', 'error', '-i', raw.path, //
    '-filter_complex', '$loop$palette', '-loop', '0', output.path,
  ]);
  if (result.exitCode != 0) fail('ffmpeg: ${result.stderr}');
  await raw.delete();
}

void main() {
  final only = env('ONLY').split(',').where((s) => s.isNotEmpty).toSet();
  final shards = int.parse(env('SHARDS', '1'));
  final shard = int.parse(env('SHARD', '0'));
  final root = env('OUT', '..');

  setUpAll(prepare);

  for (final (index, entry) in catalog.indexed) {
    if (only.isNotEmpty && !only.contains(entry.id)) continue;
    if (index % shards != shard) continue;

    testWidgets(entry.id, timeout: const Timeout(Duration(minutes: 5)), (
      tester,
    ) async {
      final ratio = entry.category.isArt ? _artRatio : _pixelRatio;
      debugDisableShadows = false;
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      tester.view
        ..physicalSize = stageSize * ratio
        // Components that take a picture of their child do so at this density.
        ..devicePixelRatio = ratio;
      addTearDown(tester.view.reset);

      final width = (stageSize.width * ratio).round();
      final height = (stageSize.height * ratio).round();
      final output = File('$root/${entry.gifPath}');
      final raw = File('${Directory.systemTemp.path}/${entry.id}.mkv');
      var frames = 0;
      Uint8List? shown;
      final ffmpeg = (await tester.runAsync(() async {
        await output.parent.create(recursive: true);
        return Process.start('ffmpeg', [
          '-y', '-loglevel', 'error', //
          '-f', 'rawvideo', '-pix_fmt', 'rgba',
          '-s', '${width}x$height', '-r', '50', '-i', '-',
          if (entry.category.isArt) ...[
            // Kept lossless first: a loop is closed once its length is known.
            '-c:v', 'ffv1', raw.path,
          ] else ...[
            '-filter_complex',
            // One palette for the whole clip keeps colours from flickering.
            '[0:v]fps=${_halfRate.contains(entry.id) ? 25 : 50},split[a][b];'
                '[a]palettegen=max_colors=255:stats_mode=full[p];'
                '[b][p]paletteuse=dither=bayer:bayer_scale=${_halfRate.contains(entry.id) ? 3 : 4}:diff_mode=rectangle',
            '-loop', '0', output.path,
          ],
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
            final image = await boundary.toImage(pixelRatio: ratio);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            );
            image.dispose();
            frames++;
            final picture = bytes!.buffer.asUint8List();
            if (entry.category.isArt) _steady(picture, shown);
            shown = picture;
            ffmpeg.stdin.add(picture);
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
          if (entry.category.isArt) await _finish(entry, raw, output, frames);
        });
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 6));
        debugDefaultTargetPlatformOverride = null;
        debugDisableShadows = true;
      }
    });
  }
}
