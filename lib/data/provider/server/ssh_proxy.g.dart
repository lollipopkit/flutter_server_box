// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ssh_proxy.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Reusable SSH proxies (SOCKS5 / HTTP CONNECT).

@ProviderFor(SshProxyNotifier)
final sshProxyProvider = SshProxyNotifierProvider._();

/// Reusable SSH proxies (SOCKS5 / HTTP CONNECT).
final class SshProxyNotifierProvider
    extends $NotifierProvider<SshProxyNotifier, SshProxyState> {
  /// Reusable SSH proxies (SOCKS5 / HTTP CONNECT).
  SshProxyNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'sshProxyProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$sshProxyNotifierHash();

  @$internal
  @override
  SshProxyNotifier create() => SshProxyNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SshProxyState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SshProxyState>(value),
    );
  }
}

String _$sshProxyNotifierHash() => r'a721400061d0ebdeafae962fa5e90b87c1850d5c';

/// Reusable SSH proxies (SOCKS5 / HTTP CONNECT).

abstract class _$SshProxyNotifier extends $Notifier<SshProxyState> {
  SshProxyState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<SshProxyState, SshProxyState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SshProxyState, SshProxyState>,
              SshProxyState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
