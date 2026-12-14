import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// What can go wrong with the Mac widget extension is silent: a Keychain group
/// in the wrong order moves the database's encryption key, and nothing fails
/// until someone adds a widget on a signed build.
void main() {
  const release = 'macos/Runner/Release.entitlements';
  const debugProfile = 'macos/Runner/DebugProfile.entitlements';
  const extension = 'macos/StatusWidget/StatusWidget.entitlements';
  const appPlist = 'macos/Runner/Info.plist';
  const macExtensionPlist = 'macos/StatusWidget/Info.plist';
  const iosExtensionPlist = 'ios/StatusWidget/Info.plist';
  const pbxproj = 'macos/Runner.xcodeproj/project.pbxproj';

  String read(String path) => File(path).readAsStringSync();

  List<String> arrayOf(String path, String key) {
    final match = RegExp(
      '<key>${RegExp.escape(key)}</key>\\s*<array>(.*?)</array>',
      dotAll: true,
    ).firstMatch(read(path));
    expect(match, isNotNull, reason: '$path has no $key array');
    return RegExp(r'<string>([^<]*)</string>')
        .allMatches(match!.group(1)!)
        .map((e) => e.group(1)!)
        .toList();
  }

  bool sandboxed(String path) => RegExp(
    r'<key>com\.apple\.security\.app-sandbox</key>\s*<true\s*/>',
  ).hasMatch(read(path));

  const own = r'$(AppIdentifierPrefix)com.lollipopkit.toolbox';
  const widgets = r'$(AppIdentifierPrefix)com.lollipopkit.toolbox.widgets';

  test('the app lists its own Keychain group first', () {
    // `flutter_secure_storage` names no group, so its database key lands in the
    // first entry: the application identifier an empty list defaulted to.
    for (final path in [release, debugProfile]) {
      expect(arrayOf(path, 'keychain-access-groups'), [own, widgets]);
    }
    expect(arrayOf(extension, 'keychain-access-groups'), [widgets]);
  });

  test('the extension is sandboxed and the app is not', () {
    expect(sandboxed(extension), true);
    expect(sandboxed(release), false);
    expect(sandboxed(debugProfile), false);
  });

  test('the app stays at macOS 13, only the extension needs 14', () {
    final targets = RegExp(
      r'MACOSX_DEPLOYMENT_TARGET = ([0-9.]+);',
    ).allMatches(read(pbxproj)).map((e) => e.group(1)!).toList();
    expect(targets.where((e) => e == '14.0').length, 3);
    expect(targets.where((e) => e == '13.0').length, targets.length - 3);
  });

  test('the Live Activity stays on iOS', () {
    expect(read(pbxproj), isNot(contains('TerminalLiveActivity')));
  });

  test('all StatusWidgetExtension configs enforce extension-safe APIs', () {
    final content = read(pbxproj);
    for (final configId in const [
      '5A7D00000000000000000020',
      '5A7D00000000000000000021',
      '5A7D00000000000000000022',
    ]) {
      final match = RegExp(
        '$configId /\\* [^/]+ \\*/ = \\{(.*?)\\n\\t\\t\\};',
        dotAll: true,
      ).firstMatch(content);
      expect(match, isNotNull, reason: 'missing build config $configId');
      expect(
        match!.group(1),
        contains('APPLICATION_EXTENSION_API_ONLY = YES;'),
        reason: 'config $configId must set APPLICATION_EXTENSION_API_ONLY = YES',
      );
    }
  });

  test('macOS app and widget extension expose both signing prefixes', () {
    for (final path in const [appPlist, macExtensionPlist]) {
      final plist = read(path);
      expect(
        RegExp(
          r'<key>AppIdentifierPrefix</key>\s*<string>\$\(AppIdentifierPrefix\)</string>',
        ).hasMatch(plist),
        isTrue,
        reason: '$path must expose AppIdentifierPrefix',
      );
      expect(
        RegExp(
          r'<key>TeamIdentifierPrefix</key>\s*<string>\$\(TeamIdentifierPrefix\)</string>',
        ).hasMatch(plist),
        isTrue,
        reason: '$path must expose TeamIdentifierPrefix',
      );
    }
  });

  test('widget extensions allow opted-in plaintext HTTP via ATS', () {
    for (final path in const [macExtensionPlist, iosExtensionPlist]) {
      final plist = read(path);
      final ats = RegExp(
        r'<key>NSAppTransportSecurity</key>\s*<dict>(.*?)</dict>',
        dotAll: true,
      ).firstMatch(plist);
      expect(ats, isNotNull, reason: '$path must declare NSAppTransportSecurity');
      expect(
        RegExp(
          r'<key>NSAllowsArbitraryLoads</key>\s*<true\s*/>',
        ).hasMatch(ats!.group(1)!),
        isTrue,
        reason: '$path must set NSAllowsArbitraryLoads = true for allowInsecure',
      );
    }
  });
}
