import 'dart:convert';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/data/model/server/monitor/monitor_push.dart';

/// Runs a single request against a server's pooled route [MonitorHttpClient].
typedef MonitorClientRunner =
    Future<T> Function<T>(Future<T> Function(MonitorHttpClient client) action);

final class MonitorPushEditArgs {
  final MonitorPushEntry entry;

  /// The types this agent can deliver through, as it reported them.
  final List<String> pushTypes;

  /// Executes a test send through the settings page's pooled route holder so
  /// withheld credentials resolve against the same agent and survive password
  /// changes or network switches.
  final MonitorClientRunner run;

  const MonitorPushEditArgs({
    required this.entry,
    required this.pushTypes,
    required this.run,
  });
}

/// One notification channel.
///
/// The fields are rendered from the channel's own config rather than from a
/// per-type form: the agent passes keys through that this app knows nothing
/// about (`legacy_go_format`, a webhook's `expected_http_status`), and a form
/// that rebuilt the map out of the fields it knows would drop them on save.
/// A new channel starts from [_templates], which mirrors what the agent's
/// `config.example.toml` documents.
///
/// A `null` value is a credential the agent withheld. It is shown as an empty
/// box marked "set", and left empty it goes back as `null`, which the agent
/// reads as "keep". Typing into it replaces the stored value; there is no way
/// from here to read one.
final class MonitorPushEditPage extends ConsumerStatefulWidget {
  final MonitorPushEditArgs args;

  const MonitorPushEditPage({super.key, required this.args});

  static const route = AppRouteArg<MonitorPushEntry, MonitorPushEditArgs>(
    page: MonitorPushEditPage.new,
    path: '/server/monitor_settings/push',
  );

  @override
  ConsumerState<MonitorPushEditPage> createState() =>
      _MonitorPushEditPageState();
}

/// One type's template.
final class _Template {
  /// What a new channel starts with — the fields the agent's own example
  /// config documents.
  final Map<String, dynamic> values;

  /// Settings the type also reads, offered blank.
  final Map<String, _FieldKind> more;

  const _Template(this.values, [this.more = const {}]);
}

/// Per type. An existing channel is rendered from whatever the agent sent,
/// plus the template's keys it does not have, offered blank; a key that is not
/// here is still editable once it is in the file.
const _templates = <String, _Template>{
  'webhook': _Template({
    'url': '',
    'method': 'POST',
    'headers': {'Content-Type': 'application/json'},
    'body_template': {'message': 'Server {{name}}: {{message}}'},
  }),
  'serverchan': _Template({
    'sc_key': '',
    'title': 'ServerBox Monitor',
    'desp': '{{message}}',
  }),
  'bark': _Template(
    {
      'server': 'https://api.day.app',
      'key': '',
      'title': 'ServerBox Monitor',
      'body': '{{message}}',
      'level': 'active',
    },
    {
      'subtitle': _FieldKind.string,
      'sound': _FieldKind.string,
      'group': _FieldKind.string,
      'icon': _FieldKind.string,
      'image': _FieldKind.string,
      'url': _FieldKind.string,
      'copy': _FieldKind.string,
      'action': _FieldKind.string,
      'badge': _FieldKind.number,
      'volume': _FieldKind.number,
      'ttl': _FieldKind.number,
      'markdown': _FieldKind.boolean,
      'call': _FieldKind.boolean,
      'auto_copy': _FieldKind.boolean,
      'is_archive': _FieldKind.boolean,
      'cipher_key': _FieldKind.string,
    },
  ),
  'ios': _Template({
    'token': '',
    'title': 'ServerBox Monitor',
    'content': '{{message}}',
    'body_regex': '.*',
    'code': 200,
  }),
  'smtp': _Template(
    {
      'host': '',
      'security': 'starttls',
      'username': '',
      'password': '',
      'from': '',
      'to': '',
      'subject': 'ServerBox Monitor: {{name}}',
      'body': '{{message}}',
    },
    {'port': _FieldKind.number},
  ),
  'telegram': _Template(
    {'bot_token': '', 'chat_id': '', 'text': '{{name}}: {{message}}'},
    {
      'parse_mode': _FieldKind.string,
      'message_thread_id': _FieldKind.number,
      'disable_notification': _FieldKind.boolean,
      'disable_link_preview': _FieldKind.boolean,
      'api_base': _FieldKind.string,
    },
  ),
  'discord': _Template(
    {'webhook_url': '', 'content': '{{name}}: {{message}}'},
    {
      'username': _FieldKind.string,
      'avatar_url': _FieldKind.string,
      // A snowflake: the agent takes it as a string too.
      'thread_id': _FieldKind.string,
    },
  ),
  'ntfy': _Template(
    {
      'server': 'https://ntfy.sh',
      'topic': '',
      'title': '{{name}}',
      'message': '{{message}}',
    },
    {
      'priority': _FieldKind.string,
      'tags': _FieldKind.string,
      'click': _FieldKind.string,
      'icon': _FieldKind.string,
      'attach': _FieldKind.string,
      'delay': _FieldKind.string,
      'email': _FieldKind.string,
      'markdown': _FieldKind.boolean,
      'token': _FieldKind.string,
      'username': _FieldKind.string,
      'password': _FieldKind.string,
    },
  ),
};

_FieldKind? _kindOf(Object? value) => switch (value) {
  num() => _FieldKind.number,
  bool() => _FieldKind.boolean,
  String() => _FieldKind.string,
  _ => null,
};

/// A scalar setting, as a string because that is what a text field holds.
/// [kind] is recovered from what the agent sent so a number goes back a
/// number — TOML is typed, and an expected status code arriving as a string
/// would not compare against anything.
final class _Field {
  final String key;
  final TextEditingController? ctrl;
  final bool boolValue;
  final _FieldKind kind;

  /// Arrived as `null`: set on the agent and not disclosed.
  final bool withheld;

  /// Not in the channel's config, offered from its type's template. Left
  /// blank, or off for a switch, it stays absent and the agent's default
  /// applies.
  final bool optional;

  _Field({
    required this.key,
    required String value,
    required this.kind,
    required this.withheld,
    this.optional = false,
  }) : ctrl = kind == _FieldKind.boolean
           ? null
           : TextEditingController(text: value),
       boolValue = kind == _FieldKind.boolean && value.toLowerCase() == 'true';

  const _Field._bool({
    required this.key,
    required this.boolValue,
    required this.withheld,
    required this.optional,
  }) : ctrl = null,
       kind = _FieldKind.boolean;

  _Field copyWithBool(bool value) => _Field._bool(
    key: key,
    boolValue: value,
    withheld: withheld,
    optional: optional,
  );
}

enum _FieldKind { string, number, boolean }

/// A nested table other than `headers` — a webhook's `body_template`. Edited
/// as JSON text because its shape is whatever the receiving service wants.
final class _JsonField {
  final String key;
  final TextEditingController ctrl;

  _JsonField({required this.key, required Object? value})
    : ctrl = TextEditingController(
        text: const JsonEncoder.withIndent('  ').convert(value),
      );
}

final class _Header {
  final TextEditingController name;
  final TextEditingController value;
  final bool withheld;

  _Header({required String name, required String value, this.withheld = false})
    : name = TextEditingController(text: name),
      value = TextEditingController(text: value);
}

const _unset = Object();

final class _PushEditKey {
  final MonitorPushEntry entry;
  _PushEditKey(this.entry);
}

final class _PushEditState {
  final String type;
  final int? fromIndex;
  final List<_Field> fields;
  final List<_JsonField> jsons;
  final List<_Header>? headers;
  final bool testing;
  final String? testResult;
  final bool testOk;

  const _PushEditState({
    required this.type,
    required this.fromIndex,
    required this.fields,
    required this.jsons,
    required this.headers,
    this.testing = false,
    this.testResult,
    this.testOk = false,
  });

  _PushEditState copyWith({
    String? type,
    Object? fromIndex = _unset,
    List<_Field>? fields,
    List<_JsonField>? jsons,
    Object? headers = _unset,
    bool? testing,
    Object? testResult = _unset,
    bool? testOk,
  }) => _PushEditState(
    type: type ?? this.type,
    fromIndex: identical(fromIndex, _unset)
        ? this.fromIndex
        : fromIndex as int?,
    fields: fields ?? this.fields,
    jsons: jsons ?? this.jsons,
    headers: identical(headers, _unset)
        ? this.headers
        : headers as List<_Header>?,
    testing: testing ?? this.testing,
    testResult: identical(testResult, _unset)
        ? this.testResult
        : testResult as String?,
    testOk: testOk ?? this.testOk,
  );
}

final _pushEditProvider = NotifierProvider.autoDispose
    .family<_PushEditNotifier, _PushEditState, _PushEditKey>(
      _PushEditNotifier.new,
    );

final class _PushEditNotifier extends Notifier<_PushEditState> {
  _PushEditNotifier(this._key);
  final _PushEditKey _key;

  List<_Field> _fields = const [];
  List<_JsonField> _jsons = const [];
  List<_Header>? _headers;

  @override
  _PushEditState build() {
    final entry = _key.entry;
    final parsed = _parseConfig(entry.config, _templates[entry.pushType]);
    _fields = parsed.fields;
    _jsons = parsed.jsons;
    _headers = parsed.headers;
    ref.onDispose(() {
      _disposeParts(_fields, _jsons, _headers);
      _fields = const [];
      _jsons = const [];
      _headers = null;
    });
    return _PushEditState(
      type: entry.pushType,
      fromIndex: entry.fromIndex,
      fields: parsed.fields,
      jsons: parsed.jsons,
      headers: parsed.headers,
    );
  }

  void setType(String type) {
    // The agent refuses to carry a credential across a type change — a Bark
    // key is not an iOS token — so the form starts over rather than going on
    // showing "set" for something that will not be saved.
    _disposeParts(_fields, _jsons, _headers);
    final template = _templates[type];
    final parsed = _parseConfig(template?.values ?? const {}, template);
    _fields = parsed.fields;
    _jsons = parsed.jsons;
    _headers = parsed.headers;
    state = state.copyWith(
      type: type,
      fromIndex: null,
      fields: parsed.fields,
      jsons: parsed.jsons,
      headers: parsed.headers,
    );
  }

  void setBoolField(String key, bool value) {
    final next = [
      for (final f in state.fields)
        if (f.key == key && f.kind == _FieldKind.boolean)
          f.copyWithBool(value)
        else
          f,
    ];
    _fields = next;
    state = state.copyWith(fields: next);
  }

  void addHeader() {
    final next = [...?state.headers, _Header(name: '', value: '')];
    _headers = next;
    state = state.copyWith(headers: next);
  }

  void removeHeader(int idx) {
    final current = state.headers;
    if (current == null || idx < 0 || idx >= current.length) return;
    final removed = current[idx];
    removed.name.dispose();
    removed.value.dispose();
    final next = [...current]..removeAt(idx);
    _headers = next;
    state = state.copyWith(headers: next);
  }

  Future<void> test(MonitorClientRunner run, MonitorPushEntry entry) async {
    state = state.copyWith(testing: true, testResult: null);
    try {
      final result = await run((c) => c.testPush(entry, l10n.pushTestMessage));
      if (!ref.mounted) return;
      state = state.copyWith(
        testing: false,
        testOk: result.ok,
        testResult: result.ok
            ? l10n.pushTestSent
            : (result.error ?? l10n.pushTestFailed),
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        testing: false,
        testOk: false,
        testResult: '$e',
      );
    }
  }

  static void _disposeParts(
    List<_Field> fields,
    List<_JsonField> jsons,
    List<_Header>? headers,
  ) {
    for (final field in fields) {
      field.ctrl?.dispose();
    }
    for (final json in jsons) {
      json.ctrl.dispose();
    }
    for (final header in headers ?? const <_Header>[]) {
      header.name.dispose();
      header.value.dispose();
    }
  }

  /// Splits a channel's config into the three things this page can render.
  /// Anything that is neither a scalar nor `headers` becomes a JSON box rather
  /// than being dropped — losing a key on load would lose it on the save too.
  static ({List<_Field> fields, List<_JsonField> jsons, List<_Header>? headers})
  _parseConfig(Map<String, dynamic> config, _Template? template) {
    final fields = <_Field>[];
    final jsons = <_JsonField>[];
    List<_Header>? headers;

    for (final entry in config.entries) {
      final value = entry.value;
      if (entry.key == 'headers' && value is Map) {
        headers = [
          for (final header in value.entries)
            _Header(
              name: '${header.key}',
              value: header.value == null ? '' : '${header.value}',
              withheld: header.value == null,
            ),
        ];
      } else if (value == null) {
        fields.add(
          _Field(
            key: entry.key,
            value: '',
            kind: _FieldKind.string,
            withheld: true,
          ),
        );
      } else if (value is Map || value is List) {
        jsons.add(_JsonField(key: entry.key, value: value));
      } else if (value is num) {
        fields.add(
          _Field(
            key: entry.key,
            value: '$value',
            kind: _FieldKind.number,
            withheld: false,
          ),
        );
      } else if (value is bool) {
        fields.add(
          _Field(
            key: entry.key,
            value: '$value',
            kind: _FieldKind.boolean,
            withheld: false,
          ),
        );
      } else {
        fields.add(
          _Field(
            key: entry.key,
            value: '$value',
            kind: _FieldKind.string,
            withheld: false,
          ),
        );
      }
    }

    final offered = <(String, _FieldKind?)>[
      for (final MapEntry(:key, :value)
          in template?.values.entries ?? const <MapEntry<String, dynamic>>[])
        (key, _kindOf(value)),
      for (final MapEntry(:key, :value)
          in template?.more.entries ?? const <MapEntry<String, _FieldKind>>[])
        (key, value),
    ];
    for (final (key, kind) in offered) {
      if (kind == null || config.containsKey(key)) continue;
      fields.add(
        _Field(
          key: key,
          value: kind == _FieldKind.boolean ? 'false' : '',
          kind: kind,
          withheld: false,
          optional: true,
        ),
      );
    }

    return (fields: fields, jsons: jsons, headers: headers);
  }
}

final class _MonitorPushEditPageState
    extends ConsumerState<MonitorPushEditPage> {
  late final _nameCtrl = TextEditingController(text: widget.args.entry.name);
  late final _stateKey = _PushEditKey(widget.args.entry);

  _PushEditNotifier get _notifier =>
      ref.read(_pushEditProvider(_stateKey).notifier);

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.args.entry;
    final s = ref.watch(_pushEditProvider(_stateKey));
    return Scaffold(
      appBar: CustomAppBar(
        title: TwoLineText(
          up: l10n.pushChannels,
          down: entry.name.isEmpty ? libL10n.add : entry.name,
        ),
        actions: [
          IconButton(
            tooltip: libL10n.save,
            icon: const Icon(Icons.save),
            onPressed: _onSave,
          ),
        ],
      ),
      body: _buildBody(s),
    );
  }
}

// --- Widget build ---

extension on _MonitorPushEditPageState {
  Widget _buildBody(_PushEditState s) {
    if (!widget.args.entry.editable) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 27),
          child: Text(
            l10n.pushUnknownType,
            style: UIs.textGrey,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    // Grouped, then laid out in the server editor's grid. One field per grid
    // entry would scatter a channel's settings across the columns: the grid
    // fills them in turn, so `url` and `method` would end up side by side in
    // different columns rather than one under the other.
    //
    // A group is added only when it has something in it — an entry that
    // renders to nothing still takes the grid's spacing on both sides, which
    // is a gap belonging to no card.
    final headers = s.headers;
    return PageColumns(
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Input(
              controller: _nameCtrl,
              label: libL10n.name,
              icon: BoxIcons.bx_rename,
              suggestion: false,
            ),
            _buildType(s),
          ],
        ),
        if (s.fields.isNotEmpty)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: s.fields.map(_buildField).toList(),
          ),
        if (headers != null)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: _buildHeaders(headers),
          ),
        if (s.jsons.isNotEmpty)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: s.jsons.map(_buildJson).toList(),
          ),
        _buildTest(s),
      ],
    );
  }

  Widget _buildType(_PushEditState s) {
    // A spelling the agent still accepts but no longer offers (the Go agent's
    // `server_chan`) would otherwise vanish from the list and take the
    // channel's type with it.
    // The agent's list when it gave one: offering a type it has no sender for
    // would only end in a refused save.
    final offered = widget.args.pushTypes.isEmpty
        ? _templates.keys
        : widget.args.pushTypes;
    final types = {...offered, s.type}.toList();
    return ListTile(
      leading: const Icon(MingCute.send_plane_line),
      title: Text(l10n.pushType),
      trailing: DropdownButton<String>(
        value: s.type,
        underline: const SizedBox.shrink(),
        items: [
          for (final type in types)
            DropdownMenuItem(value: type, child: Text(type)),
        ],
        onChanged: (type) {
          if (type == null || type == s.type) return;
          _notifier.setType(type);
        },
      ),
    ).cardx;
  }

  Widget _buildField(_Field field) {
    if (field.kind == _FieldKind.boolean) return _buildBool(field);
    return Input(
      controller: field.ctrl,
      label: field.key,
      hint: field.withheld ? l10n.pushSecretKeep : null,
      type: field.kind == _FieldKind.number
          ? TextInputType.number
          : TextInputType.text,
      suggestion: false,
      suffix: field.withheld
          ? Tooltip(
              message: l10n.pushSecretSet,
              child: const Icon(Icons.lock_outline, size: 17),
            )
          : null,
    );
  }

  /// A switch rather than a text box, so the only two values a TOML boolean
  /// has are the only two that can be typed. Free text here read anything but
  /// `true` as `false` — "yes" saved as off, without a word.
  Widget _buildBool(_Field field) {
    return ListTile(
      leading: const Icon(Icons.toggle_on_outlined),
      title: Text(field.key, style: const TextStyle(fontFamily: 'monospace')),
      trailing: SwitchX(
        value: field.boolValue,
        onChanged: (value) => _notifier.setBoolField(field.key, value),
      ),
    ).cardx;
  }

  List<Widget> _buildHeaders(List<_Header> headers) {
    return [
      CenterGreyTitle(l10n.pushHeaders),
      for (final (idx, header) in headers.indexed)
        CardX(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 7, 7, 7),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: header.name,
                    decoration: bareInputDecoration(
                      isDense: true,
                      hintText: 'Authorization',
                    ),
                  ),
                ),
                UIs.width13,
                Expanded(
                  child: TextField(
                    controller: header.value,
                    decoration: bareInputDecoration(
                      isDense: true,
                      hintText: header.withheld ? l10n.pushSecretKeep : null,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: libL10n.delete,
                  icon: const Icon(Icons.delete, size: 19),
                  onPressed: () => _notifier.removeHeader(idx),
                ),
              ],
            ),
          ),
        ),
      Btn.icon(
        icon: const Icon(Icons.add, size: 20),
        text: libL10n.add,
        onTap: _notifier.addHeader,
      ),
    ];
  }

  Widget _buildJson(_JsonField json) {
    return Input(
      controller: json.ctrl,
      label: json.key,
      maxLines: 5,
      minLines: 2,
      suggestion: false,
    );
  }

  Widget _buildTest(_PushEditState s) {
    final result = s.testResult;
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.send_outlined),
          title: TipText(libL10n.test, l10n.pushTestTip),
          trailing: s.testing
              ? const SizedBox.square(
                  dimension: 17,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.keyboard_arrow_right),
          onTap: s.testing ? null : _onTest,
        ).cardx,
        if (result != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 7),
            child: Text(
              result,
              style: UIs.textGrey.copyWith(
                color: s.testOk ? null : Theme.of(context).colorScheme.error,
              ),
            ),
          ),
      ],
    );
  }
}

// --- Actions ---

extension on _MonitorPushEditPageState {
  Future<void> _onTest() async {
    final entry = _collect();
    if (entry == null) return;
    await _notifier.test(widget.args.run, entry);
  }

  void _onSave() {
    final entry = _collect();
    if (entry == null) return;
    context.pop(entry);
  }
}

// --- Utils ---

extension on _MonitorPushEditPageState {
  /// This page's state as the agent wants it, or null after reporting why it
  /// could not be — which can only be a JSON box that does not parse.
  MonitorPushEntry? _collect() {
    final s = ref.read(_pushEditProvider(_stateKey));
    final config = <String, dynamic>{};

    for (final field in s.fields) {
      if (field.kind == _FieldKind.boolean) {
        if (field.optional && !field.boolValue) continue;
        config[field.key] = field.boolValue;
        continue;
      }
      final text = field.ctrl!.text;
      if (field.withheld) {
        // Blank means keep: the value was never shown, so there is nothing
        // else an empty box could honestly be taken to mean.
        config[field.key] = text.isEmpty ? null : text;
        continue;
      }
      // An empty box removes the key. Every sender reads its settings with a
      // default behind them, so absent and blank mean the same thing to the
      // agent — and absent is the one that lets the default apply.
      if (text.isEmpty) continue;
      config[field.key] = switch (field.kind) {
        _FieldKind.number => num.tryParse(text) ?? text,
        _FieldKind.boolean => field.boolValue,
        _FieldKind.string => text,
      };
    }

    if (s.headers case final headers?) {
      final collected = <String, dynamic>{};
      for (final header in headers) {
        final name = header.name.text.trim();
        if (name.isEmpty) continue;
        final value = header.value.text;
        if (header.withheld) {
          collected[name] = value.isEmpty ? null : value;
        } else if (value.isNotEmpty) {
          collected[name] = value;
        }
      }
      if (collected.isNotEmpty) config['headers'] = collected;
    }

    for (final json in s.jsons) {
      try {
        config[json.key] = jsonDecode(json.ctrl.text);
      } catch (_) {
        Toast.show('${json.key} ${l10n.pushJsonInvalid}');
        return null;
      }
    }

    return MonitorPushEntry(
      name: _nameCtrl.text.trim(),
      pushType: s.type,
      config: config,
      fromIndex: s.fromIndex,
      editable: widget.args.entry.editable,
    );
  }
}
