import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:test/test.dart';

import '../../hook/deployment_target.dart';

BuildInput _buildInput({
  bool buildCodeAssets = true,
  OS targetOS = OS.iOS,
  Architecture targetArchitecture = Architecture.arm64,
  IOSCodeConfig? iOS,
  MacOSCodeConfig? macOS,
  AndroidCodeConfig? android,
}) {
  final builder = BuildInputBuilder()
    ..setupShared(
      packageName: 'server_box',
      packageRoot: Uri.directory('/tmp/server_box/'),
      outputFile: Uri.file('/tmp/server_box/output.json'),
      outputDirectoryShared: Uri.directory('/tmp/server_box/shared/'),
    )
    ..setupBuildInput()
    ..config.setupBuild(linkingEnabled: true);
  if (buildCodeAssets) {
    builder.addExtension(
      CodeAssetExtension(
        targetOS: targetOS,
        targetArchitecture: targetArchitecture,
        linkModePreference: LinkModePreference.dynamic,
        iOS: iOS,
        macOS: macOS,
        android: android,
      ),
    );
  }
  return builder.build();
}

void main() {
  group('formatAppleDeploymentVersion', () {
    test('formats major.minor and optional patch', () {
      expect(formatAppleDeploymentVersion(AppleVersion(15)), '15.0');
      expect(formatAppleDeploymentVersion(AppleVersion(13, minor: 5)), '13.5');
      expect(
        formatAppleDeploymentVersion(AppleVersion(16, minor: 4, patch: 1)),
        '16.4.1',
      );
      expect(formatAppleDeploymentVersion(AppleVersion(0)), isNull);
    });
  });

  group('deploymentTargetEnvironment', () {
    test('returns IPHONEOS_DEPLOYMENT_TARGET for iOS device and simulator', () {
      final deviceInput = _buildInput(
        targetOS: OS.iOS,
        iOS: IOSCodeConfig(
          targetSdk: IOSSdk.iPhoneOS,
          deploymentVersion: AppleVersion(15),
        ),
      );
      expect(
        deploymentTargetEnvironment(deviceInput),
        {'IPHONEOS_DEPLOYMENT_TARGET': '15.0'},
      );

      final simInput = _buildInput(
        targetOS: OS.iOS,
        iOS: IOSCodeConfig(
          targetSdk: IOSSdk.iPhoneSimulator,
          deploymentVersion: AppleVersion(16, minor: 4, patch: 1),
        ),
      );
      expect(
        deploymentTargetEnvironment(simInput),
        {'IPHONEOS_DEPLOYMENT_TARGET': '16.4.1'},
      );
    });

    test('returns MACOSX_DEPLOYMENT_TARGET for macOS', () {
      final input = _buildInput(
        targetOS: OS.macOS,
        macOS: MacOSCodeConfig(deploymentVersion: AppleVersion(13, minor: 5)),
      );
      expect(
        deploymentTargetEnvironment(input),
        {'MACOSX_DEPLOYMENT_TARGET': '13.5'},
      );
    });

    test('returns empty map for non-Apple targets', () {
      final androidInput = _buildInput(
        targetOS: OS.android,
        android: AndroidCodeConfig(targetNdkApi: 24),
      );
      expect(deploymentTargetEnvironment(androidInput), isEmpty);

      final linuxInput = _buildInput(targetOS: OS.linux);
      expect(deploymentTargetEnvironment(linuxInput), isEmpty);
    });

    test('returns empty map when code assets are disabled', () {
      final input = _buildInput(buildCodeAssets: false);
      expect(deploymentTargetEnvironment(input), isEmpty);
    });

    test('returns empty map when major version is zero', () {
      final input = _buildInput(
        targetOS: OS.iOS,
        iOS: IOSCodeConfig(
          targetSdk: IOSSdk.iPhoneOS,
          deploymentVersion: AppleVersion(0),
        ),
      );
      expect(deploymentTargetEnvironment(input), isEmpty);
    });
  });
}
