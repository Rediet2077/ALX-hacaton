import 'package:flutter/material.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/views/language_screen.dart';
import 'package:adera_mobile/views/welcome.dart';

void main() => runApp(AderaApp());

class AderaApp extends StatefulWidget {
  AderaApp({super.key, LanguageController? controller}) : controller = controller ?? LanguageController();
  final LanguageController controller;
  @override
  State<AderaApp> createState() => _AderaAppState();
}

class _AderaAppState extends State<AderaApp> {
  // Decided once at start. Choosing a language must not swap the screen under her.
  late final Future<bool> firstLaunch = widget.controller.init().then((_) => !widget.controller.chosenBefore);

  @override
  Widget build(BuildContext context) => LanguageScope(
        controller: widget.controller,
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) => MaterialApp(
            // A neutral title so the app does not announce itself on a shared phone.
            title: 'Notes',
            debugShowCheckedModeBanner: false,
            theme: buildTheme(),
            // Material's own built-in labels (tooltips, dialogs) stay in English; every word we write comes from our own files.
            // Every supported language reads left to right (Amharic and Tigrinya in Ethiopic script, the rest in Latin).
            builder: (context, child) => Directionality(textDirection: TextDirection.ltr, child: child!),
            home: FutureBuilder<bool>(
              future: firstLaunch,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) return const Scaffold(backgroundColor: Palette.lavender);
                // First launch: language first, so she can read everything that follows.
                return snap.data == true ? const LanguageScreen(first: true) : const SplashScreen();
              },
            ),
          ),
        ),
      );
}
