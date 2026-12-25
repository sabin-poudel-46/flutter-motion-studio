// Compiles every complete Dart sample in the documentation, and checks that
// every relative link leads somewhere.
//
//   dart run tool/check_docs.dart
import 'dart:io';

final _sample = RegExp(r'^```dart\n(.*?)^```', multiLine: true, dotAll: true);
final _link = RegExp(r'(?:\]\(|(?:src|href)=")([^)"\s]+)');
const _repository = 'sabin-poudel-46/flutter-motion-studio';

Future<void> main() async {
  final pages = [
    for (final name in ['README.md', 'CONTRIBUTING.md', 'CHANGELOG.md'])
      File(name),
    File('example/README.md'),
    File('example/example.md'),
    ...Directory('doc')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.md')),
  ];
  // Inside lib, so that the package's own dependencies apply.
  final scratch = Directory('lib/src/doc_samples');
  if (scratch.existsSync()) scratch.deleteSync(recursive: true);
  scratch.createSync();

  final broken = <String>[];
  var samples = 0, links = 0;
  try {
    for (final page in pages) {
      final text = page.readAsStringSync();
      for (final match in _sample.allMatches(text)) {
        if (!match[1]!.contains("import 'package:")) continue;
        final name = page.path.replaceAll(RegExp(r'\W+'), '_').toLowerCase();
        File('${scratch.path}/${name}_${samples++}.dart').writeAsStringSync(
          // Samples hold state that the reader is meant to change.
          '// ignore_for_file: prefer_final_fields, public_member_api_docs\n${match[1]}',
        );
      }
      final prose = text.replaceAll(_sample, '');
      for (final match in _link.allMatches(prose)) {
        var target = match[1]!.split('#').first;
        for (final root in [
          'https://github.com/$_repository/blob/main/',
          'https://github.com/$_repository/tree/main/',
          'https://raw.githubusercontent.com/$_repository/main/',
        ]) {
          if (target.startsWith(root)) {
            target = File(target.substring(root.length)).absolute.path;
          }
        }
        if (target.isEmpty || target.contains('://')) continue;
        links++;
        final path = page.absolute.uri.resolve(target).toFilePath();
        if (FileSystemEntity.typeSync(path) == FileSystemEntityType.notFound) {
          broken.add('${page.path}: $target');
        }
      }
    }
    final result = await Process.run('dart', [
      'analyze',
      '--fatal-infos',
      scratch.path,
    ]);
    stdout.write(result.stdout);
    stderr.write(result.stderr);
    broken.forEach(stderr.writeln);
    stdout.writeln(
      '$samples samples, $links links, ${broken.length} broken links',
    );
    exitCode = result.exitCode != 0 || broken.isNotEmpty ? 1 : 0;
  } finally {
    scratch.deleteSync(recursive: true);
  }
}
