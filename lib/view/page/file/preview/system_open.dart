import 'dart:io';

import 'package:fl_lib/fl_lib.dart';
import 'package:server_box/data/file/file_preview.dart';

/// Extensions that desktop OS launchers execute directly rather than preview.
/// For these, reveal the file in the OS file manager instead of executing it.
const _executableExts = {
  'exe',
  'bat',
  'cmd',
  'com',
  'msi',
  'ps1',
  'vbs',
  'vbe',
  'js',
  'jse',
  'wsf',
  'wsh',
  'scr',
  'lnk',
  'hta',
  'cpl',
  'msc',
  'pif',
  'sh',
  'command',
  'tool',
  'app',
  'workflow',
  'pkg',
  'dmg',
  'appimage',
  'desktop',
  'run',
};

/// Opens [nativePath] in the OS default viewer on desktop, or triggers the
/// system share/open-with sheet on mobile.
///
/// Executable/script extensions are revealed in the file manager rather than
/// executed directly. Desktop launchers run detached so viewing an external
/// app never blocks the Flutter isolate.
Future<bool> openFileWithSystemApp(String nativePath, {String? title}) async {
  final file = File(nativePath);
  if (!await file.exists()) {
    Toast.error(libL10n.fail);
    return false;
  }
  final absPath = file.absolute.path;
  try {
    if (isMobile) {
      await Pfs.sharePaths(paths: [absPath], title: title);
      return true;
    }

    final ext = fileExtensionOf(title ?? absPath);
    if (_executableExts.contains(ext)) {
      await Pfs.revealPath(absPath);
      return true;
    }

    switch (Pfs.type) {
      case Pfs.macos:
        await Process.start(
          'open',
          [absPath],
          mode: ProcessStartMode.detached,
        );
        return true;
      case Pfs.linux:
        await Process.start(
          'xdg-open',
          [absPath],
          mode: ProcessStartMode.detached,
        );
        return true;
      case Pfs.windows:
        // Use ShellExecute via FileProtocolHandler instead of `explorer` so
        // filenames containing commas cannot split into explorer flags.
        await Process.start(
          'rundll32.exe',
          ['url.dll,FileProtocolHandler', absPath],
          mode: ProcessStartMode.detached,
        );
        return true;
      default:
        await Pfs.sharePaths(paths: [absPath], title: title);
        return true;
    }
  } catch (e, s) {
    Loggers.app.warning('openFileWithSystemApp: $absPath', e, s);
    Toast.error(libL10n.fail, body: '$e');
    return false;
  }
}
