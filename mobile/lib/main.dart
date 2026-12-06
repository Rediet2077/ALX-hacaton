import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/offline_sync_controller.dart';
import 'package:adera_mobile/controllers/read_aloud_controller.dart';
import 'package:adera_mobile/controllers/support_request_controller.dart';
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
  AderaApp({super.key, LanguageController? controller, SafeModeController? safeMode, OfflineSyncController? offline, this.autoRetry = true})
      : controller = controller ?? LanguageController(),
        safeMode = safeMode ?? SafeModeController.instance,
        offline = offline ?? OfflineSyncController.instance;
  final LanguageController controller;
  final SafeModeController safeMode;
  final OfflineSyncController offline;
  /// Items she already chose to send go out when the connection returns. Off in tests.
  final bool autoRetry;
  @override
  State<AderaApp> createState() => _AderaAppState();
}

enum _Start { language, shop, splash }

class _AderaAppState extends State<AderaApp> with WidgetsBindingObserver {
  // Decided once at start. Choosing a language must not swap the screen under her.
  late final Future<_Start> start = () async {
    SafeModeController.instance = widget.safeMode;
    OfflineSyncController.instance = widget.offline;
    await widget.safeMode.init();
    await widget.offline.load();
    if (widget.autoRetry) {
      widget.offline.startAutoRetry();
      // Requests she confirmed without a connection go when it returns.
      _requests = Timer.periodic(const Duration(seconds: 30), (_) => SupportRequestController.instance.flush());
    }
    await widget.controller.init();
    await ReadAloudController.instance.init();
    // Always open on the ADERA start page; the language can be changed there (and in Profile). English until she picks.
    return widget.safeMode.enabled ? _Start.shop : _Start.splash;
  }();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  Timer? _requests;

  @override
  void dispose() {
    _requests?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final safe = widget.safeMode;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      safe.wentToBackground();
      ReadAloudController.instance.stop(); // do not keep talking while she is in another app
    } else if (state == AppLifecycleState.resumed && widget.autoRetry) {
      widget.offline.retryWaiting(); // back in the app: try what she already chose to send
      SupportRequestController.instance.flush();
    }
    if (state == AppLifecycleState.resumed && safe.shouldLockOnReturn()) {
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
            builder: (context, child) => PhoneFrame(child: Directionality(textDirection: TextDirection.ltr, child: child!)),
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

/// On a wide screen (a laptop opening the web link) the app is shown inside a phone-sized frame,
/// so it always looks and behaves like the mobile app. On a phone it fills the screen as usual.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});
  final Widget child;
  static const width = 400.0, maxHeight = 860.0;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (!kIsWeb || mq.size.width < 600) return child; // only the web build on a wide screen
    final h = (mq.size.height - 32).clamp(560.0, maxHeight);
    return ColoredBox(
      color: const Color(0xFF2B2B2E),
      child: Center(
        child: Container(
          width: width,
          height: h,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(32), border: Border.all(color: const Color(0xFF111114), width: 10)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: MediaQuery(data: mq.copyWith(size: Size(width - 20, h - 20), padding: EdgeInsets.zero, viewPadding: EdgeInsets.zero), child: child),
          ),
        ),
      ),
    );
  }
}
