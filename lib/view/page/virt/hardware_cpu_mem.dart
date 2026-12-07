import 'package:fl_lib/fl_lib.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/virt/virt.dart';
import 'package:server_box/data/model/virt/virt_hardware.dart';
import 'package:server_box/data/provider/virt/virt.dart';
import 'package:server_box/view/page/virt/edit_pane.dart';
import 'package:server_box/view/page/virt/hardware_base.dart';

class _CpuDraft {
  const _CpuDraft(this.sockets, this.cores, this.online);

  final int sockets;
  final int cores;

  /// Null for all of them.
  final int? online;
}

class _MemDraft {
  const _MemDraft(this.mib, this.minMib, this.swapMib);

  final int mib;
  final int? minMib;
  final int? swapMib;
}

const _unset = Object();

final class _CpuMemDraftState {
  const _CpuMemDraftState({this.cpu, this.mem});

  final _CpuDraft? cpu;
  final _MemDraft? mem;

  _CpuMemDraftState copyWith({
    Object? cpu = _unset,
    Object? mem = _unset,
  }) => _CpuMemDraftState(
    cpu: identical(cpu, _unset) ? this.cpu : cpu as _CpuDraft?,
    mem: identical(mem, _unset) ? this.mem : mem as _MemDraft?,
  );
}

final _cpuMemDraftProvider = NotifierProvider.autoDispose
    .family<_CpuMemDraftNotifier, _CpuMemDraftState, Object>(
      _CpuMemDraftNotifier.new,
    );

final class _CpuMemDraftNotifier extends Notifier<_CpuMemDraftState> {
  _CpuMemDraftNotifier(this.key);

  final Object key;

  @override
  _CpuMemDraftState build() => const _CpuMemDraftState();

  void setCpu(_CpuDraft? value) => state = state.copyWith(cpu: value);
  void setMem(_MemDraft? value) => state = state.copyWith(mem: value);
}

/// CPU and Memory groups for [VirtHardwareView].
mixin VirtHardwareCpuMemMixin<W extends ConsumerStatefulWidget>
    on ConsumerState<W>, VirtPaneRows<W>, VirtEditPane<W>, VirtHardwareBaseMixin<W> {
  final _cpuMemKey = Object();

  _CpuMemDraftNotifier get _cpuMemNotifier =>
      ref.read(_cpuMemDraftProvider(_cpuMemKey).notifier);

  // --- CPU ---

  VirtPaneGroup cpuGroup(VirtHardware hw, bool busy) {
    final cpuDraft = ref.watch(
      _cpuMemDraftProvider(_cpuMemKey).select((s) => s.cpu),
    );
    final saved = _CpuDraft(hw.cpu.sockets, hw.cpu.cores, hw.cpu.online);
    final d = cpuDraft ?? saved;
    final threads = hw.cpu.threads;
    final total = d.sockets * d.cores * threads;
    final maxCpus = hw.limits.hostCpus ?? 4096;
    void edit(_CpuDraft next) {
      hwDrafted.putIfAbsent('cpu', () => hw);
      _cpuMemNotifier.setCpu(next);
    }
    final changed =
        cpuDraft != null &&
        (d.sockets != saved.sockets ||
            d.cores != saved.cores ||
            d.online != saved.online);
    final waits = hwWaits(hw, const ['cpu', 'cores', 'sockets', 'vcpus']);
    final allocated = hwAllocated((g) => g.vcpu);
    return VirtPaneGroup(
      key: 'cpu',
      title: editIsLxc ? 'CPU' : l10n.virtHwProcessor,
      right: waits
          ? l10n.virtHwLater
          : l10n.virtHwHostCpus(hw.limits.hostCpus ?? 0, allocated),
      warn: waits,
      indexNote: editIsLxc ? '${hw.cpu.cores}' : '${hw.cpu.total} vCPU',
      rows: [
        if (editIsLxc)
          paneStep(
            Icons.developer_board,
            l10n.virtHwCores,
            '${d.cores}',
            key: 'cores',
            onDec: d.cores <= 1
                ? null
                : () => edit(_CpuDraft(1, d.cores - 1, null)),
            onInc: d.cores >= maxCpus
                ? null
                : () => edit(_CpuDraft(1, d.cores + 1, null)),
          )
        else ...[
          paneStep(
            Icons.developer_board,
            'vCPU',
            '$total',
            key: 'cores',
            onDec: d.cores <= 1
                ? null
                : () => edit(
                    _CpuDraft(
                      d.sockets,
                      d.cores - 1,
                      _clampOnline(d.online, d.sockets * (d.cores - 1) * threads),
                    ),
                  ),
            onInc: total + d.sockets * threads > maxCpus
                ? null
                : () => edit(_CpuDraft(d.sockets, d.cores + 1, d.online)),
          ),
          paneStep(
            Icons.view_module_outlined,
            l10n.virtHwSockets,
            '${d.sockets}',
            key: 'sockets',
            onDec: d.sockets <= 1
                ? null
                : () => edit(
                    _CpuDraft(
                      d.sockets - 1,
                      d.cores,
                      _clampOnline(d.online, (d.sockets - 1) * d.cores * threads),
                    ),
                  ),
            onInc: total + d.cores * threads > maxCpus
                ? null
                : () => edit(_CpuDraft(d.sockets + 1, d.cores, d.online)),
          ),
          paneStep(
            Icons.bolt_outlined,
            l10n.virtHwOnline,
            d.online == null ? '$total' : '${d.online} / $total',
            key: 'online',
            onDec: (d.online ?? total) <= 1
                ? null
                : () => edit(
                    _CpuDraft(d.sockets, d.cores, (d.online ?? total) - 1),
                  ),
            onInc: d.online == null
                ? null
                : () => edit(
                    _CpuDraft(
                      d.sockets,
                      d.cores,
                      d.online! + 1 >= total ? null : d.online! + 1,
                    ),
                  ),
          ),
          if (hw.cpuTypes.isNotEmpty || hw.cpu.type != null)
            paneField(
              Icons.memory_outlined,
              l10n.virtHwModel,
              hw.cpu.type ?? l10n.virtHwCpuTypeDefault,
              key: const ValueKey('hw:cputype'),
              onTap: busy || hw.cpuTypes.isEmpty
                  ? null
                  : () => _pickCpuType(hw),
              trailing: hw.cpuTypes.isEmpty
                  ? null
                  : const Icon(Icons.chevron_right, size: 17),
            ),
          paneField(
            Icons.grid_view,
            l10n.virtHwTopology,
            l10n.virtHwTopologyValue(d.sockets, d.cores, threads),
          ),
        ],
        ...buildPendingRows(
          hw,
          busy,
          (p) => placeOfPending(hw, p.key) == VirtPendingPlace.cpu,
        ),
        if (changed)
          paneActions([
            VirtPaneAction(
              libL10n.cancel,
              icon: Icons.close,
              onTap: () {
                hwDrafted.remove('cpu');
                _cpuMemNotifier.setCpu(null);
              },
            ),
            VirtPaneAction(
              libL10n.save,
              key: 'hw:cpu:save',
              primary: true,
              onTap: busy
                  ? null
                  : () => hwSaveDraft(
                      'cpu',
                      hw,
                      (h) => (h.cpu.sockets, h.cpu.cores, h.cpu.online),
                      VirtHwSetCpu(
                        sockets: d.sockets,
                        cores: d.cores,
                        online: d.online,
                      ),
                      () => _cpuMemNotifier.setCpu(null),
                    ),
            ),
          ]),
      ],
    );
  }

  static int? _clampOnline(int? online, int total) =>
      online == null || online >= total ? null : online;

  Future<void> _pickCpuType(VirtHardware hw) async {
    final picked = await showVirtCpuTypeSheet(context, hw);
    if (picked == null || picked == hw.cpu.type || !mounted) return;
    await applyHwChange(
      hw,
      VirtHwSetCpu(
        sockets: hw.cpu.sockets,
        cores: hw.cpu.cores,
        online: hw.cpu.online,
        type: picked,
      ),
    );
  }

  // --- Memory ---

  static String _mib(int mib) {
    if (mib < 1024) return '$mib MiB';
    final gib = mib / 1024;
    return '${gib.toStringAsFixed(mib % 1024 == 0 ? 0 : 1)} GiB';
  }

  /// A step of memory: a quarter of a GiB up to one, whole GiB above.
  static int _memStep(int mib, {required bool up}) =>
      mib < 1024 || (!up && mib == 1024) ? 256 : 1024;

  VirtPaneGroup memGroup(VirtHardware hw, bool busy) {
    final memDraft = ref.watch(
      _cpuMemDraftProvider(_cpuMemKey).select((s) => s.mem),
    );
    final saved = _MemDraft(
      hw.memory.mib,
      hw.memory.minMib,
      hw.memory.swapMib,
    );
    final d = memDraft ?? saved;
    void edit(_MemDraft next) {
      hwDrafted.putIfAbsent('mem', () => hw);
      _cpuMemNotifier.setMem(next);
    }
    final changed =
        memDraft != null &&
        (d.mib != saved.mib ||
            d.minMib != saved.minMib ||
            d.swapMib != saved.swapMib);
    final hostMib = switch (hw.limits.hostMemoryBytes) {
      final b? => b >> 20,
      null => null,
    };
    final waits = hwWaits(hw, const ['memory', 'balloon', 'swap']);
    final allocated = hwAllocated((g) => g.memBytes) >> 20;
    final used = ref.watch(
      virtHostProvider(
        editServerId,
      ).select((s) => s.statsOf(editGuest.id)?.memUsedBytes),
    );
    final pve = editIsPve;
    final current = d.minMib ?? d.mib;
    return VirtPaneGroup(
      key: 'mem',
      title: libL10n.memory,
      right: waits
          ? l10n.virtHwLater
          : hostMib == null
          ? ''
          : l10n.virtHwHostMem(_mib(hostMib), _mib(allocated)),
      warn: waits,
      indexNote: [
        _mib(hw.memory.mib),
        if (hw.memory.balloon && hw.memory.minMib != 0) 'balloon',
      ].join(' · '),
      rows: [
        paneStep(
          Icons.memory,
          libL10n.memory,
          _mib(d.mib),
          key: 'memory',
          onDec: d.mib - _memStep(d.mib, up: false) < virtHwMinMemoryMib
              ? null
              : () {
                  final mib = d.mib - _memStep(d.mib, up: false);
                  final min = d.minMib;
                  edit(
                    _MemDraft(
                      mib,
                      min != null && min > mib ? mib : min,
                      d.swapMib,
                    ),
                  );
                },
          onInc:
              hostMib != null && d.mib + _memStep(d.mib, up: true) > hostMib
              ? null
              : () => edit(
                  _MemDraft(
                    d.mib + _memStep(d.mib, up: true),
                    d.minMib,
                    d.swapMib,
                  ),
                ),
        ),
        if (hw.memory.balloon && pve)
          paneToggle(
            Icons.compress,
            'virtio-balloon',
            d.minMib != 0,
            key: 'balloon',
            note: l10n.virtHwBalloonNote,
            onChanged: (on) => edit(
              _MemDraft(
                d.mib,
                // The floor it had, but never above the memory the draft
                // gives now: the host refuses a balloon over the memory.
                on
                    ? switch (hw.memory.minMib) {
                        null || 0 => null,
                        final min => min > d.mib ? d.mib : min,
                      }
                    : 0,
                d.swapMib,
              ),
            ),
          ),
        // libvirt's balloon is a target the host sets rather than a floor: a
        // stepper for it rather than a switch.
        if (hw.memory.balloon && !pve)
          paneStep(
            Icons.compress,
            l10n.virtHwBalloonLibvirt,
            _mib(current),
            key: 'balloon',
            onDec: current <= 256
                ? null
                : () => edit(_MemDraft(d.mib, current - 256, d.swapMib)),
            onInc: current >= d.mib
                ? null
                : () {
                    final next = current + 256;
                    edit(
                      _MemDraft(d.mib, next >= d.mib ? null : next, d.swapMib),
                    );
                  },
          ),
        if (editIsLxc && d.swapMib != null)
          paneStep(
            Icons.swap_horiz,
            l10n.virtHwSwap,
            _mib(d.swapMib!),
            key: 'swap',
            onDec: d.swapMib! <= 0
                ? null
                : () => edit(
                    _MemDraft(
                      d.mib,
                      d.minMib,
                      (d.swapMib! - 512).clamp(0, 1 << 30),
                    ),
                  ),
            onInc: () => edit(_MemDraft(d.mib, d.minMib, d.swapMib! + 512)),
          ),
        if (hw.running && used != null)
          paneField(Icons.data_usage, l10n.virtHwGuestUsed, used.bytes2Str),
        ...buildPendingRows(
          hw,
          busy,
          (p) => placeOfPending(hw, p.key) == VirtPendingPlace.memory,
        ),
        if (changed)
          paneActions([
            VirtPaneAction(
              libL10n.cancel,
              icon: Icons.close,
              onTap: () {
                hwDrafted.remove('mem');
                _cpuMemNotifier.setMem(null);
              },
            ),
            VirtPaneAction(
              libL10n.save,
              key: 'hw:memory:save',
              primary: true,
              onTap: busy
                  ? null
                  : () => hwSaveDraft(
                      'mem',
                      hw,
                      (h) => (
                        h.memory.mib,
                        h.memory.minMib,
                        h.memory.swapMib,
                        h.memory.balloon,
                      ),
                      VirtHwSetMemory(
                        mib: d.mib,
                        minMib: d.minMib,
                        swapMib: d.swapMib,
                      ),
                      () => _cpuMemNotifier.setMem(null),
                    ),
            ),
          ]),
      ],
    );
  }
}
