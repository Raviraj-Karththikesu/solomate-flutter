import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/errors/api_failure.dart';
import 'package:solomate_flutter/features/profile_settings/presentation/views/change_password_screen.dart';

final class _Fake {
  _Fake({this.error});

  final ApiFailure? error;
  final List<(String, String)> calls = [];

  Future<void> change({
    required String currentPassword,
    required String newPassword,
  }) async {
    calls.add((currentPassword, newPassword));
    if (error != null) throw error!;
  }
}

void main() {
  Future<_Fake> open(WidgetTester tester, {ApiFailure? error}) async {
    final repository = _Fake(error: error);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ChangePasswordScreen(onChange: repository.change),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    return repository;
  }

  Future<void> fill(
    WidgetTester tester, {
    String current = 'oldpassword1',
    String next = 'newpassword1',
    String confirm = 'newpassword1',
  }) async {
    await tester.enterText(find.byKey(const Key('change_current')), current);
    await tester.enterText(find.byKey(const Key('change_new')), next);
    await tester.enterText(find.byKey(const Key('change_confirm')), confirm);
    await tester.tap(find.byKey(const Key('change_submit')));
    await tester.pumpAndSettle();
  }

  testWidgets('rejects short, matching and mismatched passwords locally', (
    tester,
  ) async {
    final repository = await open(tester);

    await fill(tester, next: 'short', confirm: 'short');
    expect(find.byKey(const Key('change_error')), findsOneWidget);

    await fill(tester, next: 'oldpassword1', confirm: 'oldpassword1');
    expect(find.textContaining('different'), findsOneWidget);

    await fill(tester, confirm: 'something-else');
    expect(find.textContaining('do not match'), findsOneWidget);

    expect(repository.calls, isEmpty);
  });

  testWidgets('submits valid passwords and closes on success', (tester) async {
    final repository = await open(tester);

    await fill(tester);

    expect(repository.calls, [('oldpassword1', 'newpassword1')]);
    expect(find.byType(ChangePasswordScreen), findsNothing);
    expect(find.textContaining('Password changed'), findsOneWidget);
  });

  testWidgets('a server rejection stays on the form with an explanation', (
    tester,
  ) async {
    await open(tester, error: const ApiFailure(ApiErrorKind.validation));
    await fill(tester);

    expect(find.byType(ChangePasswordScreen), findsOneWidget);
    expect(find.byKey(const Key('change_error')), findsOneWidget);
  });

  testWidgets('rate limiting is explained', (tester) async {
    await open(tester, error: const ApiFailure(ApiErrorKind.rateLimited));
    await fill(tester);

    expect(find.textContaining('Too many attempts'), findsOneWidget);
  });
}
