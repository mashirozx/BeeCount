import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../providers.dart';
import '../../../styles/tokens.dart';
import '../../../widget/desktop_widget_style.dart';
import '../../../widget/views/monthly_entry_view.dart';
import '../../shared/scaffold/widgets/page_scaffold.dart';
import '../appearance/bindings/theme_color_options.dart';
import '../personalize_page.dart';

Color widgetPreviewAccent(WidgetRef ref) {
  final override = ref.watch(widgetDynamicColorProvider)
      ? ref.watch(wallpaperAccentProvider).valueOrNull
      : ref.watch(widgetThemeColorProvider);
  return override ?? ref.watch(displaySkinPrimaryColorProvider);
}

MonthlyEntryView monthlyPreview(AppLocalizations l, bool dark, Color color) =>
    MonthlyEntryView(
        l: l,
        month: DateTime(2026, 12),
        amount: 3268.5,
        todayAmount: 128.5,
        currency: l.localeName.startsWith('zh') ? 'CNY' : 'USD',
        income: false,
        open: false,
        dark: dark,
        color: color);

class WidgetStylePage extends ConsumerStatefulWidget {
  const WidgetStylePage({super.key});
  @override
  ConsumerState<WidgetStylePage> createState() => _WidgetStylePageState();
}

class _WidgetStylePageState extends ConsumerState<WidgetStylePage> {
  WidgetMaterial? draft;
  void commit(double _) {
    if (draft == null) return;
    ref.read(widgetMaterialProvider.notifier).state = draft!;
    setState(() => draft = null);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final saved = ref.watch(widgetMaterialProvider);
    final value = draft ?? saved;
    final color = widgetPreviewAccent(ref);
    final dynamicAccent = ref.watch(widgetDynamicColorProvider);
    final selected = ref.watch(widgetThemeColorProvider);
    final label = dynamicAccent
        ? l.widgetDynamic
        : selected == null
            ? l.widgetThemeFollowApp
            : themeColorOptions(l)
                    .where((o) =>
                        BeeHsvColorPicker.hex(o.color) ==
                        BeeHsvColorPicker.hex(selected))
                    .firstOrNull
                    ?.label ??
                BeeHsvColorPicker.hex(selected);
    return V4PageScaffold(
        body: Column(children: [
      BeePageHeader(
          title: l.desktopWidgetSettings, leading: const BackButton()),
      Expanded(
          child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
            Container(
                height: 213,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(17),
                    gradient: const LinearGradient(
                        begin: Alignment(-.3, -1),
                        end: Alignment(.3, 1),
                        colors: [
                          Color(0xff7192ce),
                          Color(0xffbad0ec),
                          Color(0xffffd7bf),
                          Color(0xffab8bab),
                          Color(0xff394e86),
                          Color(0xff1c2d53)
                        ],
                        stops: [
                          0,
                          .3,
                          .53,
                          .55,
                          .74,
                          1
                        ])),
                child: SizedBox.square(
                    dimension: 177,
                    child: FittedBox(
                        child: WidgetMaterialScope(
                            material: value,
                            child: monthlyPreview(
                                l, BeeTokens.isDark(context), color))))),
            const SizedBox(height: 14),
            BeeSurface(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: BeeMenuRow(
                    title: l.widgetThemeColor,
                    subtitle: label,
                    leading: const BeeLineIcon('Palette'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      ThemeColorDot(color),
                      const SizedBox(width: 8),
                      const BeeLineIcon('ChevronRight', size: 16)
                    ]),
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                            builder: (_) => const PersonalizePage.widgets())))),
            const SizedBox(height: 14),
            BeeSurface(
                child: BeeMaterialControls(
                    opacity: value.opacity,
                    blur: value.frost,
                    transparencyLabel: l.appearanceCardTransparency,
                    blurLabel: l.appearanceCardBlur,
                    opaqueLabel: l.appearanceCardOpaque,
                    transparentLabel: l.appearanceCardTransparent,
                    blurOffLabel: l.appearanceCardBlurOff,
                    blurStrongLabel: l.appearanceCardBlurStrong,
                    resetLabel: l.appearanceCardMaterialReset,
                    onOpacityChanged: (v) => setState(
                        () => draft = (opacity: v, frost: value.frost)),
                    onBlurChanged: (v) => setState(
                        () => draft = (opacity: value.opacity, frost: v)),
                    onOpacityChangeEnd: commit,
                    onBlurChangeEnd: commit,
                    onReset: () {
                      draft = defaultWidgetMaterial;
                      commit(0);
                    })),
            const SizedBox(height: 12),
            Text(l.widgetMaterialHint,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).hintColor, height: 1.55))
          ]))
    ]));
  }
}
