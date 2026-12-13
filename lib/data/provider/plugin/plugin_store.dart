import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:server_box/data/model/plugin/ui_node.dart';

/// Maximum distinct store keys retained per plugin session (mirrors Rust
/// `sbm_app_runtime::ui::MAX_STORE_KEYS`).
const int kPluginMaxStoreKeys = 64;

/// Immutable value slot paired with a monotonic per-key revision so Riverpod
/// `.select(...)` performs O(1) change detection even for 1,000+ row lists.
final class PluginKeySlot {
  static const empty = PluginKeySlot(null, 0);

  final Object? value;
  final int rev;

  const PluginKeySlot(this.value, this.rev);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! PluginKeySlot || rev != other.rev) return false;
    if (identical(value, other.value)) return true;
    if (value is List || value is Map || other.value is List || other.value is Map) {
      return false;
    }
    return value == other.value;
  }

  @override
  int get hashCode => rev.hashCode;
}

/// Immutable per-page reactive store backing a mounted [PluginUiSpec].
final class PluginStoreState {
  final PluginUiSpec? spec;
  final Map<String, PluginUiDerived> safeDerivedById;
  final Map<String, PluginKeySlot> slots;
  final int specRev;

  const PluginStoreState({
    this.spec,
    this.safeDerivedById = const {},
    this.slots = const {},
    this.specRev = 0,
  });

  PluginKeySlot slotOf(String key) => slots[key] ?? PluginKeySlot.empty;

  Object? valueOf(String key) => slots[key]?.value;
}

/// Drops any derived node that participates in (or depends on) a cycle so
/// [_pluginValueProvider] can never infinitely recurse even if a caller
/// bypasses the Rust `validate_derived_dag` check.
Map<String, PluginUiDerived> _acyclicDerivedMap(
  Map<String, PluginUiDerived> raw,
) {
  if (raw.isEmpty) return const {};
  // 0 = unvisited, 1 = visiting, 2 = safe acyclic, 3 = cyclic/unsafe.
  final color = <String, int>{};

  Iterable<String> depsOf(PluginUiDerived d) sync* {
    yield d.source;
    for (final op in d.ops) {
      switch (op) {
        case PluginUiDerivedSearch(:final queryKey):
          yield queryKey;
        case PluginUiDerivedFilterEq(:final valueKey):
          if (valueKey != null) yield valueKey;
        case PluginUiDerivedSort(:final fieldKey, :final descKey):
          if (fieldKey != null) yield fieldKey;
          if (descKey != null) yield descKey;
        case PluginUiDerivedFindBy(:final valueKey):
          yield valueKey;
        case PluginUiDerivedCount() || PluginUiDerivedSum():
          break;
      }
    }
  }

  bool isSafe(String id) {
    final c = color[id] ?? 0;
    if (c == 2) return true;
    if (c == 1 || c == 3) return false;
    final d = raw[id];
    if (d == null) return true;
    color[id] = 1;
    for (final dep in depsOf(d)) {
      if (raw.containsKey(dep) && !isSafe(dep)) {
        color[id] = 3;
        return false;
      }
    }
    color[id] = 2;
    return true;
  }

  final safe = <String, PluginUiDerived>{};
  for (final e in raw.entries) {
    if (isSafe(e.key)) safe[e.key] = e.value;
  }
  return Map.unmodifiable(safe);
}

/// Riverpod-native fine-grained reactive store scoped per plugin page session.
///
/// Automatically disposed when the owning page exits (`autoDispose`).
final pluginStoreProvider = NotifierProvider.autoDispose
    .family<PluginStoreNotifier, PluginStoreState, String>(
      PluginStoreNotifier.new,
    );

class PluginStoreNotifier extends Notifier<PluginStoreState> {
  final String sessionId;

  PluginStoreNotifier(this.sessionId);

  @override
  PluginStoreState build() => const PluginStoreState();

  /// Mounts or hot-reloads [spec]. When [preserveState] is true (e.g. during
  /// Stateful Hot Reload), existing user values (search query, tab, fetched
  /// rows) are preserved while enforcing [kPluginMaxStoreKeys].
  void mountSpec(PluginUiSpec spec, {bool preserveState = false}) {
    final prev = state.slots;
    final next = <String, PluginKeySlot>{};
    if (preserveState) {
      for (final e in prev.entries) {
        if (!spec.derivedById.containsKey(e.key) &&
            next.length < kPluginMaxStoreKeys) {
          next[e.key] = e.value;
        }
      }
      for (final e in spec.initialState.entries) {
        if (next.length >= kPluginMaxStoreKeys) break;
        next.putIfAbsent(e.key, () => PluginKeySlot(e.value, 1));
      }
    } else {
      for (final e in spec.initialState.entries) {
        if (next.length >= kPluginMaxStoreKeys) break;
        next[e.key] = PluginKeySlot(e.value, 1);
      }
    }
    final safeDerived = _acyclicDerivedMap(spec.derivedById);
    state = PluginStoreState(
      spec: spec,
      safeDerivedById: safeDerived,
      slots: Map.unmodifiable(next),
      specRev: state.specRev + 1,
    );
  }

  /// 0ms local store mutation. Skips scalar no-ops and enforces [kPluginMaxStoreKeys].
  void setLocal(String key, Object? value) {
    final prev = state.slots[key];
    if (prev == null && state.slots.length >= kPluginMaxStoreKeys) return;
    if (prev != null && _scalarEqual(prev.value, value)) return;
    final nextRev = (prev?.rev ?? 0) + 1;
    final next = Map<String, PluginKeySlot>.of(state.slots);
    next[key] = PluginKeySlot(value, nextRev);
    state = PluginStoreState(
      spec: state.spec,
      safeDerivedById: state.safeDerivedById,
      slots: Map.unmodifiable(next),
      specRev: state.specRev,
    );
  }

  /// 0ms local boolean toggle.
  void toggleLocal(String key) {
    final cur = state.valueOf(key);
    setLocal(key, cur is bool ? !cur : true);
  }

  /// Atomically applies a sparse remote patch, bumping revisions ONLY for
  /// keys present in [patch] while capping total keys to [kPluginMaxStoreKeys].
  void applyPatch(Map<String, Object?> patch) {
    if (patch.isEmpty) return;
    final next = Map<String, PluginKeySlot>.of(state.slots);
    var changed = false;
    for (final e in patch.entries) {
      final prev = next[e.key];
      if (prev == null && next.length >= kPluginMaxStoreKeys) continue;
      if (prev != null && _scalarEqual(prev.value, e.value)) continue;
      next[e.key] = PluginKeySlot(e.value, (prev?.rev ?? 0) + 1);
      changed = true;
    }
    if (!changed) return;
    state = PluginStoreState(
      spec: state.spec,
      safeDerivedById: state.safeDerivedById,
      slots: Map.unmodifiable(next),
      specRev: state.specRev,
    );
  }

  /// Hydrates store keys from a clicked table row + static `set` map in one
  /// atomic state update before opening a sheet or pushing a sub-page.
  void applyRowContext(
    Map<String, Object?>? row,
    Map<String, String> fromRow,
    Map<String, Object?> extraSet,
  ) {
    if (fromRow.isEmpty && extraSet.isEmpty) return;
    final patch = <String, Object?>{...extraSet};
    if (row != null) {
      for (final e in fromRow.entries) {
        patch[e.key] = row[e.value];
      }
    }
    applyPatch(patch);
  }

  /// Extracts ONLY the requested [keys] so remote actions never serialize
  /// unrelated large arrays back into Wasm.
  Map<String, Object?> sliceKeys(List<String> keys) => {
    for (final k in keys) k: state.valueOf(k),
  };

  static bool _scalarEqual(Object? a, Object? b) {
    if (identical(a, b)) return true;
    if (a is List || a is Map || b is List || b is Map) return false;
    return a == b;
  }
}

final _interpRe = RegExp(r'\{\{([a-zA-Z0-9_.\-]+)\}\}');

/// Interpolates `{{key}}` placeholders against row fields, derived DAG nodes,
/// and raw store keys via Riverpod.
String interpolatePluginTemplate(
  WidgetRef ref,
  String sessionId,
  String template, {
  Map<String, Object?>? row,
}) {
  if (!template.contains('{{')) return template;
  return template.replaceAllMapped(_interpRe, (m) {
    final key = m.group(1)!;
    final val = row != null && row.containsKey(key)
        ? row[key]
        : ref.read(pluginValueProvider((sessionId, key))).value;
    return val?.toString() ?? '';
  });
}

/// Fine-grained Riverpod selector for a single store key (O(1) revision check).
final pluginKeyProvider = Provider.autoDispose
    .family<PluginKeySlot, (String sessionId, String key)>((ref, args) {
      final (sessionId, key) = args;
      return ref.watch(
        pluginStoreProvider(sessionId).select((s) => s.slotOf(key)),
      );
    });

/// Cached per-list per-field lowercase values automatically GC'd when a `rows`
/// list is replaced on refresh. Per-field arrays prevent cross-field false
/// positives and match Monitor's `.some(...)` search semantics identically.
final Expando<Map<String, List<List<String>>>> _searchIndexCache =
    Expando<Map<String, List<List<String>>>>('pluginSearchIndex');

List<List<String>> _getFieldSearchIndex(List<Object?> rows, List<String> fields) {
  final map = _searchIndexCache[rows] ??= <String, List<List<String>>>{};
  final key = fields.join('\x00');
  return map.putIfAbsent(key, () {
    return List<List<String>>.generate(rows.length, (i) {
      final item = rows[i];
      if (item is! Map<String, Object?>) {
        return [item?.toString().toLowerCase() ?? ''];
      }
      return [
        for (final f in fields) item[f]?.toString().toLowerCase() ?? '',
      ];
    }, growable: false);
  });
}

/// Unified Riverpod selector that resolves either a derived DAG node or a raw
/// store key transparently, watching ONLY the exact upstream dependencies.
ProviderListenable<PluginKeySlot> pluginValueProvider(
  (String sessionId, String key) args,
) => _pluginValueProvider(args);

final _pluginValueProvider = Provider.autoDispose
    .family<PluginKeySlot, (String sessionId, String key)>((ref, args) {
      final (sessionId, key) = args;
      final def = ref.watch(
        pluginStoreProvider(sessionId).select((s) => s.safeDerivedById[key]),
      );
      if (def == null) {
        return ref.watch(pluginKeyProvider((sessionId, key)));
      }

      final sourceSlot = ref.watch(
        pluginValueProvider((sessionId, def.source)),
      );
      var current = sourceSlot.value;
      var combinedRev = sourceSlot.rev;

      for (final op in def.ops) {
        switch (op) {
          case PluginUiDerivedSearch(:final queryKey, :final fields):
            final qSlot = ref.watch(pluginValueProvider((sessionId, queryKey)));
            combinedRev = Object.hash(combinedRev, qSlot.rev);
            final q = (qSlot.value?.toString() ?? '').trim().toLowerCase();
            if (q.isNotEmpty && current is List<Object?>) {
              final idx = _getFieldSearchIndex(current, fields);
              final filtered = <Object?>[];
              for (var i = 0; i < current.length; i++) {
                if (idx[i].any((fieldVal) => fieldVal.contains(q))) {
                  filtered.add(current[i]);
                }
              }
              current = filtered;
            }
          case PluginUiDerivedFilterEq(
            :final field,
            :final value,
            :final valueKey,
            :final ignoreValues,
          ):
            String? target = value;
            if (valueKey != null) {
              final vSlot = ref.watch(
                pluginValueProvider((sessionId, valueKey)),
              );
              combinedRev = Object.hash(combinedRev, vSlot.rev);
              target = vSlot.value?.toString();
            }
            if (target != null &&
                target.isNotEmpty &&
                !ignoreValues.contains(target) &&
                current is List<Object?>) {
              current = [
                for (final item in current)
                  if (item is Map<String, Object?> &&
                      item[field]?.toString() == target)
                    item,
              ];
            }
          case PluginUiDerivedSort(
            :final field,
            :final fieldKey,
            :final desc,
            :final descKey,
            :final numeric,
          ):
            var sortField = field;
            if (fieldKey != null) {
              final fSlot = ref.watch(
                pluginValueProvider((sessionId, fieldKey)),
              );
              combinedRev = Object.hash(combinedRev, fSlot.rev);
              final dynField = fSlot.value?.toString();
              if (dynField != null && dynField.isNotEmpty) {
                sortField = dynField;
              }
            }
            var isDesc = desc ?? false;
            if (descKey != null) {
              final dSlot = ref.watch(
                pluginValueProvider((sessionId, descKey)),
              );
              combinedRev = Object.hash(combinedRev, dSlot.rev);
              final raw = dSlot.value;
              if (raw is bool) isDesc = raw;
            }
            if (sortField != null &&
                sortField.isNotEmpty &&
                current is List<Object?> &&
                current.length > 1) {
              final sorted = List<Object?>.of(current);
              final sortKey = sortField;
              sorted.sort((a, b) {
                final av = a is Map<String, Object?> ? a[sortKey] : a;
                final bv = b is Map<String, Object?> ? b[sortKey] : b;
                final cmp = _compareValues(av, bv, numeric: numeric);
                return isDesc ? -cmp : cmp;
              });
              current = sorted;
            }
          case PluginUiDerivedCount():
            final count = current is List ? current.length : 0;
            current = count;
            combinedRev = count;
          case PluginUiDerivedSum(:final field):
            var total = 0.0;
            if (current is List<Object?>) {
              for (final item in current) {
                final v = item is Map<String, Object?> ? item[field] : item;
                double? n;
                if (v is num) {
                  n = v.toDouble();
                } else if (v is String) {
                  n = double.tryParse(v);
                }
                if (n != null && n.isFinite) {
                  total += n;
                }
              }
            }
            current = total;
            combinedRev = total.hashCode;
          case PluginUiDerivedFindBy(:final field, :final valueKey):
            final vSlot = ref.watch(pluginValueProvider((sessionId, valueKey)));
            combinedRev = Object.hash(combinedRev, vSlot.rev);
            final target = vSlot.value?.toString();
            Object? found;
            if (target != null && current is List<Object?>) {
              for (final item in current) {
                if (item is Map<String, Object?> &&
                    item[field]?.toString() == target) {
                  found = item;
                  break;
                }
              }
            }
            current = found;
        }
      }

      return PluginKeySlot(current, combinedRev);
    });

int _compareValues(Object? a, Object? b, {required bool numeric}) {
  if (a == null && b == null) return 0;
  if (a == null) return -1;
  if (b == null) return 1;
  if (numeric || (a is num && b is num)) {
    final an = a is num ? a.toDouble() : double.tryParse(a.toString());
    final bn = b is num ? b.toDouble() : double.tryParse(b.toString());
    if (an != null && bn != null && an.isFinite && bn.isFinite) {
      return an.compareTo(bn);
    }
  }
  return a.toString().toLowerCase().compareTo(b.toString().toLowerCase());
}
