import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:worker_app/app/app.dart';
import 'package:worker_app/core/widgets/app_error_widget.dart';
import 'package:worker_app/core/widgets/app_loading_widget.dart';

void main() {
  group('WorkerApp', () {
    testWidgets('renders home placeholder and navigates to login placeholder', (
      tester,
    ) async {
      await tester.pumpWidget(const ProviderScope(child: WorkerApp()));
      await tester.pumpAndSettle();

      expect(find.text('Worker App'), findsOneWidget);
      expect(find.text('Workforce Management'), findsOneWidget);
      expect(find.text('Planned Modules'), findsOneWidget);

      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      expect(find.text('Work Email'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);

      await tester.tap(find.text('Back to Home Placeholder'));
      await tester.pumpAndSettle();

      expect(find.text('Planned Modules'), findsOneWidget);
    });
  });

  group('Core widgets', () {
    testWidgets('AppLoadingWidget renders indicator and optional message', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: AppLoadingWidget(message: 'Loading data...')),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Loading data...'), findsOneWidget);
    });

    testWidgets('AppErrorWidget renders message and triggers retry callback', (
      tester,
    ) async {
      var retried = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppErrorWidget(
              message: 'Unable to load schedule.',
              onRetry: () => retried = true,
            ),
          ),
        ),
      );

      expect(find.text('Unable to load schedule.'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(retried, isTrue);
    });
  });
}
