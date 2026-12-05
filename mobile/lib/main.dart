import 'package:flutter/material.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/safe_mode_controller.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/views/language_screen.dart';
import 'package:adera_mobile/views/safe_mode/shop_screen.dart';
import 'package:adera_mobile/views/welcome.dart';

void main() => runApp(AderaApp());

/// Lets the app leave to the shop from anywhere (auto-lock), not only from a button on a screen.
final rootNavigator = GlobalKey<NavigatorState>();

class AderaApp extends StatefulWidget {
  AderaApp({super.key, LanguageController? controller, SafeModeController? safeMode})
      : controller = controller ?? LanguageController(),
        safeMode = safeMode ?? SafeModeController.instance;
  final LanguageController controller;
  final SafeModeController safeMode;
  @override
  State<AderaApp> createState() => _AderaAppState();
}

enum _Start { language, shop, splash }

class _AderaAppState extends State<AderaApp> with WidgetsBindingObserver {
  // Decided once at start. Choosing a language must not swap the screen under her.
  late final Future<_Start> start = () async {
    SafeModeController.instance = widget.safeMode;
    await widget.safeMode.init();
    await widget.controller.init();
    if (!widget.controller.chosenBefore) return _Start.language;
    return widget.safeMode.enabled ? _Start.shop : _Start.splash;
  }();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final safe = widget.safeMode;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      safe.wentToBackground();
    } else if (state == AppLifecycleState.resumed && safe.shouldLockOnReturn()) {
      // Away too long: forget the session and come back to the shop, as if she had pressed quick exit.
      Api.instance.signOut();
      rootNavigator.currentState?.pushAndRemoveUntil(
          PageRouteBuilder(pageBuilder: (_, __, ___) => const ShopScreen(), transitionDuration: Duration.zero), (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) => LanguageScope(
        controller: widget.controller,
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) => MaterialApp(
            navigatorKey: rootNavigator,
            // A neutral title so the app does not announce itself on a shared phone.
            title: 'Shop',
            debugShowCheckedModeBanner: false,
            theme: buildTheme(),
            // Material's own built-in labels (tooltips, dialogs) stay in English; every word we write comes from our own files.
            // Every supported language reads left to right (Amharic and Tigrinya in Ethiopic script, the rest in Latin).
            builder: (context, child) => Directionality(textDirection: TextDirection.ltr, child: child!),
            home: FutureBuilder<_Start>(
              future: start,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) return const Scaffold(backgroundColor: ShopColors.bg); // neutral while loading
                return switch (snap.data) {
                  // First launch: language first, so she can read everything that follows.
                  _Start.language => const LanguageScreen(first: true),
                  _Start.shop => const ShopScreen(),
                  _ => const SplashScreen(),
                };
              },
            ),
          ),
        ),
      );
}
