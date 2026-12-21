import 'dart:math' show min;

import 'package:beecount_business_ui/maintenance.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../widget/quick_billing_settings.dart';
import '../../shared/dialogs/app_dialogs.dart';
import '../../shared/scaffold/widgets/page_scaffold.dart';

const _path = 'assets/quick_billing';

class QuickBillingPreview extends StatelessWidget {
  const QuickBillingPreview(this.settings, {super.key});
  final QuickBillingSettings settings;
  @override
  Widget build(BuildContext context) {
    final actions = settings.visible;
    final tone =
        Theme.of(context).brightness == Brightness.dark ? 'dark' : 'light';
    final h = settings.height.toDouble();
    Widget cell(BillingShortcut action, double slot) {
      final home = action == BillingShortcut.home;
      final primary =
          !actions.contains(BillingShortcut.home) && action == actions.first;
      final file = home ? 'bee' : '${primary ? 'white' : tone}-${action.name}';
      final diameter = min(h * .76, slot * .89);
      final size = home
          ? min(h * .92, slot * .99)
          : primary
              ? diameter * .68
              : min(h * .62, slot * .81);
      return Expanded(
          child: Center(
              child: Stack(alignment: Alignment.center, children: [
        if (primary) Image.asset('$_path/circle.png', height: diameter),
        Image.asset('$_path/$file.png', height: size),
      ])));
    }

    return ExcludeSemantics(
        child: Container(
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
            child: SizedBox(
                width: settings.width.toDouble(),
                height: h,
                child: LayoutBuilder(builder: (context, constraints) {
                  final slot = constraints.maxWidth / actions.length;
                  return Stack(fit: StackFit.expand, children: [
                    // 864×336 @4x, with a fixed 22dp border on each side.
                    Image.asset('$_path/$tone-base.png',
                        scale: 4,
                        centerSlice: const Rect.fromLTRB(22, 22, 194, 62),
                        fit: BoxFit.fill),
                    FractionallySizedBox(
                        widthFactor: .92,
                        child: Row(textDirection: TextDirection.ltr, children: [
                          for (final action in actions) cell(action, slot)
                        ]))
                  ]);
                }))));
  }
}

class QuickBillingSettingsPage extends ConsumerWidget {
  const QuickBillingSettingsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return V4PageScaffold(
        body: Column(children: [
      BeePageHeader(title: l.quickWidgetSettings, leading: const BackButton()),
      Expanded(
          child: ref.watch(quickBillingSettingsProvider).when(
              skipLoadingOnReload: true,
              data: (value) => _Form(value),
              error: (_, __) => Center(
                  child: TextButton(
                      onPressed: () =>
                          ref.invalidate(quickBillingSettingsProvider),
                      child: Text(l.helpCenterRetry))),
              loading: () => const SizedBox.shrink()))
    ]));
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form(this.initial);
  final QuickBillingSettings initial;
  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  late int width = widget.initial.width;
  late int height = widget.initial.height;
  late final order = widget.initial.order.toList();
  late final hidden = widget.initial.hidden.toSet();
  bool saving = false;
  QuickBillingSettings get draft => QuickBillingSettings(
      width: width, height: height, order: order, hidden: hidden);

  void toggle(BillingShortcut action, bool enabled) {
    if (!enabled && hidden.length == order.length - 1) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(AppLocalizations.of(context).quickWidgetMinimum)));
      return;
    }
    setState(() {
      if (enabled) {
        hidden.remove(action);
      } else {
        hidden.add(action);
      }
    });
  }

  Future<void> save() async {
    if (saving) return;
    setState(() => saving = true);
    final l = AppLocalizations.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      await draft.save();
      container.invalidate(quickBillingSettingsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.commonSaved)));
        Navigator.pop(context);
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

  Widget shortcutRow(int index, AppLocalizations l) {
    final action = order[index];
    final (name, desc) = switch (action) {
      BillingShortcut.home => (l.quickWidgetHome, l.quickWidgetHomeDesc),
      BillingShortcut.camera => (l.quickWidgetCamera, l.shortcutCameraDesc),
      BillingShortcut.image => (l.quickWidgetImage, l.shortcutImageDesc),
      BillingShortcut.voice => (l.quickWidgetVoice, l.shortcutVoiceDesc)
    };
    final active = !hidden.contains(action);
    final soft = BeeCardTheme.of(context).soft;
    return Padding(
        key: ValueKey(action),
        padding: const EdgeInsets.fromLTRB(14, 5, 6, 5),
        child: Row(children: [
          Expanded(
              child: Opacity(
                  opacity: active ? 1 : .55,
                  child: Row(children: [
                    Container(
                        height: 36,
                        width: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: soft,
                            borderRadius: BorderRadius.circular(12)),
                        child: action == BillingShortcut.home
                            ? Image.asset('$_path/bee.png', height: 33)
                            : Image.asset('$_path/white-${action.name}.png',
                                height: 24,
                                color:
                                    Theme.of(context).colorScheme.onSurface)),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(name, style: const TextStyle(fontSize: 14)),
                          const SizedBox(height: 3),
                          Text(desc,
                              style: TextStyle(
                                  fontSize: 11,
                                  color: Theme.of(context).hintColor))
                        ]))
                  ]))),
          Semantics(
              label: name,
              child:
                  Switch(value: active, onChanged: (on) => toggle(action, on))),
          Semantics(
              label: '${l.quickWidgetDrag} $name',
              child: ReorderableDragStartListener(
                  index: index,
                  child: SizedBox(
                      width: 48,
                      height: 60,
                      child: ColoredBox(
                          color: Colors.transparent,
                          child: Center(
                              child: Container(
                                  width: 32,
                                  height: 38,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                      color: soft,
                                      borderRadius: BorderRadius.circular(10)),
                                  child: BeeLineIcon('GripVertical',
                                      size: 20,
                                      color: Theme.of(context).hintColor)))))))
        ]));
  }

  bool get changed =>
      width != widget.initial.width ||
      height != widget.initial.height ||
      !listEquals(order, widget.initial.order) ||
      !setEquals(hidden, widget.initial.hidden);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final small = Theme.of(context).textTheme.bodySmall;
    Widget dimension(String label, int value, int min, int max, int initial,
        ValueChanged<int> update) {
      void change(int next) => setState(() => update(next));
      return Column(children: [
        Row(children: [
          Expanded(child: Text(label)),
          Text('$value dp', style: small),
        ]),
        Slider(
            min: min.toDouble(),
            max: max.toDouble(),
            divisions: max - min,
            value: value.toDouble(),
            semanticFormatterCallback: (v) => '$label ${v.round()} dp',
            onChanged: (v) => change(v.round())),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('$min', style: small),
          TextButton(
              onPressed: () => change(initial),
              child: Text(l.quickWidgetDefault(initial))),
          Text('$max', style: small),
        ])
      ]);
    }

    return PopScope<void>(
        canPop: !saving && !changed,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop || saving) return;
          final discard = await AppDialog.confirm<bool>(context,
              title: l.quickWidgetDiscard, message: l.quickWidgetUnsaved);
          if (discard == true && context.mounted) Navigator.pop(context);
        },
        child: AbsorbPointer(
            absorbing: saving,
            child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  QuickBillingPreview(draft),
                  const SizedBox(height: 12),
                  BeeMaintenanceCard(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Column(children: [
                        dimension(
                            l.quickWidgetWidth,
                            width,
                            QuickBillingSettings.minWidth,
                            QuickBillingSettings.maxWidth,
                            QuickBillingSettings.defaultWidth,
                            (value) => width = value),
                        const Divider(height: 16),
                        dimension(
                            l.quickWidgetHeight,
                            height,
                            QuickBillingSettings.minHeight,
                            QuickBillingSettings.maxHeight,
                            QuickBillingSettings.defaultHeight,
                            (value) => height = value),
                      ])),
                  Row(children: [
                    Expanded(
                        child: Text(l.quickWidgetSort,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600))),
                    TextButton(
                        onPressed: () => setState(() {
                              width = QuickBillingSettings.defaultWidth;
                              height = QuickBillingSettings.defaultHeight;
                              hidden.clear();
                              order
                                ..clear()
                                ..addAll(BillingShortcut.values);
                            }),
                        child: Text(l.desktopIconReset))
                  ]),
                  Text(l.quickWidgetMove, style: small),
                  const SizedBox(height: 10),
                  BeeMaintenanceCard(
                      padding: EdgeInsets.zero,
                      child: ReorderableListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          buildDefaultDragHandles: false,
                          itemCount: order.length,
                          onReorder: (from, to) => setState(() {
                                order.insert(to > from ? to - 1 : to,
                                    order.removeAt(from));
                              }),
                          itemBuilder: (context, index) =>
                              shortcutRow(index, l))),
                  Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(l.quickWidgetHint, style: small)),
                  BeeButton(
                      label: l.desktopIconSave,
                      onPressed: save,
                      loading: saving)
                ])));
  }
}
