import 'dart:convert';
import 'dart:typed_data';

import 'package:xterm_plus/core.dart';

/// Normalizes the terminal byte stream carried by tmux `%output`.
///
/// This is deliberately a stream parser rather than a list of ad-hoc string
/// replacements. tmux may split any escape sequence across `%output` events,
/// and pane programs may use screen/tmux private sequences which the outer
/// xterm parser does not understand. The parser keeps partial sequences until
/// they are complete, then passes, translates, or suppresses the whole
/// sequence by category.
final class TmuxOutputNormalizer {
  /// Called for an escape final byte which the outer terminal is not known to
  /// support. The byte pair is consumed instead of being printed as text.
  void Function(String escape)? onUnknownEscape;

  /// Called for a pane's program status report, progress bar or shell
  /// integration mark (OSC 7501, OSC 9;4, OSC 133), which is then taken out of
  /// the stream. While null they pass through to xterm.
  ///
  /// The pane is the terminal these belong to, not the local xterm: it shows
  /// one pane after another, each replay starting with a full reset.
  void Function(TerminalStatusEvent event)? onStatus;

  static const _maxControlBytes = 4 * 1024;
  static const _maxPayloadBytes = 2 * 1024 * 1024;

  _ParserState _state = _ParserState.data;
  final List<int> _control = [];
  final List<int> _payload = [];
  bool _waitingForStringTerminator = false;
  bool _overflowed = false;

  /// Feeds one CC `%output` chunk and returns the bytes safe for local xterm.
  Uint8List call(List<int> data) {
    final output = <int>[];
    for (final byte in data) {
      _feed(byte, output);
    }
    return Uint8List.fromList(output);
  }

  /// Discards an incomplete sequence at a pane or replay boundary.
  ///
  /// Unlike [close], this deliberately does not flush: bytes from a previous
  /// pane must not consume the new pane's reset or captured screen.
  void reset() {
    _reset();
  }

  /// Flushes an unterminated sequence when the pane stream ends.
  ///
  /// A malformed or truncated sequence is passed through rather than dropped:
  /// once the stream has ended it can no longer consume future bytes, and
  /// dropping user output would turn a parser bug into data loss.
  Uint8List close() {
    if (_state == _ParserState.data) return Uint8List(0);

    final flushed = <int>[
      ..._control,
      if (_state == _ParserState.csi) ...const <int>[],
      ..._payload,
      if (_waitingForStringTerminator) 0x1b,
    ];
    _reset();
    return Uint8List.fromList(flushed);
  }

  void _feed(int byte, List<int> output) {
    switch (_state) {
      case _ParserState.escapeIntermediate:
        _consumeEscapeIntermediate(byte, output);
      case _ParserState.data:
        if (byte == 0x1b) {
          _control
            ..clear()
            ..add(byte);
          _payload.clear();
          _state = _ParserState.escape;
          return;
        }
        output.add(byte);
      case _ParserState.escape:
        _consumeEscapeFinal(byte, output);
      case _ParserState.csi:
        _consumeCsi(byte, output);
      case _ParserState.osc:
      case _ParserState.dcs:
      case _ParserState.sos:
      case _ParserState.pm:
      case _ParserState.apc:
      case _ParserState.tmuxTitle:
        _consumeStringControl(byte, output);
    }
  }

  void _consumeEscapeFinal(int byte, List<int> output) {
    if (byte == 0x1b) {
      // ESC ESC is two escape introducers, not one two-byte sequence.
      output.add(_control.first);
      _control
        ..clear()
        ..add(byte);
      return;
    }

    _control.add(byte);
    switch (byte) {
      case 0x5b: // [
        _state = _ParserState.csi;
      case 0x5d: // ]
        _beginString(_ParserState.osc);
      case 0x50: // P
        _beginString(_ParserState.dcs);
      case 0x58: // X
        _beginString(_ParserState.sos);
      case 0x5e: // ^
        _beginString(_ParserState.pm);
      case 0x5f: // _
        _beginString(_ParserState.apc);
      case 0x6b: // k
        _beginString(_ParserState.tmuxTitle);
      case >= 0x20 && <= 0x2f:
        // ESC SP F, ESC # 8, ESC % G, ESC ( B, ...: intermediates, then the
        // final byte which belongs to the same sequence.
        _state = _ParserState.escapeIntermediate;
      case 0x36: // DECBI
      case 0x37: // DECSC
      case 0x38: // DECRC
      case 0x39: // DECFI
      case 0x44: // IND
      case 0x45: // NEL
      case 0x48: // HTS
      case 0x4d: // RI
      case 0x4e: // SS2
      case 0x4f: // SS3
      case 0x5a: // DECID
      case 0x5c: // ST
      case 0x63: // RIS
      case 0x3c: // Exit VT52 mode
      case 0x3d: // Enter keypad mode
      case 0x3e: // Exit keypad mode
        output.addAll(_control);
        _reset();
      default:
        // Unknown escape introducers are consumed as a unit. xterm's fallback
        // for an unknown ESC final prints following payload as text, which is
        // how `ESC k<title>ST` previously became `echo1` and `vim%`.
        onUnknownEscape?.call(_escapeName(byte));
        _reset();
    }
  }

  void _consumeEscapeIntermediate(int byte, List<int> output) {
    if (byte >= 0x20 && byte <= 0x2f) {
      if (_control.length >= _maxControlBytes) {
        _reset();
        return;
      }
      _control.add(byte);
      return;
    }
    if (byte >= 0x30 && byte <= 0x7e) {
      output
        ..addAll(_control)
        ..add(byte);
      _reset();
      return;
    }
    // Not a final byte: replay what was held, as the CSI state does.
    final incomplete = List<int>.of(_control);
    _reset();
    output.addAll(incomplete);
    _feed(byte, output);
  }

  void _beginString(_ParserState state) {
    _payload.clear();
    _state = state;
    _waitingForStringTerminator = false;
  }

  void _consumeCsi(int byte, List<int> output) {
    // A CSI sequence consists of parameter bytes, optional intermediate bytes,
    // then one final byte. Anything else aborts the sequence and is replayed
    // through the data state so an unexpected ESC can still start a new one.
    final isParameter = byte >= 0x30 && byte <= 0x3f;
    final isIntermediate = byte >= 0x20 && byte <= 0x2f;
    final isFinal = byte >= 0x40 && byte <= 0x7e;

    if (_overflowed) {
      if (isFinal) _reset();
      return;
    }

    if (isFinal) {
      // Without room for its final byte the sequence cannot be passed whole:
      // dropped like any other oversized one.
      if (_control.length < _maxControlBytes) {
        _control.add(byte);
        output.addAll(_normalizeCsi(_control));
      }
      _reset();
      return;
    }

    if (!isParameter && !isIntermediate) {
      final incomplete = List<int>.of(_control);
      _reset();
      output.addAll(incomplete);
      _feed(byte, output);
      return;
    }

    if (_control.length >= _maxControlBytes) {
      _overflowed = true;
      return;
    }
    _control.add(byte);
  }

  void _consumeStringControl(int byte, List<int> output) {
    if (_waitingForStringTerminator) {
      _waitingForStringTerminator = false;
      if (byte == 0x5c) {
        _finishStringControl(output);
        return;
      }

      // An ESC not followed by `\\` is data inside this malformed string. Keep
      // it and continue waiting for the real terminator.
      if (!_appendPayload(0x1b)) return;
      if (!_appendPayload(byte)) return;
      return;
    }

    if (byte == 0x07 && _state != _ParserState.dcs) {
      _finishStringControl(output, bell: true);
      return;
    }
    if (byte == 0x1b) {
      _waitingForStringTerminator = true;
      return;
    }
    _appendPayload(byte);
  }

  bool _appendPayload(int byte) {
    if (_payload.length >= _maxPayloadBytes) {
      _overflowed = true;
      return false;
    }
    _payload.add(byte);
    return true;
  }

  void _finishStringControl(List<int> output, {bool bell = false}) {
    if (_overflowed) {
      _reset();
      return;
    }
    final state = _state;
    final payload = List<int>.of(_payload);
    _reset();

    switch (state) {
      case _ParserState.tmuxTitle:
        // screen/tmux's `ESC k title ST` is equivalent to OSC 0. Translate it
        // rather than discarding the title semantics.
        output
          ..addAll([0x1b, 0x5d, 0x30, 0x3b])
          ..addAll(payload);
        if (bell) {
          output.add(0x07);
        } else {
          output
            ..add(0x1b)
            ..add(0x5c);
        }
      case _ParserState.dcs:
        if (_isDcsQuery(payload)) return;
        _finishDcs(payload, output);
      case _ParserState.osc:
        if (_isOscQuery(payload)) return;
        if (_takeStatus(payload)) return;
        output
          ..addAll(_introducerFor(state))
          ..addAll(payload);
        if (bell) {
          output.add(0x07);
        } else {
          output
            ..add(0x1b)
            ..add(0x5c);
        }
      default:
        output
          ..addAll(_introducerFor(state))
          ..addAll(payload);
        if (bell) {
          output.add(0x07);
        } else {
          output
            ..add(0x1b)
            ..add(0x5c);
        }
    }
  }

  void _finishDcs(List<int> payload, List<int> output) {
    const prefix = [0x74, 0x6d, 0x75, 0x78, 0x3b]; // "tmux;"
    if (!_startsWith(payload, prefix)) {
      output
        ..addAll([0x1b, 0x50])
        ..addAll(payload)
        ..addAll([0x1b, 0x5c]);
      return;
    }

    // tmux passthrough wraps a complete inner terminal sequence. Unwrap it and
    // normalize that sequence through the same rules instead of letting xterm
    // swallow the whole DCS as an unsupported string. tmux doubles every ESC
    // inside the payload; each pair is one ESC of the inner sequence.
    final inner = payload.sublist(prefix.length);
    for (var i = 0; i < inner.length; i++) {
      final byte = inner[i];
      if (byte == 0x1b && i + 1 < inner.length && inner[i + 1] == 0x1b) i++;
      _feed(byte, output);
    }
  }

  /// What of a complete CSI [sequence] reaches the local terminal.
  List<int> _normalizeCsi(List<int> sequence) {
    final csi = _Csi.parse(sequence);
    if (csi == null) return sequence;
    if (csi.isQuery) return const [];
    return csi.withoutPrivateMode(_colorSchemeUpdatesMode) ?? sequence;
  }

  /// DEC private mode 2031: while set, xterm reports every light/dark change
  /// unasked. From here the report would land in whichever pane is active;
  /// tmux keeps the mode per pane and reports to that pane itself.
  static const _colorSchemeUpdatesMode = 2031;

  bool _isOscQuery(List<int> payload) {
    if (payload.isEmpty) return false;
    final text = latin1.decode(payload, allowInvalid: true);
    final separator = text.indexOf(';');
    final code = separator < 0 ? text : text.substring(0, separator);
    final value = separator < 0 ? '' : text.substring(separator + 1);
    // `OSC 10;?;?` asks for 10, 11 and 12 in turn. A set in the same sequence
    // goes with it: xterm does not set these colors.
    if (const {'10', '11', '12', '4'}.contains(code)) {
      if (code != '4' && value.isEmpty) return true;
      return value.split(';').any((item) => item.trim() == '?');
    }
    // Its answer would reach the pane after tmux has answered the DA that
    // follows it, which is how a program tells there is no support, and would
    // land in the input of whatever runs there by then.
    if (code == ProgramStatusReport.oscCode) return value == '?';
    // OSC 52 is handled by TerminalSession: set requests write the system
    // clipboard and query requests are ignored.
    return false;
  }

  bool _takeStatus(List<int> payload) {
    final onStatus = this.onStatus;
    if (onStatus == null) return false;
    final fields = utf8.decode(payload, allowMalformed: true).split(';');
    final event = TerminalStatusEvent.fromOsc(fields.first, fields.sublist(1));
    if (event == null) return false;
    onStatus(event);
    return true;
  }

  bool _isDcsQuery(List<int> payload) {
    if (payload.length < 2) return false;
    final first = payload[0];
    final second = payload[1];
    return (first == 0x2b && second == 0x71) || // XTGETTCAP: +q
        (first == 0x24 && second == 0x71); // DECRQSS: $q
  }

  List<int> _introducerFor(_ParserState state) {
    final finalByte = switch (state) {
      _ParserState.osc => 0x5d,
      _ParserState.dcs => 0x50,
      _ParserState.sos => 0x58,
      _ParserState.pm => 0x5e,
      _ParserState.apc => 0x5f,
      _ParserState.tmuxTitle => 0x6b,
      _ => throw StateError('not a string control: $state'),
    };
    return [0x1b, finalByte];
  }

  void _reset() {
    _state = _ParserState.data;
    _control.clear();
    _payload.clear();
    _waitingForStringTerminator = false;
    _overflowed = false;
  }

  String _escapeName(int byte) {
    final hex = byte.toRadixString(16).padLeft(2, '0').toUpperCase();
    return 'ESC 0x$hex';
  }

  bool _startsWith(List<int> value, List<int> prefix) {
    if (value.length < prefix.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if (value[i] != prefix[i]) return false;
    }
    return true;
  }
}

/// A complete CSI sequence: `ESC [`, an optional private prefix, parameters,
/// intermediates and one final byte.
final class _Csi {
  _Csi(this.prefix, String parameters, this.intermediates, this.finalByte)
    : parameters = parameters.split(';');

  final String? prefix;

  /// As written, `;`-separated; empty for none.
  final List<String> parameters;
  final String intermediates;
  final int finalByte;

  /// [parameters] as xterm reads them: `006` is 6, an empty one is null.
  late final numbers = [for (final p in parameters) int.tryParse(p)];

  bool _only(Set<int?> values) =>
      numbers.length == 1 && values.contains(numbers.single);

  static _Csi? parse(List<int> sequence) {
    if (sequence.length < 3 || sequence[0] != 0x1b || sequence[1] != 0x5b) {
      return null;
    }
    var at = 2;
    String? prefix;
    final first = sequence[at];
    if (first == 0x3e || first == 0x3d || first == 0x3f) {
      prefix = String.fromCharCode(first);
      at++;
    }
    var parameterEnd = at;
    while (parameterEnd < sequence.length - 1) {
      final byte = sequence[parameterEnd];
      if (byte < 0x30 || byte > 0x3f) break;
      parameterEnd++;
    }
    return _Csi(
      prefix,
      String.fromCharCodes(sequence.getRange(at, parameterEnd)),
      String.fromCharCodes(
        sequence.getRange(parameterEnd, sequence.length - 1),
      ),
      sequence.last,
    );
  }

  /// A query the local terminal would answer, while tmux answers it for the
  /// pane: the local answer would be typed into the active pane.
  bool get isQuery {
    if (intermediates == r'$') {
      // DECRQM, ANSI and DEC private.
      return finalByte == 0x70 && (prefix == null || prefix == '?');
    }
    if (intermediates.isNotEmpty) return false;
    return switch (finalByte) {
      // Device attributes.
      0x63 =>
        (prefix == null || prefix == '>' || prefix == '=') &&
            _only(const {null, 0}),
      // Device status, cursor position and the light/dark scheme.
      0x6e =>
        ((prefix == null || prefix == '?') && _only(const {5, 6})) ||
            (prefix == '?' && _only(const {996})),
      // Window and text area sizes.
      0x74 =>
        prefix == null &&
            const {14, 16, 18, 19, 20, 21, 22}.contains(numbers.first),
      // Keyboard protocol flags.
      0x75 => prefix == '?' && _only(const {null}),
      _ => false,
    };
  }

  /// This DECSET/DECRST without [mode]: null when it does not name [mode],
  /// empty when no other mode is left.
  List<int>? withoutPrivateMode(int mode) {
    if (prefix != '?' || intermediates.isNotEmpty) return null;
    if (finalByte != 0x68 && finalByte != 0x6c) return null;
    final kept = [
      for (var i = 0; i < parameters.length; i++)
        if (numbers[i] != mode) parameters[i],
    ];
    if (kept.length == parameters.length) return null;
    // An empty slot names no mode.
    if (kept.every((p) => p.isEmpty)) return const [];
    return [0x1b, 0x5b, 0x3f, ...ascii.encode(kept.join(';')), finalByte];
  }
}

enum _ParserState {
  data,
  escape,
  escapeIntermediate,
  csi,
  osc,
  dcs,
  sos,
  pm,
  apc,
  tmuxTitle,
}
