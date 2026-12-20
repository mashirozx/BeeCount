import 'package:beecount_business_ui/maintenance.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../widget/glass_launcher_settings.dart';
import '../../shared/scaffold/widgets/page_scaffold.dart';

class GlassLauncherPreview extends StatelessWidget {
  const GlassLauncherPreview(this.settings, {super.key});
  final GlassLauncherSettings settings;

  // The launcher label follows the device, even with an in-app language override.
  String _launcherLabel(BuildContext context) {
    final locale = basicLocaleListResolution(
        View.of(context).platformDispatcher.locales,
        AppLocalizations.supportedLocales);
    final l = lookupAppLocalizations(locale);
    return locale.languageCode == 'zh' ? l.desktopIconLabel : l.appName;
  }

  @override
  Widget build(BuildContext context) => Container(
      height: 126,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xffa8c8ea),
                Color(0xff786f94),
                Color(0xff354364)
              ])),
      child: Transform.translate(
          offset: Offset(0, settings.offset.toDouble()),
          child: SizedBox.square(
              dimension: 86,
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                        child: Image.asset('assets/icon/glass_widget.png',
                            width: settings.size.toDouble(),
                            height: settings.size.toDouble(),
                            fit: BoxFit.contain,
                            excludeFromSemantics: true)),
                    if (settings.show) ...[
                      SizedBox(height: settings.gap.toDouble()),
                      Text(_launcherLabel(context),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: settings.text.toDouble(),
                              height: 1.2,
                              shadows: [
                                if (settings.shadow != 0)
                                  Shadow(
                                      color: const [
                                        Colors.transparent,
                                        Color(0x38000000),
                                        Color(0x73000000),
                                        Color(0xaa000000)
                                      ][settings.shadow],
                                      blurRadius: 4,
                                      offset: Offset(0, 1))
                              ]))
                    ]
                  ]))));
}

class DesktopWidgetSettingsPage extends ConsumerWidget {
  const DesktopWidgetSettingsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return V4PageScaffold(
        body: Column(children: [
      BeePageHeader(title: l.desktopIconSettings, leading: const BackButton()),
      Expanded(
          child: ref.watch(glassLauncherSettingsProvider).when(
                data: (settings) => _IconForm(initial: settings),
                loading: () => const Align(
                    alignment: Alignment.topCenter,
                    child: LinearProgressIndicator()),
                error: (_, __) => Center(
                    child: TextButton(
                        onPressed: () =>
                            ref.invalidate(glassLauncherSettingsProvider),
                        child: Text(l.helpCenterRetry))),
              ))
    ]));
  }
}

class _IconForm extends ConsumerStatefulWidget {
  const _IconForm({required this.initial});
  final GlassLauncherSettings initial;
  @override
  ConsumerState<_IconForm> createState() => _IconFormState();
}

class _IconFormState extends ConsumerState<_IconForm> {
  late int size = widget.initial.size,
      text = widget.initial.text,
      gap = widget.initial.gap,
      offset = widget.initial.offset,
      shadow = widget.initial.shadow;
  late bool show = widget.initial.show;
  bool saving = false;
  GlassLauncherSettings get draft => GlassLauncherSettings(
      size: size,
      text: text,
      gap: gap,
      show: show,
      offset: offset,
      shadow: shadow);

  Future<void> save() async {
    if (saving) return;
    setState(() => saving = true);
    final container = ProviderScope.containerOf(context, listen: false);
    final l = AppLocalizations.of(context);
    try {
      await draft.save();
      container.invalidate(glassLauncherSettingsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.commonSaved)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.desktopIconSaveFailed)));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    Widget slider(String title, int value, String unit, int min, int max,
            ValueChanged<int>? change) =>
        Column(children: [
          Row(children: [
            Expanded(child: Text(title)),
            Text('$value $unit', style: Theme.of(context).textTheme.bodySmall)
          ]),
          Slider(
              value: value.toDouble(),
              min: min.toDouble(),
              max: max.toDouble(),
              divisions: max - min,
              semanticFormatterCallback: (v) => '$title ${v.round()} $unit',
              onChanged: change == null
                  ? null
                  : (v) => setState(() => change(v.round())))
        ]);
    return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          GlassLauncherPreview(draft),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: Text(l.desktopIconGroup,
                    style: const TextStyle(fontWeight: FontWeight.w600))),
            TextButton(
                onPressed: () => setState(() {
                      const defaults = GlassLauncherSettings();
                      size = defaults.size;
                      text = defaults.text;
                      gap = defaults.gap;
                      offset = defaults.offset;
                      shadow = defaults.shadow;
                      show = defaults.show;
                    }),
                child: Text(l.desktopIconReset))
          ]),
          BeeMaintenanceCard(
              child: Column(children: [
            slider(l.desktopIconSize, size, 'dp', 32, 76, (v) => size = v),
            const Divider(),
            slider(
                l.desktopIconOffset, offset, 'dp', -12, 16, (v) => offset = v),
            const Divider(),
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.desktopIconShowLabel,
                    style: Theme.of(context).textTheme.bodyMedium),
                value: show,
                onChanged: (v) => setState(() => show = v)),
            const Divider(),
            slider(l.desktopIconTextSize, text, 'sp', 9, 18,
                show ? (v) => text = v : null),
            const Divider(),
            slider(l.desktopIconGap, gap, 'dp', 0, 16,
                show ? (v) => gap = v : null),
            const Divider(),
            Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(l.desktopIconShadow)),
            const SizedBox(height: 8),
            SizedBox(
                width: double.infinity,
                child: SegmentedButton<int>(
                    showSelectedIcon: false,
                    style: SegmentedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        selectedBackgroundColor:
                            Theme.of(context).colorScheme.primary,
                        selectedForegroundColor:
                            Theme.of(context).colorScheme.onPrimary),
                    segments: [
                      ButtonSegment(value: 0, label: Text(l.desktopShadowOff)),
                      ButtonSegment(value: 1, label: Text(l.desktopShadowLow)),
                      ButtonSegment(
                          value: 2, label: Text(l.desktopShadowMedium)),
                      ButtonSegment(value: 3, label: Text(l.desktopShadowHigh)),
                    ],
                    selected: {shadow},
                    onSelectionChanged: show
                        ? (v) => setState(() => shadow = v.single)
                        : null)),
          ])),
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(l.desktopIconHint,
                  style: Theme.of(context).textTheme.bodySmall)),
          BeeButton(
              label: l.desktopIconSave,
              loading: saving,
              onPressed: saving ? null : save)
        ]);
  }
}
