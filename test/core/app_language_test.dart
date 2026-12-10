import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

void main() {
  test('Only the three supported locales are available; unsupported falls back', () {
    final controller = AppLanguageController();
    addTearDown(controller.dispose);
    expect(AppLanguageController.names.keys, ['en', 'ta', 'si']);
    controller.select('ta-LK');
    expect(controller.value.languageCode, 'ta');
    controller.select('si');
    expect(controller.value.languageCode, 'si');
    controller.select('fr');
    expect(controller.value.languageCode, 'en');
  });
  test('Profile and navigation labels are translated with English fallback', () {
    for (final language in ['ta', 'si']) {
      for (final label in ['Profile', 'App Language', 'Home', 'Trip Planning', 'Help Me']) {
        expect(appTextFor(language, label), isNot(label));
      }
      expect(appTextFor(language, 'Untranslated sample'), 'Untranslated sample');
    }
  });
}
