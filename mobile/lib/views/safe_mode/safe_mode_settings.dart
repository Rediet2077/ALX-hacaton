import 'package:flutter/material.dart';
import 'package:adera_mobile/controllers/language_controller.dart';
import 'package:adera_mobile/controllers/safe_mode_controller.dart';
import 'package:adera_mobile/theme.dart';
import 'package:adera_mobile/widgets.dart';

/// Safe Mode settings, under Profile. Each change is saved on the phone at once and copied to her case when signed in.
class SafeModeSettingsScreen extends StatelessWidget {
  const SafeModeSettingsScreen({super.key, this.controller});
  final SafeModeController? controller;

  @override
  Widget build(BuildContext context) {
    final safe = controller ?? SafeModeController.instance;
    return ListenableBuilder(
      listenable: safe,
      builder: (context, _) => AderaPage(
        title: context.t('safe.title'),
        heading: context.t('safe.heading'),
        subtitle: context.t('safe.subtitle'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FilledButton.icon(
            key: const Key('safe_try'),
            onPressed: () => quickExit(context),
            icon: const Icon(Icons.storefront_outlined),
            label: Text(context.t('safe.try_now')),
          ),
          gap(14),
          _Switch(
            k: 'safe_enabled',
            title: context.t('safe.open_in_shop'),
            subtitle: context.t('safe.open_in_shop_sub'),
            value: safe.enabled,
            onChanged: (v) => safe.update(enabled: v),
          ),
          _Section(context.t('safe.pin_heading')),
          RowCard(
            key: const Key('safe_pin'),
            icon: Icons.pin_outlined,
            title: safe.hasPin ? context.t('safe.change_pin') : context.t('safe.set_pin'),
            subtitle: context.t('safe.pin_sub'),
            onTap: () => showDialog<void>(context: context, builder: (_) => _SetPinDialog(safe: safe)),
          ),
          if (safe.hasPin) ...[
            _Switch(
              k: 'safe_require_pin',
              title: context.t('safe.require_pin'),
              subtitle: context.t('safe.require_pin_sub'),
              value: safe.requirePin,
              onChanged: (v) => safe.update(requirePin: v),
            ),
            TextButton(onPressed: safe.clearPin, child: Text(context.t('safe.remove_pin'))),
          ],
          Notice(context.t('safe.biometrics_note'), tone: Tone.lilac),
          _Section(context.t('safe.lock_heading')),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in SafeModeController.lockChoices)
              ChoiceChip(
                key: Key('safe_lock_$m'),
                label: Text(m == 0 ? context.t('safe.lock_off') : context.t('safe.lock_minutes', {'n': '$m'})),
                selected: safe.autoLockMinutes == m,
                onSelected: (_) => safe.update(autoLockMinutes: m),
              ),
          ]),
          gap(6),
          Text(context.t('safe.lock_sub'), style: const TextStyle(color: Palette.muted, fontSize: 13.5)),
          _Section(context.t('safe.privacy_heading')),
          _Switch(
            k: 'safe_switcher',
            title: context.t('safe.hide_switcher'),
            subtitle: context.t('safe.hide_switcher_sub'),
            value: safe.hideInAppSwitcher,
            onChanged: (v) => safe.update(hideInAppSwitcher: v),
          ),
          _Switch(
            k: 'safe_notifications',
            title: context.t('safe.hide_notifications'),
            subtitle: context.t('safe.hide_notifications_sub'),
            value: safe.hideNotifications,
            onChanged: (v) => safe.update(hideNotifications: v),
          ),
          gap(8),
          // Honest limits, always visible.
          Notice(context.t('safe.limits')),
        ]),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(top: 18, bottom: 8), child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)));
}

class _Switch extends StatelessWidget {
  const _Switch({required this.k, required this.title, required this.subtitle, required this.value, required this.onChanged});
  final String k;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Palette.line)),
          child: SwitchListTile(
            key: Key(k),
            value: value,
            onChanged: onChanged,
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(subtitle, style: const TextStyle(color: Palette.muted, fontSize: 13)),
          ),
        ),
      );
}

class _SetPinDialog extends StatefulWidget {
  const _SetPinDialog({required this.safe});
  final SafeModeController safe;
  @override
  State<_SetPinDialog> createState() => _SetPinDialogState();
}

class _SetPinDialogState extends State<_SetPinDialog> {
  final a = TextEditingController();
  final b = TextEditingController();
  String? error;

  Future<void> save() async {
    if (!SafeModeController.validPin(a.text)) return setState(() => error = context.t('safe.pin_rule'));
    if (a.text != b.text) return setState(() => error = context.t('safe.pin_mismatch'));
    await widget.safe.setPin(a.text);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(context.t('safe.set_pin')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(key: const Key('safe_pin_a'), controller: a, obscureText: true, keyboardType: TextInputType.number, maxLength: 6,
              decoration: InputDecoration(labelText: context.t('safe.pin_new'))),
          TextField(key: const Key('safe_pin_b'), controller: b, obscureText: true, keyboardType: TextInputType.number, maxLength: 6,
              decoration: InputDecoration(labelText: context.t('safe.pin_again'), errorText: error)),
          Text(context.t('safe.pin_different'), style: const TextStyle(fontSize: 12.5, color: Palette.muted)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('shop.cancel'))),
          FilledButton(key: const Key('safe_pin_save'), onPressed: save, child: Text(context.t('safe.save'))),
        ],
      );
}
