import 'package:flutter_motion_studio/flutter_motion_studio.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

/// Dart source with light syntax colouring and a copy button.
class CodeView extends StatelessWidget {
  const CodeView(this.code, {super.key});
  final String code;

  static const _paper = Color(0xFF171B26);
  static const _text = Color(0xFFDDE3F0);

  static final _tokens = RegExp(
    r'(?<comment>//[^\n]*)'
    r"|(?<string>'(?:\\.|[^'\\])*')"
    r'|(?<number>\b(?:0x[0-9A-Fa-f]+|\d+(?:\.\d+)?)\b)'
    r'|(?<keyword>\b(?:import|const|final|late|void|return|async|await|if|for|true|false|null|int|double|bool|this)\b)'
    r'|(?<type>\b_?[A-Z]\w*)'
    r'|(?<param>\b[a-z]\w*(?=:))',
  );

  static const _colors = {
    'comment': Color(0xFF8A95AD),
    'string': Color(0xFFFFC98B),
    'number': Color(0xFFFF9E8A),
    'keyword': Color(0xFFC3B3FF),
    'type': Color(0xFF8ED1FF),
    'param': Color(0xFFA9E3C4),
  };

  static TextSpan highlight(String code) {
    final spans = <TextSpan>[];
    var end = 0;
    for (final match in _tokens.allMatches(code)) {
      if (match.start > end) {
        spans.add(TextSpan(text: code.substring(end, match.start)));
      }
      final kind = _colors.keys.firstWhere((k) => match.namedGroup(k) != null);
      spans.add(
        TextSpan(
          text: match[0],
          style: TextStyle(color: _colors[kind]),
        ),
      );
      end = match.end;
    }
    spans.add(TextSpan(text: code.substring(end)));
    return TextSpan(children: spans);
  }

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: _paper,
      borderRadius: BorderRadius.circular(20),
    ),
    clipBehavior: Clip.antiAlias,
    child: Stack(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(20, 60, 20, 22),
          child: SelectableText.rich(
            highlight(code),
            style: const TextStyle(
              fontFamily: Fonts.code,
              fontSize: 13,
              height: 1.6,
              color: _text,
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: Container(
            color: _paper,
            padding: const EdgeInsets.fromLTRB(20, 8, 8, 6),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Dart',
                    style: TextStyle(
                      color: _text,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Theme(
                  data: Theme.of(context).copyWith(
                    colorScheme: const ColorScheme.dark(
                      surfaceContainerHighest: Color(0xFF2A3042),
                      onSurface: _text,
                    ),
                  ),
                  child: CopyButton(
                    text: code,
                    color: _text,
                    copiedColor: const Color(0xFF7FE0B0),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
