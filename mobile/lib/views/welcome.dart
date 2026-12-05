import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/safe_mode_controller.dart';
import 'package:flutter/material.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/illustrations.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/widgets.dart';
import 'package:adera_mobile/views/shell.dart';
import 'package:adera_mobile/views/language_screen.dart';

/// Splash. The privacy line is here on purpose: she sees it before anything else.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Palette.lavender,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Spacer(flex: 2),
              Center(child: aderaLogo(size: 110)),
              gap(10),
              const Center(child: Text('ADERA', style: TextStyle(fontSize: 34, letterSpacing: 8, fontWeight: FontWeight.w700, color: Palette.purple))),
              gap(8),
              Center(child: Text(context.t('welcome.your_story_your_choice_your'), style: TextStyle(fontSize: 15, color: Palette.muted))),
              gap(14),
              Notice(context.t('safety.privacy_first'), tone: Tone.amber),
              const Spacer(flex: 3),
              Center(child: archIllustration(size: 120)),
              gap(16),
              FilledButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OnboardingScreen())),
                child: Text(context.t('welcome.begin')),
              ),
              gap(6),
              TextButton.icon(
                key: const Key('splash_language'),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LanguageScreen())),
                icon: const Icon(Icons.translate),
                label: Text(context.lang.language.nativeName),
              ),
            ]),
          ),
        ),
      );
}

class _OnbPage {
  const _OnbPage(this.title, this.body, this.art, [this.note]);
  final String title;
  final String body;
  final Widget art;
  final String? note;
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final controller = PageController();
  int page = 0;

  List<_OnbPage> get pages => <_OnbPage>[
    _OnbPage(context.t('onb.1_title'), context.t('onb.1_body'), archIllustration()),
    _OnbPage(context.t('onb.2_title'), context.t('onb.2_body'), lockIllustration()),
    _OnbPage(context.t('onb.3_title'), context.t('onb.3_body'),
        choiceIllustration(), context.t('onb.3_note')),
  ];

  void next() {
    if (page < pages.length - 1) {
      controller.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    } else {
      done();
    }
  }

  void done() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AccessScreen()));

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Palette.cream,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(children: [aderaLogo(size: 28), const Spacer(), const QuickExitPill()]),
            ),
            Expanded(
              child: PageView(
                controller: controller,
                onPageChanged: (i) => setState(() => page = i),
                children: [
                  for (final p in pages)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Spacer(),
                        Center(child: p.art),
                        gap(24),
                        Text(p.title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
                        gap(8),
                        Text(p.body, style: const TextStyle(fontSize: 16, color: Palette.muted, height: 1.4)),
                        if (p.note != null) Notice(p.note!),
                        const Spacer(flex: 2),
                      ]),
                    ),
                ],
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < pages.length; i++)
                Container(
                  margin: const EdgeInsets.all(4),
                  width: i == page ? 20 : 8,
                  height: 8,
                  decoration: BoxDecoration(color: i == page ? Palette.purple : Palette.line, borderRadius: BorderRadius.circular(4)),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
              child: FilledButton(onPressed: next, child: Text(page == pages.length - 1 ? context.t('common.continue') : context.t('common.next'))),
            ),
            TextButton(onPressed: done, child: Text(context.t('welcome.skip'))),
            gap(4),
          ]),
        ),
      );
}

/// "How would you like to continue?" Private access means no account: services and urgent help only.
class AccessScreen extends StatelessWidget {
  const AccessScreen({super.key});
  @override
  Widget build(BuildContext context) => AderaPage(
        title: context.t('welcome.welcome'),
        back: false,
        leading: aderaLogo(size: 30),
        heading: context.t('welcome.how_would_you_like_to'),
        subtitle: context.t('welcome.you_can_explore_without_giving'),
        bottom: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FilledButton(
            onPressed: () => Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const MainShell()), (_) => false),
            child: Text(context.t('welcome.continue_with_private_access')),
          ),
          gap(10),
          OutlinedButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignInScreen())), child: Text(context.t('welcome.sign_in'))),
          TextButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CreateAccountScreen())), child: Text(context.t('welcome.create_an_account'))),
          Notice(context.t('welcome.private_access_does_not_save'), tone: Tone.lilac),
        ]),
        child: Align(alignment: Alignment.centerLeft, child: aderaLogo(size: 72)),
      );
}

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final code = TextEditingController();
  final pin = TextEditingController();
  bool busy = false;

  Future<void> go() async {
    setState(() => busy = true);
    final ok = await guard(context, () async { await Api.instance.signIn(code.text.trim(), pin.text); return true; });
    if (!mounted) return;
    setState(() => busy = false);
    if (ok == true) {
      await context.lang.syncFromServer();
      await SafeModeController.instance.syncAfterSignIn();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const MainShell()), (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) => AderaPage(
        title: context.t('welcome.sign_in'),
        heading: context.t('welcome.welcome_back'),
        bottom: FilledButton(onPressed: busy ? null : go, child: Text(busy ? context.t('common.please_wait') : context.t('welcome.sign_in'))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(context.t('welcome.your_code'), style: TextStyle(fontSize: 13, color: Palette.muted)),
          gap(4),
          TextField(controller: code, keyboardType: TextInputType.number, decoration: InputDecoration(hintText: context.t('welcome.example_81234567'))),
          gap(),
          Text(context.t('welcome.your_pin'), style: TextStyle(fontSize: 13, color: Palette.muted)),
          gap(4),
          TextField(controller: pin, obscureText: true, keyboardType: TextInputType.number, maxLength: 4, decoration: InputDecoration(hintText: context.t('welcome.4_digits'), counterText: '')),
          gap(),
          Notice(context.t('welcome.after_several_wrong_tries_the'), tone: Tone.lilac),
        ]),
      );
}

class CreateAccountScreen extends StatefulWidget {
  const CreateAccountScreen({super.key});
  @override
  State<CreateAccountScreen> createState() => _CreateAccountScreenState();
}

class _CreateAccountScreenState extends State<CreateAccountScreen> {
  final pin = TextEditingController();
  final pin2 = TextEditingController();
  String? code;
  bool busy = false;

  Future<void> create() async {
    if (!RegExp(r'^\d{4}$').hasMatch(pin.text)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('welcome.pin_must_be_4_digits'))));
      return;
    }
    if (pin.text != pin2.text) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.t('welcome.the_pins_did_not_match'))));
      return;
    }
    setState(() => busy = true);
    final c = await guard(context, () => Api.instance.createCase(pin.text));
    if (mounted) setState(() { busy = false; code = c; });
    if (c != null && mounted) await context.lang.select(context.lang.code); // keep her language on her new case
    if (c != null) await SafeModeController.instance.pushToServer(); // and her Safe Mode choices
  }

  @override
  Widget build(BuildContext context) {
    if (code != null) {
      return AderaPage(
        title: context.t('welcome.your_code'),
        back: false,
        heading: context.t('welcome.your_private_account_is_ready'),
        bottom: FilledButton(
          onPressed: () => Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const MainShell()), (_) => false),
          child: Text(context.t('welcome.i_have_saved_it')),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: Palette.lilac, borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              SelectableText(code!, style: const TextStyle(fontSize: 38, letterSpacing: 4, fontWeight: FontWeight.w700, color: Palette.purple)),
              Text(context.t('welcome.your_case_code'), style: TextStyle(color: Palette.muted)),
            ]),
          ),
          Notice(context.t('welcome.keep_your_code_and_pin')),
        ]),
      );
    }
    return AderaPage(
      title: context.t('welcome.create_account'),
      heading: context.t('welcome.create_a_private_account'),
      subtitle: context.t('welcome.no_name_email_or_phone'),
      bottom: FilledButton(onPressed: busy ? null : create, child: Text(busy ? context.t('common.please_wait') : context.t('welcome.create_account'))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(context.t('welcome.choose_a_4_digit_pin')),
        gap(),
        TextField(controller: pin, obscureText: true, keyboardType: TextInputType.number, maxLength: 4, decoration: InputDecoration(labelText: context.t('welcome.pin'), counterText: '')),
        gap(),
        TextField(controller: pin2, obscureText: true, keyboardType: TextInputType.number, maxLength: 4, decoration: InputDecoration(labelText: context.t('welcome.same_pin_again'), counterText: '')),
        gap(),
        Notice(context.t('welcome.your_code_is_shown_on')),
      ]),
    );
  }
}
