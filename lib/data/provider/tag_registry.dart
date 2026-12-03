import 'dart:async';

import 'package:fl_lib/fl_lib.dart' hide Provider;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:server_box/core/sync/sync.dart';
import 'package:server_box/data/model/app/tag_entry.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/model/status/card_item.dart';
import 'package:server_box/data/provider/bmc/targets.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/provider/snippet.dart';
import 'package:server_box/data/provider/uptimer/uptimer.dart';
import 'package:server_box/data/store/bmc_target.dart';
import 'package:server_box/data/store/server.dart';
import 'package:server_box/data/store/setting.dart';
import 'package:server_box/data/store/snippet.dart';
import 'package:server_box/data/store/stores.dart';

/// Which entity collection a tag registry governs.
enum TagScope { server, snippet }

/// Last rename event emitted by a [TagRegistryNotifier] so active filters can
/// follow a renamed tag without losing selection.
typedef TagRenameEvent = ({String from, String to, int seq});

@immutable
final class TagRegistryState {
  const TagRegistryState({
    this.entries = const [],
    this.showUngrouped = true,
    this.lastRename,
  });

  final List<TagEntry> entries;
  final bool showUngrouped;
  final TagRenameEvent? lastRename;

  /// Whether the built-in "Ungrouped" filter entry is active and meaningful
  /// (requires at least one registered tag so grouping actually divides items).
  bool get hasUngroupedFilter => showUngrouped && entries.isNotEmpty;

  List<String> get enabledNames => [
    for (final e in entries)
      if (e.enabled) e.name,
  ];

  List<String> get allNames => [for (final e in entries) e.name];

  Set<String> get allNameSet => {for (final e in entries) e.name};

  Set<String> get hiddenNames => {
    for (final e in entries)
      if (!e.enabled) e.name,
  };

  int get hiddenCount => entries.where((e) => !e.enabled).length;

  bool isEnabled(String name) {
    for (final e in entries) {
      if (e.name == name) return e.enabled;
    }
    return true;
  }

  /// Resolves [current] against the current registry state, falling back to
  /// "All" (`''`) when a selected tag is disabled/deleted or "Ungrouped" is off.
  String resolveFilter(String current) {
    if (isAllTagFilter(current)) return current;
    if (isUngroupedTagFilter(current)) {
      return hasUngroupedFilter ? current : TagSwitcher.kDefaultTag;
    }
    for (final e in entries) {
      if (e.name == current && e.enabled) return current;
    }
    return TagSwitcher.kDefaultTag;
  }

  TagRegistryState copyWith({
    List<TagEntry>? entries,
    bool? showUngrouped,
    TagRenameEvent? lastRename,
  }) => TagRegistryState(
    entries: entries ?? this.entries,
    showUngrouped: showUngrouped ?? this.showUngrouped,
    lastRename: lastRename ?? this.lastRename,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TagRegistryState &&
          listEquals(entries, other.entries) &&
          showUngrouped == other.showUngrouped &&
          lastRename == other.lastRename;

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(entries), showUngrouped, lastRename);
}

final tagRegistryProvider = NotifierProvider.family<
    TagRegistryNotifier,
    TagRegistryState,
    TagScope>(TagRegistryNotifier.new);

final class TagRegistryNotifier extends Notifier<TagRegistryState> {
  TagRegistryNotifier(this.scope);

  final TagScope scope;
  bool _writing = false;
  int _mutatingDepth = 0;
  int _writeEpoch = 0;
  int _renameSeq = 0;
  TagRenameEvent? _lastRename;
  Future<void> _opChain = Future<void>.value();

  bool get _mutating => _mutatingDepth > 0;

  SqlitePropDefault<List<Map<String, Object?>>> get _registryProp =>
      switch (scope) {
        TagScope.server => Stores.setting.serverTagRegistry,
        TagScope.snippet => Stores.setting.snippetTagRegistry,
      };

  SqlitePropDefault<bool> get _showUngroupedProp => switch (scope) {
    TagScope.server => Stores.setting.serverShowUngroupedTag,
    TagScope.snippet => Stores.setting.snippetShowUngroupedTag,
  };

  bool get _hasSettingStore => getIt.isRegistered<SettingStore>();
  bool get _hasServerStore => getIt.isRegistered<ServerStore>();
  bool get _hasBmcTargetStore => getIt.isRegistered<BmcTargetStore>();
  bool get _hasSnippetStore => getIt.isRegistered<SnippetStore>();
  bool get _hasLocalDbStore =>
      _hasSettingStore ||
      switch (scope) {
        TagScope.server => _hasServerStore || _hasBmcTargetStore,
        TagScope.snippet => _hasSnippetStore,
      };

  @override
  TagRegistryState build() {
    final usedTags = _watchUsedTags();

    if (_hasSettingStore) {
      final regListenable = _registryProp.listenable();
      final ungroupedListenable = _showUngroupedProp.listenable();
      void onStoreChanged() {
        if (_writing) return;
        ref.invalidateSelf();
      }

      regListenable.addListener(onStoreChanged);
      ungroupedListenable.addListener(onStoreChanged);
      ref.onDispose(() {
        regListenable.removeListener(onStoreChanged);
        ungroupedListenable.removeListener(onStoreChanged);
      });
    }

    final stored = _readStoredEntries();
    final reconciled = reconcileTagEntries(stored, usedTags);
    final showUngrouped = _hasSettingStore ? _showUngroupedProp.fetch() : true;

    // Persist newly discovered tags from live entities silently (without
    // bumping sync timestamps) so removing the last item from an existing tag
    // preserves the tag at 0 items even if the user never opened Manage Tags.
    if (_hasSettingStore && !_mutating && !listEquals(stored, reconciled)) {
      final epoch = _writeEpoch;
      scheduleMicrotask(() {
        if (!ref.mounted || _mutating || epoch != _writeEpoch) return;
        final freshStored = _readStoredEntries();
        final freshReconciled = reconcileTagEntries(
          freshStored,
          _readUsedTags(),
        );
        if (!listEquals(freshStored, freshReconciled)) {
          _writeEntries(freshReconciled, markUserEdit: false);
        }
      });
    }

    return TagRegistryState(
      entries: reconciled,
      showUngrouped: showUngrouped,
      lastRename: _lastRename,
    );
  }

  Set<String> _watchUsedTags() {
    switch (scope) {
      case TagScope.server:
        final serverTags = _hasServerStore
            ? ref.watch(serversProvider.select((s) => s.tags))
            : const <String>{};
        final bmcTags = _hasBmcTargetStore
            ? ref.watch(bmcTargetsProvider.select((s) => s.tags))
            : const <String>{};
        final uptimerTags = ref.watch(uptimerProvider.select((s) => s.tags));
        return {...serverTags, ...bmcTags, ...uptimerTags};
      case TagScope.snippet:
        return _hasSnippetStore
            ? ref.watch(snippetProvider.select((s) => s.tags))
            : const <String>{};
    }
  }

  Set<String> _readUsedTags() {
    switch (scope) {
      case TagScope.server:
        final serverTags = _hasServerStore
            ? ref.read(serversProvider).tags
            : const <String>{};
        final bmcTags = _hasBmcTargetStore
            ? ref.read(bmcTargetsProvider).tags
            : const <String>{};
        final uptimerTags = ref.read(uptimerProvider).tags;
        return {...serverTags, ...bmcTags, ...uptimerTags};
      case TagScope.snippet:
        return _hasSnippetStore
            ? ref.read(snippetProvider).tags
            : const <String>{};
    }
  }

  List<TagEntry> _readStoredEntries() {
    if (!_hasSettingStore) return const [];
    final raw = _registryProp.fetch();
    return [for (final item in raw) ?TagEntry.fromJson(item)];
  }

  void _writeEntries(List<TagEntry> entries, {required bool markUserEdit}) {
    _writeEpoch++;
    if (!_hasSettingStore) return;
    final encoded = [for (final e in entries) e.toJson()];
    _writing = true;
    try {
      if (markUserEdit) {
        _registryProp.put(encoded);
      } else {
        Stores.setting.set(
          _registryProp.key,
          encoded,
          updateLastUpdateTsOnSet: false,
        );
      }
    } finally {
      _writing = false;
    }
  }

  void _commitEntries(
    List<TagEntry> entries, {
    TagRenameEvent? lastRename,
    bool sync = true,
  }) {
    if (lastRename != null) _lastRename = lastRename;
    _writeEntries(entries, markUserEdit: true);
    state = state.copyWith(entries: entries, lastRename: _lastRename);
    if (sync) bakSync.syncSoon();
  }

  Future<T> _serialized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _opChain = _opChain.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, s) {
        completer.completeError(e, s);
      }
    });
    return completer.future;
  }

  /// Creates a new enabled tag if [rawName] is valid and not already registered.
  bool createTag(String rawName) {
    final name = sanitizeTagName(rawName);
    if (name.isEmpty) return false;
    if (state.entries.any((e) => e.name == name)) return false;
    _commitEntries([...state.entries, TagEntry(name: name, enabled: true)]);
    return true;
  }

  /// Registers any tags in [rawNames] that are not yet durably saved in the
  /// registry, stamping the setting for cross-device sync.
  void ensureRegistered(Iterable<String> rawNames) {
    final stored = _readStoredEntries();
    final storedNames = {for (final e in stored) e.name};
    final needsPersist = rawNames.any((raw) {
      final name = sanitizeTagName(raw);
      return name.isNotEmpty && !storedNames.contains(name);
    });
    final next = reconcileTagEntries(
      state.entries,
      rawNames,
    );
    if (!needsPersist && listEquals(next, state.entries)) return;
    _commitEntries(next);
  }

  /// Enables or hides [name] without deleting it or removing it from items.
  void setEnabled(String name, bool enabled) {
    final idx = state.entries.indexWhere((e) => e.name == name);
    if (idx < 0 || state.entries[idx].enabled == enabled) return;
    final next = List<TagEntry>.of(state.entries);
    next[idx] = next[idx].copyWith(enabled: enabled);
    _commitEntries(next);
  }

  /// Toggles visibility of the built-in "Ungrouped" filter entry.
  void setShowUngrouped(bool show) {
    if (state.showUngrouped == show) return;
    if (_hasSettingStore) {
      _writing = true;
      try {
        _showUngroupedProp.put(show);
      } finally {
        _writing = false;
      }
    }
    state = state.copyWith(showUngrouped: show);
    bakSync.syncSoon();
  }

  /// Moves the tag at [oldIndex] to [newIndex] (already adjusted for removal,
  /// matching `ReorderableListView.onReorderItem`).
  void reorder(int oldIndex, int newIndex) {
    final entries = state.entries;
    if (oldIndex < 0 ||
        oldIndex >= entries.length ||
        newIndex < 0 ||
        newIndex >= entries.length ||
        oldIndex == newIndex) {
      return;
    }
    final next = List<TagEntry>.of(entries);
    final moved = next.removeAt(oldIndex);
    next.insert(newIndex, moved);
    _commitEntries(next);
  }

  /// Runs [action] on this notifier's mutation queue so external async writes
  /// (such as saving an Uptimer monitor) cannot race with [renameTag] or
  /// [deleteTag].
  Future<T> runSerialized<T>(Future<T> Function() action) => _serialized(action);

  /// Renames [from] to [rawTo] across all entities in [scope], per-tag prefs,
  /// and the registry itself.
  ///
  /// When [allowMerge] is false (default), returns false if [rawTo] already
  /// exists in the registry. When true, merges [from] into the existing [rawTo].
  Future<bool> renameTag(
    String from,
    String rawTo, {
    bool allowMerge = false,
  }) => _serialized(() async {
    final to = sanitizeTagName(rawTo);
    if (to.isEmpty || from == to) return false;
    if (!state.entries.any((e) => e.name == from)) return false;
    if (!allowMerge && state.entries.any((e) => e.name == to)) return false;

    _mutatingDepth++;
    try {
      var movedUptimer = false;
      if (scope == TagScope.server) {
        final uptimerIds = _uptimerIdsForTag(from);
        if (uptimerIds.isNotEmpty) {
          await ref.read(uptimerProvider.notifier).assignGroup(uptimerIds, to);
          movedUptimer = true;
        }
      }
      if (!ref.mounted) return false;

      // Recompute from fresh persisted + live state after any async boundary.
      final freshBase = reconcileTagEntries(
        _readStoredEntries(),
        _readUsedTags().where((t) => t != to),
      );
      final fromIdx = freshBase.indexWhere((e) => e.name == from);
      final toExists = freshBase.any((e) => e.name == to);
      if (fromIdx < 0 && !movedUptimer) return false;
      // If Uptimer monitors were already moved to [to] before a concurrent
      // creation of [to], merge locally so remote and local stores stay aligned.
      if (!allowMerge && toExists && !movedUptimer) return false;

      final next = List<TagEntry>.of(freshBase);
      if (toExists) {
        if (fromIdx >= 0) next.removeAt(fromIdx);
      } else if (fromIdx >= 0) {
        next[fromIdx] = next[fromIdx].copyWith(name: to);
      } else {
        next.add(TagEntry(name: to, enabled: true));
      }

      // Run entity renames and registry/prefs writes in one SQLite savepoint
      // so a failed store rename leaves the registry on the old name. Publish
      // `_lastRename` before registry/prefs writes and reloads so no rebuild
      // observes an intermediate state without `lastRename`.
      final event = (from: from, to: to, seq: ++_renameSeq);
      final prevRename = _lastRename;
      void commitLocalRename() {
        switch (scope) {
          case TagScope.server:
            if (_hasServerStore) {
              Stores.server.renameTag(from, to);
            }
            if (_hasBmcTargetStore) {
              Stores.bmcTarget.renameTag(from, to);
            }
          case TagScope.snippet:
            if (_hasSnippetStore) {
              Stores.snippet.renameTag(from, to);
            }
        }
        _lastRename = event;
        _writeEntries(next, markUserEdit: true);
        if (scope == TagScope.server && _hasSettingStore) {
          Stores.setting.renamePerTagServerPrefs(from, to);
        }
      }

      try {
        if (_hasLocalDbStore) {
          SqliteStore.transact(commitLocalRename);
        } else {
          commitLocalRename();
        }
      } catch (_) {
        _lastRename = prevRename;
        rethrow;
      }

      switch (scope) {
        case TagScope.server:
          if (_hasServerStore) {
            unawaited(
              ref
                  .read(serversProvider.notifier)
                  .reload(refreshConnections: false),
            );
          }
          if (_hasBmcTargetStore) {
            ref.read(bmcTargetsProvider.notifier).reload();
          }
        case TagScope.snippet:
          if (_hasSnippetStore) {
            ref.read(snippetProvider.notifier).reload();
          }
      }

      final updated = state.copyWith(entries: next, lastRename: event);
      if (state != updated) {
        state = updated;
      }
      bakSync.syncSoon();
      return true;
    } finally {
      _mutatingDepth--;
    }
  });

  /// Deletes [name] from all entities in [scope], per-tag prefs, and registry.
  Future<void> deleteTag(String name) => _serialized(() async {
    _mutatingDepth++;
    try {
      if (scope == TagScope.server) {
        final uptimerIds = _uptimerIdsForTag(name);
        if (uptimerIds.isNotEmpty) {
          await ref
              .read(uptimerProvider.notifier)
              .assignGroup(uptimerIds, null);
        }
      }
      if (!ref.mounted) return;

      final freshBase = reconcileTagEntries(
        _readStoredEntries(),
        _readUsedTags(),
      );
      final next = [
        for (final e in freshBase)
          if (e.name != name) e,
      ];

      void commitLocalDelete() {
        switch (scope) {
          case TagScope.server:
            if (_hasServerStore) {
              Stores.server.removeTag(name);
            }
            if (_hasBmcTargetStore) {
              Stores.bmcTarget.removeTag(name);
            }
          case TagScope.snippet:
            if (_hasSnippetStore) {
              Stores.snippet.removeTag(name);
            }
        }
        _writeEntries(next, markUserEdit: true);
        if (scope == TagScope.server && _hasSettingStore) {
          Stores.setting.removePerTagServerPrefs(name);
        }
      }

      if (_hasLocalDbStore) {
        SqliteStore.transact(commitLocalDelete);
      } else {
        commitLocalDelete();
      }

      switch (scope) {
        case TagScope.server:
          if (_hasServerStore) {
            unawaited(
              ref
                  .read(serversProvider.notifier)
                  .reload(refreshConnections: false),
            );
          }
          if (_hasBmcTargetStore) {
            ref.read(bmcTargetsProvider.notifier).reload();
          }
        case TagScope.snippet:
          if (_hasSnippetStore) {
            ref.read(snippetProvider.notifier).reload();
          }
      }

      final updated = state.copyWith(entries: next);
      if (state != updated) {
        state = updated;
      }
      bakSync.syncSoon();
    } finally {
      _mutatingDepth--;
    }
  });

  List<int> _uptimerIdsForTag(String tag) {
    final uptimer = ref.read(uptimerProvider);
    final ids = <int>{...uptimer.monitors.keys, ...uptimer.configs.keys};
    return [
      for (final id in ids)
        if ((uptimer.configs.containsKey(id)
                ? uptimer.configs[id]!.groupName
                : uptimer.monitors[id]?.groupName) ==
            tag)
          id,
    ];
  }
}

/// Computes the updated tag list after a registry rename or deletion, matching
/// the exact rewrite performed by `ServerStore.renameTag` / `removeTag`.
List<String>? applyTagRegistryChangeToList(
  List<String>? current,
  TagRegistryState? prev,
  TagRegistryState next,
) {
  if (current == null || current.isEmpty) return current;
  final rename = next.lastRename;
  if (rename != null &&
      rename != prev?.lastRename &&
      current.contains(rename.from)) {
    final updated = <String>[];
    for (final t in current) {
      final mapped = t == rename.from ? rename.to : t;
      if (!updated.contains(mapped)) updated.add(mapped);
    }
    return updated.isEmpty ? null : updated;
  }
  if (prev == null) return current;
  final removed = prev.allNameSet.difference(next.allNameSet);
  if (removed.isEmpty || !current.any(removed.contains)) return current;
  final updated = [
    for (final t in current)
      if (!removed.contains(t)) t,
  ];
  return updated.isEmpty ? null : updated;
}

/// Computes the updated tag set after a registry rename or deletion.
Set<String> applyTagRegistryChangeToSet(
  Set<String> current,
  TagRegistryState? prev,
  TagRegistryState next,
) {
  if (current.isEmpty) return current;
  final rename = next.lastRename;
  if (rename != null &&
      rename != prev?.lastRename &&
      current.contains(rename.from)) {
    return {for (final t in current) t == rename.from ? rename.to : t};
  }
  if (prev == null) return current;
  final removed = prev.allNameSet.difference(next.allNameSet);
  if (removed.isEmpty || !current.any(removed.contains)) return current;
  return {
    for (final t in current)
      if (!removed.contains(t)) t,
  };
}

/// Resolves a single-tag field (e.g. Uptimer group name) after a registry
/// rename or deletion. Returns `''` when the tag was deleted.
String resolveSingleTagOnRegistryChange(
  String current,
  TagRegistryState? prev,
  TagRegistryState next,
) {
  if (current.isEmpty) return current;
  final rename = next.lastRename;
  if (rename != null && rename != prev?.lastRename && current == rename.from) {
    return rename.to;
  }
  if (prev == null) return current;
  final removed = prev.allNameSet.difference(next.allNameSet);
  if (removed.contains(current)) return '';
  return current;
}

/// Keeps an edit form's selected [tags] aligned when a tag is renamed or
/// deleted in the shared registry.
void syncTagSelectionOnRegistryChange(
  ValueNotifier<Set<String>> tags,
  TagRegistryState? prev,
  TagRegistryState next,
) {
  final current = tags.value;
  final updated = applyTagRegistryChangeToSet(current, prev, next);
  if (updated.length == current.length && updated.containsAll(current)) return;
  tags.value = updated;
}

/// Live item counts for a [TagScope], used by the tag filter and manager sheets.
typedef TagUsageCounts = ({int total, int ungrouped, Map<String, int> byTag});

final tagUsageCountsProvider = Provider.family<TagUsageCounts, TagScope>((
  ref,
  scope,
) {
  final byTag = <String, int>{};
  var total = 0;
  var ungrouped = 0;

  void countItem(Iterable<String>? tags) {
    total++;
    if (tags == null || tags.isEmpty) {
      ungrouped++;
      return;
    }
    for (final t in tags.toSet()) {
      byTag[t] = (byTag[t] ?? 0) + 1;
    }
  }

  switch (scope) {
    case TagScope.server:
      final servers = getIt.isRegistered<ServerStore>()
          ? ref.watch(serversProvider).servers
          : const <String, Spi>{};
      for (final spi in servers.values) {
        countItem(spi.tags);
      }
      if (getIt.isRegistered<BmcTargetStore>()) {
        final serverIds = servers.keys.toSet();
        for (final target
            in ref.watch(bmcTargetsProvider).standalone(serverIds)) {
          countItem(target.tags);
        }
      }
      for (final m in ref.watch(uptimerProvider).monitors.values) {
        final g = m.groupName;
        countItem(g == null || g.isEmpty ? null : [g]);
      }
    case TagScope.snippet:
      if (getIt.isRegistered<SnippetStore>()) {
        for (final s in ref.watch(snippetProvider).snippets) {
          countItem(s.tags);
        }
      }
  }

  return (total: total, ungrouped: ungrouped, byTag: byTag);
});

/// Live item counts per [StatusCardKind] on the Status tab.
final statusKindCountsProvider = Provider<Map<StatusCardKind, int>>((ref) {
  final servers = getIt.isRegistered<ServerStore>()
      ? ref.watch(serversProvider).servers
      : const <String, Spi>{};
  final bmcCount = getIt.isRegistered<BmcTargetStore>()
      ? ref.watch(bmcTargetsProvider).standalone(servers.keys.toSet()).length
      : 0;
  final uptimerCount = ref.watch(uptimerProvider).monitors.length;
  return {
    StatusCardKind.server: servers.length,
    StatusCardKind.bmc: bmcCount,
    StatusCardKind.uptimer: uptimerCount,
  };
});
