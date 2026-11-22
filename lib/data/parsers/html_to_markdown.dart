/// 把校務系統（ASP.NET Web Forms）的 HTML 轉成精簡 Markdown。
///
/// 校方頁面是「表格疊表格」的舊式版面，直接顯示原始 HTML 無法在手機閱讀，
/// 因此只保留看得懂的內容：標題、段落、清單、表格列。
/// 腳本、表單控制項與隱藏欄位一律丟棄（VIEWSTATE 不進畫面）。
library;

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

const Set<String> _skipTags = {
  'script',
  'style',
  'noscript',
  'head',
  'link',
  'meta',
  'input',
  'select',
  'option',
  'textarea',
  'button',
  'iframe',
  'frameset',
  'frame',
  'svg',
  'canvas',
  'object',
  'embed',
};

const Map<String, int> _headingTags = {
  'h1': 1,
  'h2': 2,
  'h3': 3,
  'h4': 4,
  'h5': 5,
  'h6': 6,
};

/// 這些標籤結束時視為一個段落結束。
const Set<String> _blockTags = {
  'p',
  'div',
  'section',
  'article',
  'header',
  'footer',
  'main',
  'nav',
  'ul',
  'ol',
  'dl',
  'dt',
  'dd',
  'table',
  'tbody',
  'thead',
  'tfoot',
  'form',
  'center',
  'fieldset',
  'figure',
  'blockquote',
};

final RegExp _whitespace = RegExp(r'[\s\u00a0]+');

/// 將 [html] 轉成 Markdown；空頁面回傳空字串。
String htmlToMarkdown(String html) {
  if (html.trim().isEmpty) return '';
  final document = html_parser.parse(html);
  final root = document.body ?? document.documentElement;
  if (root == null) return '';
  final writer = _MarkdownWriter();
  for (final node in root.nodes) {
    writer.write(node);
  }
  return writer.finish();
}

class _MarkdownWriter {
  final List<List<String>> _blocks = <List<String>>[];
  final StringBuffer _inline = StringBuffer();
  bool _rowOpen = false;

  void write(Node node) {
    if (node is Text) {
      _text(node.text);
      return;
    }
    if (node is! Element) return;
    final tag = node.localName ?? '';
    if (_skipTags.contains(tag) || node.attributes.containsKey('hidden')) {
      return;
    }
    if (tag == 'br') {
      paragraph();
      return;
    }
    final heading = _headingTags[tag];
    if (heading != null) {
      paragraph();
      final value = _inlineText(node);
      if (value.isNotEmpty) _line('${'#' * heading} $value');
      return;
    }
    if (tag == 'li') {
      paragraph();
      final value = _inlineText(node);
      if (value.isNotEmpty) _line('- $value');
      return;
    }
    if (tag == 'tr') {
      paragraph();
      _row(<String>[
        for (final cell in node.children)
          if (cell.localName == 'td' || cell.localName == 'th')
            _inlineText(cell),
      ]);
      return;
    }
    if (tag == 'hr') {
      paragraph();
      return;
    }
    for (final child in node.nodes) {
      write(child);
    }
    if (_blockTags.contains(tag)) paragraph();
  }

  void _text(String value) {
    final collapsed = value.replaceAll(_whitespace, ' ');
    if (collapsed.trim().isEmpty) return;
    if (_inline.isNotEmpty) _inline.write(' ');
    _inline.write(collapsed.trim());
  }

  void paragraph() {
    final value = _inline.toString().trim();
    _inline.clear();
    _rowOpen = false;
    if (value.isEmpty) return;
    _blocks.add(<String>[value]);
  }

  void _line(String value) {
    final text = value.trim();
    if (text.isEmpty) return;
    _rowOpen = false;
    _blocks.add(<String>[text]);
  }

  void _row(List<String> cells) {
    final values = cells
        .map((cell) => cell.trim())
        .where((cell) => cell.isNotEmpty)
        .toList(growable: false);
    if (values.isEmpty) return;
    final row = '| ${values.join(' | ')} |';
    if (_rowOpen && _blocks.isNotEmpty) {
      _blocks.last.add(row);
    } else {
      _blocks.add(<String>[row]);
      _rowOpen = true;
    }
  }

  String finish() {
    paragraph();
    final buffer = StringBuffer();
    for (var index = 0; index < _blocks.length; index++) {
      if (index > 0) buffer.write('\n\n');
      buffer.write(_blocks[index].join('\n'));
    }
    return buffer.toString().trim();
  }
}

/// 取元素的純文字（忽略腳本與隱藏欄位，區塊之間補空白）。
String _inlineText(Node node) {
  final buffer = StringBuffer();

  void walk(Node current) {
    if (current is Text) {
      buffer.write(current.text);
      return;
    }
    if (current is! Element) return;
    final tag = current.localName ?? '';
    if (_skipTags.contains(tag) || current.attributes.containsKey('hidden')) {
      return;
    }
    if (tag == 'br') {
      buffer.write(' ');
      return;
    }
    for (final child in current.nodes) {
      walk(child);
    }
    buffer.write(' ');
  }

  walk(node);
  return buffer.toString().replaceAll(_whitespace, ' ').trim();
}
