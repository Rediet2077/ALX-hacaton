import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:flutter/material.dart';
import 'package:adera_mobile/services/api.dart';
import 'package:adera_mobile/illustrations.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/widgets.dart';
import 'package:adera_mobile/views/concern.dart';
import 'package:adera_mobile/views/emergency.dart';
import 'package:adera_mobile/views/requests.dart';
import 'package:adera_mobile/views/services.dart';
import 'package:adera_mobile/views/evidence_vault.dart';
import 'package:adera_mobile/views/language_screen.dart';
import 'package:adera_mobile/views/tell_story.dart';
import 'package:adera_mobile/views/welcome.dart';
import 'package:adera_mobile/views/safe_mode/safe_mode_settings.dart';
import 'package:adera_mobile/views/outbox_screen.dart';
import 'package:adera_mobile/views/discreet_recorder.dart';
import 'package:adera_mobile/views/read_aloud.dart';
import 'package:adera_mobile/controllers/support_request_controller.dart';
import 'package:adera_mobile/controllers/offline_sync_controller.dart';

/// Bottom navigation: Home, Get help, Services, Requests, Profile.
class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int index = 0;
  void go(int i) => setState(() => index = i);

  @override
  Widget build(BuildContext context) {
    final tabs = <Widget>[
      HomeTab(goTab: go),
      GetHelpTab(),
      TabFrame(title: context.t('shell.services'), heading: context.t('shell.find_services'), child: ServicesView()),
      TabFrame(title: context.t('shell.requests'), heading: context.t('shell.my_requests'), child: RequestsView()),
      ProfileTab(),
    ];
    return Scaffold(
      body: IndexedStack(index: index, children: tabs),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: go,
        destinations: [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: context.t('shell.home')),
          NavigationDestination(icon: Icon(Icons.favorite_border), selectedIcon: Icon(Icons.favorite), label: context.t('shell.get_help')),
          NavigationDestination(icon: Icon(Icons.search), label: context.t('shell.services')),
          NavigationDestination(icon: Icon(Icons.inbox_outlined), selectedIcon: Icon(Icons.inbox), label: context.t('shell.requests')),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: context.t('shell.profile')),
        ],
      ),
    );
  }
}

/// A tab page: logo and quick exit on top, then a heading and content.
class TabFrame extends StatelessWidget {
  const TabFrame({super.key, required this.title, required this.heading, required this.child, this.subtitle});
  final String title;
  final String heading;
  final String? subtitle;
  final Widget child;
  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              aderaLogo(size: 30),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: const TextStyle(color: Palette.muted, fontSize: 14))),
              const QuickExitPill(),
            ]),
            gap(14),
            Text(heading, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, height: 1.2)),
            if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(subtitle!, style: const TextStyle(fontSize: 15, color: Palette.muted))),
            gap(14),
            child,
          ]),
        ),
      );
}

Future<T?> push<T>(BuildContext c, Widget w) => Navigator.of(c).push<T>(MaterialPageRoute(builder: (_) => w));

class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.goTab});
  final void Function(int) goTab;

  @override
  Widget build(BuildContext context) => TabFrame(
        title: 'Adera',
        heading: context.t('shell.you_are_welcome_here'),
        subtitle: context.t('shell.take_your_time_you_choose'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Material(
            color: Palette.purple,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => goTab(1),
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(context.t('shell.get_help'), style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
                      SizedBox(height: 2),
                      Text(context.t('shell.health_legal_counselling_shelter'), style: TextStyle(color: Color(0xFFE0D6F2), fontSize: 14)),
                    ]),
                  ),
                  Icon(Icons.arrow_forward, color: Colors.white),
                ]),
              ),
            ),
          ),
          gap(12),
          RowCard(
            key: const Key('home_story'),
            icon: Icons.mic_none,
            title: context.t('story.title'),
            subtitle: context.t('story.subtitle'),
            tint: Palette.amber,
            iconColor: Palette.amberInk,
            onTap: () async { if (await needCase(context) && context.mounted) push(context, const TellStoryScreen()); },
          ),
          RowCard(
            icon: Icons.emergency_outlined,
            title: context.t('shell.emergency_help'),
            subtitle: context.t('shell.urgent_numbers_and_your_trusted'),
            tint: const Color(0xFFFDECE7),
            iconColor: Palette.danger,
            onTap: () => push(context, const EmergencyScreen()),
          ),
          RowCard(
            icon: Icons.lock_outline,
            title: context.t('shell.my_evidence'),
            subtitle: context.t('vault.seal_file'),
            onTap: () async { if (await needCase(context) && context.mounted) push(context, const EvidenceVaultScreen()); },
          ),
          ListenableBuilder(
            listenable: OfflineSyncController.instance,
            builder: (context, _) => RowCard(
              key: const Key('home_outbox'),
              icon: Icons.phone_android,
              title: context.t('sync.title'),
              subtitle: OfflineSyncController.instance.pending == 0 ? context.t('sync.home_sub') : context.t('sync.home_pending', {'n': '${OfflineSyncController.instance.pending}'}),
              tint: Palette.amber,
              iconColor: Palette.amberInk,
              onTap: () => push(context, const OutboxScreen()),
            ),
          ),
          RowCard(
            key: const Key('home_discreet'),
            icon: Icons.notes,
            title: context.t('discreet.home_title'),
            subtitle: context.t('discreet.home_sub'),
            tint: Palette.lilac,
            iconColor: Palette.purple,
            onTap: () => push(context, const DiscreetRecorderScreen()),
          ),
          RowCard(icon: Icons.search, title: context.t('shell.find_support_services'), subtitle: context.t('shell.checked_by_hand'), tint: Palette.mint, iconColor: Palette.teal, onTap: () => goTab(2)),
          RowCard(
            icon: Icons.verified_user_outlined,
            title: context.t('shell.my_permissions'),
            subtitle: context.t('shell.see_who_can_open_what'),
            onTap: () async { if (await needCase(context) && context.mounted) push(context, PermissionsScreen()); },
          ),
          RowCard(icon: Icons.inbox_outlined, title: context.t('shell.my_requests'), subtitle: context.t('shell.check_progress'), tint: Palette.mint, iconColor: Palette.teal, onTap: () => goTab(3)),
          Center(child: TextButton(onPressed: () => goTab(4), child: Text(context.t('shell.privacy_settings')))),
          Notice(context.t('safety.urgent'), urgent: true),
        ]),
      );
}

class GetHelpTab extends StatelessWidget {
  const GetHelpTab({super.key});
  // Text keys, not words, so the list follows the chosen language.
  static const options = [
    ('health', Icons.medical_services_outlined, 'health'),
    ('counselling', Icons.chat_bubble_outline, 'counselling'),
    ('legal', Icons.balance_outlined, 'legal'),
    ('shelter', Icons.home_work_outlined, 'shelter'),
    ('general', Icons.volunteer_activism_outlined, ''),
  ];

  @override
  Widget build(BuildContext context) => TabFrame(
        title: context.t('shell.get_help'),
        heading: context.t('shell.what_kind_of_help_would'),
        subtitle: context.t('shell.these_are_starting_points_you'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RowCard(
            icon: Icons.mic_none,
            title: context.t('story.title'),
            subtitle: context.t('story.subtitle'),
            tint: Palette.amber,
            iconColor: Palette.amberInk,
            onTap: () async { if (await needCase(context) && context.mounted) push(context, const TellStoryScreen()); },
          ),
          for (final o in options)
            RowCard(
              icon: o.$2,
              title: context.t('help.opt.${o.$1}'),
              subtitle: context.t('help.opt.${o.$1}_sub'),
              onTap: () => push(context, ServicesScreen(initialType: o.$3, title: context.t('help.opt.${o.$1}'))),
            ),
          Notice(context.t('shell.nothing_is_sent_to_anyone'), tone: Tone.mint),
        ]),
      );
}

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});
  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  Future<void> stop() async {
    final n = await guard(context, () => Api.instance.stopAccess());
    if (n != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(n == 0 ? context.t('common.nothing_to_stop') : context.t('common.all_stopped', {'n': '$n'}))));
    }
  }

  Future<void> delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(context.t('shell.delete_your_case')),
        content: Text(context.t('shell.this_cannot_be_undone_a')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.t('shell.keep_it'))),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(context.t('shell.delete'))),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final ok = await guard(context, () async { await Api.instance.deleteCase(); await SupportRequestController.instance.clear(); return true; });
    if (ok == true && mounted) quickExit(context);
  }

  @override
  Widget build(BuildContext context) {
    final inCase = Api.instance.signedIn;
    return TabFrame(
      title: context.t('shell.profile'),
      heading: context.t('shell.privacy_and_settings'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Notice(context.t('shell.nothing_about_your_case_is'), tone: Tone.lilac),
        RowCard(icon: Icons.translate, title: context.t('shell.language'), subtitle: context.lang.language.nativeName, onTap: () => push(context, const LanguageScreen())),
        RowCard(key: const Key('profile_read_aloud'), icon: Icons.volume_up_outlined, title: context.t('tts.title'), subtitle: context.t('tts.row_sub'), onTap: () => push(context, const ReadAloudSettingsScreen())),
        RowCard(key: const Key('profile_safe_mode'), icon: Icons.storefront_outlined, title: context.t('safe.title'), subtitle: context.t('safe.row_sub'), onTap: () => push(context, const SafeModeSettingsScreen())),
        if (inCase) ...[
          // One step, no confirmation: she may be in a hurry.
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Palette.danger, minimumSize: const Size.fromHeight(58)),
            onPressed: stop,
            icon: const Icon(Icons.block),
            label: Text(context.t('shell.stop_all_sharing_now')),
          ),
          gap(10),
          RowCard(icon: Icons.delete_outline, title: context.t('shell.delete_my_case'), subtitle: context.t('shell.cannot_be_undone'), tint: const Color(0xFFFDECE7), iconColor: Palette.danger, onTap: delete),
          RowCard(icon: Icons.logout, title: context.t('shell.sign_out'), subtitle: context.t('shell.forget_this_session_on_the'), onTap: () {
            Api.instance.signOut();
            Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const AccessScreen()), (_) => false);
          }),
        ] else ...[
          gap(6),
          FilledButton(onPressed: () => push(context, const CreateAccountScreen()), child: Text(context.t('shell.create_a_private_account'))),
          gap(10),
          OutlinedButton(onPressed: () => push(context, const SignInScreen()), child: Text(context.t('shell.sign_in'))),
        ],
        gap(10),
        RowCard(icon: Icons.groups_outlined, title: context.t('shell.i_am_worried_about_someone'), subtitle: context.t('shell.no_account_needed'), onTap: () => push(context, const ConcernScreen())),
      ]),
    );
  }
}
