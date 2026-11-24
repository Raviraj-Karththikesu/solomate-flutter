import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:solomate_flutter/core/errors/api_failure.dart';
import 'package:solomate_flutter/core/theme/solo_theme.dart';
import 'package:solomate_flutter/shared/widgets/solo_feedback_widgets.dart';

void main() {
  Widget host(Widget child) {
    return MaterialApp(
      theme: SoloTheme.light,
      home: Scaffold(body: Center(child: child)),
    );
  }

  testWidgets('primary button invokes supplied action', (tester) async {
    var calls = 0;

    await tester.pumpWidget(
      host(SoloButton(label: 'Continue', onPressed: () => calls++)),
    );

    await tester.tap(find.byType(FilledButton));
    await tester.pump();

    expect(calls, 1);
  });

  testWidgets('secondary button invokes supplied action', (tester) async {
    var calls = 0;

    await tester.pumpWidget(
      host(
        SoloButton(label: 'Back', secondary: true, onPressed: () => calls++),
      ),
    );

    await tester.tap(find.byType(OutlinedButton));
    await tester.pump();

    expect(calls, 1);
  });

  testWidgets('button without callback is disabled', (tester) async {
    await tester.pumpWidget(
      host(const SoloButton(label: 'Continue', onPressed: null)),
    );

    final button = tester.widget<FilledButton>(find.byType(FilledButton));

    expect(button.onPressed, isNull);
  });

  testWidgets('loading button blocks repeated submission', (tester) async {
    var calls = 0;

    await tester.pumpWidget(
      host(
        SoloButton(label: 'Submit', isLoading: true, onPressed: () => calls++),
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    final button = tester.widget<FilledButton>(find.byType(FilledButton));

    expect(button.onPressed, isNull);

    await tester.tap(find.byType(FilledButton));
    await tester.pump();

    expect(calls, 0);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('loading indicator displays supplied message', (tester) async {
    await tester.pumpWidget(
      host(const SoloLoadingIndicator(message: 'Loading information')),
    );

    expect(find.text('Loading information'), findsOneWidget);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('empty state hides unsupported actions', (tester) async {
    await tester.pumpWidget(
      host(
        const SoloEmptyState(
          title: 'No items',
          message: 'There are no items to display.',
          actionLabel: 'Add item',
        ),
      ),
    );

    expect(find.text('No items'), findsOneWidget);
    expect(find.byType(SoloButton), findsNothing);
  });

  testWidgets('empty state supports a functional action', (tester) async {
    var calls = 0;

    await tester.pumpWidget(
      host(
        SoloEmptyState(
          title: 'No items',
          message: 'There are no items to display.',
          actionLabel: 'Add item',
          onAction: () => calls++,
        ),
      ),
    );

    await tester.tap(find.text('Add item'));
    await tester.pump();

    expect(calls, 1);
  });

  testWidgets('error state displays safe centralized message', (tester) async {
    await tester.pumpWidget(
      host(const SoloErrorState(failure: ApiFailure(ApiErrorKind.transport))),
    );

    expect(find.text('Unable to connect to the service.'), findsOneWidget);

    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('safe retry calls supplied handler', (tester) async {
    var calls = 0;

    await tester.pumpWidget(
      host(
        SoloErrorState(
          failure: const ApiFailure(ApiErrorKind.timeout),
          onRetry: () => calls++,
        ),
      ),
    );

    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(calls, 1);
  });

  testWidgets('authorization error does not offer retry', (tester) async {
    await tester.pumpWidget(
      host(
        SoloErrorState(
          failure: const ApiFailure(ApiErrorKind.unauthorized),
          onRetry: () {},
        ),
      ),
    );

    expect(find.text('Authentication is required.'), findsOneWidget);

    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('confirmation dialog returns false on cancel', (tester) async {
    bool? result;

    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) {
            return FilledButton(
              onPressed: () async {
                result = await showSoloConfirmationDialog(
                  context: context,
                  title: 'Confirm action',
                  message: 'Continue?',
                );
              },
              child: const Text('Open dialog'),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Open dialog'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(result, isFalse);
  });

  testWidgets('confirmation dialog requires explicit confirmation', (
    tester,
  ) async {
    bool? result;

    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) {
            return FilledButton(
              onPressed: () async {
                result = await showSoloConfirmationDialog(
                  context: context,
                  title: 'Confirm action',
                  message: 'Continue?',
                );
              },
              child: const Text('Open dialog'),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Open dialog'));
    await tester.pumpAndSettle();

    expect(result, isNull);

    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(result, isTrue);
  });

  testWidgets('feedback renders in narrow mobile viewport', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 480);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      host(
        const SoloEmptyState(
          title: 'No information available',
          message: 'Information will appear here when available.',
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('No information available'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });
}
