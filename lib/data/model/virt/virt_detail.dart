import 'package:server_box/src/rust/api/virt_view.dart' as vv;

/// The consoles a guest offers — see `VirtConsole` for what opening one gives.
typedef VirtConsoleKind = vv.ConsoleKind;

/// A disk, CD drive or container volume.
typedef VirtDisk = vv.VirtDiskReport;

/// A network interface.
typedef VirtNic = vv.Nic;

/// A graphics device in the guest's configuration.
typedef VirtGraphics = vv.Graphics;

/// Where a running libvirt guest's display listens (`virsh domdisplay`).
typedef VirtDisplay = vv.Display;

/// Phase 1 guest detail: disks, NICs, display, and which consoles open.
typedef VirtGuestDetail = vv.VirtGuestDetailReport;

extension VirtDiskX on VirtDisk {
  /// Size in bytes, where the configuration says (PVE `size=`).
  int? get sizeBytes => size?.toInt();
}
