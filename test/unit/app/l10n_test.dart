// Every language the app offers must be one every delegate has strings for.
// fl_pi_llm had no Italian, Korean or Azerbaijani: the home page's builder
// threw before it set the app's own strings, so switching to Italian left
// half the settings in English and the next launch on a blank page (#1643).
import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/generated/l10n/l10n.dart';
import 'package:server_box/generated/l10n/l10n_fr.dart';

void main() {
  test('every delegate supports every offered locale', () {
    final unsupported = [
      for (final locale in AppLocalizations.supportedLocales)
        for (final delegate in appLocalizationsDelegates)
          if (!delegate.isSupported(locale)) '${delegate.type} $locale',
    ];
    expect(unsupported, isEmpty);
  });

  // The translation itself is what is checked, so its text is written out.
  group('French', () {
    test('process count uses the singular only for one', () {
      final l10n = AppLocalizationsFr();

      expect(l10n.processCount(0), '0 processus');
      expect(l10n.processCount(1), '1 processus');
      expect(l10n.processCount(2), '2 processus');
    });
  });
}
