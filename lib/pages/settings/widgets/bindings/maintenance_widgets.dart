import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers.dart';
import '../../../../styles/tokens.dart';
import '../../../../utils/ui_scale_extensions.dart';
import '../../../../widget/glass_launcher_settings.dart';
import '../glass_launcher_settings_page.dart';
import '../quick_billing_settings_page.dart';
import '../../../../widget/quick_billing_settings.dart';
import '../../../../widget/widget_spec.dart';
import 'package:flutter/services.dart';
import '../../../../widget/desktop_widget_style.dart';
import '../widget_style_page.dart';
import '../../../shared/dialogs/app_dialogs.dart';
import '../../../../widget/widget_preview.dart';
import 'package:beecount_business_ui/maintenance.dart';
import 'package:beecount_ui/beecount_ui.dart';
import '../../../shared/scaffold/widgets/page_scaffold.dart';
import '../../data/bindings/maintenance_access.dart';

/// All supported home-screen sizes, rendered with the same cards as the launcher.
class MaintenanceWidgetsControls extends ConsumerWidget {
  const MaintenanceWidgetsControls({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);

    final redForIncome = ref.watch(incomeExpenseColorSchemeProvider);
    final dark = BeeTokens.isDark(context);
    final android =
        ref.watch(maintenancePlatformProvider) == TargetPlatform.android;

    final primaryColor = android
        ? widgetPreviewAccent(ref)
        : ref.watch(displaySkinPrimaryColorProvider);
    final icon = android
        ? ref.watch(glassLauncherSettingsProvider).valueOrNull ??
            const GlassLauncherSettings()
        : const GlassLauncherSettings();
    final quick = android
        ? ref.watch(quickBillingSettingsProvider).valueOrNull ??
            const QuickBillingSettings()
        : const QuickBillingSettings();
    Widget configure(String label, Widget page, {String? status}) => Semantics(
        label: label,
        child: InkWell(
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => page)),
            child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Row(children: [
                  const BeeLineIcon('SlidersHorizontal', size: 20),
                  const SizedBox(width: 10),
                  Expanded(child: Text(l10n.commonConfigure)),
                  if (status != null)
                    Text(status, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(width: 8),
                  const BeeLineIcon('ChevronRight', size: 16)
                ]))));
    return WidgetMaterialScope(
        material:
            android ? ref.watch(widgetMaterialProvider) : defaultWidgetMaterial,
        child: V4PageScaffold(
          body: Column(
            children: [
              BeePageHeader(
                title: l10n.widgetManagement,
                subtitle: l10n.widgetManagementDesc,
                leading: const BackButton(),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.0.scaled(context, ref),
                    vertical: 8.0.scaled(context, ref),
                  ),
                  children: [
                    if (android) ...[
                      BeeMaintenanceCard(
                        padding: EdgeInsets.zero,
                        child: BeeMenuRow(
                            title: l10n.desktopWidgetSettings,
                            leading: const BeeLineIcon('SlidersHorizontal',
                                size: 21),
                            onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                    builder: (_) => const WidgetStylePage()))),
                      ),
                      const SizedBox(height: 16),
                    ],
                    _buildGalleryHeader(context, ref, l10n),
                    SizedBox(height: 10.0.scaled(context, ref)),

                    if (android) ...[
                      BeeMaintenanceWidgetCard(
                          title: l10n.desktopIconTitle,
                          subtitle: l10n.desktopIconDesc,
                          sizeLabel: l10n.widgetIconSizeLabel,
                          previewSize: Size.square(icon.size.toDouble()),
                          fullWidthPreview: true,
                          preview: GlassLauncherPreview(icon),
                          footer: configure(l10n.desktopIconSettings,
                              const DesktopWidgetSettingsPage()),
                          action: const _PinButton(
                              'com.tntlikely.beecount.GlassLauncherWidgetProvider')),
                      const SizedBox(height: 12),
                      BeeMaintenanceWidgetCard(
                          title: l10n.widgetQuickEntryTitle,
                          subtitle:
                              quick.visible.contains(BillingShortcut.home) &&
                                      quick.visible.length > 1
                                  ? l10n.quickWidgetDesc
                                  : l10n.quickWidgetSimple,
                          sizeLabel: l10n.quickWidgetHorizontal,
                          previewSize: Size(
                              quick.width.toDouble(), quick.height.toDouble()),
                          fullWidthPreview: true,
                          preview: QuickBillingPreview(quick),
                          action:
                              const _PinButton(QuickBillingSettings.receiver),
                          footer: configure(l10n.quickWidgetSettings,
                              const QuickBillingSettingsPage(),
                              status:
                                  l10n.quickWidgetCount(quick.visible.length))),
                      const SizedBox(height: 12),
                      BeeMaintenanceWidgetCard(
                          title: l10n.monthlyEntryTitle,
                          subtitle: l10n.monthlyEntryDesc,
                          sizeLabel: l10n.widgetSizeSmall,
                          previewSize: WidgetSpec.glanceSmall.logicalSize,
                          preview: monthlyPreview(l10n, dark, primaryColor),
                          action: _PinButton(WidgetSpec
                              .glanceSmall.androidExtraClassNames.single)),
                      const SizedBox(height: 12),
                    ],
                    for (final spec in WidgetSpec.catalog) ...[
                      _galleryCard(l10n, spec,
                          android: android,
                          color: primaryColor,
                          dark: dark,
                          redForIncome: redForIncome),
                      if (spec != WidgetSpec.catalog.last)
                        SizedBox(height: 12.0.scaled(context, ref)),
                    ],
                    SizedBox(height: 20.0.scaled(context, ref)),

                    // 添加指引
                    _buildAddGuideSection(context, ref, l10n),
                    SizedBox(height: 16.0.scaled(context, ref)),

                    // 快捷记账说明
                    _buildQuickEntrySection(context, ref, l10n),
                    SizedBox(height: 16.0.scaled(context, ref)),

                    // 说明文字
                    _buildDescriptionSection(context, ref, l10n),
                  ],
                ),
              ),
            ],
          ),
        ));
  }

  // -------------------------------------------------------------------
  // 组件库画廊
  // -------------------------------------------------------------------

  Widget _buildGalleryHeader(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.0.scaled(context, ref)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.widgetGalleryTitle,
            style: TextStyle(
              fontSize: 18.0.scaled(context, ref),
              fontWeight: FontWeight.w700,
              color: BeeTokens.textPrimary(context),
            ),
          ),
          SizedBox(height: 4.0.scaled(context, ref)),
          Text(
            l10n.widgetGalleryDesc,
            style: TextStyle(
              fontSize: 12.5.scaled(context, ref),
              color: BeeTokens.textTertiary(context),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _galleryCard(
    AppLocalizations l,
    WidgetSpec spec, {
    required bool android,
    required Color color,
    required bool dark,
    required bool redForIncome,
  }) {
    final (title, subtitle) = switch (spec.type) {
      HWType.glance => (l.widgetGalleryGlanceTitle, l.widgetGalleryGlanceDesc),
      HWType.netWorth => (l.accountTotalBalance, l.widgetGalleryNetWorthDesc),
      HWType.quickAdd => (
          l.widgetGalleryQuickAddTitle,
          l.widgetGalleryQuickAddDesc
        ),
      HWType.budget => (l.budgetMonthlyBudget, l.widgetGalleryBudgetDesc),
      HWType.recent => (l.widgetRecentTransactions, l.widgetGalleryRecentDesc),
      HWType.dashboard => (
          l.widgetGalleryDashboardTitle,
          l.widgetGalleryDashboardDesc
        ),
      HWType.consumptionRhythm => (
          l.widgetConsumptionRhythmTitle,
          l.widgetGalleryConsumptionRhythmDesc
        ),
      HWType.beeTrail => (l.widgetBeeTrailTitle, l.widgetGalleryBeeTrailDesc),
    };
    final sizeLabel = switch (spec.size) {
      HWSize.small => l.widgetSizeSmall,
      HWSize.medium => l.widgetSizeMedium,
      HWSize.large => l.widgetSizeLarge,
    };
    final size = spec.canvasSize(android: android);
    return BeeMaintenanceWidgetCard(
        title: title,
        action: android ? _PinButton(spec.androidPinProvider) : null,
        subtitle: subtitle,
        sizeLabel: sizeLabel,
        previewSize: size,
        preview: buildWidgetPreview(
            spec: spec,
            canvas: size,
            l: l,
            dark: dark,
            themeColor: color,
            redForIncome: redForIncome));
  }

  Widget _buildAddGuideSection(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) {
    return BeeMaintenanceGuide(
        title: l10n.howToAddWidget,
        steps: ref.watch(maintenancePlatformProvider) == TargetPlatform.iOS
            ? [
                l10n.iosWidgetStep1,
                l10n.iosWidgetStep2,
                l10n.iosWidgetStep3,
                l10n.iosWidgetStep4
              ]
            : [
                l10n.androidWidgetStep1,
                l10n.androidWidgetStep2,
                l10n.androidWidgetStep3,
                l10n.androidWidgetStep4
              ]);
  }

  Widget _buildQuickEntrySection(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) {
    return BeeMaintenanceInfo(
        title: l10n.widgetQuickEntryTitle,
        message: l10n.widgetQuickEntryDesc,
        icon: const BeeLineIcon('MousePointerClick', size: 22));
  }

  Widget _buildDescriptionSection(
          BuildContext context, WidgetRef ref, AppLocalizations l10n) =>
      BeeMaintenanceInfo(
          title: l10n.aboutWidget,
          message: l10n.widgetDescription,
          icon: const BeeLineIcon('Info', size: 22));
}

class _PinButton extends StatelessWidget {
  const _PinButton(this.receiver);
  final String receiver;
  static const channel = MethodChannel('beecount/desktopWidgets');
  Future<void> request(BuildContext context) async {
    final l = AppLocalizations.of(context);
    try {
      // A true result means the launcher accepted the request, not that the user confirmed.
      if (await channel.invokeMethod<bool>('pin', receiver) == true) return;
    } on PlatformException {
      // OEM policy or unsupported launcher.
    } on MissingPluginException {
      // No pinning bridge.
    }
    if (context.mounted) {
      await AppDialog.info<void>(context,
          title: l.howToAddWidget, message: l.widgetPinManual);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final dark = BeeTokens.isDark(context);
    return Semantics(
        button: true,
        child: InkWell(
            onTap: () => request(context),
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 4),
                          decoration: BoxDecoration(
                              color: color.withValues(alpha: .17),
                              borderRadius: BorderRadius.circular(8)),
                          child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    BeeLineIcon('Plus', size: 12, color: color),
                                    const SizedBox(width: 3),
                                    Text(AppLocalizations.of(context).widgetPin,
                                        maxLines: 1,
                                        style: TextStyle(
                                            fontSize: 10,
                                            height: 1.4,
                                            fontWeight: FontWeight.w600,
                                            color: Color.lerp(
                                                color,
                                                dark
                                                    ? Colors.white
                                                    : Colors.black,
                                                dark ? .48 : .62)))
                                  ])))
                    ]))));
  }
}
