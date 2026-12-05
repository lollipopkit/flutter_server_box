part of 'view.dart';

// --- The web apps the server's monitor agent deployed ---

extension on _ServerDetailPageState {
  /// The agent's deployed web apps, each opened in a browser through the
  /// agent's proxy. Absent unless the agent has some: deploying is the
  /// panel's.
  Widget? _buildWebApps(ServerState srv) {
    final state = ref.watch(webAppsProvider(srv.spi.id));
    final apps = state.apps;
    if (apps == null || apps.isEmpty) return null;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final scheme = Theme.of(context).colorScheme;
    return _buildReadoutCard(
      cardKey: 'webApps',
      icon: ServerDetailCards.webApps.icon,
      title: l10n.webApps,
      mark: Feature.monitor.mark(),
      verdict: state.error == null ? null : (text: libL10n.fail, tone: ReadoutVerdict.bad),
      // Not `rows`, which a card cuts at [kReadoutCardRows]: each is the way
      // to its app, and none may be hidden.
      extra: [
        for (final app in apps)
          if (webAppStatus(app) case (final status, final tone))
            ServerDetailReadoutRow(
              k: app.titleIn(locale),
              v: status,
              sub: app.failing.isEmpty ? null : app.failing.join(', '),
              dot: tone.color(scheme),
              style: _layoutStyle,
              onTap: app.proxy ? () => openWebApp(ref, srv.spi.id, app.id) : null,
            ),
      ],
      initiallyExpanded: true,
    );
  }
}
