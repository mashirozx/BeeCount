import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/theme_providers.dart';
import '../../widget/desktop_widget_style.dart';
import '../shared/scaffold/widgets/page_scaffold.dart';
import 'appearance/bindings/theme_color_options.dart';
import 'appearance/widgets/theme_color_dialog.dart';
import '../../styles/header_skins.dart';
import 'header_skin_page.dart';

// Compatibility with original imports.
final headerStyleProvider = StateProvider<String>((ref) => 'primary');

class PersonalizePage extends ConsumerStatefulWidget {
  const PersonalizePage({super.key}) : forWidgets = false;
  const PersonalizePage.widgets({super.key}) : forWidgets = true;
  final bool forWidgets;
  @override
  ConsumerState<PersonalizePage> createState() => _PersonalizePageState();
}

class _PersonalizePageState extends ConsumerState<PersonalizePage> {
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void select(Color color, {bool remember = true}) {
    if (widget.forWidgets) {
      ref.read(widgetDynamicColorProvider.notifier).state = false;
      ref.read(widgetThemeColorProvider.notifier).state = color;
      return;
    }
    if (headerSkinById(ref.read(effectiveHeaderSkinProvider))
            ?.hasFixedPalette ??
        false) {
      return;
    }
    ref.read(primaryColorProvider.notifier).state = color;
    // Original presets remember user choice; custom confirms write primary only.
    if (remember) ref.read(userChosenPrimaryProvider.notifier).state = color;
  }

  Future<void> custom() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final color = await showDialog<Color>(
        context: context,
        barrierColor: Colors.black.withValues(alpha: .26),
        builder: (_) => const ThemeColorDialog());
    if (mounted && color != null) {
      // Persist the same RGB bytes shown by the HSV preview.
      final rgb =
          int.parse(BeeHsvColorPicker.hex(color).substring(1), radix: 16);
      select(Color(0xff000000 | rgb), remember: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final primary = widget.forWidgets
        ? ref.watch(displaySkinPrimaryColorProvider)
        : ref.watch(primaryColorProvider);
    final dynamicAccent =
        widget.forWidgets && ref.watch(widgetDynamicColorProvider);
    final wallpaper =
        widget.forWidgets ? ref.watch(wallpaperAccentProvider) : null;
    final selected =
        widget.forWidgets ? ref.watch(widgetThemeColorProvider) : primary;
    final skin = headerSkinById(ref.watch(effectiveHeaderSkinProvider));
    final locked = !widget.forWidgets && (skin?.hasFixedPalette ?? false);
    final options = themeColorOptions(l);
    return V4PageScaffold(
        body: Column(children: [
      BeePageHeader(
          title: widget.forWidgets ? l.widgetThemeColor : l.personalizeTitle,
          leading: const BackButton()),
      Expanded(
          child: ListView(
              controller: scroll,
              padding: const EdgeInsets.all(17),
              children: [
            if (widget.forWidgets) ...[
              BeeSurface(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(children: [
                  BeeMenuRow(
                    divider: true,
                    title: l.widgetThemeFollowApp,
                    subtitle: l.widgetThemeFollowAppHint,
                    leading: const BeeLineIcon('SunMoon'),
                    selected: selected == null && !dynamicAccent,
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      ThemeColorDot(primary),
                      if (selected == null && !dynamicAccent) ...[
                        const SizedBox(width: 8),
                        const BeeLineIcon('Check', size: 18)
                      ],
                    ]),
                    onTap: () {
                      ref.read(widgetDynamicColorProvider.notifier).state =
                          false;
                      ref.read(widgetThemeColorProvider.notifier).state = null;
                    },
                  ),
                  BeeMenuRow(
                      title: l.widgetDynamic,
                      subtitle: dynamicAccent &&
                              wallpaper?.valueOrNull == null &&
                              wallpaper?.isLoading != true
                          ? l.widgetDynamicFallback
                          : l.widgetDynamicHint,
                      leading: const BeeLineIcon('Images'),
                      selected: dynamicAccent,
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        ThemeColorDot(wallpaper?.valueOrNull ?? primary),
                        if (dynamicAccent) ...[
                          const SizedBox(width: 8),
                          const BeeLineIcon('Check', size: 18)
                        ]
                      ]),
                      onTap: () {
                        ref.read(widgetThemeColorProvider.notifier).state =
                            null;
                        ref.read(widgetDynamicColorProvider.notifier).state =
                            true;
                      })
                ]),
              ),
              const SizedBox(height: 16),
            ],
            if (locked) ...[
              BeeSurface(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                    BeeStatus(
                        label: l.personalizeLockedBySkin(skin!.nameOf(l)),
                        icon: const BeeLineIcon('Lock'),
                        tone: BeeTone.warning),
                    const SizedBox(height: 8),
                    Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                            onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                    builder: (_) => const HeaderSkinPage())),
                            child: Text(l.personalizeFixedSkinAction))),
                  ])),
              const SizedBox(height: 16),
            ],
            BeeSurface(
                child: BeeColorPalette<String>(
                    items: [
                  for (final option in options)
                    BeeColorOption(
                        value: BeeHsvColorPicker.hex(option.color),
                        color: option.color,
                        label: option.label)
                ],
                    value:
                        selected == null ? '' : BeeHsvColorPicker.hex(selected),
                    showLabels: true,
                    onChanged: locked
                        ? null
                        : (hex) => select(options
                            .firstWhere((option) =>
                                BeeHsvColorPicker.hex(option.color) == hex)
                            .color))),
            const SizedBox(height: 16),
            Semantics(
                enabled: !locked,
                child: Opacity(
                    opacity: locked ? .42 : 1,
                    child: BeeSurface(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: BeeMenuRow(
                            title: l.personalizeCustomColor,
                            subtitle:
                                BeeHsvColorPicker.hex(selected ?? primary),
                            leading: const BeeLineIcon('Palette'),
                            onTap: locked ? null : custom)))),
          ])),
    ]));
  }
}

class ThemeColorDot extends StatelessWidget {
  const ThemeColorDot(this.color, {super.key});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            border: Border.all(color: Theme.of(context).dividerColor)),
      );
}
