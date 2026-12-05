import 'package:flutter/material.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/illustrations.dart';
import 'package:adera_mobile/models/language.dart';
import 'package:adera_mobile/views/welcome.dart';
import 'package:adera_mobile/widgets.dart';

/// Pick a language. Each language is written in its own script so she can find hers. The screen switches at once.
/// [first] is true on the very first launch: it leads on to the welcome screen. From Profile it just closes.
class LanguageScreen extends StatelessWidget {
  const LanguageScreen({super.key, this.first = false});
  final bool first;

  @override
  Widget build(BuildContext context) {
    final lc = context.lang;
    return AderaPage(
      title: context.t('shell.language'),
      back: !first,
      leading: first ? aderaLogo(size: 30) : null,
      heading: context.t('lang.title'),
      subtitle: context.t('lang.subtitle'),
      bottom: FilledButton(
        key: const Key('lang_continue'),
        onPressed: () {
          if (first) {
            Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const SplashScreen()));
          } else {
            Navigator.of(context).pop();
          }
        },
        child: Text(context.t('common.continue')),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final l in kLanguages)
          RowCard(
            key: Key('lang_${l.code}'),
            icon: Icons.translate,
            title: l.nativeName,
            subtitle: l.englishName,
            selected: lc.code == l.code,
            trailing: lc.code == l.code ? Tag(context.t('lang.selected')) : null,
            onTap: () => lc.select(l.code),
          ),
        // Honest: until a native speaker has checked a language, say so.
        if (!lc.language.reviewed) Notice(context.t('lang.draft_note'), tone: Tone.amber),
      ]),
    );
  }
}
