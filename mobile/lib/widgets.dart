import 'package:adera_mobile/controllers/read_aloud_controller.dart';
import 'package:adera_mobile/views/read_aloud.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:flutter/material.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/views/welcome.dart';
import 'package:adera_mobile/views/safe_mode/shop_screen.dart';
import 'package:adera_mobile/theme.dart';

/// Quick exit: forget the session, close every screen (so no case content stays in memory behind it),
/// hide any open message, and show the neutral shopping screen. Coming back needs sign-in again, and the
/// Safe Mode PIN first if she set one. It does not erase phone history or anything outside this app.
void quickExit(BuildContext context) {
  ReadAloudController.instance.stop(); // silence at once
  Api.instance.signOut();
  ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
  Navigator.of(context, rootNavigator: true)
      .pushAndRemoveUntil(PageRouteBuilder(pageBuilder: (_, __, ___) => const ShopScreen(), transitionDuration: Duration.zero), (_) => false);
}

/// The dark pill from the design. On every screen, top right.
class QuickExitPill extends StatelessWidget {
  const QuickExitPill({super.key});
  @override
  Widget build(BuildContext context) => Material(
        color: Palette.ink,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => quickExit(context),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.close, size: 16, color: Colors.white),
              SizedBox(width: 4),
              Text(context.t('common.quick_exit'), style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
}

class _BackButton extends StatelessWidget {
  const _BackButton();
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Palette.line)),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.of(context).maybePop(),
          child: const SizedBox(width: 40, height: 40, child: Icon(Icons.chevron_left)),
        ),
      );
}

/// Screen frame from the design: back button, small title, quick exit; then a big heading, content, and a sticky action area.
class AderaPage extends StatelessWidget {
  const AderaPage({super.key, required this.title, required this.child, this.heading, this.subtitle, this.bottom, this.back = true, this.leading, this.readAloud});
  final String title;
  final String? heading;
  final String? subtitle;
  final Widget child;
  final Widget? bottom;
  final bool back;
  final Widget? leading;
  /// What the speaker reads. Defaults to the heading and subtitle; empty hides the speaker.
  final String? readAloud;

  String get _spoken => readAloud ?? [heading, subtitle].whereType<String>().join('. ');

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Palette.cream,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(children: [
                if (back) const _BackButton() else leading ?? const SizedBox(width: 0),
                const SizedBox(width: 12),
                Expanded(child: Text(title, style: const TextStyle(fontSize: 14, color: Palette.muted), overflow: TextOverflow.ellipsis)),
                if (_spoken.trim().isNotEmpty) ReadAloudButton(text: _spoken),
                const QuickExitPill(),
              ]),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (heading != null) Text(heading!, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, height: 1.2)),
                  if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(subtitle!, style: const TextStyle(fontSize: 15, color: Palette.muted))),
                  if (heading != null || subtitle != null) const SizedBox(height: 16),
                  child,
                ]),
              ),
            ),
            if (bottom != null) Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 14), child: bottom),
          ]),
        ),
      );
}

enum Tone { amber, mint, lilac, danger }

/// A coloured note box: amber for cautions, mint for reassurance, lilac for general info.
class Notice extends StatelessWidget {
  const Notice(this.text, {super.key, this.urgent = false, this.tone});
  final String text;
  final bool urgent;
  final Tone? tone;
  @override
  Widget build(BuildContext context) {
    final t = tone ?? (urgent ? Tone.danger : Tone.amber);
    final (bg, fg) = switch (t) {
      Tone.amber => (Palette.amber, Palette.amberInk),
      Tone.mint => (Palette.mint, Palette.mintInk),
      Tone.lilac => (Palette.lilac, Palette.purple),
      Tone.danger => (const Color(0xFFFDECE7), Palette.danger),
    };
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Text(text, style: TextStyle(fontSize: 14.5, color: fg, height: 1.35)),
    );
  }
}

/// A white card row with an icon tile, title and subtitle, like the lists in the design.
class RowCard extends StatelessWidget {
  const RowCard({super.key, required this.icon, required this.title, this.subtitle, this.onTap, this.selected = false, this.tint = Palette.lilac, this.iconColor = Palette.purple, this.trailing});
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool selected;
  final Color tint;
  final Color iconColor;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: selected ? Palette.lilac : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: selected ? Palette.purple : Palette.line, width: selected ? 1.6 : 1),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, color: iconColor, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    if (subtitle != null) Text(subtitle!, style: const TextStyle(fontSize: 13, color: Palette.muted)),
                  ]),
                ),
                if (trailing != null) trailing! else if (onTap != null) const Icon(Icons.chevron_right, color: Palette.muted),
              ]),
            ),
          ),
        ),
      );
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.tone = Tone.mint});
  final String text;
  final Tone tone;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = tone == Tone.amber ? (Palette.amber, Palette.amberInk) : (Palette.mint, Palette.mintInk);
    return Container(
      margin: const EdgeInsets.only(right: 6, top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: TextStyle(fontSize: 11.5, color: fg, fontWeight: FontWeight.w600)),
    );
  }
}

Widget gap([double h = 14]) => SizedBox(height: h);

/// Runs an API call. Shows the error in a snackbar, and goes back to the start if she has been signed out.
Future<T?> guard<T>(BuildContext context, Future<T> Function() fn) async {
  try {
    return await fn();
  } on ApiError catch (e) {
    if (!context.mounted) return null;
    if (e.signedOut) {
      Api.instance.signOut();
      Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const AccessScreen()), (_) => false);
      return null;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    return null;
  }
}

/// Things that need a case ask her to create or open one first. Browsing services and urgent help never do.
Future<bool> needCase(BuildContext context) async {
  if (Api.instance.signedIn) return true;
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Palette.cream,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.all(20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(context.t('common.need_account'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        gap(6),
        Text(context.t('common.need_account_body'), style: TextStyle(color: Palette.muted)),
        gap(16),
        FilledButton(onPressed: () { Navigator.pop(ctx); Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CreateAccountScreen())); }, child: Text(context.t('welcome.create_private'))),
        gap(10),
        OutlinedButton(onPressed: () { Navigator.pop(ctx); Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignInScreen())); }, child: Text(context.t('common.sign_in_code'))),
      ]),
    ),
  );
  return Api.instance.signedIn;
}
