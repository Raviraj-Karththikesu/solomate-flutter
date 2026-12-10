import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solomate_flutter/core/localization/app_language.dart';

void main() {
  testWidgets('const app labels change on locale switch; dynamic data does not', (tester) async {
    final controller = AppLanguageController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(ValueListenableBuilder<Locale>(
      valueListenable: controller,
      builder: (context, locale, _) => MaterialApp(
        locale: locale,
        supportedLocales: AppLanguageController.supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const Scaffold(body: Column(children: [
          AppText('Nearby Attractions'),
          AppText('Messages'),
          AppText('Send Request'),
          Text('Jaffna Fort'),
        ])),
      ),
    ));
    for (final code in ['en', 'ta', 'si', 'en']) {
      controller.select(code);
      await tester.pumpAndSettle();
      for (final key in ['Nearby Attractions', 'Messages', 'Send Request']) {
        expect(find.text(appTextFor(code, key)), findsWidgets);
        if (code != 'en') expect(appTextFor(code, key), isNot(key));
      }
      expect(find.text('Jaffna Fort'), findsOneWidget);
    }
  });
}
