import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:fl_tty/fl_tty.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/store/stores.dart';

/// Opens the sheet for selecting or entering the default interactive shell
/// used by local desktop terminals.
Future<void> showLocalShellSheet(BuildContext context) async {
  final current = Stores.setting.localShell.fetch().trim();
  final detected = LocalShellDetector.detect();
  final bodyKey = GlobalKey<LocalShellSheetBodyState>();

  final picked = await context.showSheet<String>(
    title: l10n.localShell,
    childBuilder: (sheetCtx) => LocalShellSheetBody(
      key: bodyKey,
      initialValue: current,
      defaultShellPath: LocalShellBackend.defaultShellPath,
      detected: detected,
      onSelected: (value) => sheetCtx.popSheet(value),
    ),
    actions: [
      Btn.cancel(),
      Btn.ok(onTap: () => bodyKey.currentState?.submit()),
    ],
  );
  if (picked == null) return;
  await Stores.setting.localShell.set(picked);
}

/// Content body of the local shell picker sheet.
class LocalShellSheetBody extends StatefulWidget {
  const LocalShellSheetBody({
    super.key,
    required this.initialValue,
    required this.defaultShellPath,
    required this.detected,
    required this.onSelected,
    this.resolveExecutable,
    this.pickFile,
    this.isWindows,
  });

  final String initialValue;
  final String defaultShellPath;
  final List<DetectedLocalShell> detected;
  final ValueChanged<String> onSelected;
  final String? Function(String executable)? resolveExecutable;
  final Future<String?> Function()? pickFile;
  final bool? isWindows;

  @override
  State<LocalShellSheetBody> createState() => LocalShellSheetBodyState();
}

class LocalShellSheetBodyState extends State<LocalShellSheetBody> {
  late final TextEditingController _ctrl;
  String? _errorText;
  var _submitted = false;
  var _picking = false;

  bool get _isWindows => widget.isWindows ?? Platform.isWindows;

  String? Function(String executable) get _resolver =>
      widget.resolveExecutable ??
      (exec) => LocalShellSpec.resolveExecutable(exec, isWindows: _isWindows);

  bool Function(String path)? get _customFileExists =>
      widget.resolveExecutable != null
      ? (path) => _resolver(path) != null
      : null;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  LocalShellSpec? get _currentSpec => widget.initialValue.isEmpty
      ? null
      : LocalShellSpec.parse(
          widget.initialValue,
          isWindows: _isWindows,
          fileExists: _customFileExists,
        );

  bool _matchesShell(DetectedLocalShell shell) {
    final current = _currentSpec;
    if (current == null) return false;
    if (current.arguments.length != shell.arguments.length) return false;
    for (var i = 0; i < current.arguments.length; i++) {
      if (current.arguments[i] != shell.arguments[i]) return false;
    }
    if (_isWindows) {
      return current.executable.replaceAll('/', r'\').toLowerCase() ==
          shell.path.replaceAll('/', r'\').toLowerCase();
    }
    return current.executable == shell.path;
  }

  void _selectOnce(String value) {
    if (_submitted) return;
    _submitted = true;
    widget.onSelected(value);
  }

  Future<void> _pickFile() async {
    if (_picking) return;
    _picking = true;
    try {
      final picker = widget.pickFile ?? Pfs.pickFilePath;
      final path = await picker();
      if (path == null || !mounted) return;
      _ctrl.text = LocalShellSpec(executable: path)
          .toCommandLine(isWindows: _isWindows);
      if (_errorText != null) {
        setState(() => _errorText = null);
      }
    } finally {
      _picking = false;
    }
  }

  void submit() {
    final raw = _ctrl.text.trim();
    if (raw.isEmpty) {
      _selectOnce('');
      return;
    }
    final spec = LocalShellSpec.parse(
      raw,
      isWindows: _isWindows,
      fileExists: _customFileExists,
    );
    if (spec == null) {
      setState(() => _errorText = libL10n.invalid);
      return;
    }
    if (_resolver(spec.executable) == null) {
      setState(() => _errorText = l10n.localShellNotFound);
      return;
    }
    _selectOnce(spec.toCommandLine(isWindows: _isWindows));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final monoSubtitle = UIs.text12Grey.copyWith(fontFamily: 'monospace');
    final isSystem = widget.initialValue.isEmpty;

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardX(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  dense: true,
                  title: Text(libL10n.system),
                  subtitle: Text(
                    widget.defaultShellPath,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: monoSubtitle,
                  ),
                  trailing: isSystem
                      ? Icon(Icons.check, size: 18, color: scheme.primary)
                      : null,
                  onTap: () => _selectOnce(''),
                ),
                for (final shell in widget.detected) ...[
                  Divider(
                    height: Hairline.thickness,
                    thickness: Hairline.thickness,
                    color: Hairline.color(context),
                  ),
                  ListTile(
                    dense: true,
                    title: Text(shell.name),
                    subtitle: Text(
                      shell.spec.toCommandLine(isWindows: _isWindows),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: monoSubtitle,
                    ),
                    trailing: _matchesShell(shell)
                        ? Icon(Icons.check, size: 18, color: scheme.primary)
                        : null,
                    onTap: () => _selectOnce(
                      shell.spec.toCommandLine(isWindows: _isWindows),
                    ),
                  ),
                ],
              ],
            ),
          ),
          UIs.height13,
          Input(
            controller: _ctrl,
            label: libL10n.custom,
            hint: _isWindows
                ? r'C:\Program Files\PowerShell\7\pwsh.exe'
                : Platform.isMacOS
                ? '/opt/homebrew/bin/fish'
                : '/usr/bin/zsh',
            errorText: _errorText,
            action: TextInputAction.done,
            onChanged: (_) {
              if (_errorText != null) {
                setState(() => _errorText = null);
              }
            },
            onSubmitted: (_) => submit(),
            suffix: Btn.icon(
              icon: const Icon(Icons.folder_open),
              text: libL10n.file,
              onTap: _pickFile,
            ),
          ),
        ],
      ),
    );
  }
}
