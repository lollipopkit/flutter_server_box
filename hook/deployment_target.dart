import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

/// The oldest Apple OS the app targets, for everything Cargo and `cc` compile.
///
/// Without `IPHONEOS_DEPLOYMENT_TARGET` / `MACOSX_DEPLOYMENT_TARGET`, `cc`
/// builds C/assembly crates (such as `aws-lc-sys`, `oslog`, `dart-sys`) for
/// the SDK's own version (e.g. iOS 27.2 on Xcode 27), while `rustc` links for
/// its default floor (iOS 10.0). Newer SDK objects emit stack-probe calls to
/// `___chkstk_darwin`, which `libSystem.B.tbd` hides below iOS 12.2, failing
/// the link with `Undefined symbols`. Both `cc` and `rustc` honour the same
/// environment variables, so passing the hook's deployment version aligns them
/// on the app's minimum target.
Map<String, String> deploymentTargetEnvironment(BuildInput input) {
  if (!input.config.buildCodeAssets) return const {};
  final code = input.config.code;
  return switch (code.targetOS) {
    OS.iOS => _targetEnv('IPHONEOS_DEPLOYMENT_TARGET', code.iOS.deploymentVersion),
    OS.macOS => _targetEnv('MACOSX_DEPLOYMENT_TARGET', code.macOS.deploymentVersion),
    _ => const {},
  };
}

/// Formats [version] as `major.minor` (or `major.minor.patch` when [patch] is
/// non-zero), returning `null` when [major] is not positive.
String? formatAppleDeploymentVersion(AppleVersion version) {
  if (version.major <= 0) return null;
  return version.patch > 0
      ? '${version.major}.${version.minor}.${version.patch}'
      : '${version.major}.${version.minor}';
}

Map<String, String> _targetEnv(String name, AppleVersion version) {
  final formatted = formatAppleDeploymentVersion(version);
  return formatted == null ? const {} : {name: formatted};
}
