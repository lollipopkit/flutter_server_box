import 'dart:async';

import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/core/tailscale/errors.dart';
import 'package:server_box/core/tailscale/manager.dart';
import 'package:server_box/core/tailscale/peers.dart';
import 'package:server_box/data/model/server/tailscale_account.dart';
import 'package:server_box/data/provider/server/tailscale_account.dart';
import 'package:server_box/view/widget/search_pill.dart';

typedef PickedTailscalePeer = ({
  TailscalePeer peer,
  String address,
  TailscalePeerAddressKind kind,
});

/// Action returned by [showTailscalePeersSheet] when the caller should navigate
/// or launch a follow-up sheet after closing the peer browser.
sealed class TailscalePeerSheetAction {
  const TailscalePeerSheetAction();
}

final class AddTailscalePeerServerAction extends TailscalePeerSheetAction {
  const AddTailscalePeerServerAction({
    required this.peer,
    required this.address,
  });

  final TailscalePeer peer;
  final String address;
}

final class BatchImportTailscalePeersAction extends TailscalePeerSheetAction {
  const BatchImportTailscalePeersAction();
}

/// Prompts the user to pick one peer from [account]'s live tailnet status.
///
/// Mobile (`iOS`/`android`) peers are hidden by default and can be toggled on.
Future<PickedTailscalePeer?> pickTailscalePeer(
  BuildContext context, {
  required TailscaleAccount account,
  TailscaleTailnetStatus? initialStatus,
  bool allowUnsaved = false,
}) {
  return showResizableSheet<PickedTailscalePeer>(
    context,
    builder: (_) => _TailscalePeersSheet.pick(
      account: account,
      initialStatus: initialStatus,
      allowUnsaved: allowUnsaved,
    ),
  );
}

/// Shows all peers of [account]'s tailnet for browsing, copying addresses,
/// creating one server, or starting batch discovery.
Future<TailscalePeerSheetAction?> showTailscalePeersSheet(
  BuildContext context, {
  required TailscaleAccount account,
  TailscaleTailnetStatus? initialStatus,
  bool allowUnsaved = false,
}) {
  return showResizableSheet<TailscalePeerSheetAction>(
    context,
    builder: (_) => _TailscalePeersSheet.browse(
      account: account,
      initialStatus: initialStatus,
      allowUnsaved: allowUnsaved,
    ),
  );
}

/// Shared row rendering one [TailscalePeer] with online dot, name, monospace
/// address, OS label, and optional trailing action.
class TailscalePeerTile extends StatelessWidget {
  const TailscalePeerTile({
    super.key,
    required this.peer,
    required this.addressKind,
    this.onTap,
    this.trailing,
    this.dense = false,
  });

  final TailscalePeer peer;
  final TailscalePeerAddressKind addressKind;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final addr = peer.addressFor(addressKind) ?? '';
    final dotColor = peer.online ? scheme.primary : scheme.outline;
    final opacity = peer.online ? 1.0 : 0.55;

    return ListTile(
      dense: dense,
      minLeadingWidth: 20,
      leading: SizedBox(
        width: 20,
        height: 20,
        child: Center(
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: peer.online ? dotColor : null,
              border: peer.online
                  ? null
                  : Border.all(color: dotColor, width: 1.5),
            ),
          ),
        ),
      ),
      title: Opacity(
        opacity: opacity,
        child: Text(peer.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      subtitle: Opacity(
        opacity: opacity,
        child: Text.rich(
          TextSpan(
            children: [
              if (addr.isNotEmpty)
                TextSpan(
                  text: addr,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
                ),
              if (peer.os case final os?)
                TextSpan(
                  text: addr.isNotEmpty ? ' · $os' : os,
                  style: UIs.text12Grey,
                ),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      trailing: trailing,
      onTap: addr.isEmpty ? null : onTap,
    );
  }
}

class _TailscalePeersSheet extends ConsumerStatefulWidget {
  const _TailscalePeersSheet.pick({
    required this.account,
    this.initialStatus,
    this.allowUnsaved = false,
  }) : _picking = true;

  const _TailscalePeersSheet.browse({
    required this.account,
    this.initialStatus,
    this.allowUnsaved = false,
  }) : _picking = false;

  final TailscaleAccount account;
  final TailscaleTailnetStatus? initialStatus;
  final bool allowUnsaved;
  final bool _picking;

  @override
  ConsumerState<_TailscalePeersSheet> createState() =>
      _TailscalePeersSheetState();
}

class _TailscalePeersSheetState extends ConsumerState<_TailscalePeersSheet> {
  static const _kSearchThreshold = 6;

  final _searchCtrl = TextEditingController();

  late TailscaleAccount _account;
  bool _accountDeleted = false;
  TailscaleTailnetStatus? _status;
  bool _loading = false;
  String? _error;
  int _loadGen = 0;
  String _query = '';
  TailscalePeerAddressKind _addressKind = TailscalePeerAddressKind.ip;
  late bool _showMobile = !widget._picking;

  TailscaleAccount? _readSavedAccount() => ref
      .read(tailscaleAccountProvider)
      .accounts
      .firstWhereOrNull((a) => a.id == widget.account.id);

  @override
  void initState() {
    super.initState();
    final saved = _readSavedAccount();
    if (saved == null && !widget.allowUnsaved) {
      _account = widget.account;
      _accountDeleted = true;
      _status = null;
      _error = TailscaleErr.defaultMessage(TailscaleErrType.accountNotFound);
      return;
    }
    _account = saved ?? widget.account;
    final configMatchesInitial = saved != null
        ? saved.sameConnectionConfigAs(widget.account)
        : widget.allowUnsaved;
    _status = configMatchesInitial ? widget.initialStatus : null;
    if (_status == null) {
      unawaited(_load(notify: false));
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onAccountsChanged(TailscaleAccountState next) {
    final live = next.accounts.firstWhereOrNull(
      (a) => a.id == widget.account.id,
    );
    if (live == null) {
      if (widget.allowUnsaved) return;
      _loadGen++;
      setState(() {
        _accountDeleted = true;
        _status = null;
        _loading = false;
        _error = TailscaleErr.defaultMessage(TailscaleErrType.accountNotFound);
      });
      return;
    }
    if (_accountDeleted || !live.sameConnectionConfigAs(_account)) {
      final gen = ++_loadGen;
      setState(() {
        _accountDeleted = false;
        _account = live;
        _status = null;
        _loading = true;
        _error = null;
      });
      // Defer refresh to a microtask so any concurrent `onAccountUpdated` or
      // `reconcileAccounts` call on the same turn establishes its close barrier
      // before `fetchStatus` runs.
      unawaited(
        Future<void>.microtask(() {
          if (!mounted || gen != _loadGen || _accountDeleted) return;
          unawaited(_load());
        }),
      );
      return;
    }
    if (live != _account) {
      setState(() => _account = live);
    }
  }

  Future<void> _load({bool notify = true}) async {
    final live = _readSavedAccount();
    if (live == null && !widget.allowUnsaved) {
      _loadGen++;
      if (!mounted) return;
      setState(() {
        _accountDeleted = true;
        _status = null;
        _loading = false;
        _error = TailscaleErr.defaultMessage(TailscaleErrType.accountNotFound);
      });
      return;
    }
    final target = live ?? _account;
    final configChanged = !target.sameConnectionConfigAs(_account);
    if (live != null) {
      _account = live;
    }
    final gen = ++_loadGen;
    if (notify) {
      setState(() {
        if (configChanged) _status = null;
        _accountDeleted = false;
        _loading = true;
        _error = null;
      });
    } else {
      if (configChanged) _status = null;
      _accountDeleted = false;
      _loading = true;
      _error = null;
    }
    try {
      final status = await TailscaleManager.shared.fetchStatus(target);
      if (!mounted ||
          gen != _loadGen ||
          _accountDeleted ||
          !target.sameConnectionConfigAs(_account)) {
        return;
      }
      setState(() {
        _status = status;
        _loading = false;
      });
    } on TailscaleErr catch (e) {
      if (!mounted ||
          gen != _loadGen ||
          _accountDeleted ||
          !target.sameConnectionConfigAs(_account)) {
        return;
      }
      _handleLoadError(e.message);
    } catch (e) {
      if (!mounted ||
          gen != _loadGen ||
          _accountDeleted ||
          !target.sameConnectionConfigAs(_account)) {
        return;
      }
      _handleLoadError('$e');
    }
  }

  void _handleLoadError(String message) {
    if (_status != null) {
      setState(() => _loading = false);
      Toast.error(libL10n.fail, body: message);
      return;
    }
    setState(() {
      _loading = false;
      _error = message;
    });
  }

  void _resetSearch() {
    _searchCtrl.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<TailscaleAccountState>(
      tailscaleAccountProvider,
      (_, next) => _onAccountsChanged(next),
    );
    final status = _status;
    final effectiveKind = (status?.canToggleMagicDns ?? false)
        ? _addressKind
        : TailscalePeerAddressKind.ip;
    final peers = status?.peers ?? const <TailscalePeer>[];
    final mobileCount = peers.where((p) => p.isMobile).length;
    final nonMobileCount = peers.length - mobileCount;
    final basePeers = widget._picking && !_showMobile
        ? peers.where((p) => !p.isMobile)
        : peers;
    final shown = _query.isEmpty
        ? basePeers.toList()
        : basePeers.where((p) => p.matchesQuery(_query)).toList();

    final subtitleParts = <String>[
      _account.name,
      if (status != null)
        l10n.tailscalePeersOnline(status.onlineCount, peers.length),
    ];

    final showControls =
        status != null &&
        (status.canToggleMagicDns ||
            (widget._picking && mobileCount > 0) ||
            (!widget._picking && nonMobileCount > 0));

    return SheetScaffold(
      title: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.tailscalePeers,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  subtitleParts.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UIs.text12Grey,
                ),
              ],
            ),
          ),
          Btn.icon(
            icon: const Icon(Icons.refresh, size: 19),
            text: libL10n.refresh,
            onTap: (_loading || _accountDeleted) ? null : () => unawaited(_load()),
          ),
        ],
      ),
      contentPadding: EdgeInsets.zero,
      headerPadding: EdgeInsets.zero,
      header: status == null || peers.isEmpty
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (peers.length > _kSearchThreshold || _query.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                    child: SearchPill(
                      controller: _searchCtrl,
                      hint: l10n.discoveryFilter,
                      onChanged: (v) =>
                          setState(() => _query = v.trim().toLowerCase()),
                    ),
                  ),
                if (showControls)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (status.canToggleMagicDns)
                          SegmentedTabs<TailscalePeerAddressKind>(
                            trackColor: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHigh,
                            selected: effectiveKind,
                            segments: [
                              SegmentedTab(
                                value: TailscalePeerAddressKind.ip,
                                label: status.hasIpv4 ? 'IPv4' : 'IP',
                              ),
                              const SegmentedTab(
                                value: TailscalePeerAddressKind.magicDns,
                                label: 'MagicDNS',
                              ),
                            ],
                            onSelected: (v) => setState(() => _addressKind = v),
                          ),
                        if (widget._picking && mobileCount > 0)
                          FilterChip(
                            label: Text(
                              l10n.tailscaleShowMobileDevices(mobileCount),
                            ),
                            selected: _showMobile,
                            onSelected: (v) => setState(() => _showMobile = v),
                            visualDensity: VisualDensity.compact,
                          ),
                        if (!widget._picking && nonMobileCount > 0)
                          Btn.row(
                            onTap: () {
                              const TailscalePeerSheetAction action =
                                  BatchImportTailscalePeersAction();
                              context.popSheet(action);
                            },
                            icon: const Icon(Icons.playlist_add, size: 18),
                            mainAxisSize: MainAxisSize.min,
                            text: l10n.tailscaleBatchImport,
                          ),
                      ],
                    ),
                  ),
                Divider(
                  height: Hairline.thickness,
                  thickness: Hairline.thickness,
                  color: Hairline.color(context),
                ),
              ],
            ),
      child: Column(
        children: [
          if (_loading && status != null)
            const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: _buildBody(
              context,
              status: status,
              shown: shown,
              mobileCount: mobileCount,
              effectiveKind: effectiveKind,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required TailscaleTailnetStatus? status,
    required List<TailscalePeer> shown,
    required int mobileCount,
    required TailscalePeerAddressKind effectiveKind,
  }) {
    final scheme = Theme.of(context).colorScheme;
    if (_loading && status == null) {
      return const Center(child: SizedLoading.medium);
    }
    if (_error != null && status == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 32, color: scheme.error),
              UIs.height7,
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.error),
              ),
              if (!_accountDeleted) ...[
                UIs.height13,
                Btn.row(
                  onTap: () => unawaited(_load()),
                  icon: Icon(Icons.refresh, size: 17, color: scheme.primary),
                  gap: 6,
                  mainAxisSize: MainAxisSize.min,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  text: libL10n.retry,
                  textStyle: TextStyle(
                    color: scheme.primary,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }
    if (status == null || shown.isEmpty) {
      final noPeers = status == null || status.peers.isEmpty;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                noPeers ? l10n.tailscaleNoPeers : libL10n.empty,
                style: UIs.textGrey,
                textAlign: TextAlign.center,
              ),
              if (widget._picking &&
                  !_showMobile &&
                  mobileCount > 0 &&
                  _query.isEmpty) ...[
                UIs.height7,
                Btn.text(
                  text: l10n.tailscaleShowMobileDevices(mobileCount),
                  onTap: () => setState(() => _showMobile = true),
                ),
              ] else if (_query.isNotEmpty) ...[
                UIs.height7,
                Btn.text(text: libL10n.reset, onTap: _resetSearch),
              ],
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: shown.length,
      separatorBuilder: (_, _) => Divider(
        height: Hairline.thickness,
        thickness: Hairline.thickness,
        indent: 16,
        endIndent: 16,
        color: Hairline.color(context),
      ),
      itemBuilder: (context, index) {
        final peer = shown[index];
        final addr = peer.addressFor(effectiveKind) ?? '';
        if (widget._picking) {
          return TailscalePeerTile(
            peer: peer,
            addressKind: effectiveKind,
            trailing: const Icon(Icons.chevron_right, size: 18),
            onTap: () {
              final PickedTailscalePeer picked = (
                peer: peer,
                address: addr,
                kind: effectiveKind,
              );
              context.popSheet(picked);
            },
          );
        }
        return TailscalePeerTile(
          peer: peer,
          addressKind: effectiveKind,
          trailing: peer.isMobile
              ? null
              : Btn.icon(
                  text: libL10n.add,
                  icon: const Icon(Icons.add, size: 20),
                  onTap: addr.isEmpty
                      ? null
                      : () {
                          final TailscalePeerSheetAction action =
                              AddTailscalePeerServerAction(
                                peer: peer,
                                address: addr,
                              );
                          context.popSheet(action);
                        },
                ),
          onTap: () {
            Pfs.copy(addr);
            Toast.show('$addr (${libL10n.copy})');
          },
        );
      },
    );
  }
}
