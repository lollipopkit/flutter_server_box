// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'tailscale_account.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Reusable userspace Tailscale / Headscale accounts.

@ProviderFor(TailscaleAccountNotifier)
final tailscaleAccountProvider = TailscaleAccountNotifierProvider._();

/// Reusable userspace Tailscale / Headscale accounts.
final class TailscaleAccountNotifierProvider
    extends $NotifierProvider<TailscaleAccountNotifier, TailscaleAccountState> {
  /// Reusable userspace Tailscale / Headscale accounts.
  TailscaleAccountNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tailscaleAccountProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tailscaleAccountNotifierHash();

  @$internal
  @override
  TailscaleAccountNotifier create() => TailscaleAccountNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TailscaleAccountState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TailscaleAccountState>(value),
    );
  }
}

String _$tailscaleAccountNotifierHash() =>
    r'513ce83248c4fec67599bbd2553e9ffa91d48579';

/// Reusable userspace Tailscale / Headscale accounts.

abstract class _$TailscaleAccountNotifier
    extends $Notifier<TailscaleAccountState> {
  TailscaleAccountState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<TailscaleAccountState, TailscaleAccountState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<TailscaleAccountState, TailscaleAccountState>,
              TailscaleAccountState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
