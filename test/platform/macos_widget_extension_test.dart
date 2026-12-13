import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Mac widgets are an extension the unsandboxed app embeds, and almost
/// everything that can go wrong with one is silent: a Keychain group listed in
/// the wrong order moves the database's encryption key, a profile for the wrong
/// target signs the extension with the app's, and an extension that is not
/// sandboxed is one the system declines to load. None of those is a build
/// error, and none shows until someone adds a widget on a signed build.
void main() {
  const release = 'macos/Runner/Release.entitlements';
  const debugProfile = 'macos/Runner/DebugProfile.entitlements';
  const extension = 'macos/StatusWidget/StatusWidget.entitlements';
  const pbxproj = 'macos/Runner.xcodeproj/project.pbxproj';
  const iosPbxproj = 'ios/Runner.xcodeproj/project.pbxproj';
  const dmgScript = 'scripts/release/release-macos-dmg.sh';
  const store = 'ios/Runner/WidgetStore.swift';

  String read(String path) {
    final file = File(path);
    expect(file.existsSync(), true, reason: '$path is gone');
    return file.readAsStringSync();
  }

  /// The strings of `<key>[key]</key><array>…</array>`.
  List<String> arrayOf(String path, String key) {
    final match = RegExp(
      '<key>${RegExp.escape(key)}</key>\\s*<array>(.*?)</array>',
      dotAll: true,
    ).firstMatch(read(path));
    expect(match, isNotNull, reason: '$path has no $key array');
    return RegExp(
      r'<string>([^<]*)</string>',
    ).allMatches(match!.group(1)!).map((e) => e.group(1)!).toList();
  }

  bool? sandboxOf(String path) {
    final match = RegExp(
      r'<key>com\.apple\.security\.app-sandbox</key>\s*<(true|false)\s*/>',
    ).firstMatch(read(path));
    return switch (match?.group(1)) {
      'true' => true,
      'false' => false,
      _ => null,
    };
  }

  const own = r'$(AppIdentifierPrefix)com.lollipopkit.toolbox';
  const widgets = r'$(AppIdentifierPrefix)com.lollipopkit.toolbox.widgets';
  const appGroup = r'$(TeamIdentifierPrefix)com.lollipopkit.toolbox';

  group('the app keeps its own Keychain group', () {
    // An item added without naming a group lands in the first entry, and
    // `flutter_secure_storage` names none: the database key is written there.
    // What an empty list defaulted to was the application identifier, which is
    // the same string; the widgets' group may only ever come after it.
    for (final path in [release, debugProfile]) {
      test('$path: its own first, the widgets\' second', () {
        expect(arrayOf(path, 'keychain-access-groups'), [own, widgets]);
      });

      test('$path: the App Group is the team-prefixed one', () {
        expect(arrayOf(path, 'com.apple.security.application-groups'), [appGroup]);
      });
    }
  });

  group('the extension', () {
    test('is sandboxed, while the app is not', () {
      // WidgetKit will not run one that is not; the app needs the opposite
      // (`macos_entitlements_test.dart`).
      expect(sandboxOf(extension), true);
      expect(sandboxOf(release), false);
      expect(sandboxOf(debugProfile), false);
    });

    test('reaches the network and nothing of the app\'s own', () {
      expect(read(extension), contains('com.apple.security.network.client'));
      // Only the shared group: the app's own holds the database key.
      expect(arrayOf(extension, 'keychain-access-groups'), [widgets]);
      expect(arrayOf(extension, 'com.apple.security.application-groups'), [
        appGroup,
      ]);
    });

    test('names the same groups the code asks for', () {
      // `WidgetStore` builds both names from `AppIdentifierPrefix`; the
      // entitlements spell them out. A rename on one side is a widget that
      // reads nothing.
      final code = read(store);
      expect(code, contains('com.lollipopkit.toolbox.widgets'));
      expect(code, contains(r'"\(prefix)com.lollipopkit.toolbox"'));
    });

    test('both bundles carry the team prefix the code reads', () {
      for (final plist in ['macos/Runner/Info.plist', 'macos/StatusWidget/Info.plist']) {
        expect(
          RegExp(
            r'<key>AppIdentifierPrefix</key>\s*<string>\$\(AppIdentifierPrefix\)</string>',
          ).hasMatch(read(plist)),
          true,
          reason: '$plist does not carry AppIdentifierPrefix',
        );
      }
    });
  });

  group('the project', () {
    test('builds the extension and embeds it in the app', () {
      final project = read(pbxproj);
      expect(project, contains('productType = "com.apple.product-type.app-extension"'));
      expect(project, contains('/* Embed Foundation Extensions */'));
      // 13 is PlugIns on macOS.
      expect(
        RegExp(
          r'dstSubfolderSpec = 13;[^}]*?name = "Embed Foundation Extensions"',
          dotAll: true,
        ).hasMatch(project),
        true,
      );
    });

    test('the app stays at macOS 13, only the extension needs 14', () {
      // `AppIntentConfiguration`, which picking a server needs, is macOS 14.
      // The app is not raised for it: `macos/CLAUDE.md`.
      final targets = RegExp(
        r'MACOSX_DEPLOYMENT_TARGET = ([0-9.]+);',
      ).allMatches(read(pbxproj)).map((e) => e.group(1)!).toList();
      // Project Debug/Release/Profile, Runner's three, the extension's three.
      expect(targets.where((e) => e == '14.0').length, 3);
      expect(targets.where((e) => e == '13.0').length, targets.length - 3);
    });

    test('the Live Activity stays on iOS', () {
      expect(read(pbxproj), isNot(contains('TerminalLiveActivity')));
      expect(read(iosPbxproj), contains('TerminalLiveActivity'));
    });

    test('the Lock Screen families are not offered on the Mac', () {
      final widget = read('ios/StatusWidget/StatusWidget.swift');
      final families = RegExp(
        r'private static var families[^{]*\{(.*?)\n    \}',
        dotAll: true,
      ).firstMatch(widget)!.group(1)!;
      final mac = families.split('#else').last;
      expect(mac, contains('.systemSmall'));
      expect(mac, isNot(contains('accessory')));
    });
  });

  group('the release', () {
    test('signs the extension with its own profile', () {
      final script = read(dmgScript);
      expect(script, contains('WIDGET_PROFILE_NAME'));
      expect(script, contains(r'provisioningProfiles:$WIDGET_BUNDLE_ID'));
      // Each profile is found by the name the project ships with, so neither
      // target can be handed the other's.
      expect(read(pbxproj), contains('"ServerBox Widget AppStore Profile"'));
      expect(script, contains('ServerBox Widget AppStore Profile'));
    });

    test('looks inside the extension for the wrong architecture', () {
      expect(read(dmgScript), contains(r'"$app_path/Contents/PlugIns"'));
      expect(
        read('.github/workflows/build.yml'),
        contains(r'"$app/Contents/PlugIns"'),
      );
    });

    test('refuses an export that lost the extension', () {
      expect(read(dmgScript), contains('verify_widget_extension "\$app_path"'));
    });
  });
}
