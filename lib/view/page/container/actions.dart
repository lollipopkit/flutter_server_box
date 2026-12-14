part of 'container.dart';

extension on _ContainerPageState {
  /// The notifier for the container state.
  ContainerNotifier get _containerNotifier => ref.read(_provider.notifier);

  /// Watch the current state of the container.
  ContainerState get _containerState => ref.watch(_provider);

  bool get _containerActionsBusy =>
      _containerState.isBusy || _containerState.runLog != null;

  String _errorMessage(String? message) {
    final trimmed = message?.trim();
    return trimmed?.isNotEmpty == true ? trimmed! : libL10n.fail;
  }

  bool _needsSudoPrompt(ContainerErr? err) =>
      err?.type == ContainerErrType.sudoPasswordRequired ||
      err?.type == ContainerErrType.sudoPasswordIncorrect;

  Future<String?> _promptSudoPassword() async {
    if (!mounted) return null;
    final pwd = await SudoPassword.ask(
      context,
      widget.args.spi.id,
      label: SpiRouteQuery.primarySshUserOf(widget.args.spi),
    );
    return mounted ? pwd : null;
  }

  /// Execute a container action with loading dialog and error handling.
  Future<void> _execContainerAction(
    Future<ContainerErr?> Function({String? password}) action,
  ) async {
    var (result, err) = await context.showLoadingSheet<ContainerErr?>(
      fn: () => action(),
    );
    if (!mounted) return;
    if (err == null && _needsSudoPrompt(result)) {
      final pwd = await _promptSudoPassword();
      if (pwd != null && mounted) {
        (result, err) = await context.showLoadingSheet<ContainerErr?>(
          fn: () => action(password: pwd),
        );
        if (!mounted) return;
      }
    }
    if (err != null || result != null) {
      final e = result?.message ?? err?.toString();
      await context.showSheet(
        title: libL10n.error,
        child: Text(_errorMessage(e)),
      );
    } else {
      Toast.success(libL10n.success);
    }
  }

  Future<void> _showAddFAB() async {
    final imageCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final argsCtrl = TextEditingController();
    await context.showSheet(
      title: l10n.newContainer,
      child: DisposeWith(
        notifiers: [imageCtrl, nameCtrl, argsCtrl],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Input(
              autoFocus: true,
              type: TextInputType.text,
              label: l10n.image,
              hint: 'xxx:1.1',
              controller: imageCtrl,
              suggestion: false,
            ),
            Input(
              type: TextInputType.text,
              controller: nameCtrl,
              label: libL10n.name,
              hint: 'xxx',
              suggestion: false,
            ),
            Input(
              type: TextInputType.text,
              controller: argsCtrl,
              label: l10n.extraArgs,
              hint: '-p 2222:22 -v ~/.xxx/:/xxx',
              suggestion: false,
            ),
          ],
        ),
      ),
      actions: Btn.ok(
        onTap: () async {
          try {
            final extraArgs = parseContainerRunArgs(argsCtrl.text.trim());
            context.popSheet();
            await _showAddCmdPreview(
              _containerNotifier.runCommand(
                image: imageCtrl.text.trim(),
                name: nameCtrl.text.trim(),
                extraArgs: extraArgs,
              ),
            );
          } on FormatException {
            Toast.show(libL10n.invalid);
          }
        },
      ).toList,
    );
  }

  Future<void> _showPruneDialog({
    required String title,
    String? message,
    required Future<ContainerErr?> Function({String? password}) onConfirm,
  }) async {
    final confirmed = await context.showSheet<bool>(
      title: title,
      child: Text(message ?? libL10n.askContinue('${libL10n.prune} $title')),
      actions: Btnx.cancelRedOk,
    );
    if (confirmed == true && mounted) await _execContainerAction(onConfirm);
  }

  Future<void> _showImagePruneDialog() async {
    final images = _containerState.images ?? const <ContainerImg>[];
    final danglingCount = images.where((image) => image.isDangling).length;
    final containerImages = _containerState.items?.map((item) => item.image);
    final unusedTaggedCount = containerImages == null
        ? null
        : countUnusedTaggedImages(images, containerImages);
    final stateKey = Object();
    final sub = ref.listenManual(_containerBoolFlagProvider(stateKey), (_, _) {});
    try {
      final confirmed = await context.showSheet<bool>(
        title: l10n.pruneImages,
        child: Consumer(
          builder: (_, sheetRef, _) {
            final allUnused = sheetRef.watch(
              _containerBoolFlagProvider(stateKey),
            );
            return SingleChildScrollView(
              child: ContainerImagePruneOptionsView(
                danglingCount: danglingCount,
                unusedTaggedCount: unusedTaggedCount,
                allUnused: allUnused,
                onAllUnusedChanged: (value) => sheetRef
                    .read(_containerBoolFlagProvider(stateKey).notifier)
                    .set(value),
                commandPreview: _containerNotifier.imagePruneCommand(
                  allUnused: allUnused,
                ),
              ),
            );
          },
        ),
        actions: Btnx.cancelRedOk,
      );
      if (confirmed == true && mounted) {
        final allUnused = sub.read();
        await _execContainerAction(
          ({password}) => _containerNotifier.pruneImages(
            allUnused: allUnused,
            password: password,
          ),
        );
      }
    } finally {
      sub.close();
    }
  }

  Future<void> _showSystemPruneDialog() async {
    final stateKey = Object();
    final sub = ref.listenManual(
      _systemPruneOptionsProvider(stateKey),
      (_, _) {},
    );
    try {
      final confirmed = await context.showSheet<bool>(
        title: l10n.pruneUnusedData,
        child: Consumer(
          builder: (_, sheetRef, _) {
            final opts = sheetRef.watch(_systemPruneOptionsProvider(stateKey));
            final notifier = sheetRef.read(
              _systemPruneOptionsProvider(stateKey).notifier,
            );
            return SingleChildScrollView(
              child: ContainerSystemPruneOptionsView(
                allUnusedImages: opts.allUnusedImages,
                includeVolumes: opts.includeVolumes,
                onAllUnusedImagesChanged: notifier.setAllUnusedImages,
                onIncludeVolumesChanged: notifier.setIncludeVolumes,
                commandPreview: _containerNotifier.systemPruneCommand(
                  allUnusedImages: opts.allUnusedImages,
                  includeVolumes: opts.includeVolumes,
                ),
              ),
            );
          },
        ),
        actions: Btnx.cancelRedOk,
      );
      if (confirmed == true && mounted) {
        final opts = sub.read();
        await _execContainerAction(
          ({password}) => _containerNotifier.pruneSystem(
            allUnusedImages: opts.allUnusedImages,
            includeVolumes: opts.includeVolumes,
            password: password,
          ),
        );
      }
    } finally {
      sub.close();
    }
  }

  Future<void> _showAddCmdPreview(String cmd) async {
    await context.showSheet(
      title: libL10n.preview,
      child: Text(cmd),
      actions: [
        TextButton(onPressed: () => context.popSheet(), child: Text(libL10n.cancel)),
        TextButton(
          onPressed: () async {
            context.popSheet();
            await _execContainerAction(
              ({password}) => _containerNotifier.run(cmd, password: password),
            );
          },
          child: Text(libL10n.run),
        ),
      ],
    );
  }

  Future<void> _showEditHostDialog() async {
    final id = widget.args.spi.id;
    final host = Stores.container.fetch(id, _containerState.type);
    final hostVariable = _containerState.type == ContainerType.podman
        ? 'CONTAINER_HOST'
        : 'DOCKER_HOST';
    final ctrl = TextEditingController(text: host);
    // Disposed with the field, not when the dialog answers. See [DisposeWith].
    await context.showSheet(
      title: libL10n.edit,
      child: DisposeWith(
        notifiers: [ctrl],
        child: Input(
          maxLines: 2,
          controller: ctrl,
          onSubmitted: _onSaveContainerHost,
          hint: hostVariable == 'CONTAINER_HOST'
              ? r'$XDG_RUNTIME_DIR/podman/podman.sock'
              : 'unix:///run/user/1000/docker.sock',
          suggestion: false,
        ),
      ),
      actions: Btn.ok(onTap: () => _onSaveContainerHost(ctrl.text)).toList,
    );
  }

  void _onSaveContainerHost(String val) {
    context.popSheet();
    Stores.container.put(widget.args.spi.id, _containerState.type, val.trim());
    _containerNotifier.resetSudoProbe();
    unawaited(_refreshContainerTab(_lastResourceTab));
  }

  void _showImageRmDialog(ContainerImg e) {
    // The tag on the row, not the id: `rmi -f <id>` removes every tag the
    // image has, and the user picked one. Only an image with no name is
    // removed by its id.
    final tag = e.tag;
    final id = e.isDangling || tag == null
        ? e.id
        : '${e.repository.trim()}:${tag.trim()}';
    if (id == null || id.isEmpty) {
      Toast.show(libL10n.empty);
      return;
    }
    context.showSheet(
      title: libL10n.attention,
      child: Text(
        libL10n.askContinue('${libL10n.delete} Image($id)'),
      ),
      actions: Btn.ok(
        onTap: () async {
          context.popSheet();
          await _execContainerAction(
            ({password}) =>
                _containerNotifier.removeImage(id, password: password),
          );
        },
        red: true,
      ).toList,
    );
  }

  void _onTapImageMenu(ImageMenu item, ContainerImg e) {
    switch (item) {
      case ImageMenu.pull:
        // Dangling covers a missing or `<none>` repository or tag.
        final tag = e.tag;
        if (e.isDangling || tag == null) {
          Toast.show(libL10n.empty);
          return;
        }
        final imageRef = '${e.repository.trim()}:${tag.trim()}';
        context.showSheet(
          title: libL10n.attention,
          child: Text(
            libL10n.askContinue('${l10n.pull} ${l10n.image}($imageRef)'),
          ),
          actions: Btn.ok(
            onTap: () async {
              context.popSheet();
              await _execContainerAction(
                ({password}) =>
                    _containerNotifier.pullImage(imageRef, password: password),
              );
            },
          ).toList,
        );
        break;
      case ImageMenu.rm:
        _showImageRmDialog(e);
        break;
    }
  }

  void _onTapMoreBtn(ContainerMenu item, ContainerPs dItem) async {
    final id = dItem.id;
    if (id == null) {
      Toast.show('ID: ${libL10n.empty}');
      return;
    }
    switch (item) {
      case ContainerMenu.rm:
        final stateKey = Object();
        final sub = ref.listenManual(
          _containerBoolFlagProvider(stateKey),
          (_, _) {},
        );
        try {
          await context.showSheet(
            title: libL10n.attention,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  libL10n.askContinue(
                    '${libL10n.delete} Container(${dItem.name})',
                  ),
                ),
                UIs.height13,
                Row(
                  children: [
                    Consumer(
                      builder: (_, sheetRef, _) {
                        final force = sheetRef.watch(
                          _containerBoolFlagProvider(stateKey),
                        );
                        return Checkbox(
                          value: force,
                          onChanged: (val) => sheetRef
                              .read(
                                _containerBoolFlagProvider(stateKey).notifier,
                              )
                              .set(val ?? false),
                        );
                      },
                    ),
                    Text(libL10n.force),
                  ],
                ),
              ],
            ),
            actions: Btn.ok(
              onTap: () async {
                final force = sub.read();
                context.popSheet();
                await _execContainerAction(
                  ({password}) => _containerNotifier.delete(
                    id,
                    force,
                    password: password,
                  ),
                );
              },
              red: true,
            ).toList,
          );
        } finally {
          sub.close();
        }
        break;
      case ContainerMenu.start:
        await _execContainerAction(
          ({password}) => _containerNotifier.start(id, password: password),
        );
        break;
      case ContainerMenu.stop:
        await _execContainerAction(
          ({password}) => _containerNotifier.stop(id, password: password),
        );
        break;
      case ContainerMenu.restart:
        await _execContainerAction(
          ({password}) => _containerNotifier.restart(id, password: password),
        );
        break;
      case ContainerMenu.logs:
        final prepared = await _containerNotifier.prepareInteractiveCommand(
          _containerNotifier.logsCommand(id),
        );
        if (!mounted || prepared == null) return;
        final args = SshPageArgs(
          source: ServerSource(widget.args.spi),
          initCmd: prepared.command,
          initCmdSudo: prepared.needSudo,
        );
        unawaited(SSHPage.route.go(context, args));
        break;
      case ContainerMenu.terminal:
        final prepared = await _containerNotifier.prepareInteractiveCommand(
          _containerNotifier.shellCommand(id),
        );
        if (!mounted || prepared == null) return;
        final args = SshPageArgs(
          source: ServerSource(widget.args.spi),
          initCmd: prepared.command,
          initCmdSudo: prepared.needSudo,
        );
        unawaited(SSHPage.route.go(context, args));
        break;
    }
  }

  void _initAutoRefresh() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = null;
    if (!Stores.setting.containerAutoRefresh.fetch()) return;
    final duration = serverStatusRefreshInterval();
    if (duration == null) return;
    _autoRefreshTimer = Timer.periodic(duration, (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (!isAppForeground()) return;
      unawaited(_refreshCurrentContainerTab(isAuto: true));
    });
  }

  Future<void> _refreshCurrentContainerTab({bool isAuto = false}) {
    return _refreshContainerTab(
      _ContainerTabs.values[_tabCtrl.index],
      isAuto: isAuto,
    );
  }

  Future<void> _refreshContainerTab(
    _ContainerTabs tab, {
    bool isAuto = false,
    bool showLoading = false,
  }) async {
    final Future<ContainerErr?> Function({String? password})? action =
        switch (tab) {
          _ContainerTabs.ps => ({password}) => _containerNotifier
              .refreshContainers(isAuto: isAuto, password: password),
          _ContainerTabs.images => ({password}) => _containerNotifier
              .refreshImages(isAuto: isAuto, password: password),
          _ContainerTabs.settings => null,
        };
    if (action == null) return;
    Future<ContainerErr?> runRefresh({String? password}) async {
      if (showLoading) {
        final (res, _) = await context.showLoadingSheet<ContainerErr?>(
          fn: () => action(password: password),
        );
        return res;
      }
      return action(password: password);
    }

    final err = await runRefresh();
    if (isAuto || !mounted) return;
    if (_needsSudoPrompt(err)) {
      final pwd = await _promptSudoPassword();
      if (pwd != null && mounted) {
        await runRefresh(password: pwd);
      }
    }
  }
}

final _containerBoolFlagProvider = NotifierProvider.autoDispose
    .family<_ContainerBoolFlagNotifier, bool, Object>(
      _ContainerBoolFlagNotifier.new,
    );

final class _ContainerBoolFlagNotifier extends Notifier<bool> {
  _ContainerBoolFlagNotifier(Object _);

  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final class _SystemPruneOptionsState {
  final bool allUnusedImages;
  final bool includeVolumes;

  const _SystemPruneOptionsState({
    this.allUnusedImages = false,
    this.includeVolumes = false,
  });

  _SystemPruneOptionsState copyWith({
    bool? allUnusedImages,
    bool? includeVolumes,
  }) {
    return _SystemPruneOptionsState(
      allUnusedImages: allUnusedImages ?? this.allUnusedImages,
      includeVolumes: includeVolumes ?? this.includeVolumes,
    );
  }
}

final _systemPruneOptionsProvider = NotifierProvider.autoDispose
    .family<_SystemPruneOptionsNotifier, _SystemPruneOptionsState, Object>(
      _SystemPruneOptionsNotifier.new,
    );

final class _SystemPruneOptionsNotifier
    extends Notifier<_SystemPruneOptionsState> {
  _SystemPruneOptionsNotifier(Object _);

  @override
  _SystemPruneOptionsState build() => const _SystemPruneOptionsState();

  void setAllUnusedImages(bool value) =>
      state = state.copyWith(allUnusedImages: value);

  void setIncludeVolumes(bool value) =>
      state = state.copyWith(includeVolumes: value);
}
