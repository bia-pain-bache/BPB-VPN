import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;

import 'models/settings.dart';
import 'services/vpn_channel.dart';
import 'services/windows/tray.dart';
import 'state/app_state.dart';
import 'ui/home_page.dart';
import 'ui/license_page.dart';
import 'ui/setup_wizard.dart';
import 'ui/theme.dart';
import 'ui/tv_navigation.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerBundledLicenses();
  final state = AppState();
  await state.init();
  await _initTray(state);
  runApp(BpbApp(state: state, television: await VpnChannel.isTelevision()));
}

/// Connects the Windows notification-area icon to the app state. Off Windows
/// this is a no-op.
Future<void> _initTray(AppState state) async {
  if (!Platform.isWindows) return;

  void sync() {
    unawaited(
      WindowsTray.setState(status: state.status, mode: state.device.appMode),
    );
  }

  void syncTheme() =>
      unawaited(WindowsTray.setTheme(state.themeMode.value.name));

  await WindowsTray.init(
    labels: {for (final mode in AppMode.values) mode: mode.label},
    onAction: (action) {
      switch (action) {
        case 'toggle':
          unawaited(state.toggle());
          break;
        case 'vpn':
        case 'proxy':
        case 'systemProxy':
          state.setAppMode(AppMode.values.byName(action));
          break;
        case 'exit':
          state.removeListener(sync);
          state.themeMode.removeListener(syncTheme);
          unawaited(() async {
            try {
              await state.disconnect();
            } catch (_) {
              // Still quit; a failed stop is reported in the app state.
            }
            await WindowsTray.quit();
            // Fallback in case the native runner could not quit.
            exit(0);
          }());
          break;
        default:
          break;
      }
    },
  );
  state.addListener(sync);
  state.themeMode.addListener(syncTheme);
  sync();
  syncTheme();
}

class BpbApp extends StatelessWidget {
  final AppState state;
  final bool television;
  const BpbApp({super.key, required this.state, this.television = false});

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      // Rebuilds only when the theme colour or mode changes (picked in Settings).
      child: ListenableBuilder(
        listenable: Listenable.merge([state.themeColor, state.themeMode]),
        builder: (context, _) => MaterialApp(
          title: 'BPB',
          debugShowCheckedModeBanner: false,
          // Preserve the same BPB theme while making D-pad focus traversal predictable
          // across the home page, setup wizard, settings and secondary pages.
          builder: (context, child) => Theme(
            data: scaleThemeText(Theme.of(context)),
            child: Shortcuts(
              shortcuts: const <ShortcutActivator, Intent>{
                SingleActivator(LogicalKeyboardKey.select): ActivateIntent(),
                SingleActivator(LogicalKeyboardKey.gameButtonA): ActivateIntent(),
              },
              child: FocusTraversalGroup(
                policy: ReadingOrderTraversalPolicy(),
                child: SafeArea(
                  top: false,
                  child: television && child != null
                      ? TvNavigation(child: child)
                      : child ?? const SizedBox.shrink(),
                ),
              ),
            ),
          ),
          theme: buildTheme(Brightness.light, state.themeColor.value),
          darkTheme: buildTheme(Brightness.dark, state.themeColor.value),
          themeMode: state.themeMode.value,
          home: const _Root(),
        ),
      ),
    );
  }
}

/// The setup wizard until a VPN worker is set up, then the home page.
class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final needsSetup = AppScope.of(context).needsSetup;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: needsSetup
          ? const SetupWizard(key: ValueKey('setup'))
          : const HomePage(key: ValueKey('home')),
    );
  }
}
