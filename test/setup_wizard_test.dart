import 'package:bpb/main.dart';
import 'package:bpb/state/app_state.dart';
import 'package:bpb/ui/setup_wizard.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final key in [LogicalKeyboardKey.select, LogicalKeyboardKey.gameButtonA]) {
    testWidgets('TV ${key.debugName} activates the focused setup button', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final state = AppState();
      addTearDown(state.dispose);
      await tester.pumpWidget(BpbApp(state: state, television: true));
      await tester.pumpAndSettle();
      expect(Focus.of(tester.element(find.text('Yes'))).hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(Focus.of(tester.element(find.text('No, sign me up'))).hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(key, physicalKey: PhysicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Create an API token'), findsOneWidget);
    });
  }

  Future<void> pumpWizard(WidgetTester tester) async {
    // A small phone (360×800 dp) to catch overflows.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        state: AppState(),
        child: const MaterialApp(home: SetupWizard()),
      ),
    );
  }

  testWidgets(
    'step 1 asks about a Cloudflare account, No shows sign-up steps',
    (tester) async {
      await pumpWizard(tester);
      expect(find.text('Step 1 of 3'), findsOneWidget);
      expect(find.text('Welcome to BPB'), findsOneWidget);

      await tester.tap(find.text('No, sign me up'));
      await tester.pumpAndSettle();
      expect(find.text('Create your Cloudflare account'), findsOneWidget);

      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome to BPB'), findsOneWidget);
    },
  );

  testWidgets('Yes goes to the token step, Back returns', (tester) async {
    await pumpWizard(tester);
    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();
    expect(find.text('Step 2 of 3'), findsOneWidget);
    expect(find.text('Create an API token'), findsOneWidget);

    // Next without a token shows an error instead of calling Cloudflare.
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Paste your API token first'), findsOneWidget);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Step 1 of 3'), findsOneWidget);
  });
}
