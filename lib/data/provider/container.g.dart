// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'container.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(ContainerNotifier)
final containerProvider = ContainerNotifierFamily._();

final class ContainerNotifierProvider
    extends $NotifierProvider<ContainerNotifier, ContainerState> {
  ContainerNotifierProvider._({
    required ContainerNotifierFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'containerProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$containerNotifierHash();

  @override
  String toString() {
    return r'containerProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  ContainerNotifier create() => ContainerNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ContainerState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ContainerState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ContainerNotifierProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$containerNotifierHash() => r'd854976d148b7d62d0d600df151a0c0758d6336e';

final class ContainerNotifierFamily extends $Family
    with
        $ClassFamilyOverride<
          ContainerNotifier,
          ContainerState,
          ContainerState,
          ContainerState,
          String
        > {
  ContainerNotifierFamily._()
    : super(
        retry: null,
        name: r'containerProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  ContainerNotifierProvider call(String serverId) =>
      ContainerNotifierProvider._(argument: serverId, from: this);

  @override
  String toString() => r'containerProvider';
}

abstract class _$ContainerNotifier extends $Notifier<ContainerState> {
  late final _$args = ref.$arg as String;
  String get serverId => _$args;

  ContainerState build(String serverId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ContainerState, ContainerState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ContainerState, ContainerState>,
              ContainerState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
