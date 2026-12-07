import 'dart:convert';

import 'package:server_box/data/file/file_preview.dart';
import 'package:xml/xml.dart';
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
  final prettyBuf = StringBuffer();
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
    if (prettyBuf.length < kStructuredMaxPrettyChars) {
      if (prettyBuf.isNotEmpty) prettyBuf.writeln();
      _writeBoundedJson(
        decoded,
        prettyBuf,
        budget,
        depth: 0,
        maxChars: kStructuredMaxPrettyChars,
      );
    } else {
      budget.truncated = true;
    }
  }
  return StructuredParseResult(
    format: StructuredFormat.jsonl,
    roots: roots,
    prettyText: prettyBuf.isEmpty ? null : prettyBuf.toString(),
    truncated: budget.truncated,
  );
}

StructuredParseResult _parseYaml(String text) {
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

String? _formatBoundedJson(Object? value, _NodeBudget budget) {
  try {
    final buf = StringBuffer();
    _writeBoundedJson(
      value,
      buf,
      budget,
      depth: 0,
      maxChars: kStructuredMaxPrettyChars,
    );
    return buf.toString();
  } catch (_) {
    // Preserve already-built tree even if formatting fails.
    budget.truncated = true;
    return null;
  }
}

void _writeBoundedJson(
  Object? value,
  StringBuffer buf,
  _NodeBudget budget, {
  required int depth,
  required int maxChars,
}) {
  if (buf.length >= maxChars) {
    budget.truncated = true;
    return;
  }
  final indent = '  ' * depth;
  final childIndent = '  ' * (depth + 1);
  if (value is Map) {
    if (value.isEmpty) {
      buf.write('{}');
      return;
    }
    if (depth >= kStructuredMaxDepth) {
      budget.truncated = true;
      buf.write('{...}');
      return;
    }
    buf.writeln('{');
    var idx = 0;
    for (final entry in value.entries) {
      if (buf.length >= maxChars) {
        budget.truncated = true;
        return;
      }
      buf.write(childIndent);
      buf.write(jsonEncode('${entry.key}'));
      buf.write(': ');
      _writeBoundedJson(
        entry.value,
        buf,
        budget,
        depth: depth + 1,
        maxChars: maxChars,
      );
      idx++;
      if (idx < value.length) buf.write(',');
      buf.writeln();
    }
    buf.write('$indent}');
    return;
  }
  if (value is List) {
    if (value.isEmpty) {
      buf.write('[]');
      return;
    }
    if (depth >= kStructuredMaxDepth) {
      budget.truncated = true;
      buf.write('[...]');
      return;
    }
    buf.writeln('[');
    for (var i = 0; i < value.length; i++) {
      if (buf.length >= maxChars) {
        budget.truncated = true;
        return;
      }
      buf.write(childIndent);
      _writeBoundedJson(
        value[i],
        buf,
        budget,
        depth: depth + 1,
        maxChars: maxChars,
      );
      if (i + 1 < value.length) buf.write(',');
      buf.writeln();
    }
    buf.write('$indent]');
    return;
  }
  final encoded = jsonEncode(value);
  if (buf.length + encoded.length > maxChars) {
    budget.truncated = true;
    final rem = maxChars - buf.length;
    if (rem > 0) buf.write(encoded.substring(0, rem));
    return;
  }
  buf.write(encoded);
}

String? _formatBoundedXml(XmlElement root, _NodeBudget budget) {
  try {
    final buf = StringBuffer();
    _writeBoundedXml(
      root,
      buf,
      budget,
      depth: 0,
      maxChars: kStructuredMaxPrettyChars,
    );
    return buf.toString();
  } catch (_) {
    budget.truncated = true;
    return null;
  }
}

void _writeBoundedXml(
  XmlElement element,
  StringBuffer buf,
  _NodeBudget budget, {
  required int depth,
  required int maxChars,
}) {
  if (buf.length >= maxChars) {
    budget.truncated = true;
    return;
  }
  final indent = '  ' * depth;
  final name = element.name.qualified;
  buf.write('$indent<$name');
  for (final attr in element.attributes) {
    if (buf.length >= maxChars) {
      budget.truncated = true;
      return;
    }
    buf.write(' ${attr.name.qualified}="${attr.value}"');
  }
  final children = element.childElements.toList();
  if (children.isEmpty) {
    final text = element.innerText.trim();
    if (text.isEmpty) {
      buf.writeln('/>');
    } else {
      buf.writeln('>$text</$name>');
    }
    return;
  }
  if (depth >= kStructuredMaxDepth) {
    budget.truncated = true;
    buf.writeln('>...</$name>');
    return;
  }
  buf.writeln('>');
  for (final child in children) {
    if (buf.length >= maxChars) {
      budget.truncated = true;
      return;
    }
    _writeBoundedXml(
      child,
      buf,
      budget,
      depth: depth + 1,
      maxChars: maxChars,
    );
  }
  if (buf.length < maxChars) {
    buf.writeln('$indent</$name>');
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

/// Linear-time O(N) `<title>...</title>` extractor without backtracking regexes.
String? _extractHtmlTitleLinear(String html) {
  final lower = html.toLowerCase();
  final open = lower.indexOf('<title');
  if (open < 0) return null;
  final openEnd = lower.indexOf('>', open + 6);
  if (openEnd < 0) return null;
  final close = lower.indexOf('</title>', openEnd + 1);
  if (close < 0) return null;
  final raw = html.substring(openEnd + 1, close).trim();
  return raw.isEmpty ? null : _decodeHtmlEntities(raw);
}

/// Linear-time O(N) HTML-to-readable-text stripper immune to ReDoS on
/// adversarial or unclosed tags.
String _stripHtmlLinear(String html) {
  const skipTags = {'head', 'script', 'style', 'noscript'};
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

  final lower = html.toLowerCase();
  final out = StringBuffer();
  var i = 0;
  final len = html.length;

  while (i < len) {
    final lt = html.indexOf('<', i);
    if (lt < 0) {
      out.write(html.substring(i));
      break;
    }
    if (lt > i) {
      out.write(html.substring(i, lt));
    }
    final gt = html.indexOf('>', lt + 1);
    if (gt < 0) {
      // Unclosed trailing `<`; stop cleanly in O(1).
      break;
    }

    // Extract tag name right after `<` (ignoring leading `/`).
    var nameStart = lt + 1;
    final isClosing = nameStart < gt && html.codeUnitAt(nameStart) == 0x2F;
    if (isClosing) nameStart++;
    var nameEnd = nameStart;
    while (nameEnd < gt) {
      final c = lower.codeUnitAt(nameEnd);
      final isIdent =
          (c >= 0x61 && c <= 0x7A) || (c >= 0x30 && c <= 0x39) || c == 0x2D;
      if (!isIdent) break;
      nameEnd++;
    }
    final tag = lower.substring(nameStart, nameEnd);

    if (!isClosing && skipTags.contains(tag)) {
      final closeToken = '</$tag>';
      final closeIdx = lower.indexOf(closeToken, gt + 1);
      if (closeIdx < 0) {
        // Unclosed <script>/<head>/<style>: skip remainder linearly.
        break;
      }
      i = closeIdx + closeToken.length;
      continue;
    }

    if (blockTags.contains(tag)) {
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
      i++;
      continue;
    }
    if (c == delimCode) {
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
    if (row.length < maxCols) cell.writeCharCode(c);
    i++;
  }

  if (rows.length < maxRows && (cell.isNotEmpty || row.isNotEmpty)) {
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

List<StructuredNode> _buildDynamicRoots(Object? value, _NodeBudget budget) {
  final ancestors = Set<Object>.identity();
  if (value is Map) {
    ancestors.add(value);
    final nodes = <StructuredNode>[];
    for (final entry in value.entries) {
      if (!budget.take()) break;
      nodes.add(_buildDynamicNode('${entry.key}', entry.value, budget, ancestors, 1));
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
        _buildDynamicNode('${entry.key}', entry.value, budget, ancestors, depth + 1),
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
  int depth,
) {
  budget.take();
  if (depth >= kStructuredMaxDepth) {
    return StructuredNode(
      label: '<${element.name.qualified}>',
      value: '…',
      typeTag: 'depth',
    );
  }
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
  final childElements = element.childElements.toList();
  for (final child in childElements) {
    if (budget.exhausted) {
      budget.truncated = true;
      break;
    }
    children.add(_buildXmlNode(child, budget, depth + 1));
  }
  final text = childElements.isEmpty ? element.innerText.trim() : null;
  return StructuredNode(
    label: '<${element.name.qualified}>',
    value: text != null && text.isNotEmpty ? text : null,
    typeTag: childElements.isNotEmpty ? '(${childElements.length})' : null,
    children: children,
  );
}
