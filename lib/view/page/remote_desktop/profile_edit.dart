import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/route/spi_route_query.dart';
import 'package:server_box/core/utils/app_auth.dart';
import 'package:server_box/data/model/app/tab.dart';
import 'package:server_box/data/model/server/remote_desktop.dart';
import 'package:server_box/data/model/server/server_private_info.dart';
import 'package:server_box/data/provider/app/session_requests.dart';
import 'package:server_box/data/provider/remote_desktop.dart';
import 'package:server_box/data/provider/server/all.dart';
import 'package:server_box/data/store/entity_store.dart';
import 'package:server_box/src/rust/api/desktop.dart' as ffi;
import 'package:server_box/view/page/ssh/present_server.dart';
import 'package:server_box/view/widget/group_title.dart';

/// One profile's form: the fields, and the ways out of it.
///
/// A page rather than the dialog this was. Two things decided it: a form with
/// this many fields wants a bar to save from and a corner to act from, and a
/// dialog has neither; and it takes the place of the profile list it was
/// opened from (`RemoteDesktopProfilesPage`), inside the remote desktop tab.
///
/// Connecting lives in the app bar, not in the list rows: opening a session
/// is what a profile is for, and the action stays visible while the form scrolls.
/// The list rows still offer it, so a profile that is already set up does not
/// have to be opened to be used.
final class RemoteDesktopProfileEditPage extends ConsumerStatefulWidget {
  const RemoteDesktopProfileEditPage({super.key, required this.args});

  final RemoteDesktopProfileEditArgs args;

  @override
  ConsumerState<RemoteDesktopProfileEditPage> createState() =>
      _RemoteDesktopProfileEditPageState();
}

final class RemoteDesktopProfileEditArgs {
  const RemoteDesktopProfileEditArgs({
    this.serverId,
    this.profile,
    required this.onClose,
    this.onTestSessionOpening,
  });

  final String? serverId;

  /// The profile being edited, or null for one being added.
  final RemoteDesktopProfile? profile;
  /// Back to the list.
  final VoidCallback onClose;
  final ValueChanged<String?>? onTestSessionOpening;
}

typedef _ProfileFormKey = ({
  Object id,
  String? serverId,
  RemoteDesktopProtocol protocol,
  bool viewOnly,
  bool shared,
  bool savePassword,
});

final class _ProfileFormState {
  const _ProfileFormState({
    required this.serverId,
    required this.protocol,
    required this.viewOnly,
    required this.shared,
    required this.savePassword,
  });

  final String? serverId;
  final RemoteDesktopProtocol protocol;
  final bool viewOnly;
  final bool shared;
  final bool savePassword;

  static const _unset = Object();

  _ProfileFormState copyWith({
    Object? serverId = _unset,
    RemoteDesktopProtocol? protocol,
    bool? viewOnly,
    bool? shared,
    bool? savePassword,
  }) => _ProfileFormState(
    serverId: identical(serverId, _unset) ? this.serverId : serverId as String?,
    protocol: protocol ?? this.protocol,
    viewOnly: viewOnly ?? this.viewOnly,
    shared: shared ?? this.shared,
    savePassword: savePassword ?? this.savePassword,
  );
}

final class _ProfileFormNotifier extends Notifier<_ProfileFormState> {
  _ProfileFormNotifier(this._key);

  final _ProfileFormKey _key;

  @override
  _ProfileFormState build() => _ProfileFormState(
    serverId: _key.serverId,
    protocol: _key.protocol,
    viewOnly: _key.viewOnly,
    shared: _key.shared,
    savePassword: _key.savePassword,
  );

  void setServerId(String? value) => state = state.copyWith(serverId: value);
  void setProtocol(RemoteDesktopProtocol value) =>
      state = state.copyWith(protocol: value);
  void setViewOnly(bool value) => state = state.copyWith(viewOnly: value);
  void setShared(bool value) => state = state.copyWith(shared: value);
  void setSavePassword(bool value) =>
      state = state.copyWith(savePassword: value);
}

final _profileFormProvider = NotifierProvider.autoDispose
    .family<_ProfileFormNotifier, _ProfileFormState, _ProfileFormKey>(
      _ProfileFormNotifier.new,
    );

class _RemoteDesktopProfileEditPageState
    extends ConsumerState<RemoteDesktopProfileEditPage> {
  late final TextEditingController _name;
  late final TextEditingController _host;
  late final TextEditingController _port;
  late final TextEditingController _username;
  late final TextEditingController _domain;
  late final TextEditingController _password;
  late final _ProfileFormKey _formKey;

  /// Opened with a saved password, shown only after [AppAuth.confirm].
  late final bool _storedPassword;

  /// The id this form will be saved under, made once.
  ///
  /// Not per save: connecting from here opens a session keyed by the profile's
  /// id, so an id that changed on save would leave the session pointing at a
  /// record that no longer exists — and a second Test would open a second
  /// session for one profile.
  late final String _id = widget.args.profile?.id ?? ShortId.generate();

  @override
  void initState() {
    super.initState();
    final existing = widget.args.profile;
    final initialServerId = existing?.serverId ?? widget.args.serverId;
    final protocol = existing?.protocol ?? RemoteDesktopProtocol.rdp;
    _formKey = (
      id: Object(),
      serverId: initialServerId,
      protocol: protocol,
      viewOnly: existing?.viewOnly ?? false,
      shared: existing?.shared ?? true,
      savePassword: existing?.password != null,
    );
    _name = TextEditingController(text: existing?.name ?? '');
    _host = TextEditingController(
      text: existing?.host ?? (initialServerId != null ? '127.0.0.1' : ''),
    );
    _port = TextEditingController(
      text: (existing?.port ?? protocol.defaultPort).toString(),
    );
    _username = TextEditingController(text: existing?.username ?? '');
    _domain = TextEditingController(text: existing?.domain ?? '');
    _password = TextEditingController(text: existing?.password ?? '');
    _storedPassword = existing?.password?.isNotEmpty ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _host.dispose();
    _port.dispose();
    _username.dispose();
    _domain.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CustomAppBar(
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const Icon(Icons.arrow_back),
          onPressed: _leave,
        ),
        title: Text(
          widget.args.profile == null
              ? l10n.remoteDesktopAdd
              : l10n.remoteDesktopEdit,
        ),
        actions: _buildActions(),
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: _buildForm(),
      ),
    );
  }
}

// --- Widgets ---

extension _Widgets on _RemoteDesktopProfileEditPageState {
  Widget _buildForm() {
    final form = ref.watch(_profileFormProvider(_formKey));
    final notifier = ref.read(_profileFormProvider(_formKey).notifier);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(13, 7, 13, 34),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Input(
                controller: _name,
                label: libL10n.name,
                icon: Icons.drive_file_rename_outline,
              ),
              GroupTitle(
                context.l10n.connection,
                right: form.protocol.name.toUpperCase(),
              ),
              _buildTunnelStrip(form.serverId, form.protocol),
              _buildRoutePicker(form.serverId, notifier),
              _buildProtocolPicker(form.protocol, notifier),
              Row(
                children: [
                  Expanded(
                    child: Input(
                      controller: _host,
                      label: libL10n.host,
                      icon: Icons.dns_outlined,
                      suggestion: false,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 124,
                    child: Input(
                      controller: _port,
                      label: libL10n.port,
                      type: TextInputType.number,
                    ),
                  ),
                ],
              ),
              GroupTitle(context.l10n.authShort),
              if (form.protocol == RemoteDesktopProtocol.rdp) ...[
                Input(
                  controller: _username,
                  label: libL10n.user,
                  icon: Icons.person_outline,
                ),
                Input(
                  controller: _domain,
                  label: l10n.remoteDesktopDomain,
                  icon: Icons.domain_outlined,
                ),
              ],
              Input(
                controller: _password,
                label: l10n.remoteDesktopPassword,
                hint: form.protocol == RemoteDesktopProtocol.vnc
                    ? l10n.remoteDesktopVncPasswordHint
                    : null,
                icon: Icons.password,
                obscureText: true,
                onReveal: _storedPassword ? AppAuth.confirm : null,
                suggestion: false,
              ),
              _buildSwitch(
                title: l10n.remoteDesktopSavePassword,
                subtitle: l10n.remoteDesktopSavePasswordTip,
                icon: Icons.save_outlined,
                value: form.savePassword,
                onChanged: notifier.setSavePassword,
              ),
              GroupTitle(context.l10n.behaviour),
              _buildSwitch(
                title: l10n.remoteDesktopViewOnly,
                icon: Icons.visibility_outlined,
                value: form.viewOnly,
                onChanged: notifier.setViewOnly,
              ),
              if (form.protocol == RemoteDesktopProtocol.vnc)
                _buildSwitch(
                  title: l10n.remoteDesktopShareSession,
                  icon: Icons.people_outline,
                  value: form.shared,
                  onChanged: notifier.setShared,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTunnelStrip(String? serverId, RemoteDesktopProtocol protocol) {
    final spi = serverId == null
        ? null
        : ref.watch(serversProvider.select((s) => s.servers[serverId]));
    final effectiveTransport = serverId == null
        ? null
        : ref.watchPresentEffectiveTransport(serverId);
    final serverName = spi?.name ?? serverId;
    final routeTitle = serverId == null
        ? l10n.remoteDesktopDirect
        : switch (effectiveTransport) {
            ServerTransport.monitorHttp => 'Monitor · $serverName',
            ServerTransport.local => 'Local · $serverName',
            ServerTransport.ssh || null => 'SSH · $serverName',
          };
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge([_host, _port]),
      builder: (_, _) {
        final host = _host.text.trim().isEmpty
            ? (serverId != null ? '127.0.0.1' : '—')
            : _host.text.trim();
        final port = _port.text.trim().isEmpty
            ? '${protocol.defaultPort}'
            : _port.text.trim();
        return CardX(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            child: Row(
              key: const ValueKey('rd:edit:tunnel'),
              children: [
                Icon(
                  serverId == null ? Icons.lan_outlined : Icons.shield_outlined,
                  size: 16,
                  color: scheme.primary,
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    routeTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(
                    Icons.arrow_forward,
                    size: 14,
                    color: scheme.primary,
                  ),
                ),
                Expanded(
                  child: Text(
                    '$host:$port',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildRoutePicker(String? serverId, _ProfileFormNotifier notifier) {
    final servers = ref.watch(serversProvider);
    final available = [
      for (final id in servers.serverOrder) ?servers.servers[id],
    ];
    if (available.isEmpty && serverId == null) return const SizedBox.shrink();
    final viaServer = serverId != null;
    final selectedId = available.any((s) => s.id == serverId)
        ? serverId
        : null;
    return CardX(
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedTabs<bool>(
              key: const ValueKey('rd:edit:route-mode'),
              expand: true,
              segments: [
                SegmentedTab(value: false, label: l10n.remoteDesktopDirect),
                SegmentedTab(value: true, label: l10n.remoteDesktopViaServer),
              ],
              selected: viaServer,
              onSelected: (useTunnel) {
                if (useTunnel) {
                  final nextId = selectedId ?? available.firstOrNull?.id;
                  if (nextId == null) return;
                  notifier.setServerId(nextId);
                  if (_host.text.trim().isEmpty) _host.text = '127.0.0.1';
                } else {
                  notifier.setServerId(null);
                  if (_host.text.trim() == '127.0.0.1') _host.clear();
                }
              },
            ),
            if (viaServer && available.isNotEmpty) ...[
              const SizedBox(height: 9),
              DropdownButtonFormField<String>(
                key: ValueKey(('rd:edit:server-select', selectedId)),
                isExpanded: true,
                initialValue: selectedId,
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.dns_outlined, size: 18),
                  labelText: libL10n.server,
                  border: const OutlineInputBorder(),
                ),
                items: [
                  for (final s in available)
                    DropdownMenuItem(
                      value: s.id,
                      child: Text(
                        '${s.name} (${SpiRouteQuery.displayAddrOf(s)})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) notifier.setServerId(value);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSwitch({
    required String title,
    required IconData icon,
    required bool value,
    required ValueChanged<bool> onChanged,
    String? subtitle,
  }) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle, style: UIs.text12Grey),
    trailing: SwitchX(value: value, onChanged: onChanged),
    onTap: () => onChanged(!value),
  ).cardx;

  Widget _buildProtocolPicker(
    RemoteDesktopProtocol protocol,
    _ProfileFormNotifier notifier,
  ) {
    return CardX(
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.desktop_windows_outlined),
                const SizedBox(width: 13),
                Text(l10n.remoteDesktopProtocol),
              ],
            ),
            const SizedBox(height: 8),
            SegmentedTabs<RemoteDesktopProtocol>(
              expand: true,
              segments: const [
                SegmentedTab(value: RemoteDesktopProtocol.rdp, label: 'RDP'),
                SegmentedTab(value: RemoteDesktopProtocol.vnc, label: 'VNC'),
              ],
              selected: protocol,
              onSelected: (next) {
                final oldDefault = protocol.defaultPort.toString();
                notifier.setProtocol(next);
                if (_port.text.isEmpty || _port.text == oldDefault) {
                  _port.text = next.defaultPort.toString();
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

// --- Actions ---

extension _Actions on _RemoteDesktopProfileEditPageState {
  List<Widget> _buildActions() {
    final existing = widget.args.profile;
    return [
      TextButton(
        onPressed: _connect,
        style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
        child: Text(libL10n.test),
      ),
      if (existing != null)
        IconButton(
          onPressed: () => _delete(existing),
          tooltip: libL10n.delete,
          icon: const Icon(Icons.delete),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7),
        child: FilledButton(
          onPressed: _save,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 17),
            visualDensity: VisualDensity.compact,
          ),
          child: Text(libL10n.save),
        ),
      ),
    ];
  }

  void _save() {
    final profile = _draft();
    if (profile == null) return;
    final existing = widget.args.profile;
    final notifier = ref.read(allRemoteDesktopProfilesProvider.notifier);
    try {
      if (existing == null) {
        notifier.add(profile);
      } else {
        notifier.update(existing, profile);
      }
      if (existing?.serverId case final oldSid?) {
        ref.invalidate(remoteDesktopProfilesProvider(oldSid));
      }
      if (profile.serverId case final newSid?) {
        ref.invalidate(remoteDesktopProfilesProvider(newSid));
      }
    } on DuplicateNameException {
      // The name is unique in the schema rather than in whichever dialog last
      // remembered to check, so this is where a collision is found. The page
      // stays open on the name that has to change.
      Toast.show(l10n.remoteDesktopUniqueName);
      return;
    } catch (error, stackTrace) {
      context.showErrSheet(error, stackTrace);
      return;
    }
    _leave();
  }

  Future<void> _delete(RemoteDesktopProfile profile) async {
    final confirmed = await context.showSheet<bool>(
      title: libL10n.attention,
      child: Text(l10n.remoteDesktopDeleteProfile(profile.name)),
      actions: Btnx.cancelOk,
    );
    if (confirmed != true || !mounted) return;
    await ref
        .read(remoteDesktopSessionsProvider.notifier)
        .closeForProfile(profile.id);
    ref.read(allRemoteDesktopProfilesProvider.notifier).delete(profile);
    if (profile.serverId case final sid?) {
      ref.invalidate(remoteDesktopProfilesProvider(sid));
    }
    if (!mounted) return;
    _leave();
  }

  /// Opens a session for what the fields say right now, saved or not.
  ///
  /// The draft rather than the stored record, so a host can be corrected and
  /// tried without committing it first. It carries [_id], so saving afterwards updates the
  /// record the session was opened from.
  Future<void> _connect() async {
    // The typed password is validated even when it is not being saved: it is
    // what this connection authenticates with, and a VNC one that is too long
    // or not ASCII would otherwise be sent and refused by the server rather
    // than caught on the field that has to change.
    final profile = _draft(connecting: true);
    if (profile == null || !mounted) return;

    // A session for this id may already be open — carrying the host and
    // password as they were when it started. This button is how corrected
    // fields are tried, so the old connection goes rather than being focused:
    // `open` on an existing id only selects it.
    final sessions = ref.read(remoteDesktopSessionsProvider.notifier);
    if (ref
        .read(remoteDesktopSessionsProvider)
        .sessions
        .containsKey(profile.id)) {
      await sessions.close(profile.id);
      if (!mounted) return;
    }

    try {
      await openRemoteDesktop(
        context,
        ref,
        profile,
        sessionPassword: _password.text,
        onOpening: () => widget.args.onTestSessionOpening?.call(profile.id),
        switchToTab: false,
      );
    } finally {
      widget.args.onTestSessionOpening?.call(null);
    }
  }
}

// --- Utils ---

extension _Utils on _RemoteDesktopProfileEditPageState {
  /// What the fields say, or null after saying why they say nothing usable.
  ///
  /// [connecting] is for Test: it validates the password the typed
  /// field holds rather than only a saved one, because that is the password the
  /// session about to open will present. Saving excludes it when the save
  /// switch is off, which is the whole point of that switch.
  RemoteDesktopProfile? _draft({bool connecting = false}) {
    final form = ref.read(_profileFormProvider(_formKey));
    final port = int.tryParse(_port.text.trim());
    final withPassword = form.savePassword || connecting;
    final error = validateRemoteDesktopProfileInput(
      name: _name.text,
      host: _host.text,
      port: port,
      protocol: form.protocol,
      username: _username.text,
      domain: _domain.text,
      password: withPassword ? _password.text : '',
    );
    if (error != null) {
      Toast.show(error);
      return null;
    }
    final servers = ref.read(serversProvider);
    if (form.serverId != null && !servers.servers.containsKey(form.serverId)) {
      Toast.show(libL10n.server);
      return null;
    }
    final existing = widget.args.profile;
    return RemoteDesktopProfile(
      id: _id,
      serverId: form.serverId,
      name: _name.text.trim(),
      protocol: form.protocol,
      host: _host.text.trim(),
      port: port!,
      username: form.protocol == RemoteDesktopProtocol.rdp
          ? _emptyToNull(_username.text)
          : null,
      domain: form.protocol == RemoteDesktopProtocol.rdp
          ? _emptyToNull(_domain.text)
          : null,
      password: form.savePassword ? _emptyToNull(_password.text) : null,
      viewOnly: form.viewOnly,
      shared: form.protocol == RemoteDesktopProtocol.vnc ? form.shared : true,
      trustedCertSha256: existing?.trustedCertSha256,
    ).clearTrustWhenEndpointChanged(existing);
  }

  /// Leaves the editor, back to the list.
  void _leave() => widget.args.onClose();
}

/// Opens [profile], switching to the remote desktop tab for list actions.
///
/// Shared by the list's rows and the editor's Test action: both have the same
/// question to answer — a profile with no stored password needs one before
/// there is anything to connect with — and answering it twice is how the two
/// would come to disagree.
Future<bool> openRemoteDesktop(
  BuildContext context,
  WidgetRef ref,
  RemoteDesktopProfile profile, {
  String? sessionPassword,
  VoidCallback? onOpening,
  bool switchToTab = true,
}) async {
  final sessions = ref.read(remoteDesktopSessionsProvider.notifier);
  final existing = ref.read(remoteDesktopSessionsProvider).byId(profile.id);
  if (existing != null) {
    if (existing.profile.sameEndpointAs(profile)) {
      sessions.select(profile.id);
      if (switchToTab) {
        ref.read(homeTabRequestProvider.notifier).go(AppTab.remoteDesktop);
      }
      return true;
    }
    final replace = await showRowsSheet<bool>(
      context,
      title: profile.name,
      rows: (sheetContext) => [
        SheetChoiceTile(
          key: const ValueKey('rd:connect:replace'),
          icon: Icons.refresh,
          title: l10n.remoteDesktopReconnect,
          subtitle: '${profile.host}:${profile.port}',
          selected: false,
          onTap: () => Navigator.of(sheetContext).pop(true),
        ),
        SheetChoiceTile(
          key: const ValueKey('rd:connect:resume'),
          icon: Icons.play_arrow,
          title: libL10n.running,
          subtitle: '${existing.profile.host}:${existing.profile.port}',
          selected: false,
          onTap: () => Navigator.of(sheetContext).pop(false),
        ),
      ],
    );
    if (replace == null || !context.mounted) return false;
    if (!replace) {
      sessions.select(profile.id);
      if (switchToTab) {
        ref.read(homeTabRequestProvider.notifier).go(AppTab.remoteDesktop);
      }
      return true;
    }
    await sessions.close(profile.id);
    if (!context.mounted) return false;
  }
  var password = sessionPassword?.isNotEmpty == true
      ? sessionPassword
      : profile.password;
  if (password == null) {
    password = await _askPassword(context, profile);
    if (password == null) return false;
  }
  onOpening?.call();
  sessions.open(profile, sessionPassword: password);
  if (switchToTab) {
    ref.read(homeTabRequestProvider.notifier).go(AppTab.remoteDesktop);
  }
  return true;
}

/// The password a profile without a stored one cannot connect without.
///
/// A profile is not edited through a text field for this: the answer is used
/// once and kept only if the form's save switch says so.
Future<String?> _askPassword(
  BuildContext context,
  RemoteDesktopProfile profile,
) {
  final controller = TextEditingController();
  return context.showSheet<String>(
    title: '${profile.protocol.name.toUpperCase()} ${libL10n.pwd}',
    childBuilder: (dialogContext) => DisposeWith(
      notifiers: [controller],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (profile.username case final username?) ...[
            Text(username, style: UIs.text13Grey),
            const SizedBox(height: 8),
          ],
          Input(
            controller: controller,
            hint: libL10n.pwd,
            obscureText: true,
            autoFocus: true,
            onSubmitted: (value) =>
                _answerPassword(dialogContext, profile, value),
          ),
        ],
      ),
    ),
    actionsBuilder: (dialogContext) => [
      Btn.cancel(),
      TextButton(
        onPressed: () =>
            _answerPassword(dialogContext, profile, controller.text),
        child: Text(
          profile.protocol == RemoteDesktopProtocol.vnc
              ? l10n.connect
              : libL10n.ok,
        ),
      ),
    ],
  );
}

/// Answers the password dialog, or refuses the answer and leaves it open.
///
/// The dialog itself is closed here — the button that was pressed carries an
/// `onTap` of its own, so it is this that has to hand the value over.
void _answerPassword(
  BuildContext dialogContext,
  RemoteDesktopProfile profile,
  String password,
) {
  // The form's own rule, from Rust: any length, ASCII only (#1637).
  if (profile.protocol == RemoteDesktopProtocol.vnc &&
      ffi.desktopValidateVncPassword(password: password) != null) {
    Toast.show(l10n.remoteDesktopVncPasswordAscii);
    return;
  }
  dialogContext.popSheet(password);
}

String? _emptyToNull(String value) {
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// What the form refuses to save, in the words the toast shows. The rules are
/// `sbm_parser::desktop`'s — the ones the monitor agent applies to the web
/// panel's routes — so this only says what was typed and phrases the answer.
String? validateRemoteDesktopProfileInput({
  required String name,
  required String host,
  required int? port,
  required RemoteDesktopProtocol protocol,
  required String username,
  required String password,
  String domain = '',
}) {
  final rdp = protocol == RemoteDesktopProtocol.rdp;
  final refused = ffi.desktopValidateProfile(
    input: ffi.ProfileInput(
      // What the profile will carry: the rules refuse untrimmed values.
      name: name.trim(),
      protocol: protocol.name,
      host: host.trim(),
      port: port,
      // A VNC profile keeps neither.
      username: rdp ? username.trim() : null,
      domain: rdp ? domain.trim() : null,
    ),
  );
  if (refused != null) {
    return switch (refused) {
      ffi.ProfileError.nameRequired => l10n.remoteDesktopNameRequired,
      ffi.ProfileError.invalidName => l10n.remoteDesktopNameInvalid,
      ffi.ProfileError.invalidProtocol => l10n.remoteDesktopProtocolInvalid,
      ffi.ProfileError.hostRequired => l10n.remoteDesktopHostRequired,
      ffi.ProfileError.invalidHost => l10n.remoteDesktopHostInvalid,
      ffi.ProfileError.invalidPort => l10n.remoteDesktopPortRequired,
      ffi.ProfileError.usernameRequired => l10n.remoteDesktopUsernameRequired,
      ffi.ProfileError.invalidCredential => l10n.remoteDesktopCredentialInvalid,
    };
  }
  if (rdp) return null;
  return switch (ffi.desktopValidateVncPassword(password: password)) {
    null => null,
    ffi.VncPasswordError.notAscii => l10n.remoteDesktopVncPasswordAscii,
  };
}
