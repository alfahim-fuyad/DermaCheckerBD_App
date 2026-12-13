/// Mini rich-text renderer for the chatbot's allowlisted HTML replies
/// (b, i, em, strong, code, br, ul, ol, li, p — the same allowlist the
/// backend applies to Gemini/FAQ answers). No WebView, no external package.
library;

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

/// Renders a small HTML subset into Flutter text/widgets.
class RichTextView extends StatelessWidget {
  const RichTextView(this.html, {super.key, this.baseStyle, this.color});

  final String html;
  final TextStyle? baseStyle;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = baseStyle ?? DcType.body(size: 14, color: color);
    return _HtmlBlock(html: html, style: style);
  }
}

class _HtmlBlock extends StatelessWidget {
  const _HtmlBlock({required this.html, required this.style});

  final String html;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    // Split into block-level chunks (p / ul / ol), else one paragraph.
    final blockRe = RegExp(r'<(p|ul|ol)[^>]*>(.*?)</\1>', dotAll: true);
    var consumed = 0;
    for (final m in blockRe.allMatches(html)) {
      if (m.start > consumed) {
        children.add(_inline(html.substring(consumed, m.start), style));
      }
      if (m.group(1) == 'p') {
        children.add(_inline(m.group(2) ?? '', style));
      } else {
        children.add(_list(m.group(2) ?? '', style, ordered: m.group(1) == 'ol'));
      }
      consumed = m.end;
    }
    if (consumed < html.length) {
      children.add(_inline(html.substring(consumed), style));
    }
    if (children.isEmpty) children.add(_inline(html, style));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (final c in children) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: c)],
    );
  }

  Widget _inline(String text, TextStyle style) {
    final spans = <TextSpan>[];
    _parseInline(text, style, spans, bold: false, italic: false, mono: false);
    if (spans.isEmpty) return const SizedBox.shrink();
    return Text.rich(
      TextSpan(children: spans),
    );
  }

  void _parseInline(
    String text,
    TextStyle style,
    List<TextSpan> spans, {
    required bool bold,
    required bool italic,
    required bool mono,
  }) {
    final tagRe = RegExp(r'<(b|strong|i|em|code|br)[^>]*/?>');
    var pos = 0;
    for (final m in tagRe.allMatches(text)) {
      if (m.start > pos) {
        spans.add(_plainSpan(
            _stripTags(text.substring(pos, m.start)), style,
            bold: bold, italic: italic, mono: mono));
      }
      final tag = m.group(1)!;
      if (tag == 'br') {
        spans.add(const TextSpan(text: '\n'));
      } else {
        final isClosing = text.startsWith('</', m.start);
        final inner = _contentAfter(text, m.end, tag);
        if (isClosing) {
          pos = m.end;
          continue;
        }
        spans.add(_plainSpan(_stripTags(inner), style,
            bold: bold || tag == 'b' || tag == 'strong',
            italic: italic || tag == 'i' || tag == 'em',
            mono: mono || tag == 'code'));
        final endTag = '</$tag>';
        final end = text.indexOf(endTag, m.end);
        pos = end == -1 ? text.length : end + endTag.length;
        continue;
      }
      pos = m.end;
    }
    if (pos < text.length) {
      spans.add(_plainSpan(_stripTags(text.substring(pos)), style,
          bold: bold, italic: italic, mono: mono));
    }
  }

  String _contentAfter(String text, int from, String tag) {
    final endTag = '</$tag>';
    final end = text.indexOf(endTag, from);
    return end == -1 ? text.substring(from) : text.substring(from, end);
  }

  String _stripTags(String s) =>
      s.replaceAll(RegExp(r'<[^>]+>'), '').replaceAll('&amp;', '&').trim();

  TextSpan _plainSpan(String text, TextStyle style,
      {required bool bold, required bool italic, required bool mono}) {
    return TextSpan(
      text: text,
      style: style.copyWith(
        fontWeight: bold ? FontWeight.w700 : null,
        fontStyle: italic ? FontStyle.italic : null,
        fontFamily: mono ? DcType.monoFamily : null,
        backgroundColor: mono ? DcColors.bgSoft : null,
        fontSize: mono ? 12.5 : null,
      ),
    );
  }

  Widget _list(String inner, TextStyle style, {required bool ordered}) {
    final items = RegExp(r'<li[^>]*>(.*?)</li>', dotAll: true)
        .allMatches(inner)
        .map((m) => m.group(1) ?? '')
        .toList();
    if (items.isEmpty) return _inline(inner, style);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ordered ? '${i + 1}.' : '•',
                  style: style.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: 8),
                Expanded(child: _inline(items[i], style)),
              ],
            ),
          ),
      ],
    );
  }
}
