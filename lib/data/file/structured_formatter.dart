import 'dart:convert';

import 'package:server_box/data/file/file_preview.dart';
import 'package:xml/xml.dart';
// `package:yaml`'s public `loadYaml` eagerly hashes collection-valued mapping
// keys with unmemoized `deepHashCode` before any node budget applies. Inspect
// the libyaml event stream from `Parser` first to reject collection keys and
// cap event count linearly.
// ignore: implementation_imports
import 'package:yaml/src/event.dart' as yaml_event;
// ignore: implementation_imports
import 'package:yaml/src/parser.dart' as yaml_parser;
import 'package:yaml/yaml.dart';

/// Maximum rows parsed into a table preview for CSV/TSV files.
const kStructuredMaxTableRows = 5000;

/// Maximum columns parsed per row for CSV/TSV files so adversarial lines cannot
/// blow up table layout.
const kStructuredMaxTableCols = 100;

/// Maximum tree nodes materialized for JSON/YAML/XML structured previews.
const kStructuredMaxTreeNodes = 10000;

/// Maximum nesting depth when traversing dynamic/YAML graphs.
const kStructuredMaxDepth = 32;

/// Maximum formatted-source characters kept for the Formatted preview tab.
const kStructuredMaxPrettyChars = 512 * 1024;

/// One node in a collapsible structured preview tree (JSON / YAML / XML).
final class StructuredNode {
  const StructuredNode({
    required this.label,
    this.value,
    this.typeTag,
    this.children = const [],
  });

  final String label;
  final String? value;
  final String? typeTag;
  final List<StructuredNode> children;

  bool get isBranch => children.isNotEmpty;
}

/// Parsed tabular preview for CSV/TSV files.
final class StructuredTable {
  const StructuredTable({
    required this.headers,
    required this.rows,
    this.truncated = false,
  });

  final List<String> headers;
  final List<List<String>> rows;
  final bool truncated;
}

/// Extracted readable preview for HTML files.
final class StructuredHtmlPreview {
  const StructuredHtmlPreview({
    this.title,
    required this.readableText,
    required this.prettySource,
  });

  final String? title;
  final String readableText;
  final String prettySource;
}

/// Result of parsing a structured text file in a background isolate.
final class StructuredParseResult {
  const StructuredParseResult({
    required this.format,
    this.roots = const [],
    this.table,
    this.html,
    this.prettyText,
    this.truncated = false,
    this.error,
  });

  final StructuredFormat format;
  final List<StructuredNode> roots;
  final StructuredTable? table;
  final StructuredHtmlPreview? html;
  final String? prettyText;
  final bool truncated;
  final String? error;
}

/// Request payload for `compute(parseStructuredFile, ...)`.
final class StructuredParseRequest {
  const StructuredParseRequest({
    required this.path,
    required this.format,
    this.maxBytes = FilePreviewLimits.structuredMaxBytes,
  });

  final String path;
  final StructuredFormat format;
  final int maxBytes;
}

/// Isolate entry point that reads and parses a structured file with a strict
/// byte ceiling so growing files cannot cause unbounded allocation.
StructuredParseResult parseStructuredFile(StructuredParseRequest req) {
  try {
    final bytes = readFileBytesBoundedSync(req.path, req.maxBytes);
    if (bytes == null) {
      return StructuredParseResult(
        format: req.format,
        error: 'File exceeds ${req.maxBytes} bytes structured preview limit.',
      );
    }
    final text = utf8.decode(bytes);
    return parseStructuredText(text, req.format);
  } catch (e) {
    return StructuredParseResult(format: req.format, error: '$e');
  }
}

/// Parses [text] according to [format] into a tree, table, or HTML preview.
StructuredParseResult parseStructuredText(
  String text,
  StructuredFormat format,
) {
  try {
    return switch (format) {
      StructuredFormat.json => _parseJson(text),
      StructuredFormat.jsonl => _parseJsonl(text),
      StructuredFormat.yaml => _parseYaml(text),
      StructuredFormat.xml => _parseXml(text),
      StructuredFormat.csv => _parseDelimited(text, format, ','),
      StructuredFormat.tsv => _parseDelimited(text, format, '\t'),
      StructuredFormat.html => _parseHtml(text),
    };
  } catch (e) {
    return StructuredParseResult(format: format, error: '$e');
  }
}

String _capPretty(String text, _NodeBudget budget) {
  if (text.length <= kStructuredMaxPrettyChars) return text;
  budget.truncated = true;
  return text.substring(0, kStructuredMaxPrettyChars);
}

StructuredParseResult _parseJson(String text) {
  final decoded = jsonDecode(text);
  final budget = _NodeBudget(kStructuredMaxTreeNodes);
  final roots = _buildDynamicRoots(decoded, budget);
  final pretty = _formatBoundedJson(decoded, budget);
  return StructuredParseResult(
    format: StructuredFormat.json,
    roots: roots,
    prettyText: pretty,
    truncated: budget.truncated,
  );
}

StructuredParseResult _parseJsonl(String text) {
  final budget = _NodeBudget(kStructuredMaxTreeNodes);
  final roots = <StructuredNode>[];
  final writer = _BoundedWriter(kStructuredMaxPrettyChars, budget);
  var lineNo = 0;
  for (final raw in const LineSplitter().convert(text)) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) continue;
    if (budget.exhausted) {
      budget.truncated = true;
      break;
    }
    lineNo++;
    final decoded = jsonDecode(trimmed);
    if (budget.take()) {
      roots.add(
        _buildDynamicNode('[$lineNo]', decoded, budget, Set<Object>.identity(), 0),
      );
    }
    if (!writer.isFull) {
      if (writer.isNotEmpty) writer.writeln();
      _writeBoundedJson(decoded, writer, budget, depth: 0);
    } else {
      budget.truncated = true;
    }
  }
  return StructuredParseResult(
    format: StructuredFormat.jsonl,
    roots: roots,
    prettyText: writer.isEmpty ? null : writer.toString(),
    truncated: budget.truncated,
  );
}

const _kMaxYamlParserEvents = 100000;

StructuredParseResult _parseYaml(String text) {
  // Inspect the libyaml event stream linearly before `loadYaml` constructs
  // `YamlMap`s so collection-valued (or collection-alias) mapping keys cannot
  // trigger exponential `deepHashCode` expansion before `_NodeBudget` applies.
  final rejection = _validateYamlForPreview(text);
  if (rejection != null) {
    return StructuredParseResult(format: StructuredFormat.yaml, error: rejection);
  }
  // Traverse `YamlMap` / `YamlList` directly under `_NodeBudget` and cycle
  // detection instead of deep-copying first, preventing YAML alias bombs
  // (Billion Laughs) and cyclic anchors from causing OOM or StackOverflow.
  final doc = loadYaml(text);
  final budget = _NodeBudget(kStructuredMaxTreeNodes);
  final roots = _buildDynamicRoots(doc, budget);
  return StructuredParseResult(
    format: StructuredFormat.yaml,
    roots: roots,
    prettyText: _capPretty(text, budget),
    truncated: budget.truncated,
  );
}

final class _YamlFrame {
  _YamlFrame({required this.isMapping});

  final bool isMapping;
  var expectingKey = true;
}

/// Validates [text] using `package:yaml`'s libyaml [yaml_parser.Parser] event
/// stream in bounded linear time, returning an error message if the document
/// exceeds [_kMaxYamlParserEvents] or uses a collection-valued mapping key.
String? _validateYamlForPreview(String text) {
  final parser = yaml_parser.Parser(text);
  final stack = <_YamlFrame>[];
  final collectionAnchors = <String>{};
  var eventCount = 0;

  void finishValueInParent() {
    if (stack.isNotEmpty && stack.last.isMapping) {
      stack.last.expectingKey = !stack.last.expectingKey;
    }
  }

  while (!parser.isDone) {
    if (++eventCount > _kMaxYamlParserEvents) {
      return 'YAML document exceeds structured preview complexity limit.';
    }
    final event = parser.parse();
    switch (event.type) {
      case yaml_event.EventType.streamStart:
      case yaml_event.EventType.documentStart:
      case yaml_event.EventType.documentEnd:
        break;
      case yaml_event.EventType.streamEnd:
        return null;
      case yaml_event.EventType.mappingStart:
        if (stack.isNotEmpty &&
            stack.last.isMapping &&
            stack.last.expectingKey) {
          return 'Collection-valued YAML mapping keys are not supported in structured preview.';
        }
        final anchor = (event as yaml_event.MappingStartEvent).anchor;
        if (anchor != null) collectionAnchors.add(anchor);
        stack.add(_YamlFrame(isMapping: true));
      case yaml_event.EventType.sequenceStart:
        if (stack.isNotEmpty &&
            stack.last.isMapping &&
            stack.last.expectingKey) {
          return 'Collection-valued YAML mapping keys are not supported in structured preview.';
        }
        final anchor = (event as yaml_event.SequenceStartEvent).anchor;
        if (anchor != null) collectionAnchors.add(anchor);
        stack.add(_YamlFrame(isMapping: false));
      case yaml_event.EventType.mappingEnd:
      case yaml_event.EventType.sequenceEnd:
        if (stack.isNotEmpty) stack.removeLast();
        finishValueInParent();
      case yaml_event.EventType.scalar:
        final anchor = (event as yaml_event.ScalarEvent).anchor;
        if (anchor != null) collectionAnchors.remove(anchor);
        finishValueInParent();
      case yaml_event.EventType.alias:
        final name = (event as yaml_event.AliasEvent).name;
        if (stack.isNotEmpty &&
            stack.last.isMapping &&
            stack.last.expectingKey &&
            collectionAnchors.contains(name)) {
          return 'Collection-valued YAML alias mapping keys are not supported in structured preview.';
        }
        finishValueInParent();
    }
  }
  return null;
}

StructuredParseResult _parseXml(String text) {
  final doc = XmlDocument.parse(text);
  final budget = _NodeBudget(kStructuredMaxTreeNodes);
  final root = _buildXmlNode(doc.rootElement, budget, 0);
  final pretty = _formatBoundedXml(doc.rootElement, budget);
  return StructuredParseResult(
    format: StructuredFormat.xml,
    roots: [root],
    prettyText: pretty,
    truncated: budget.truncated,
  );
}

final class _BoundedWriter {
  _BoundedWriter(this.maxChars, this.budget);

  final int maxChars;
  final _NodeBudget budget;
  final _buf = StringBuffer();
  var _truncated = false;

  bool get isFull => _truncated || _buf.length >= maxChars;
  bool get isEmpty => _buf.isEmpty;
  bool get isNotEmpty => _buf.isNotEmpty;

  void write(String s) {
    if (s.isEmpty) return;
    if (isFull) {
      budget.truncated = true;
      return;
    }
    final rem = maxChars - _buf.length;
    if (s.length <= rem) {
      _buf.write(s);
      return;
    }
    _truncated = true;
    budget.truncated = true;
    var cut = rem;
    // Avoid splitting a UTF-16 surrogate pair at the truncation boundary.
    if (cut > 0 && _isHighSurrogate(s.codeUnitAt(cut - 1))) {
      cut--;
    }
    if (cut > 0) _buf.write(s.substring(0, cut));
  }

  void writeln([String s = '']) {
    if (s.isNotEmpty) write(s);
    write('\n');
  }

  @override
  String toString() => _buf.toString();

  static bool _isHighSurrogate(int codeUnit) =>
      codeUnit >= 0xD800 && codeUnit <= 0xDBFF;
}

String? _formatBoundedJson(Object? value, _NodeBudget budget) {
  try {
    final writer = _BoundedWriter(kStructuredMaxPrettyChars, budget);
    _writeBoundedJson(value, writer, budget, depth: 0);
    return writer.toString();
  } catch (_) {
    // Preserve already-built tree even if formatting fails.
    budget.truncated = true;
    return null;
  }
}

void _writeBoundedJson(
  Object? value,
  _BoundedWriter out,
  _NodeBudget budget, {
  required int depth,
}) {
  if (out.isFull) {
    budget.truncated = true;
    return;
  }
  final indent = '  ' * depth;
  final childIndent = '  ' * (depth + 1);
  if (value is Map) {
    if (value.isEmpty) {
      out.write('{}');
      return;
    }
    if (depth >= kStructuredMaxDepth) {
      budget.truncated = true;
      out.write('{...}');
      return;
    }
    out.writeln('{');
    var idx = 0;
    for (final entry in value.entries) {
      if (out.isFull) {
        budget.truncated = true;
        return;
      }
      out.write(childIndent);
      out.write(jsonEncode('${entry.key}'));
      out.write(': ');
      _writeBoundedJson(entry.value, out, budget, depth: depth + 1);
      idx++;
      if (idx < value.length) out.write(',');
      out.writeln();
    }
    out.write('$indent}');
    return;
  }
  if (value is List) {
    if (value.isEmpty) {
      out.write('[]');
      return;
    }
    if (depth >= kStructuredMaxDepth) {
      budget.truncated = true;
      out.write('[...]');
      return;
    }
    out.writeln('[');
    for (var i = 0; i < value.length; i++) {
      if (out.isFull) {
        budget.truncated = true;
        return;
      }
      out.write(childIndent);
      _writeBoundedJson(value[i], out, budget, depth: depth + 1);
      if (i + 1 < value.length) out.write(',');
      out.writeln();
    }
    out.write('$indent]');
    return;
  }
  out.write(jsonEncode(value));
}

String _escapeXmlText(String input) => input
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

String _escapeXmlAttr(String input) => input
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll('\r', '&#xD;')
    .replaceAll('\n', '&#xA;')
    .replaceAll('\t', '&#x9;');

String? _formatBoundedXml(XmlElement root, _NodeBudget budget) {
  try {
    final writer = _BoundedWriter(kStructuredMaxPrettyChars, budget);
    _writeBoundedXml(root, writer, budget, depth: 0);
    return writer.toString();
  } catch (_) {
    budget.truncated = true;
    return null;
  }
}

bool _resolveXmlPreserveSpace(XmlElement element, bool inherited) {
  for (final attr in element.attributes) {
    if (attr.name.qualified == 'xml:space') {
      if (attr.value == 'preserve') return true;
      if (attr.value == 'default') return false;
    }
  }
  return inherited;
}

void _writeBoundedXml(
  XmlElement element,
  _BoundedWriter out,
  _NodeBudget budget, {
  required int depth,
  bool preserveSpace = false,
  bool inline = false,
}) {
  if (out.isFull) {
    budget.truncated = true;
    return;
  }
  final nextPreserve = _resolveXmlPreserveSpace(element, preserveSpace);
  final indent = inline ? '' : '  ' * depth;
  final childIndent = '  ' * (depth + 1);
  final name = element.name.qualified;
  out.write('$indent<$name');
  for (final attr in element.attributes) {
    if (out.isFull) {
      budget.truncated = true;
      return;
    }
    out.write(' ${attr.name.qualified}="${_escapeXmlAttr(attr.value)}"');
  }

  final hasChildElement = element.children.any((n) => n is XmlElement);
  if (!hasChildElement) {
    final text = nextPreserve ? element.innerText : element.innerText.trim();
    if (text.isEmpty) {
      inline ? out.write('/>') : out.writeln('/>');
    } else {
      out.write('>');
      out.write(_escapeXmlText(text));
      inline ? out.write('</$name>') : out.writeln('</$name>');
    }
    return;
  }
  if (depth >= kStructuredMaxDepth) {
    budget.truncated = true;
    inline ? out.write('>...</$name>') : out.writeln('>...</$name>');
    return;
  }
  final childInline = inline || nextPreserve;
  childInline ? out.write('>') : out.writeln('>');
  for (final node in element.children) {
    if (out.isFull) {
      budget.truncated = true;
      return;
    }
    if (node is XmlElement) {
      _writeBoundedXml(
        node,
        out,
        budget,
        depth: depth + 1,
        preserveSpace: nextPreserve,
        inline: childInline,
      );
    } else if (node is XmlCDATA) {
      if (node.value.isNotEmpty) {
        if (!childInline) out.write(childIndent);
        out.write('<![CDATA[');
        out.write(node.value.replaceAll(']]>', ']]]]><![CDATA[>'));
        childInline ? out.write(']]>') : out.writeln(']]>');
      }
    } else if (node is XmlText) {
      final textVal = nextPreserve ? node.value : node.value.trim();
      if (textVal.isNotEmpty) {
        if (childInline) {
          out.write(_escapeXmlText(textVal));
        } else {
          out.write(childIndent);
          out.writeln(_escapeXmlText(textVal));
        }
      }
    }
  }
  if (!out.isFull) {
    if (childInline) {
      inline ? out.write('</$name>') : out.writeln('</$name>');
    } else {
      out.writeln('$indent</$name>');
    }
  }
}

StructuredParseResult _parseDelimited(
  String text,
  StructuredFormat format,
  String delimiter,
) {
  final parsed = _parseCsvBounded(
    text,
    delimiter: delimiter,
    maxRows: kStructuredMaxTableRows + 2,
    maxCols: kStructuredMaxTableCols,
  );
  if (parsed.rows.isEmpty) {
    return StructuredParseResult(
      format: format,
      table: const StructuredTable(headers: [], rows: []),
    );
  }
  final rowTruncated = parsed.rows.length > kStructuredMaxTableRows + 1;
  final truncated = rowTruncated || parsed.colTruncated;
  final headers = parsed.rows.first;
  final dataRows = parsed.rows.skip(1).take(kStructuredMaxTableRows).toList();
  return StructuredParseResult(
    format: format,
    table: StructuredTable(
      headers: headers,
      rows: dataRows,
      truncated: truncated,
    ),
    truncated: truncated,
  );
}

StructuredParseResult _parseHtml(String text) {
  final budget = _NodeBudget(1);
  final title = _extractHtmlTitleLinear(text);
  final readable = _stripHtmlLinear(text);
  return StructuredParseResult(
    format: StructuredFormat.html,
    html: StructuredHtmlPreview(
      title: title,
      readableText: readable,
      prettySource: _capPretty(text, budget),
    ),
    prettyText: _capPretty(text, budget),
    truncated: budget.truncated,
  );
}

/// Finds the first unquoted `>` closing an HTML tag starting at [lt] in O(N),
/// ignoring `>` characters inside single- or double-quoted attribute values.
int _findHtmlTagEnd(String html, int lt) {
  var quote = 0;
  for (var j = lt + 1; j < html.length; j++) {
    final c = html.codeUnitAt(j);
    if (quote != 0) {
      if (c == quote) quote = 0;
      continue;
    }
    if (c == 0x22 /* " */ || c == 0x27 /* ' */) {
      quote = c;
    } else if (c == 0x3E /* > */) {
      return j;
    }
  }
  return -1;
}

int _asciiLowerUnit(int c) => (c >= 0x41 && c <= 0x5A) ? c + 32 : c;

bool _asciiMatchesAt(String s, int start, String lowerNeedle) {
  if (start < 0 || start + lowerNeedle.length > s.length) return false;
  for (var k = 0; k < lowerNeedle.length; k++) {
    if (_asciiLowerUnit(s.codeUnitAt(start + k)) != lowerNeedle.codeUnitAt(k)) {
      return false;
    }
  }
  return true;
}

/// Linear-time O(N) `<title>...</title>` extractor using ASCII-safe tag
/// boundary checks (immune to `<titlebar>`, whitespace before `>`, and Unicode
/// `toLowerCase()` index drift).
String? _extractHtmlTitleLinear(String html) {
  final open = _findOpeningTagStart(html, 'title', 0);
  if (open < 0) return null;
  final openEnd = _findHtmlTagEnd(html, open);
  if (openEnd < 0) return null;
  final close = _findClosingTagStart(html, 'title', openEnd + 1);
  if (close < 0) return null;
  final raw = html.substring(openEnd + 1, close).trim();
  return raw.isEmpty ? null : _decodeHtmlEntities(raw);
}

/// Linear-time O(N) HTML-to-readable-text stripper immune to ReDoS on
/// adversarial or unclosed tags, Unicode `toLowerCase()` length drift, and
/// omitted `</head>` end tags.
String _stripHtmlLinear(String html) {
  const rawSkipTags = {'script', 'style', 'noscript', 'title'};
  const blockTags = {
    'br',
    'p',
    'div',
    'li',
    'tr',
    'h1',
    'h2',
    'h3',
    'h4',
    'h5',
    'h6',
    'section',
    'article',
    'header',
    'footer',
  };

  final out = StringBuffer();
  var i = 0;
  var inHead = false;
  final len = html.length;

  while (i < len) {
    final lt = html.indexOf('<', i);
    if (lt < 0) {
      if (!inHead) out.write(html.substring(i));
      break;
    }
    if (lt > i && !inHead) {
      out.write(html.substring(i, lt));
    }
    // Skip HTML comments directly so apostrophes or `<body>` inside comments
    // never enter quoted-attribute mode or exit `<head>`.
    if (lt + 3 < len &&
        html.codeUnitAt(lt + 1) == 0x21 /* ! */ &&
        html.codeUnitAt(lt + 2) == 0x2D /* - */ &&
        html.codeUnitAt(lt + 3) == 0x2D /* - */) {
      final commentEnd = html.indexOf('-->', lt + 4);
      if (commentEnd < 0) break;
      i = commentEnd + 3;
      continue;
    }
    // Treat bare `<` in body text (not followed by ASCII letter, `/`, `!`, `?`)
    // as literal text rather than opening a tag.
    if (lt + 1 < len) {
      final next = html.codeUnitAt(lt + 1);
      final isTagStart =
          (next >= 0x41 && next <= 0x5A) ||
          (next >= 0x61 && next <= 0x7A) ||
          next == 0x2F /* / */ ||
          next == 0x21 /* ! */ ||
          next == 0x3F /* ? */;
      if (!isTagStart) {
        if (!inHead) out.write('<');
        i = lt + 1;
        continue;
      }
    }
    final gt = _findHtmlTagEnd(html, lt);
    if (gt < 0) {
      // Unclosed trailing `<`; stop cleanly in O(1).
      break;
    }

    // Extract lowercase ASCII tag name right after `<` (ignoring leading `/`).
    var nameStart = lt + 1;
    final isClosing = nameStart < gt && html.codeUnitAt(nameStart) == 0x2F;
    if (isClosing) nameStart++;
    var nameEnd = nameStart;
    final tagBuf = StringBuffer();
    while (nameEnd < gt) {
      final c = _asciiLowerUnit(html.codeUnitAt(nameEnd));
      final isIdent =
          (c >= 0x61 && c <= 0x7A) || (c >= 0x30 && c <= 0x39) || c == 0x2D;
      if (!isIdent) break;
      tagBuf.writeCharCode(c);
      nameEnd++;
    }
    final tag = tagBuf.toString();

    // `<head>` is a container element whose end tag is optional in HTML5:
    // suppress text while inside `<head>` until `</head>` or a real `<body>`
    // start tag, while still parsing comments, attributes, and `<script>` /
    // `<style>` / `<title>` inside `<head>` properly.
    if (tag == 'head') {
      inHead = !isClosing;
      i = gt + 1;
      continue;
    }
    if (!isClosing && tag == 'body') {
      inHead = false;
      i = gt + 1;
      continue;
    }

    if (!isClosing && rawSkipTags.contains(tag)) {
      final closeEnd = _findClosingTagEnd(html, tag, gt + 1);
      if (closeEnd < 0) {
        // Unclosed <script>/<style>/<noscript>/<title>: skip remainder linearly.
        break;
      }
      i = closeEnd;
      continue;
    }

    if (!inHead && blockTags.contains(tag)) {
      out.write('\n');
    }
    i = gt + 1;
  }

  final decoded = _decodeHtmlEntities(out.toString());
  return decoded
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .join('\n\n');
}

bool _isHtmlTagBoundary(int codeUnit) =>
    codeUnit == 0x3E /* > */ ||
    codeUnit == 0x2F /* / */ ||
    codeUnit == 0x20 /* space */ ||
    codeUnit == 0x09 /* \t */ ||
    codeUnit == 0x0A /* \n */ ||
    codeUnit == 0x0C /* \f */ ||
    codeUnit == 0x0D /* \r */;

/// Finds the start index of a matching closing tag `</tag...>` (allowing
/// whitespace before `>`) using ASCII-only case folding on [html] directly.
int _findClosingTagStart(String html, String lowerTag, int start) {
  final needle = '</$lowerTag';
  var pos = start;
  while (pos < html.length) {
    final lt = html.indexOf('<', pos);
    if (lt < 0) return -1;
    if (_asciiMatchesAt(html, lt, needle)) {
      final afterName = lt + needle.length;
      if (afterName < html.length &&
          _isHtmlTagBoundary(html.codeUnitAt(afterName))) {
        final gt = html.indexOf('>', afterName);
        if (gt >= 0) return lt;
        return -1;
      }
    }
    pos = lt + 1;
  }
  return -1;
}

/// Finds the index right after the matching closing tag `</tag...>`, or `-1`.
int _findClosingTagEnd(String html, String lowerTag, int start) {
  final lt = _findClosingTagStart(html, lowerTag, start);
  if (lt < 0) return -1;
  final gt = html.indexOf('>', lt + lowerTag.length + 2);
  return gt < 0 ? -1 : gt + 1;
}

/// Finds the start index of `<tag` followed by a valid HTML tag boundary, or `-1`.
int _findOpeningTagStart(String html, String lowerTag, int start) {
  final needle = '<$lowerTag';
  var pos = start;
  while (pos < html.length) {
    final lt = html.indexOf('<', pos);
    if (lt < 0) return -1;
    if (_asciiMatchesAt(html, lt, needle)) {
      final afterName = lt + needle.length;
      if (afterName < html.length &&
          _isHtmlTagBoundary(html.codeUnitAt(afterName))) {
        return lt;
      }
    }
    pos = lt + 1;
  }
  return -1;
}

String _decodeHtmlEntities(String input) => input
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&amp;', '&');

/// RFC-4180 CSV/TSV parser supporting quoted fields, escaped quotes (`""`),
/// embedded newlines, and row/column limits.
List<List<String>> parseCsvRows(
  String input, {
  String delimiter = ',',
  int maxRows = kStructuredMaxTableRows + 2,
  int maxCols = kStructuredMaxTableCols,
}) => _parseCsvBounded(
  input,
  delimiter: delimiter,
  maxRows: maxRows,
  maxCols: maxCols,
).rows;

({List<List<String>> rows, bool colTruncated}) _parseCsvBounded(
  String input, {
  required String delimiter,
  required int maxRows,
  required int maxCols,
}) {
  final delimCode = delimiter.codeUnitAt(0);
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;
  var rowStarted = false;
  var colTruncated = false;
  var i = 0;

  void finishCell() {
    if (row.length < maxCols) {
      row.add(cell.toString());
    } else {
      colTruncated = true;
    }
    cell.clear();
  }

  void finishRow() {
    finishCell();
    rows.add(row);
    row = <String>[];
    rowStarted = false;
  }

  while (i < input.length && rows.length < maxRows) {
    final c = input.codeUnitAt(i);
    if (inQuotes) {
      if (c == 0x22 /* " */) {
        if (i + 1 < input.length && input.codeUnitAt(i + 1) == 0x22) {
          if (row.length < maxCols) cell.write('"');
          i += 2;
          continue;
        }
        inQuotes = false;
        i++;
        continue;
      }
      if (row.length < maxCols) cell.writeCharCode(c);
      i++;
      continue;
    }

    if (c == 0x22 /* " */ && cell.isEmpty) {
      inQuotes = true;
      rowStarted = true;
      i++;
      continue;
    }
    if (c == delimCode) {
      rowStarted = true;
      finishCell();
      i++;
      continue;
    }
    if (c == 0x0D /* \r */) {
      if (i + 1 < input.length && input.codeUnitAt(i + 1) == 0x0A) i++;
      finishRow();
      i++;
      continue;
    }
    if (c == 0x0A /* \n */) {
      finishRow();
      i++;
      continue;
    }
    rowStarted = true;
    if (row.length < maxCols) cell.writeCharCode(c);
    i++;
  }

  if (rows.length < maxRows && rowStarted) {
    finishRow();
  }
  return (rows: rows, colTruncated: colTruncated);
}

final class _NodeBudget {
  _NodeBudget(this.limit);

  final int limit;
  var count = 0;
  var truncated = false;

  bool get exhausted => count >= limit;

  bool take() {
    if (count >= limit) {
      truncated = true;
      return false;
    }
    count++;
    return true;
  }
}

String _formatKeyLabel(Object? key) {
  if (key is Map) return '{${key.length}}';
  if (key is List) return '[${key.length}]';
  return '$key';
}

List<StructuredNode> _buildDynamicRoots(Object? value, _NodeBudget budget) {
  final ancestors = Set<Object>.identity();
  if (value is Map) {
    ancestors.add(value);
    final nodes = <StructuredNode>[];
    for (final entry in value.entries) {
      if (!budget.take()) break;
      nodes.add(
        _buildDynamicNode(
          _formatKeyLabel(entry.key),
          entry.value,
          budget,
          ancestors,
          1,
        ),
      );
    }
    ancestors.remove(value);
    return nodes;
  }
  if (value is List) {
    ancestors.add(value);
    final nodes = <StructuredNode>[];
    for (var i = 0; i < value.length; i++) {
      if (!budget.take()) break;
      nodes.add(_buildDynamicNode('[$i]', value[i], budget, ancestors, 1));
    }
    ancestors.remove(value);
    return nodes;
  }
  budget.take();
  return [_buildDynamicNode('value', value, budget, ancestors, 0)];
}

StructuredNode _buildDynamicNode(
  String label,
  Object? value,
  _NodeBudget budget,
  Set<Object> ancestors,
  int depth,
) {
  if (value is Map) {
    if (depth >= kStructuredMaxDepth || ancestors.contains(value)) {
      return StructuredNode(
        label: label,
        value: ancestors.contains(value) ? '<cycle>' : '{${value.length}}',
        typeTag: 'ref',
      );
    }
    ancestors.add(value);
    final children = <StructuredNode>[];
    for (final entry in value.entries) {
      if (!budget.take()) break;
      children.add(
        _buildDynamicNode(
          _formatKeyLabel(entry.key),
          entry.value,
          budget,
          ancestors,
          depth + 1,
        ),
      );
    }
    ancestors.remove(value);
    return StructuredNode(
      label: label,
      typeTag: '{${value.length}}',
      children: children,
    );
  }
  if (value is List) {
    if (depth >= kStructuredMaxDepth || ancestors.contains(value)) {
      return StructuredNode(
        label: label,
        value: ancestors.contains(value) ? '<cycle>' : '[${value.length}]',
        typeTag: 'ref',
      );
    }
    ancestors.add(value);
    final children = <StructuredNode>[];
    for (var i = 0; i < value.length; i++) {
      if (!budget.take()) break;
      children.add(
        _buildDynamicNode('[$i]', value[i], budget, ancestors, depth + 1),
      );
    }
    ancestors.remove(value);
    return StructuredNode(
      label: label,
      typeTag: '[${value.length}]',
      children: children,
    );
  }
  if (value == null) {
    return StructuredNode(label: label, value: 'null', typeTag: 'null');
  }
  if (value is bool) {
    return StructuredNode(label: label, value: '$value', typeTag: 'bool');
  }
  if (value is num) {
    return StructuredNode(label: label, value: '$value', typeTag: 'num');
  }
  return StructuredNode(label: label, value: '$value', typeTag: 'str');
}

StructuredNode _buildXmlNode(
  XmlElement element,
  _NodeBudget budget,
  int depth, {
  bool preserveSpace = false,
}) {
  budget.take();
  if (depth >= kStructuredMaxDepth) {
    return StructuredNode(
      label: '<${element.name.qualified}>',
      value: '…',
      typeTag: 'depth',
    );
  }
  final nextPreserve = _resolveXmlPreserveSpace(element, preserveSpace);
  final children = <StructuredNode>[];
  for (final attr in element.attributes) {
    if (!budget.take()) break;
    children.add(
      StructuredNode(
        label: '@${attr.name.qualified}',
        value: attr.value,
        typeTag: 'attr',
      ),
    );
  }
  final hasChildElement = element.children.any((n) => n is XmlElement);
  final emitTextChildren = hasChildElement || children.isNotEmpty;
  var contentChildrenCount = 0;
  if (emitTextChildren) {
    for (final node in element.children) {
      if (node is XmlElement) {
        if (budget.exhausted) {
          budget.truncated = true;
          break;
        }
        contentChildrenCount++;
        children.add(
          _buildXmlNode(
            node,
            budget,
            depth + 1,
            preserveSpace: nextPreserve,
          ),
        );
      } else if (node is XmlCDATA) {
        if (node.value.isNotEmpty) {
          if (!budget.take()) break;
          contentChildrenCount++;
          children.add(
            StructuredNode(
              label: '#cdata',
              value: node.value,
              typeTag: 'text',
            ),
          );
        }
      } else if (node is XmlText) {
        final textVal = nextPreserve ? node.value : node.value.trim();
        if (textVal.isNotEmpty) {
          if (!budget.take()) break;
          contentChildrenCount++;
          children.add(
            StructuredNode(
              label: '#text',
              value: textVal,
              typeTag: 'text',
            ),
          );
        }
      }
    }
  }
  final text = !emitTextChildren
      ? (nextPreserve ? element.innerText : element.innerText.trim())
      : null;
  return StructuredNode(
    label: '<${element.name.qualified}>',
    value: text != null && text.isNotEmpty ? text : null,
    typeTag: contentChildrenCount > 0 ? '($contentChildrenCount)' : null,
    children: children,
  );
}
