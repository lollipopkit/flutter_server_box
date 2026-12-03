import 'package:flutter/foundation.dart';

/// Sentinel filter key for items that carry no tags at all.
///
/// Uses a leading NUL so it can never collide with a user-typed tag name
/// (all user tag names are sanitized via [sanitizeTagName]).
const kUngroupedTag = '\u0000ungrouped';

/// Whether [filter] represents "All" (no tag filter active).
bool isAllTagFilter(String filter) => filter.isEmpty;

/// Whether [filter] selects items that carry no tags.
bool isUngroupedTagFilter(String filter) => filter == kUngroupedTag;

/// Whether an item with [tags] matches the active tag [filter].
bool matchesTagFilter(String filter, Iterable<String>? tags) {
  if (filter.isEmpty) return true;
  if (filter == kUngroupedTag) return tags == null || tags.isEmpty;
  return tags?.contains(filter) ?? false;
}

/// Normalizes a user-typed tag name by stripping NUL bytes and trimming.
String sanitizeTagName(String raw) => raw.replaceAll('\u0000', '').trim();

/// A persisted tag definition belonging to a tag registry scope.
@immutable
final class TagEntry {
  const TagEntry({required this.name, this.enabled = true});

  final String name;
  final bool enabled;

  TagEntry copyWith({String? name, bool? enabled}) =>
      TagEntry(name: name ?? this.name, enabled: enabled ?? this.enabled);

  Map<String, Object?> toJson() => {'name': name, 'enabled': enabled};

  static TagEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final rawName = raw['name'];
    if (rawName is! String) return null;
    final name = sanitizeTagName(rawName);
    if (name.isEmpty) return null;
    final enabled = raw['enabled'];
    return TagEntry(name: name, enabled: enabled is bool ? enabled : true);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TagEntry && name == other.name && enabled == other.enabled;

  @override
  int get hashCode => Object.hash(name, enabled);

  @override
  String toString() => 'TagEntry(name: $name, enabled: $enabled)';
}

/// Reconciles persisted [stored] entries with live [usedTags] from entities.
///
/// Preserves the order and enabled state of every entry in [stored] (including
/// tags currently carried by 0 items), deduplicates by name, and appends any
/// newly discovered tags in [usedTags] sorted alphabetically as enabled.
List<TagEntry> reconcileTagEntries(
  Iterable<TagEntry> stored,
  Iterable<String> usedTags,
) {
  final result = <TagEntry>[];
  final seen = <String>{};

  for (final entry in stored) {
    final name = sanitizeTagName(entry.name);
    if (name.isEmpty || !seen.add(name)) continue;
    result.add(name == entry.name ? entry : entry.copyWith(name: name));
  }

  final discovered = <String>[];
  for (final raw in usedTags) {
    final name = sanitizeTagName(raw);
    if (name.isEmpty || !seen.add(name)) continue;
    discovered.add(name);
  }
  discovered.sort();
  for (final name in discovered) {
    result.add(TagEntry(name: name, enabled: true));
  }

  return result;
}
