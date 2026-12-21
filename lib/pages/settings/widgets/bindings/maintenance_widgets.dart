import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../../../../widget/desktop_widget_style.dart';
import '../widget_style_page.dart';
import '../../../../widget/widget_preview.dart';
import 'package:beecount_business_ui/maintenance.dart';
import 'package:beecount_ui/beecount_ui.dart';
import '../../../shared/scaffold/widgets/page_scaffold.dart';
import '../../../shared/dialogs/app_dialogs.dart';
import '../../data/bindings/maintenance_access.dart';

enum _WidgetCategoryFilter { all, flow, asset, habit }

/// All supported home-screen sizes, grouped by type with inline size switching.
class MaintenanceWidgetsControls extends ConsumerStatefulWidget {
  const MaintenanceWidgetsControls({super.key});

  @override
  ConsumerState<MaintenanceWidgetsControls> createState() =>
      _MaintenanceWidgetsControlsState();
}

class _MaintenanceWidgetsControlsState
    extends ConsumerState<MaintenanceWidgetsControls> {
  static const List<HWType> _orderedTypes = [
    HWType.glance,
    HWType.quickAdd,
    HWType.dashboard,
    HWType.netWorth,
    HWType.budget,
    HWType.recent,
    HWType.consumptionRhythm,
    HWType.beeTrail,
  ];

  bool _guideExpanded = true;
  _WidgetCategoryFilter _category = _WidgetCategoryFilter.all;
  bool _whiteStage = false;
  final Map<HWType, HWSize> _selectedSizes = {
    HWType.glance: HWSize.medium,
    HWType.quickAdd: HWSize.medium,
    HWType.dashboard: HWSize.large,
    HWType.netWorth: HWSize.medium,
    HWType.budget: HWSize.medium,
    HWType.recent: HWSize.medium,
    HWType.consumptionRhythm: HWSize.medium,
    HWType.beeTrail: HWSize.small,
  };

  List<HWType> get _visibleTypes => switch (_category) {
        _WidgetCategoryFilter.all => _orderedTypes,
        _WidgetCategoryFilter.flow => const [
            HWType.glance,
            HWType.dashboard,
            HWType.recent,
          ],
        _WidgetCategoryFilter.asset => const [
            HWType.netWorth,
            HWType.budget,
          ],
        _WidgetCategoryFilter.habit => const [
            HWType.quickAdd,
            HWType.consumptionRhythm,
            HWType.beeTrail,
          ],
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final redForIncome = ref.watch(incomeExpenseColorSchemeProvider);
    final dark = BeeTokens.isDark(context);
    final platform = ref.watch(maintenancePlatformProvider);
    final android = platform == TargetPlatform.android;
    final visibleTypes = _visibleTypes;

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
                  // 置顶可折叠添加指引（默认展开）
                  _buildAddGuideSection(context, l10n, platform),
                  SizedBox(height: 14.0.scaled(context, ref)),

                  if (android) ...[
                    BeeMaintenanceCard(
                      padding: EdgeInsets.zero,
                      child: BeeMenuRow(
                        title: l10n.desktopWidgetSettings,
                        leading:
                            const BeeLineIcon('SlidersHorizontal', size: 21),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                              builder: (_) => const WidgetStylePage()),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // 画廊标题与舞台底色切换
                  _buildGalleryHeader(context, l10n),
                  SizedBox(height: 8.0.scaled(context, ref)),

                  // 分类筛选标签
                  _buildCategoryFilters(l10n, android: android),
                  SizedBox(height: 10.0.scaled(context, ref)),

                  if (android &&
                      (_category == _WidgetCategoryFilter.all ||
                          _category == _WidgetCategoryFilter.habit)) ...[
                    BeeMaintenanceWidgetCard(
                        key: const ValueKey('widget-card-glass-launcher'),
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
                        key: const ValueKey('widget-card-quick-billing'),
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
                        action: const _PinButton(QuickBillingSettings.receiver),
                        footer: configure(l10n.quickWidgetSettings,
                            const QuickBillingSettingsPage(),
                            status:
                                l10n.quickWidgetCount(quick.visible.length))),
                    const SizedBox(height: 12),
                  ],
                  if (android &&
                      (_category == _WidgetCategoryFilter.all ||
                          _category == _WidgetCategoryFilter.flow)) ...[
                    BeeMaintenanceWidgetCard(
                        key: const ValueKey('widget-card-monthly-entry'),
                        whiteStage: _whiteStage,
                        title: l10n.monthlyEntryTitle,
                        subtitle: l10n.monthlyEntryDesc,
                        sizeLabel: l10n.widgetSizeSmall,
                        previewSize: WidgetSpec.glanceSmall.logicalSize,
                        preview: monthlyPreview(l10n, dark, primaryColor),
                        action: _PinButton(WidgetSpec
                            .glanceSmall.androidExtraClassNames.single)),
                    const SizedBox(height: 12),
                  ],
                  // 按 8 类聚合的组件卡片（支持卡内切尺寸）
                  for (var i = 0; i < visibleTypes.length; i++) ...[
                    _galleryCard(
                      l10n,
                      visibleTypes[i],
                      android: android,
                      color: primaryColor,
                      dark: dark,
                      redForIncome: redForIncome,
                    ),
                    if (i != visibleTypes.length - 1)
                      SizedBox(height: 12.0.scaled(context, ref)),
                  ],
                  SizedBox(height: 16.0.scaled(context, ref)),

                  // 快捷记账说明
                  _buildQuickEntrySection(l10n),
                  SizedBox(height: 12.0.scaled(context, ref)),

                  // 说明文字
                  _buildDescriptionSection(l10n),
                  SizedBox(height: 12.0.scaled(context, ref)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------
  // 置顶添加指引
  // -------------------------------------------------------------------

  Widget _buildAddGuideSection(
    BuildContext context,
    AppLocalizations l10n,
    TargetPlatform platform,
  ) {
    final isIOS = platform == TargetPlatform.iOS;
    return BeeMaintenanceGuide(
      key: const ValueKey('widget-add-guide'),
      title: l10n.howToAddWidget,
      highlighted: true,
      collapsible: true,
      expanded: _guideExpanded,
      onToggle: () => setState(() => _guideExpanded = !_guideExpanded),
      toggleLabel:
          _guideExpanded ? l10n.widgetGuideCollapse : l10n.widgetGuideExpand,
      steps: isIOS
          ? [
              l10n.iosWidgetStep1,
              l10n.iosWidgetStep2,
              l10n.iosWidgetStep3,
              l10n.iosWidgetStep4,
            ]
          : [
              l10n.androidWidgetStep1,
              l10n.androidWidgetStep2,
              l10n.androidWidgetStep3,
              l10n.androidWidgetStep4,
            ],
      tip: isIOS ? null : l10n.widgetAndroidRomTip,
    );
  }

  // -------------------------------------------------------------------
  // 组件库画廊标题、分类筛选与底色切换
  // -------------------------------------------------------------------

  Widget _buildGalleryHeader(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.0.scaled(context, ref)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Text(
                  l10n.widgetGalleryTitle,
                  style: TextStyle(
                    fontSize: 18.0.scaled(context, ref),
                    fontWeight: FontWeight.w700,
                    color: BeeTokens.textPrimary(context),
                  ),
                ),
                _buildStageToggle(context, l10n),
              ],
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

  Widget _buildStageToggle(BuildContext context, AppLocalizations l10n) {
    final cards = BeeCardTheme.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Container(
        key: const ValueKey('widget-stage-toggle'),
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: cards.soft,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _stageOption(
              context,
              key: const ValueKey('widget-stage-wallpaper'),
              label: l10n.widgetStageWallpaper,
              selected: !_whiteStage,
              isDark: isDark,
              surface: cards.surface,
              onTap: () => setState(() => _whiteStage = false),
            ),
            _stageOption(
              context,
              key: const ValueKey('widget-stage-white'),
              label: l10n.widgetStageWhite,
              selected: _whiteStage,
              isDark: isDark,
              surface: cards.surface,
              onTap: () => setState(() => _whiteStage = true),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stageOption(
    BuildContext context, {
    required Key key,
    required String label,
    required bool selected,
    required bool isDark,
    required Color surface,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: selected
              ? BoxDecoration(
                  color: isDark ? const Color(0xFF363E47) : surface,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: isDark
                      ? null
                      : const [
                          BoxShadow(
                            color: Color(0x14000000),
                            blurRadius: 3,
                            offset: Offset(0, 1),
                          ),
                        ],
                )
              : null,
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.35,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? theme.colorScheme.onSurface : theme.hintColor,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryFilters(AppLocalizations l10n, {required bool android}) {
    final items = <(_WidgetCategoryFilter, Key, String)>[
      (
        _WidgetCategoryFilter.all,
        const ValueKey('widget-filter-all'),
        '${l10n.widgetCategoryAll} (${_orderedTypes.length + (android ? 2 : 0)})',
      ),
      (
        _WidgetCategoryFilter.flow,
        const ValueKey('widget-filter-flow'),
        l10n.widgetCategoryFlow,
      ),
      (
        _WidgetCategoryFilter.asset,
        const ValueKey('widget-filter-asset'),
        l10n.widgetCategoryAsset,
      ),
      (
        _WidgetCategoryFilter.habit,
        const ValueKey('widget-filter-habit'),
        l10n.widgetCategoryHabit,
      ),
    ];
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 2.0.scaled(context, ref)),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (filter, key, label) in items)
            BeeChoiceChip(
              key: key,
              compact: true,
              label: label,
              selected: _category == filter,
              onSelected: (_) => setState(() => _category = filter),
            ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------
  // 聚合组件卡片
  // -------------------------------------------------------------------

  Widget _galleryCard(
    AppLocalizations l,
    HWType type, {
    required bool android,
    required Color color,
    required bool dark,
    required bool redForIncome,
  }) {
    final specs = WidgetSpec.catalog.where((s) => s.type == type).toList();
    final selectedSize = _selectedSizes[type];
    final selectedIndex = specs.indexWhere((s) => s.size == selectedSize);
    final effectiveIndex = selectedIndex >= 0 ? selectedIndex : 0;
    final spec = specs[effectiveIndex];

    final (title, subtitle) = switch (type) {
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
    final size = spec.canvasSize(android: android);
    return BeeMaintenanceWidgetCard(
      key: ValueKey('widget-card-${type.name}'),
      action: android ? _PinButton(spec.androidPinProvider) : null,
      title: title,
      subtitle: subtitle,
      sizeLabel: _sizeLabel(l, spec.size),
      sizeOptions: [for (final s in specs) _sizeLabel(l, s.size)],
      selectedSizeIndex: effectiveIndex,
      onSizeSelected: specs.length > 1
          ? (idx) => setState(() => _selectedSizes[type] = specs[idx].size)
          : null,
      previewSize: size,
      preview: buildWidgetPreview(
        spec: spec,
        canvas: size,
        l: l,
        dark: dark,
        themeColor: color,
        redForIncome: redForIncome,
      ),
      hotzoneHint: _hotzoneHint(l, type),
      gridLabel: l.widgetGridLabel(_gridText(spec.size)),
      whiteStage: _whiteStage,
    );
  }

  String _sizeLabel(AppLocalizations l, HWSize size) => switch (size) {
        HWSize.small => l.widgetSizeSmall,
        HWSize.medium => l.widgetSizeMedium,
        HWSize.large => l.widgetSizeLarge,
      };

  String _gridText(HWSize size) => switch (size) {
        HWSize.small => '2×2',
        HWSize.medium => '4×2',
        HWSize.large => '4×4',
      };

  String _hotzoneHint(AppLocalizations l, HWType type) => switch (type) {
        HWType.glance => l.widgetHotzoneGlance,
        HWType.quickAdd => l.widgetHotzoneQuickAdd,
        HWType.dashboard => l.widgetHotzoneDashboard,
        HWType.netWorth => l.widgetHotzoneNetWorth,
        HWType.budget => l.widgetHotzoneBudget,
        HWType.recent => l.widgetHotzoneRecent,
        HWType.consumptionRhythm => l.widgetHotzoneRhythm,
        HWType.beeTrail => l.widgetHotzoneBeeTrail,
      };

  Widget _buildQuickEntrySection(AppLocalizations l10n) {
    return BeeMaintenanceInfo(
      title: l10n.widgetQuickEntryTitle,
      message: l10n.widgetQuickEntryDesc,
      icon: const BeeLineIcon('MousePointerClick', size: 22),
    );
  }

  Widget _buildDescriptionSection(AppLocalizations l10n) => BeeMaintenanceInfo(
        title: l10n.aboutWidget,
        message: l10n.widgetDescription,
        icon: const BeeLineIcon('Info', size: 22),
      );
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
