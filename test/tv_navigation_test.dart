import 'package:bpb/state/app_state.dart';
import 'package:bpb/ui/chip_menu.dart';
import 'package:bpb/ui/connection_card.dart';
import 'package:bpb/ui/home_page.dart';
import 'package:bpb/ui/prefs.dart';
import 'package:bpb/ui/status_card.dart';
import 'package:bpb/ui/theme.dart';
import 'package:bpb/ui/tv_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('TV choices only commit on OK, not on arrows or Back', (tester) async {
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => TvNavigation(child: child!),
      home: const Scaffold(body: Text('Settings')),
    ));
    Future<String?> open() => showDialog<String>(
      context: tester.element(find.text('Settings')),
      builder: (_) => const SimpleDialog(
        title: Text('TLS Fingerprint'),
        children: [
          ChoiceList<String>(
            selected: 'Safari',
            options: {
              'Firefox': Text('Firefox'),
              'Safari': Text('Safari'),
              'iOS': Text('iOS'),
            },
          ),
        ],
      ),
    );
    for (final cancel in [true, false]) {
      final result = open();
      await tester.pumpAndSettle();
      expect(Focus.of(tester.element(find.text('Safari'))).hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(find.text('TLS Fingerprint'), findsOneWidget);
      expect(Focus.of(tester.element(find.text('iOS'))).hasFocus, isTrue);
      expect(tester.widget<ListTile>(find.widgetWithText(ListTile, 'Safari')).selected, isTrue);
      if (cancel) {
        await tester.binding.handlePopRoute();
      } else {
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      }
      await tester.pumpAndSettle();
      expect(find.byType(SimpleDialog), findsNothing);
      expect(await result, cancel ? null : 'iOS');
    }
  });

  testWidgets('TV dashboard puts controls and traffic beside status at 720p', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      final font = FontLoader('Baloo')
        ..addFont(rootBundle.load('assets/fonts/Baloo2-VariableFont_wght.ttf'));
      await font.load();
    });
    final state = AppState();
    addTearDown(state.dispose);
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: buildTheme(Brightness.light, state.themeColor.value),
        builder: (context, child) => Theme(
          data: scaleThemeText(Theme.of(context)),
          child: TvNavigation(child: child!),
        ),
        home: const HomePage(),
      ),
    ));
    await tester.pumpAndSettle();
    final status = tester.getRect(find.byType(StatusCard));
    final controls = tester.getRect(find.byType(ConnectionCard));
    expect(controls.left, greaterThan(status.right));
    expect(controls.top, status.top);
    expect(status.bottom, lessThanOrEqualTo(720));
    for (final label in ['Download', 'Upload']) {
      final metric = tester.getRect(find.text(label));
      expect(metric.top, greaterThan(controls.bottom));
      expect(metric.bottom, lessThanOrEqualTo(720));
    }
  });

  testWidgets('Back dismisses only the TV menu before leaving the page', (tester) async {
    String? selected;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => TvNavigation(child: child!),
      home: const Scaffold(body: Text('Home')),
    ));
    Navigator.of(tester.element(find.text('Home'))).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        body: ChipMenu<String>(
          values: const ['One', 'Two'],
          selected: 'One',
          label: (value) => value,
          onSelected: (value) => selected = value,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final anchor = Focus.of(tester.element(find.text('One')));
    anchor.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Two'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Two'), findsNothing);
    expect(find.text('One'), findsOneWidget);
    expect(selected, isNull);
    expect(anchor.hasFocus, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('remote opens a chip, changes the value and returns focus', (tester) async {
    String? selected;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => TvNavigation(child: child!),
      home: Scaffold(
        body: Center(
          child: ChipMenu<String>(
            values: const ['One', 'Two', 'Three'],
            selected: 'Two',
            label: (value) => value,
            onSelected: (value) => selected = value,
          ),
        ),
      ),
    ));
    final anchor = Focus.of(tester.element(find.text('Two')));
    anchor.requestFocus();
    await tester.pumpAndSettle();
    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.enter]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }
    expect(selected, 'Three');
    expect(anchor.hasFocus, isTrue);
    expect(Navigator.of(anchor.context!).canPop(), isFalse);
  });
}
