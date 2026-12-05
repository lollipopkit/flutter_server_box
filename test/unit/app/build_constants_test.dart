/// Values the build writes or another program reads, which nothing at run
/// time would notice being wrong.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/data/model/app/scripts/script_consts.dart';
import 'package:server_box/src/rust/frb_generated.dart';

void main() {
  test('the FRB loader stem is the cargo cdylib name', () {
    // flutter_rust_bridge_codegen 2.13 fills this from `cargo metadata`.
    // When that fails it writes UNKNOWN; Android then dlopens libUNKNOWN.so
    // and the app never starts.
    expect(RustLib.kDefaultExternalLibraryLoaderConfig.stem, 'sbm_ffi');
  });

  // Two apps must not write different scripts under one name; nothing else
  // reads the number, which is why a wrong value was never a failure anywhere
  // it would be noticed.
  test('the script version reaches the file name and nothing else', () {
    expect(ScriptConstants.scriptFile, 'srvboxm_v${ScriptConstants.version}.sh');
    expect(ScriptConstants.scriptFileWindows, 'srvboxm_v${ScriptConstants.version}.ps1');
  });
}
