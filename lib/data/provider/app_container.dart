import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Neutral holder for the app-wide [ProviderContainer] created in `main`.
///
/// Bound at startup before background services, store reload, or the Agent
/// initialize so non-UI code (such as `StoreReload` and Agent tools) can read
/// the same providers as the widget tree without depending on the AI module.
abstract final class AppContainer {
  static ProviderContainer? _container;

  static ProviderContainer get container {
    final c = _container;
    if (c == null) {
      throw StateError('AppContainer has not been bound');
    }
    return c;
  }

  /// Binds [container] as the process-wide app container and returns an unbind
  /// callback that clears the binding if [container] is still the active one.
  static void Function() bind(ProviderContainer container) {
    assert(_container == null, 'AppContainer already bound');
    _container = container;
    return () {
      if (identical(_container, container)) _container = null;
    };
  }

  /// [container], or null where the app's providers are not up — such as an
  /// isolated widget test that pumps a single page.
  static ProviderContainer? get maybeContainer => _container;

  @visibleForTesting
  static void reset() => _container = null;
}
