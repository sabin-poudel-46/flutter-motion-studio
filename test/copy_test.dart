import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'host.dart';

void main() {
  void clipboard(Future<Object?> Function(MethodCall call) answer) {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, answer);
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
  }

  testWidgets('CopyButton confirms once the text is on the clipboard', (
    tester,
  ) async {
    final done = Completer<Object?>();
    MethodCall? sent;
    clipboard((call) {
      if (call.method != 'Clipboard.setData') return Future.value();
      sent = call;
      return done.future;
    });
    var copied = 0;
    await tester.pumpWidget(
      host(CopyButton(text: 'abc', onCopied: () => copied++)),
    );
    await tester.tap(find.byType(CopyButton));
    await tester.pump();
    expect((sent!.arguments as Map)['text'], 'abc');
    expect(copied, 0);
    done.complete();
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    expect(copied, 1);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('CopyButton claims nothing when the platform refuses', (
    tester,
  ) async {
    clipboard((call) async {
      if (call.method != 'Clipboard.setData') return null;
      throw PlatformException(code: 'copy_fail');
    });
    final log = <Object>[];
    await tester.pumpWidget(
      host(
        CopyButton(
          text: 'abc',
          onCopied: () => log.add('copied'),
          onFailed: log.add,
        ),
      ),
    );
    await tester.tap(find.byType(CopyButton));
    await tester.pumpAndSettle();
    expect(log.single, isA<PlatformException>());
    expect(find.text('Copied'), findsNothing);
  });

  testWidgets('CopyButton can go away while it is copying', (tester) async {
    final done = Completer<Object?>();
    clipboard(
      (call) => call.method == 'Clipboard.setData'
          ? done.future
          : Future<Object?>.value(),
    );
    await tester.pumpWidget(host(const CopyButton(text: 'abc')));
    await tester.tap(find.byType(CopyButton));
    await tester.pumpWidget(host(const SizedBox()));
    done.complete();
    await tester.pump();
  });
}
