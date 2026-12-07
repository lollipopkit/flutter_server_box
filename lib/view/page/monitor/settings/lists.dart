/// The three collections a `monitor` agent's settings hold, each on a page of
/// its own.
///
/// Pages rather than sections of the settings form: laid out there they were
/// most of its length, so the intervals at the top could not be reached without
/// scrolling past every rule and channel a configured agent happens to have.
///
/// Each takes the list it edits and a callback, rather than answering with the
/// edited list when it closes. A page can be left by a back gesture, which
/// answers `null` and cannot be told apart from "changed nothing"; reporting
/// each change as it is made means the form's dirty flag is set exactly when
/// something actually changed.
library;

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icons_plus/icons_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/monitor/http.dart';
import 'package:server_box/data/model/server/monitor/monitor_push.dart';
import 'package:server_box/data/model/server/monitor/monitor_settings.dart';
import 'package:server_box/data/res/url.dart';
import 'package:server_box/view/page/monitor/settings/push_edit.dart';
import 'package:server_box/view/page/monitor/settings/widgets.dart';

final class _RulesKey {
  final List<MonitorRule> initial;
  _RulesKey(this.initial);
}

final _rulesProvider = NotifierProvider.autoDispose
    .family<_RulesNotifier, List<MonitorRule>, _RulesKey>(_RulesNotifier.new);

final class _RulesNotifier extends Notifier<List<MonitorRule>> {
  _RulesNotifier(this._key);
  final _RulesKey _key;

  @override
  List<MonitorRule> build() => [..._key.initial];

  List<MonitorRule> removeAt(int idx) {
    final next = [...state]..removeAt(idx);
    state = next;
    return next;
  }

  List<MonitorRule> upsert(int? idx, MonitorRule edited) {
    final next = [...state];
    if (idx == null) {
      next.add(edited);
    } else {
      next[idx] = edited;
    }
    state = next;
    return next;
  }
}

final class _RuleTypeKey {
  final String initial;
  _RuleTypeKey(this.initial);
}

final _ruleTypeProvider = NotifierProvider.autoDispose
    .family<_RuleTypeNotifier, String, _RuleTypeKey>(_RuleTypeNotifier.new);

final class _RuleTypeNotifier extends Notifier<String> {
  _RuleTypeNotifier(this._key);
  final _RuleTypeKey _key;

  @override
  String build() => _key.initial;

  void select(String type) => state = type;
}

final class _PushListKey {
  final List<MonitorPushEntry> initial;
  _PushListKey(this.initial);
}

final _pushListProvider = NotifierProvider.autoDispose
    .family<_PushListNotifier, List<MonitorPushEntry>, _PushListKey>(
      _PushListNotifier.new,
    );

final class _PushListNotifier extends Notifier<List<MonitorPushEntry>> {
  _PushListNotifier(this._key);
  final _PushListKey _key;

  @override
  List<MonitorPushEntry> build() => [..._key.initial];

  List<MonitorPushEntry> removeAt(int idx) {
    final next = [...state]..removeAt(idx);
    state = next;
    return next;
  }

  List<MonitorPushEntry> upsert(int? idx, MonitorPushEntry edited) {
    final next = [...state];
    if (idx == null) {
      next.add(edited);
    } else {
      next[idx] = edited;
    }
    state = next;
    return next;
  }
}

final class _CorsKey {
  final List<String> initial;
  _CorsKey(this.initial);
}

final _corsProvider = NotifierProvider.autoDispose
    .family<_CorsNotifier, List<String>, _CorsKey>(_CorsNotifier.new);

final class _CorsNotifier extends Notifier<List<String>> {
  _CorsNotifier(this._key);
  final _CorsKey _key;

  @override
  List<String> build() => [..._key.initial];

  List<String> removeAt(int idx) {
    final next = [...state]..removeAt(idx);
    state = next;
    return next;
  }

  List<String> add(String origin) {
    final next = [...state, origin];
    state = next;
    return next;
  }
}


/// What a rule's `monitor_type` may be, in the spellings the agent's
/// `RuleKind::parse` (`monitor/src/monitoring/rules.rs`) canonicalises to.
///
/// Offered rather than typed because the agent answers an unrecognised one with
/// a `warn!` in its own log and a rule that never fires again — nothing reaches
/// this app, so a typo here is an alert that silently stops arriving. The
/// aliases a migrated Go config holds (`mem`, `net`, `temp`) are still accepted
/// and are not offered; one already in a rule is kept, the way
/// [MonitorPushEditPage] keeps a push type it no longer offers.
const _kRuleTypes = [
  'cpu',
  'memory',
  'swap',
  'disk',
  'network',
  'temperature',
];

/// Metrics whose `matcher` the agent reads and ignores — see the docs page this
/// list links to, and `check_disk_rule` / `check_temperature_rule`.
const _kIgnoresMatcher = {'disk', 'temperature', 'temp'};

// --- Alert rules ---

final class MonitorRulesArgs {
  final List<MonitorRule> rules;

  /// What the agent answered with, for the live/restart note under the list.
  final MonitorSettings settings;

  final void Function(List<MonitorRule>) onChanged;

  const MonitorRulesArgs({
    required this.rules,
    required this.settings,
    required this.onChanged,
  });
}

final class MonitorRulesPage extends ConsumerStatefulWidget {
  final MonitorRulesArgs args;

  const MonitorRulesPage({super.key, required this.args});

  static const route = AppRouteArg<void, MonitorRulesArgs>(
    page: MonitorRulesPage.new,
    path: '/server/monitor_settings/rules',
  );

  @override
  ConsumerState<MonitorRulesPage> createState() => _MonitorRulesPageState();
}

final class _MonitorRulesPageState extends ConsumerState<MonitorRulesPage> {
  late final _stateKey = _RulesKey(widget.args.rules);

  void _emit(List<MonitorRule> rules) => widget.args.onChanged([...rules]);

  @override
  Widget build(BuildContext context) {
    final rules = ref.watch(_rulesProvider(_stateKey));
    final notifier = ref.read(_rulesProvider(_stateKey).notifier);
    return Scaffold(
      appBar: CustomAppBar(title: Text(l10n.monitoringRules)),
      body: MonitorUi.column(
        children: [
          // The docs site rather than a paragraph here. What is worth knowing
          // about a rule is what a form cannot show: that a threshold with no
          // comparator means `<`, that a unit which does not fit its metric
          // never fires, and that a network rule is quiet for one cycle after
          // the agent starts. None of that fits beside a text box, and all of
          // it is the difference between a rule that works and one that is
          // silently inactive.
          ListTile(
            leading: const Icon(MingCute.doc_line),
            title: Text(libL10n.doc),
            trailing: const Icon(Icons.open_in_new, size: 17),
            onTap: Urls.monitorRulesDoc.launchUrl,
          ).cardx,
          for (final (idx, rule) in rules.indexed)
            ListTile(
              leading: MonitorUi.index(idx),
              title: Text(rule.name.isEmpty ? libL10n.empty : rule.name),
              subtitle: Text(_summary(rule), style: UIs.textGrey),
              trailing: IconButton(
                tooltip: libL10n.delete,
                icon: const Icon(Icons.delete, size: 19),
                onPressed: () => _emit(notifier.removeAt(idx)),
              ),
              onTap: () => _editRule(idx),
            ).cardx,
          MonitorUi.addBtn(() => _editRule(null)),
          MonitorUi.effectNote(widget.args.settings, 'rules'),
        ],
      ),
    );
  }

  /// What a rule watches, with the parts that say nothing left out.
  ///
  /// The agent ignores `matcher` for a disk or a temperature rule, and for a
  /// whole-CPU rule it repeats the metric — the row read `cpu cpu >=80%`. Shown
  /// only where it picks something out: one core, one memory field, one
  /// direction.
  String _summary(MonitorRule rule) {
    final type = rule.monitorType;
    final matcher = rule.matcher.trim();
    final picks =
        matcher.isNotEmpty &&
        matcher != type &&
        !_kIgnoresMatcher.contains(type);
    return picks
        ? '$type · $matcher ${rule.threshold}'
        : '$type ${rule.threshold}';
  }

  Future<void> _editRule(int? idx) async {
    final rules = ref.read(_rulesProvider(_stateKey));
    final rule = idx == null ? null : rules[idx];
    final name = TextEditingController(text: rule?.name ?? '');
    final threshold = TextEditingController(text: rule?.threshold ?? '>=80%');
    final matcher = TextEditingController(text: rule?.matcher ?? 'cpu');
    final typeKey = _RuleTypeKey(rule?.monitorType ?? _kRuleTypes.first);

    final edited = await context.showSheet<MonitorRule>(
      title: l10n.monitoringRules,
      child: DisposeWith(
        notifiers: [name, threshold, matcher],
        child: SingleChildScrollView(
          child: Consumer(
            builder: (_, sheetRef, _) {
              final type = sheetRef.watch(_ruleTypeProvider(typeKey));
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Input(
                    controller: name,
                    label: libL10n.name,
                    icon: BoxIcons.bx_rename,
                    suggestion: false,
                  ),
                  // Whatever the rule already says is in the list, so a spelling
                  // the agent accepts but no longer offers cannot be lost by
                  // opening the rule that holds it.
                  ListTile(
                    leading: const Icon(MingCute.alert_line),
                    title: Text(l10n.ruleMonitorType),
                    trailing: ContextMenuButton(
                      actions: () => [
                        for (final e in {..._kRuleTypes, type})
                          ContextMenuAction(
                            text: e,
                            checked: e == type,
                            onTap: () => sheetRef
                                .read(_ruleTypeProvider(typeKey).notifier)
                                .select(e),
                          ),
                      ],
                      child: ContextMenuButton.value(Text(type)),
                    ),
                  ).cardx,
                  Input(
                    controller: threshold,
                    label: l10n.ruleThreshold,
                    icon: Icons.show_chart,
                    hint: '>=80%',
                    suggestion: false,
                  ),
                  Input(
                    controller: matcher,
                    label: l10n.ruleMatcher,
                    icon: MingCute.search_line,
                    hint: 'cpu / used / rx',
                    suggestion: false,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Text(l10n.ruleTip, style: UIs.textGrey),
                  ),
                ],
              );
            },
          ),
        ),
      ),
      actions: [
        Btn.cancel(),
        Btn.ok(
          onTap: () {
            final type = ref.read(_ruleTypeProvider(typeKey));
            context.popSheet(
              MonitorRule(
                name: name.text.trim(),
                monitorType: type,
                threshold: threshold.text.trim(),
                matcher: matcher.text.trim(),
              ),
            );
          },
        ),
      ],
    );

    if (edited == null || !mounted) return;
    _emit(ref.read(_rulesProvider(_stateKey).notifier).upsert(idx, edited));
  }
}

// --- Notification channels ---

final class MonitorPushListArgs {
  final List<MonitorPushEntry> pushes;

  /// What the agent answered with: the types it can deliver through, and
  /// whether its push configuration needs a restart.
  final MonitorPushList? push;

  /// The rate limit, owned and disposed by the settings form — its listener is
  /// what marks the push half dirty.
  final TextEditingController rateCtrl;

  /// Borrowed, not owned: a test send goes through the same session the list
  /// was loaded with, so a withheld credential resolves against the same agent.
  final MonitorHttpClient client;

  final void Function(List<MonitorPushEntry>) onChanged;

  const MonitorPushListArgs({
    required this.pushes,
    required this.push,
    required this.rateCtrl,
    required this.client,
    required this.onChanged,
  });
}

final class MonitorPushListPage extends ConsumerStatefulWidget {
  final MonitorPushListArgs args;

  const MonitorPushListPage({super.key, required this.args});

  static const route = AppRouteArg<void, MonitorPushListArgs>(
    page: MonitorPushListPage.new,
    path: '/server/monitor_settings/pushes',
  );

  @override
  ConsumerState<MonitorPushListPage> createState() =>
      _MonitorPushListPageState();
}

final class _MonitorPushListPageState
    extends ConsumerState<MonitorPushListPage> {
  late final _stateKey = _PushListKey(widget.args.pushes);

  void _emit(List<MonitorPushEntry> pushes) =>
      widget.args.onChanged([...pushes]);

  @override
  Widget build(BuildContext context) {
    final push = widget.args.push;
    final pushes = ref.watch(_pushListProvider(_stateKey));
    return Scaffold(
      appBar: CustomAppBar(title: Text(l10n.pushChannels)),
      body: MonitorUi.column(
        children: [
          Input(
            controller: widget.args.rateCtrl,
            label: l10n.pushRate,
            hint: '1/1m',
            icon: Icons.speed,
            suggestion: false,
          ),
          for (final (idx, entry) in pushes.indexed)
            ListTile(
              leading: MonitorUi.index(idx),
              title: Text(entry.name.isEmpty ? libL10n.empty : entry.name),
              subtitle: Text(entry.pushType, style: UIs.textGrey),
              trailing: IconButton(
                tooltip: libL10n.delete,
                icon: const Icon(Icons.delete, size: 19),
                onPressed: () => _removePush(idx),
              ),
              onTap: () => _editPush(idx),
            ).cardx,
          MonitorUi.addBtn(() => _editPush(null)),
          if (push?.appliesOnRestart ?? true)
            Padding(
              padding: const EdgeInsets.only(left: 17, right: 17, bottom: 7),
              child: MonitorUi.restartNote(),
            ),
        ],
      ),
    );
  }

  /// The one list here that asks before it removes a row.
  ///
  /// Not a general rule about deleting, but about what this row holds: a
  /// channel's credential was never disclosed to this app — `null` in its
  /// config means "set on the agent, not shown" — so once the removal is saved,
  /// neither the agent nor this page nor the screen it was read off has it any
  /// more. A rule and a CORS origin are both entirely visible in the row that
  /// holds them, can be typed back from what is on screen, and go on one tap.
  Future<void> _removePush(int idx) async {
    final entry = ref.read(_pushListProvider(_stateKey))[idx];
    final name = entry.name.isEmpty ? libL10n.empty : entry.name;
    final ok = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(
        libL10n.askContinue('${libL10n.delete} ${l10n.pushChannels}($name)'),
      ),
      // Cancel as well as the red confirm. Without it, declining means tapping
      // outside the dialog, which is the one gesture nobody makes on purpose —
      // on the one action here that cannot be undone from what is on screen.
      actions: Btnx.cancelRedOk,
    );
    if (ok != true || !mounted) return;
    _emit(ref.read(_pushListProvider(_stateKey).notifier).removeAt(idx));
  }

  Future<void> _editPush(int? idx) async {
    final push = widget.args.push;
    final pushes = ref.read(_pushListProvider(_stateKey));
    final entry = idx == null
        ? const MonitorPushEntry(name: '', pushType: 'webhook')
        : pushes[idx];
    final edited = await MonitorPushEditPage.route.go(
      context,
      MonitorPushEditArgs(
        entry: entry,
        pushTypes: push?.pushTypes ?? const [],
        client: widget.args.client,
      ),
    );
    if (edited == null || !mounted) return;
    _emit(ref.read(_pushListProvider(_stateKey).notifier).upsert(idx, edited));
  }
}

// --- CORS allowed origins ---

final class MonitorCorsArgs {
  final List<String> origins;
  final void Function(List<String>) onChanged;

  const MonitorCorsArgs({required this.origins, required this.onChanged});
}

final class MonitorCorsPage extends ConsumerStatefulWidget {
  final MonitorCorsArgs args;

  const MonitorCorsPage({super.key, required this.args});

  static const route = AppRouteArg<void, MonitorCorsArgs>(
    page: MonitorCorsPage.new,
    path: '/server/monitor_settings/cors',
  );

  @override
  ConsumerState<MonitorCorsPage> createState() => _MonitorCorsPageState();
}

final class _MonitorCorsPageState extends ConsumerState<MonitorCorsPage> {
  late final _stateKey = _CorsKey(widget.args.origins);

  void _emit(List<String> origins) => widget.args.onChanged([...origins]);

  @override
  Widget build(BuildContext context) {
    final origins = ref.watch(_corsProvider(_stateKey));
    final notifier = ref.read(_corsProvider(_stateKey).notifier);
    return Scaffold(
      appBar: CustomAppBar(title: Text(l10n.corsOrigins)),
      body: MonitorUi.column(
        children: [
          // Above the list rather than below the Add button, where it was read
          // after the decision it informs.
          ListTile(
            leading: const Icon(MingCute.question_line),
            title: TipText(libL10n.about, l10n.corsOriginsTip),
          ).cardx,
          for (final (idx, origin) in origins.indexed)
            ListTile(
              leading: MonitorUi.index(idx),
              title: Text(origin),
              trailing: IconButton(
                tooltip: libL10n.delete,
                icon: const Icon(Icons.delete, size: 19),
                onPressed: () => _emit(notifier.removeAt(idx)),
              ),
            ).cardx,
          MonitorUi.addBtn(_addOrigin),
        ],
      ),
    );
  }

  Future<void> _addOrigin() async {
    final ctrl = TextEditingController();
    final ok = await context.showSheet<bool>(
      title: l10n.corsOrigins,
      child: DisposeWith(
        notifiers: [ctrl],
        child: Input(
          controller: ctrl,
          label: 'URL',
          hint: 'https://panel.example.com',
          icon: MingCute.web_line,
          type: TextInputType.url,
          suggestion: false,
        ),
      ),
      actions: Btnx.cancelOk,
    );
    final origin = ctrl.text.trim();
    if (ok != true || origin.isEmpty || !mounted) return;
    if (ref.read(_corsProvider(_stateKey)).contains(origin)) return;
    _emit(ref.read(_corsProvider(_stateKey).notifier).add(origin));
  }
}
