part of 'view.dart';

// --- The BMC card, and the power actions it offers ---

extension on _ServerDetailPageState {
  /// What the BMC says, which is worth showing precisely when the host is not
  /// saying anything.
  ///
  /// Absent unless a [BmcTarget] is linked to this server.
  Widget? _buildBmc(ServerState srv) {
    final target = ref.watch(
      bmcTargetsProvider.select((s) => s.forServer(srv.spi.id)),
    );
    if (target == null) return null;
    final bmc = ref.watch(bmcProvider(target.id));

    final rows = <Widget>[];
    final system = bmc.topology?.system;
    final sensors = bmc.sensors;
    final wattsVal = sensors.watts;
    final inletTemp = sensors.temperatures.firstWhereOrNull(
      (t) =>
          t.name.toLowerCase().contains('inlet') ||
          t.name.toLowerCase().contains('ambient'),
    );
    final summarySensorName = wattsVal != null && wattsVal.isFinite
        ? (inletTemp?.name ?? sensors.fans.firstOrNull?.name)
        : null;

    if (system != null) {
      for (final (label, value) in [
        ('BIOS', system.biosVersion),
        ('Serial', system.serial),
        ('Health', system.health),
      ]) {
        if (value == null || value.isEmpty) continue;
        rows.add(
          ServerDetailReadoutRow(k: label, v: value, style: _layoutStyle),
        );
      }
      final boot = system.boot;
      if (boot != null && boot.active) {
        rows.add(
          ServerDetailReadoutRow(
            k: l10n.bmcBoot,
            v: '${boot.target ?? libL10n.unknown} · ${bmcBootEnabledText(boot.enabled!)}',
            style: _layoutStyle,
          ),
        );
      }
    }

    for (final reading in [...sensors.temperatures, ...sensors.fans]) {
      if (reading.name == summarySensorName) continue;
      rows.add(
        ServerDetailReadoutRow(
          k: reading.name,
          v: formatBmcReading(reading),
          style: _layoutStyle,
        ),
      );
    }

    final needsCert =
        bmc.failure == RedfishFailure.certificateRejected ||
        bmc.failure == RedfishFailure.certNotReviewed;

    final verdict = switch (bmc) {
      BmcState(failure: final failure?) => (
        text: bmcFailureText(failure, bmc.failureDetail),
        tone: ReadoutVerdict.bad,
      ),
      BmcState(hasData: false, isBusy: true) => null,
      BmcState(powerState: PowerState.on_) => (
        text: l10n.bmcPowerOn,
        tone: ReadoutVerdict.ok,
      ),
      _ => (text: bmcPowerText(bmc.powerState), tone: ReadoutVerdict.warn),
    };

    final isCrisp = _layoutStyle == StatusLayoutStyle.crisp;
    final hPad = isCrisp ? 4.0 : 16.0;
    final subtitleParts = <String>[
      if (system?.model case final m? when m.isNotEmpty) m,
      'Redfish',
    ];

    final summaryHeader = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                target.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                subtitleParts.join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: UIs.text11Grey,
              ),
            ],
          ),
        ),
        if (wattsVal != null && wattsVal.isFinite)
          Padding(
            padding: EdgeInsets.fromLTRB(hPad, 2, hPad, 8),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: isCrisp ? 0 : 12,
                vertical: isCrisp ? 4 : 9,
              ),
              decoration: isCrisp
                  ? null
                  : BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Theme.of(
                          context,
                        ).colorScheme.outlineVariant.withValues(alpha: 0.2),
                        width: 0.8,
                      ),
                    ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(l10n.power, style: UIs.text12Grey),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      [
                        '${wattsVal.toStringAsFixed(0)} W',
                        if (inletTemp != null)
                          '${inletTemp.name} ${formatBmcReading(inletTemp)}'
                        else
                          for (final fan in sensors.fans.take(1))
                            '${fan.name} ${formatBmcReading(fan)}',
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        fontFeatures: kTabularFigures,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (needsCert)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 6),
            child: OutlinedButton.icon(
              onPressed: () =>
                  unawaited(trustBmcTargetCert(context, ref, target)),
              icon: const Icon(Icons.verified_user_outlined, size: 17),
              label: Text(l10n.bmcCert),
            ),
          ),
        if (bmc.hasData) ...[
          BmcPowerActions(
            target: target,
            busy: bmc.isPowering,
            padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 6),
          ),
          BmcManageActions(
            target: target,
            bmc: bmc,
            padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 4),
          ),
        ],
      ],
    );

    return _buildReadoutCard(
      cardKey: 'bmc',
      icon: Icons.developer_board,
      title: 'Linked BMC',
      meta: 'Out-of-band',
      mark: Feature.bmc.mark(),
      verdict: verdict,
      header: summaryHeader,
      rows: rows,
      footer: readoutFooter([
        if (bmc.sensorsTruncated) l10n.bmcSensorsTruncated,
        if (bmc.topology?.hasMultipleSystems == true) l10n.bmcMultipleSystems,
      ]),
      initiallyExpanded: true,
    );
  }
}
