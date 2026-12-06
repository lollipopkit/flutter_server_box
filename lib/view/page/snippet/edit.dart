import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/inset.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/app/app_link.dart';
import 'package:server_box/data/model/server/snippet.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/snippet.dart';
import 'package:server_box/data/provider/tag_registry.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/view/page/ssh/snippet_run.dart';
import 'package:server_box/view/widget/app_link.dart';
import 'package:server_box/view/widget/server_picker.dart';
import 'package:server_box/view/widget/tag_manager_sheet.dart';

final class SnippetEditPageArgs {
  final Snippet? snippet;

  /// A new snippet's script, filled in: text shared from another app.
  final String? script;

  const SnippetEditPageArgs({this.snippet, this.script});
}

class SnippetEditPage extends ConsumerStatefulWidget {
  final SnippetEditPageArgs? args;

  const SnippetEditPage({super.key, this.args});

  @override
  ConsumerState<SnippetEditPage> createState() => _SnippetEditPageState();

  static const route = AppRoute(
    page: SnippetEditPage.new,
    path: '/snippets/edit',
  );
}

class _SnippetEditPageState extends ConsumerState<SnippetEditPage> {
  static const _controlTokens = [
    r'${ctrl+c}',
    r'${ctrl+b}d',
    r'${sleep 1}',
    r'${enter 1}',
  ];

  final _nameController = TextEditingController();
  final _scriptController = TextEditingController();
  final _noteController = TextEditingController();
  final _nameNode = FocusNode();
  final _scriptNode = FocusNode();
  final _autoRunOn = ValueNotifier(<String>[]);
  final _tags = <String>{}.vn;

  final _nameKey = GlobalKey();
  final _noteKey = GlobalKey();
  final _tagKey = GlobalKey();
  final _autoRunKey = GlobalKey();

  late final List<String> _serverKeys = SnippetX.serverKeys;
  late final List<String> _tokens = [..._serverKeys, ..._controlTokens];

  late final _headerListenable = Listenable.merge([
    _nameController,
    _scriptController,
    _noteController,
    _autoRunOn,
    _tags,
  ]);

  String _initialName = '';
  String _initialScript = '';
  String _initialNote = '';
  Set<String> _initialTags = const {};
  List<String> _initialAutoRun = const [];

  bool get _isDirty =>
      _nameController.text != _initialName ||
      _scriptController.text != _initialScript ||
      _noteController.text != _initialNote ||
      !setEquals(_tags.value, _initialTags) ||
      !listEquals(_autoRunOn.value, _initialAutoRun);

  void _loadFromSnippet(Snippet? snippet, {String? fallbackScript}) {
    if (snippet == null) {
      final initialScript = fallbackScript ?? '';
      _nameController.text = '';
      _scriptController.text = initialScript;
      _noteController.text = '';
      _tags.value = <String>{};
      _autoRunOn.value = <String>[];
      _initialName = '';
      _initialScript = initialScript;
      _initialNote = '';
      _initialTags = const {};
      _initialAutoRun = const [];
      return;
    }
    _nameController.text = snippet.name;
    _scriptController.text = snippet.script;
    _noteController.text = snippet.note ?? '';
    _tags.value = snippet.tags?.toSet() ?? <String>{};
    _autoRunOn.value = snippet.autoRunOn == null
        ? <String>[]
        : [...snippet.autoRunOn!];

    _initialName = _nameController.text;
    _initialScript = _scriptController.text;
    _initialNote = _noteController.text;
    _initialTags = Set<String>.from(_tags.value);
    _initialAutoRun = List<String>.from(_autoRunOn.value);
  }

  /// Filled here rather than after the first layout: the page is opened beside
  /// the list, where its first frame is the one that animates in.
  @override
  void initState() {
    super.initState();
    _loadFromSnippet(widget.args?.snippet, fallbackScript: widget.args?.script);
    if (widget.args?.snippet == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _nameNode.requestFocus();
      });
    }
  }

  @override
  void didUpdateWidget(covariant SnippetEditPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldSnippet = oldWidget.args?.snippet;
    final newSnippet = widget.args?.snippet;
    if (oldSnippet == newSnippet) return;
    if (oldSnippet?.id != newSnippet?.id || !_isDirty) {
      _loadFromSnippet(newSnippet, fallbackScript: widget.args?.script);
      return;
    }
    if (newSnippet != null) {
      // Adopt synchronized fields the user has not locally modified.
      if (_nameController.text == _initialName) {
        _nameController.text = newSnippet.name;
        _initialName = newSnippet.name;
      }
      if (_scriptController.text == _initialScript) {
        _scriptController.text = newSnippet.script;
        _initialScript = newSnippet.script;
      }
      final newNote = newSnippet.note ?? '';
      if (_noteController.text == _initialNote) {
        _noteController.text = newNote;
        _initialNote = newNote;
      }
      final newTags = newSnippet.tags?.toSet() ?? <String>{};
      if (setEquals(_tags.value, _initialTags)) {
        _tags.value = newTags;
        _initialTags = Set<String>.from(newTags);
      }
      final newAutoRun = newSnippet.autoRunOn == null
          ? <String>[]
          : [...newSnippet.autoRunOn!];
      if (listEquals(_autoRunOn.value, _initialAutoRun)) {
        _autoRunOn.value = newAutoRun;
        _initialAutoRun = List<String>.from(newAutoRun);
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _scriptController.dispose();
    _noteController.dispose();
    _nameNode.dispose();
    _scriptNode.dispose();
    _autoRunOn.dispose();
    _tags.dispose();
    super.dispose();
  }

  void _onTagRegistryChanged(TagRegistryState? prev, TagRegistryState next) {
    syncTagSelectionOnRegistryChange(_tags, prev, next);
    final updatedBaseline = applyTagRegistryChangeToList(
      _initialTags.toList(),
      prev,
      next,
    );
    _initialTags = updatedBaseline?.toSet() ?? const {};
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(tagRegistryProvider(TagScope.snippet), _onTagRegistryChanged);
    return Scaffold(
      appBar: CustomAppBar(
        title: ListenBuilder(
          listenable: _headerListenable,
          builder: () {
            final name = _nameController.text.trim();
            final title = name.isNotEmpty
                ? name
                : (widget.args?.snippet == null ? libL10n.add : libL10n.edit);
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (_isDirty) ...[
                  const SizedBox(width: 7),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        actions: _buildAppBarActions(context),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(Hairline.thickness),
          child: Divider(
            height: Hairline.thickness,
            thickness: Hairline.thickness,
            color: Hairline.color(context),
          ),
        ),
      ),
      body: _buildBody(context),
    );
  }

  /// Leaves the editor, wherever it is.
  ///
  /// A pushed page pops. As the content pane's root page there is nothing to
  /// pop — `context.pop()` there does nothing and looks broken — so the way
  /// out is closing the pane, which hands the width back to the list.
  void _leave() {
    final closePane = PaneScope.closeDetailOf(context);
    if (closePane != null) {
      closePane();
      return;
    }
    context.pop();
  }

  List<Widget> _buildAppBarActions(BuildContext context) {
    final snippet = widget.args?.snippet;
    return [
      if (snippet != null)
        Btn.icon(
          onTap: () => AppLinkUi.copy(SnippetLink(snippet.id)),
          text: l10n.copyLink,
          icon: const Icon(Icons.link, size: 19),
        ),
      if (snippet != null) _buildDeleteBtn(snippet),
      Btn.icon(
        onTap: _save,
        text: libL10n.save,
        icon: const Icon(Icons.save_outlined, size: 20),
      ),
      Padding(
        padding: const EdgeInsetsDirectional.only(start: 2, end: 8),
        child: FilledButton.tonalIcon(
          onPressed: _run,
          style: FilledButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 0),
            minimumSize: const Size(0, 30),
          ),
          icon: const Icon(Icons.play_arrow_rounded, size: 17),
          label: Text(
            libL10n.run,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    ];
  }

  Widget _buildDeleteBtn(Snippet snippet) {
    return Btn.icon(
      onTap: () async {
        final confirmed = await context.showSheet<bool>(
          title: libL10n.attention,
          child: Text(
            libL10n.askContinue(
              '${libL10n.delete} ${libL10n.snippet}(${snippet.name})',
            ),
          ),
          actions: Btn.ok(red: true).toList,
        );
        if (confirmed != true || !context.mounted) return;
        ref.read(snippetProvider.notifier).delete(snippet);
        _leave();
      },
      text: libL10n.delete,
      icon: const Icon(Icons.delete_outline, size: 20),
    );
  }

  /// What the fields say right now, saved or not.
  ///
  /// Running reads this rather than `widget.args.snippet`, so a script can be
  /// changed and tried without committing it first.
  Snippet? _draft() {
    final name = _nameController.text;
    final script = _scriptController.text;
    if (name.isEmpty || script.isEmpty) {
      Toast.show(libL10n.empty);
      return null;
    }
    final note = _noteController.text;
    return Snippet(
      id: widget.args?.snippet?.id ?? ShortId.generate(),
      name: name,
      script: script,
      tags: _tags.value.isEmpty ? null : _tags.value.toList(),
      note: note.isEmpty ? null : note,
      autoRunOn: _autoRunOn.value.isEmpty ? null : _autoRunOn.value,
    );
  }

  Future<void> _save() async {
    final draft = _draft();
    if (draft == null) return;
    final oldSnippet = widget.args?.snippet;
    final notifier = ref.read(snippetProvider.notifier);

    Snippet toSave = draft;
    Snippet? base = oldSnippet;
    // What the user already agreed to overwrite. The store can change again
    // while the sheet is open, so the merge is always rebuilt from what is
    // stored once it closes, and a new conflict asks again.
    Snippet? confirmed;
    while (oldSnippet != null) {
      final latest = ref
          .read(snippetProvider)
          .snippets
          .firstWhereOrNull((s) => s.id == oldSnippet.id);
      // Deleted elsewhere since it opened: saving brings it back.
      if (latest == null) {
        base = null;
        break;
      }
      final latestNote = latest.note ?? '';
      final latestTags = latest.tags?.toSet() ?? <String>{};
      final latestAutoRun = latest.autoRunOn ?? const <String>[];

      final nameLocal = _nameController.text != _initialName;
      final scriptLocal = _scriptController.text != _initialScript;
      final noteLocal = _noteController.text != _initialNote;
      final tagsLocal = !setEquals(_tags.value, _initialTags);
      final autoRunLocal = !listEquals(_autoRunOn.value, _initialAutoRun);

      final nameRemote = latest.name != _initialName;
      final scriptRemote = latest.script != _initialScript;
      final noteRemote = latestNote != _initialNote;
      final tagsRemote = !setEquals(latestTags, _initialTags);
      final autoRunRemote = !listEquals(latestAutoRun, _initialAutoRun);

      final hasConflict =
          (nameLocal && nameRemote && draft.name != latest.name) ||
          (scriptLocal && scriptRemote && draft.script != latest.script) ||
          (noteLocal && noteRemote && (draft.note ?? '') != latestNote) ||
          (tagsLocal && tagsRemote && !setEquals(_tags.value, latestTags)) ||
          (autoRunLocal &&
              autoRunRemote &&
              !listEquals(_autoRunOn.value, latestAutoRun));

      if (hasConflict && latest != confirmed) {
        final overwrite = await context.showSheet<bool>(
          title: libL10n.attention,
          child: Text(l10n.changedElsewhereOverwrite(latest.name)),
          actions: Btnx.cancelRedOk,
        );
        if (overwrite != true || !mounted) return;
        confirmed = latest;
        continue;
      }

      base = latest;
      final mergedTags = tagsLocal ? _tags.value : latestTags;
      final mergedAutoRun = autoRunLocal ? _autoRunOn.value : latestAutoRun;
      final mergedNote = noteLocal ? _noteController.text : latestNote;
      toSave = Snippet(
        id: latest.id,
        name: nameLocal ? draft.name : latest.name,
        script: scriptLocal ? draft.script : latest.script,
        note: mergedNote.isEmpty ? null : mergedNote,
        tags: mergedTags.isEmpty ? null : mergedTags.toList(),
        autoRunOn: mergedAutoRun.isEmpty ? null : List.of(mergedAutoRun),
      );
      break;
    }

    try {
      if (base != null) {
        notifier.update(base, toSave);
      } else {
        notifier.add(toSave);
      }
      if (toSave.tags case final savedTags? when savedTags.isNotEmpty) {
        ref
            .read(tagRegistryProvider(TagScope.snippet).notifier)
            .ensureRegistered(savedTags);
      }
    } on DuplicateNameException catch (e) {
      Toast.error(l10n.nameAlreadyExistsFmt(e.name));
      return;
    }
    _leave();
  }

  /// Picks a server, then runs what is in the editor on it.
  Future<void> _run() async {
    final snippet = _draft();
    if (snippet == null) return;

    if (ref.read(serversProvider).servers.isEmpty) {
      Toast.show(libL10n.empty);
      return;
    }

    final chosen = await pickServer(context, title: libL10n.server);
    if (chosen == null || !mounted) return;

    unawaited(
      SnippetRunPage.route.go(
        context,
        SnippetRunPageArgs(spi: chosen, snippet: snippet),
      ),
    );
  }

  void _insertToken(String token) {
    final value = _scriptController.value;
    final sel = value.selection;
    final text = value.text;
    final start = sel.isValid ? sel.start.clamp(0, text.length) : text.length;
    final end = sel.isValid ? sel.end.clamp(start, text.length) : text.length;
    final nextText = text.replaceRange(start, end, token);
    _scriptController.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: start + token.length),
    );
    _scriptNode.requestFocus();
  }

  Widget _buildBody(BuildContext context) {
    final nameInput = Input(
      key: _nameKey,
      controller: _nameController,
      node: _nameNode,
      type: TextInputType.text,
      onSubmitted: (_) => FocusScope.of(context).requestFocus(_scriptNode),
      label: libL10n.name,
      icon: Icons.info_outline,
      suggestion: true,
    );
    final noteInput = Input(
      key: _noteKey,
      controller: _noteController,
      minLines: 2,
      maxLines: 4,
      type: TextInputType.multiline,
      label: libL10n.note,
      icon: Icons.note_outlined,
      suggestion: true,
    );
    final tagCard = Consumer(
      key: _tagKey,
      builder: (_, ref, _) {
        final registry = ref.watch(tagRegistryProvider(TagScope.snippet));
        return TagTile(
          tags: _tags,
          allTags: registry.allNameSet,
          onEdit: _editTags,
        ).cardx;
      },
    );
    final autoRunCard = KeyedSubtree(key: _autoRunKey, child: _buildAutoRunOn());

    return LayoutBuilder(
      builder: (_, cons) {
        final wide = cons.maxWidth >= 620;
        return SingleChildScrollView(
          padding: context.padBottom(
            EdgeInsets.fromLTRB(
              wide ? 22 : 13,
              wide ? 16 : 10,
              wide ? 22 : 13,
              28,
            ),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildScriptCard(context),
                  const SizedBox(height: 14),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [nameInput, noteInput],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [tagCard, autoRunCard],
                          ),
                        ),
                      ],
                    )
                  else ...[
                    nameInput,
                    noteInput,
                    tagCard,
                    autoRunCard,
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _scriptHelpMarkdown() => '''
${l10n.supportFmtArgs}

${_serverKeys.map((e) => '`$e`').join(', ')}

`\${ctrl+?}`, `\${alt+?}`, `\${sleep N}`, `\${enter N}`

${libL10n.example}:
- `\${ctrl+c}` (Control + C)
- `\${ctrl+b}d` (Tmux Detach)
''';

  Widget _buildScriptCard(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hairline = Hairline.color(context);
    final dark = scheme.brightness == Brightness.dark;
    final codeBg = dark
        ? scheme.surfaceContainerLowest
        : scheme.surfaceContainerLow;

    return CardX(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 8, 13, 8),
            child: Row(
              children: [
                Icon(Icons.code, size: 15, color: scheme.onSurfaceVariant),
                const SizedBox(width: 7),
                Text(
                  libL10n.snippet,
                  style: UIs.text12Grey.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 6),
                TipButton(_scriptHelpMarkdown(), isMarkdown: true),
                const Spacer(),
                ListenableBuilder(
                  listenable: _scriptController,
                  builder: (_, _) {
                    final text = _scriptController.text;
                    final lines = text.isEmpty ? 0 : text.split('\n').length;
                    return Text(
                      '$lines',
                      style: UIs.text11Grey.copyWith(
                        fontFamily: 'monospace',
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          Divider(
            height: Hairline.thickness,
            thickness: Hairline.thickness,
            color: hairline,
          ),
          ColoredBox(
            color: codeBg,
            child: TextField(
              controller: _scriptController,
              focusNode: _scriptNode,
              minLines: 8,
              maxLines: 18,
              keyboardType: TextInputType.multiline,
              autocorrect: false,
              enableSuggestions: false,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 13,
                height: 1.55,
                color: scheme.onSurface,
              ),
              decoration: bareInputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.all(13),
                hintText: libL10n.snippet,
                hintStyle: UIs.text13Grey.copyWith(fontFamily: 'monospace'),
              ),
            ),
          ),
          Divider(
            height: Hairline.thickness,
            thickness: Hairline.thickness,
            color: hairline,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: 6,
                children: [
                  for (final token in _tokens)
                    _TokenInsertChip(
                      token: token,
                      onTap: () => _insertToken(token),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editTags(BuildContext context) {
    return showManagedTagPicker(
      context,
      scope: TagScope.snippet,
      tags: _tags,
    );
  }

  Widget _buildAutoRunOn() {
    return CardX(
      child: Consumer(
        builder: (_, ref, _) {
          final servers = ref.watch(serversProvider).servers;
          return ValBuilder(
            listenable: _autoRunOn,
            builder: (vals) {
              final subtitle = vals.isEmpty
                  ? null
                  : vals.map((e) => servers[e]?.name ?? e).join(', ');
              return ListTile(
                leading: const Padding(
                  padding: EdgeInsetsDirectional.only(start: 5),
                  child: Icon(Icons.settings_remote, size: 19),
                ),
                title: Text(l10n.autoRun),
                trailing: const Icon(Icons.keyboard_arrow_right),
                subtitle: subtitle == null
                    ? null
                    : Text(
                        subtitle,
                        maxLines: 1,
                        style: UIs.textGrey,
                        overflow: TextOverflow.ellipsis,
                      ),
                onTap: () async {
                  final picked = await pickServers(
                    context,
                    title: l10n.autoRun,
                    initial: vals,
                    clearable: true,
                  );
                  if (picked != null && mounted) {
                    _autoRunOn.value = [for (final spi in picked) spi.id];
                  }
                },
              );
            },
          );
        },
      ),
    );
  }
}

final class _TokenInsertChip extends StatelessWidget {
  const _TokenInsertChip({required this.token, required this.onTap});

  final String token;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hairline = Hairline.color(context);
    return Hover(
      builder: (hovered) => Material(
        color: hovered ? scheme.primaryContainer : scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(
            color: hovered ? Colors.transparent : hairline,
            width: Hairline.thickness,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
            child: Text(
              token,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: hovered ? scheme.onPrimaryContainer : scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
