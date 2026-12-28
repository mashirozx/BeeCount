import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../providers/github_community_provider.dart';
import '../../../providers/skin_frame_rate_provider.dart';
import '../../../providers/skin_preferences_provider.dart';
import '../../../providers/theme_providers.dart';
import '../../../skins/premium_skins.dart';
import '../../../styles/header_skins.dart';
import '../../../styles/header_skins/skin_frame_pacing.dart';
import '../../../styles/header_skins/skin_preferences.dart';
import '../../../styles/header_skins/starry_night.dart';
import '../../../styles/header_skins/starry_night_settings.dart';
import '../github_community_page.dart';
import '../support/bindings/support_platform.dart';
import '../../shared/appearance/skin_animation_scope.dart';
import 'bindings/skin_choices.dart';
import 'skin_store_actions.dart';
import 'skin_trial_page.dart';

String activeSkinId(String freeId, PremiumSkins runtime) =>
    runtime.selectedSkin?.id ?? headerSkinById(freeId)?.id ?? kHeaderSkinNone;

String skinAdjustmentTitle(BuildContext context) =>
    skinText(context, '皮肤调节', 'Skin settings');

Future<void> showSkinEditor(BuildContext context, String id,
    {required bool editingActive}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    enableDrag: false,
    backgroundColor: BeeCardTheme.of(context).overlay,
    constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .9, maxWidth: 560),
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
    builder: (_) => SkinEditor(skinId: id, editingActive: editingActive),
  );
}

class SkinEditor extends ConsumerStatefulWidget {
  const SkinEditor({
    super.key,
    required this.skinId,
    required this.editingActive,
  });

  final String skinId;
  final bool editingActive;

  @override
  ConsumerState<SkinEditor> createState() => _SkinEditorState();
}

enum _SkinSection { material, motion, light }

class _SkinEditorState extends ConsumerState<SkinEditor> {
  late final pack =
      ref.read(premiumSkinsProvider).collectionForSkin(widget.skinId);
  late final paid = pack?.skin(widget.skinId);
  late final free = headerSkinById(widget.skinId);
  late final _spec = free?.preferenceSpec ?? const SkinPreferenceSpec();
  late var _sceneDraft = (_spec.hasLocalPreferences
          ? ref.read(skinPreferencesProvider(widget.skinId))?.scene
          : null) ??
      _spec.defaults.scene;
  late var _draft = _initialDraft();

  SkinAppearance _initialDraft() {
    if (paid != null) {
      return ref.read(premiumSkinsProvider).appearanceFor(widget.skinId);
    }
    final material = ref.read(effectiveSkinMaterialProvider(widget.skinId));
    return SkinAppearance(
      skinId: widget.skinId,
      transparency: material.transparency,
      blur: material.blur,
      animated: ref.read(skinAnimationEnabledProvider),
    );
  }

  bool get _starry => widget.skinId == starryLiveId;
  late var _section = _starry ? _SkinSection.motion : _SkinSection.material;
  Brightness? _tone;
  bool _working = false;
  String? _message;

  void _update({
    double? transparency,
    double? blur,
    double? scene,
    double? motion,
    bool? animated,
  }) {
    setState(() => _draft = SkinAppearance(
          skinId: widget.skinId,
          transparency: transparency ?? _draft.transparency,
          blur: blur ?? _draft.blur,
          scene: scene ?? _draft.scene,
          motion: motion ?? _draft.motion,
          animated: animated ?? _draft.animated,
        ));
  }

  void _reset() {
    _sceneDraft = _spec.defaults.scene;
    setState(() => _draft = paid != null
        ? SkinAppearance(skinId: widget.skinId)
        : SkinAppearance(
            skinId: widget.skinId,
            transparency: _spec.defaults.cardTransparency ??
                1 - BeePageMaterial.defaultOpacity,
            blur: BeePageMaterial.defaultBlur,
            animated: free?.isAnimated == true ? true : _draft.animated));
  }

  bool _canEdit(PremiumSkins runtime, String current) {
    if (widget.editingActive && current != widget.skinId) return false;
    if (pack != null) return runtime.ownsPack(pack!.id);
    if (free?.isCommunityHonor == true) {
      return ref
          .read(githubCommunityProvider)
          .isCommunitySkinUnlocked(widget.skinId);
    }
    return widget.skinId == kHeaderSkinNone || free != null;
  }

  Future<void> _save(PremiumSkins runtime) async {
    final current = activeSkinId(ref.read(headerSkinProvider), runtime);
    if (_working ||
        !ref.read(headerSkinsEnabledProvider) ||
        !_canEdit(runtime, current)) {
      return;
    }
    setState(() {
      _working = true;
      _message = null;
    });
    bool saved;
    try {
      if (paid != null) {
        saved = await runtime.select(widget.skinId, _draft);
      } else {
        if (_spec.hasLocalPreferences) {
          final next = SkinPreferences(
            cardTransparency: _spec.material.usesPerSkinTransparency
                ? _draft.transparency
                : null,
            scene: _sceneDraft,
          );
          await ref
              .read(skinPreferencesProvider(widget.skinId).notifier)
              .save(_spec, next);
          if (!mounted) return;
        }
        if (!_spec.material.usesPerSkinTransparency) {
          ref.read(skinCardOpacityProvider.notifier).state =
              1 - _draft.transparency;
        }
        if (!widget.editingActive) {
          await runtime.clearSelection();
          if (!mounted) return;
          applyHeaderSkin(ref, widget.skinId);
        }
        ref.read(skinCardBlurProvider.notifier).state = _draft.blur;
        if (free?.isAnimated == true) {
          ref.read(skinAnimationEnabledProvider.notifier).state =
              _draft.animated;
        }
        await saveSkinCardMaterial(ref);
        saved = true;
      }
    } catch (_) {
      saved = false;
    }
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _working = false;
        _message = skinText(context, '暂时无法保存皮肤，请稍后重试。',
            'Unable to save the skin. Try again later.');
      });
    }
  }

  Future<void> _buy(PremiumSkins runtime) async {
    final collection = pack;
    if (collection == null ||
        _working ||
        !ref.read(headerSkinsEnabledProvider) ||
        !runtime.canPurchasePack(collection)) {
      return;
    }
    setState(() {
      _working = true;
      _message = null;
    });
    var result = SkinPurchaseResult.unavailable;
    try {
      result = await runtime.purchasePack(collection.id);
    } catch (_) {
      // Show the retry message and re-enable the controls.
    }
    if (!mounted) return;
    setState(() {
      _working = false;
      _message = skinPurchaseFeedback(
          context, result, runtime.ownsPack(collection.id));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final runtime = ref.watch(premiumSkinsProvider);
    final freeId = ref.watch(headerSkinProvider);
    final enabled = ref.watch(headerSkinsEnabledProvider);
    final current = activeSkinId(freeId, runtime);
    final collection = pack;
    final community = ref.watch(githubCommunityProvider);
    final platform = ref.watch(supportPlatformProvider);
    final communityLocked = free?.isCommunityHonor == true &&
        !community.isCommunitySkinUnlocked(widget.skinId);
    final locked = collection != null && !runtime.ownsPack(collection.id);
    final base = Theme.of(context);
    final skin = paid;
    final palette = skin?.colors(base.brightness);
    final name = skin == null
        ? free?.nameOf(l) ?? l.headerSkinNone
        : premiumSkinName(context, skin);
    final details = widget.editingActive
        ? skinText(context, '当前皮肤设置', 'Current skin settings')
        : skinText(context, '皮肤试穿', 'Skin preview');
    final accent = _starry
        ? base.colorScheme.copyWith(
            primary: base.brightness == Brightness.dark
                ? free?.darkAccent
                : free?.boundPrimary,
            onPrimary: base.brightness == Brightness.dark
                ? const Color(0xff192944)
                : Colors.white)
        : palette == null
            ? base.colorScheme
            : base.colorScheme
                .copyWith(primary: palette.accent, onPrimary: palette.onAccent);

    final scrollStoreLinks = MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(14) > 18;
    final storeLinks = locked
        ? Wrap(
            spacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(skinText(context, '一次购买', 'One-time purchase'),
                  style: base.textTheme.bodySmall),
              SkinStoreActions(pack: collection, fromPreview: true),
            ],
          )
        : null;

    final tone = _tone ?? base.brightness;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final sample = SizedBox(
      height: skin == null
          ? (screenHeight * .29).clamp(145.0, 248.0)
          : (screenHeight * .40).clamp(196.0, 345.0),
      child: _sample(context, tone, freeId),
    );

    return PopScope(
      canPop: !_working,
      child: Theme(
        data: base.copyWith(colorScheme: accent),
        child: BeeSheet(
          title: _starry ? '$name  ${l.headerSkinVanGogh}' : name,
          titleAction: _starry ? _trialButton(context, l) : null,
          onClose: _working ? () {} : null,
          footer: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_message != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(_message!,
                        key: const ValueKey('official-purchase-message')),
                  ),
                ),
              Row(children: [
                TextButton(
                  onPressed: _working ? null : _reset,
                  child: Text(skinText(context, '恢复默认', 'Reset')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    key: ValueKey(locked
                        ? 'official-buy-pack'
                        : (communityLocked
                            ? 'community-skin-locked'
                            : 'official-apply')),
                    onPressed: !enabled || _working
                        ? null
                        : locked
                            ? runtime.canPurchasePack(collection)
                                ? () => _buy(runtime)
                                : null
                            : communityLocked
                                ? (platform.isIOS
                                    ? null
                                    : () {
                                        Navigator.of(context).pop();
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                const GitHubCommunityPage(),
                                          ),
                                        );
                                      })
                                : _canEdit(runtime, current)
                                    ? () => _save(runtime)
                                    : null,
                    child: Text(locked
                        ? skinPurchaseLabel(context, runtime, collection)
                        : communityLocked
                            ? (platform.isIOS
                                ? l.githubSkinLockedHintIOS
                                : l.githubSkinUnlockAction)
                            : widget.editingActive
                                ? skinText(context, '保存设置', 'Save settings')
                                : skinText(context, '应用皮肤', 'Apply skin')),
                  ),
                ),
              ]),
              if (storeLinks != null && !scrollStoreLinks) storeLinks,
            ],
          ),
          child: _starry
              ? _starryBody(context, l, sample)
              : SingleChildScrollView(
                  key: const ValueKey('skin-editor-scroll'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                          spacing: 8,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Wrap(spacing: 8, children: [
                              if (collection != null)
                                Text(collection.nameOf(context),
                                    style: base.textTheme.labelMedium),
                              Text(details, style: base.textTheme.bodySmall),
                            ]),
                            if (skin != null) _trialButton(context, l),
                          ]),
                      const SizedBox(height: 8),
                      sample,
                      const SizedBox(height: 12),
                      _controls(context, l),
                      if (storeLinks != null && scrollStoreLinks) storeLinks,
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _starryBody(BuildContext context, AppLocalizations l, Widget sample) {
    final controls = _controls(context, l);
    return LayoutBuilder(builder: (context, bounds) {
      // Pin the ledger while adjusting long control lists. In landscape or a
      // very short sheet scroll both, rather than squeezing the artwork.
      final short = bounds.maxHeight < 410;
      const gap = SizedBox(height: 8);
      const key = ValueKey('skin-editor-scroll');
      if (short) {
        return SingleChildScrollView(
          key: key,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [sample, gap, controls],
          ),
        );
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        sample,
        gap,
        Expanded(child: SingleChildScrollView(key: key, child: controls)),
      ]);
    });
  }

  Widget _trialButton(BuildContext context, AppLocalizations l) =>
      TextButton.icon(
        key: const ValueKey('skin-preview-expand'),
        onPressed: _working
            ? null
            : () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                      fullscreenDialog: true,
                      builder: (_) => SkinTrialPage(
                            skin: paid,
                            starryScene: _starry ? _sceneDraft : null,
                            appearance: _draft,
                            initialTone: _tone ?? Theme.of(context).brightness,
                            onToneChanged: (tone) {
                              if (mounted) setState(() => _tone = tone);
                            },
                          )),
                ),
        icon: const Icon(Icons.fullscreen, size: 20),
        label: Text(l.skinPreviewExpand),
      );

  Widget _sample(BuildContext context, Brightness brightness, String freeId) {
    final theme =
        brightness == Brightness.dark ? ThemeData.dark() : ThemeData.light();
    final ledger = Builder(builder: (sampleContext) {
      final text = Theme.of(sampleContext).textTheme;
      return Padding(
        padding: const EdgeInsets.all(10),
        child: LayoutBuilder(builder: (context, bounds) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: bounds.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Expanded(
                      child: Text(
                          AppLocalizations.of(context).skinPreviewLedger,
                          style: text.titleSmall),
                    ),
                    SizedBox(
                      width: 124,
                      child: BeeSegmented<Brightness>(
                        dense: true,
                        value: brightness,
                        items: [
                          BeeSegment(Brightness.light,
                              AppLocalizations.of(context).skinPreviewLight),
                          BeeSegment(Brightness.dark,
                              AppLocalizations.of(context).skinPreviewDark),
                        ],
                        onChanged: (tone) => setState(() => _tone = tone),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  Column(children: [
                    _ledgerLine(skinText(context, '本月支出', 'Monthly spending'),
                        '¥ 1,286.50', text.titleLarge ?? const TextStyle()),
                    const SizedBox(height: 5),
                    _ledgerLine(AppLocalizations.of(context).skinPreviewLunch,
                        '¥ 28.00', text.bodyMedium ?? const TextStyle()),
                  ]),
                ],
              ),
            ),
          );
        }),
      );
    });
    final skin = paid;
    if (skin != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: Theme(
          data: theme,
          child: Builder(
              builder: (context) => skin.scene(context, _draft, ledger, 0)),
        ),
      );
    }
    final primary = boundPrimaryOf(freeId) == null
        ? ref.watch(primaryColorProvider)
        : ref.watch(userChosenPrimaryProvider);
    final previewBuilder = free?.editorPreviewBuilder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(17),
      child: Theme(
        data: BeePageMaterial.theme(theme,
            allowFullyTransparent: _spec.material.allowFullyTransparent,
            surfaceColor:
                brightness == Brightness.dark ? free?.darkSurface : null,
            opacity: 1 - _draft.transparency,
            blur: _draft.blur),
        child: Stack(fit: StackFit.expand, children: [
          Builder(builder: (context) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(
                  disableAnimations:
                      media.disableAnimations || !_draft.animated),
              child: previewBuilder != null
                  ? SkinAnimationScope(
                      previewEnabled: _draft.animated,
                      child: previewBuilder(
                          brightness == Brightness.dark, _sceneDraft))
                  : skinChoice(context, id: widget.skinId, primary: primary)
                      .preview,
            );
          }),
          ledger,
        ]),
      ),
    );
  }

  Widget _ledgerLine(String label, String amount, TextStyle style) =>
      BeeSurface(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        borderRadius: BorderRadius.circular(10),
        child: Row(children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 8),
          Flexible(
            fit: FlexFit.tight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(amount,
                  style: style.copyWith(fontWeight: FontWeight.w600)),
            ),
          ),
        ]),
      );

  Widget _controls(BuildContext context, AppLocalizations l) {
    final isPaid = paid != null;
    final defaultFps = _spec.defaultFps;
    final rates = _section == _SkinSection.motion && defaultFps != null
        ? watchSkinFrameRates(context, ref)
        : const <int>[];
    final hasMotion = isPaid || free?.isAnimated == true;
    final material = skinText(context, '卡片材质', 'Card material');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasMotion)
          BeeSegmented<_SkinSection>(
            dense: true,
            value: _section,
            items: [
              if (!_starry) BeeSegment(_SkinSection.material, material),
              BeeSegment(
                  _SkinSection.motion,
                  isPaid
                      ? skinText(context, '景物与动效', 'Scenery and motion')
                      : skinText(context, '动效', 'Motion')),
              if (_starry) ...[
                BeeSegment(_SkinSection.light, l.starryBrightness),
                BeeSegment(_SkinSection.material, material),
              ],
            ],
            onChanged: (value) => setState(() => _section = value),
          )
        else
          Text(material, style: Theme.of(context).textTheme.titleSmall),
        SizedBox(height: _starry ? 3 : 10),
        if (_section == _SkinSection.material) ...[
          BeeSliderField(
            label: l.appearanceCardTransparency,
            value: _draft.transparency,
            max: isPaid
                ? SkinAppearance.maxTransparency
                : _spec.material.maxTransparency,
            divisions: isPaid ? null : _spec.material.transparencyDivisions,
            valueLabel: _percent(_draft.transparency),
            onChanged: (value) => _update(transparency: value),
          ),
          BeeSliderField(
            label: l.appearanceCardBlur,
            value: _draft.blur,
            max: isPaid ? SkinAppearance.maxBlur : BeePageMaterial.maxBlur,
            valueLabel: _draft.blur.round() == 0
                ? l.appearanceCardBlurOff
                : '${_draft.blur.round()}',
            onChanged: (value) => _update(blur: value),
          ),
          if (_starry)
            Text(l.starryMaterialHint,
                style: Theme.of(context).textTheme.bodySmall),
        ] else ...[
          if (isPaid)
            BeeSliderField(
              label: skinText(context, '景物浓度', 'Scenery intensity'),
              value: _draft.scene,
              valueLabel: _percent(_draft.scene),
              onChanged: (value) => _update(scene: value),
            ),
          BeeToggleRow(
            title: l.appearanceSkinAnimation,
            subtitle: _starry && !_draft.animated ? l.starryStatic : null,
            value: _draft.animated,
            onChanged: (value) => _update(animated: value),
          ),
          if (_starry)
            for (final slider in _section == _SkinSection.motion
                ? starryMotionSliders
                : starryLightSliders)
              _starrySlider(context, l, slider)
          else
            for (final slider in _spec.effectSliders)
              BeeSliderField(
                  label: slider.label(l),
                  value: _sceneDraft.effects[slider.key] ?? slider.initial,
                  min: slider.min,
                  max: slider.max,
                  divisions: slider.divisions,
                  valueLabel: slider.format(
                      _sceneDraft.effects[slider.key] ?? slider.initial),
                  onChanged: (value) => setState(() =>
                      _sceneDraft = _sceneDraft.withEffect(slider.key, value))),
          if (defaultFps != null && rates.isNotEmpty)
            _frameRate(context, l, rates, defaultFps),
          if (isPaid)
            BeeSliderField(
              label: skinText(context, '动态强度', 'Motion intensity'),
              value: _draft.motion,
              valueLabel: _percent(_draft.motion),
              onChanged:
                  _draft.animated ? (value) => _update(motion: value) : null,
            ),
        ],
      ],
    );
  }

  Widget _frameRate(BuildContext context, AppLocalizations l, List<int> rates,
      int defaultFps) {
    final label =
        Text(l.artworkFps, style: Theme.of(context).textTheme.bodySmall);
    final choices = BeeSegmented<int>(
        dense: true,
        value: resolveSkinFps(_sceneDraft.preferredFps ?? defaultFps, rates),
        items: [for (final fps in rates) BeeSegment(fps, '$fps')],
        onChanged: _starry && !_draft.animated
            ? null
            : (fps) => setState(() => _sceneDraft = _sceneDraft.withFps(fps)));
    return LayoutBuilder(builder: (context, box) {
      if (_starry &&
          rates.length <= 4 &&
          box.maxWidth >= 320 &&
          MediaQuery.textScalerOf(context).scale(12) <= 14) {
        return Row(children: [
          Flexible(flex: 1, child: label),
          const SizedBox(width: 8),
          Expanded(flex: 2, child: choices)
        ]);
      }
      return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [label, const SizedBox(height: 6), choices]);
    });
  }

  Widget _starrySlider(
      BuildContext context, AppLocalizations l, SkinEffectSliderSpec slider) {
    final value = slider.read(_sceneDraft.effects);
    final (icon, detail, hint) = switch (slider.key) {
      'flowSpeed' => (Icons.waves, null, null),
      'twinkleSpeed' => (Icons.auto_awesome_outlined, null, null),
      'motion' => (Icons.brush_outlined, null, null),
      'windSpeed' => (Icons.air, null, l.starryWindHint),
      'starBrightness' => (null, 'star', null),
      'moonBrightness' => (null, 'moon', l.starryMoonHint),
      _ => (null, 'house', l.starryLampHint),
    };
    final theme = Theme.of(context);
    final label = Text.rich(
        TextSpan(text: slider.label(l), children: [
          if (hint != null)
            TextSpan(
                text: '  $hint',
                style: theme.textTheme.bodySmall
                    ?.copyWith(fontSize: 10, color: theme.hintColor)),
        ]),
        style: const TextStyle(fontSize: 12));
    final number = Text(slider.format(value),
        textAlign: TextAlign.end,
        style: TextStyle(
            fontSize: 13,
            color: _draft.animated
                ? theme.colorScheme.primary
                : theme.disabledColor,
            fontWeight: FontWeight.w600));
    final track = SizedBox(
        height: 38,
        child: SliderTheme(
          data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              showValueIndicator: ShowValueIndicator.never,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              tickMarkShape: SliderTickMarkShape.noTickMark),
          child: Slider(
              key: ValueKey('starry-${slider.key}'),
              value: value,
              min: slider.min,
              max: slider.max,
              divisions: slider.divisions,
              semanticFormatterCallback: (v) =>
                  '${slider.label(l)} ${slider.format(v)}',
              onChanged: !_draft.animated
                  ? null
                  : (v) => setState(() =>
                      _sceneDraft = _sceneDraft.withEffect(slider.key, v))),
        ));
    return LayoutBuilder(builder: (context, box) {
      final inline = icon != null &&
          box.maxWidth >= 305 &&
          MediaQuery.textScalerOf(context).scale(12) <= 13 &&
          Localizations.localeOf(context).languageCode == 'zh';
      return Row(children: [
        if (detail != null) ...[
          ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset('assets/starry_night/detail_$detail.jpg',
                  width: 42, height: 42, excludeFromSemantics: true)),
          const SizedBox(width: 12),
        ] else if (icon != null) ...[
          Icon(icon, size: 16),
          const SizedBox(width: 5)
        ],
        if (inline) ...[
          SizedBox(width: 92, child: label),
          Expanded(child: track),
          SizedBox(width: 44, child: number)
        ] else
          Expanded(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [Expanded(child: label), number]),
            track
          ])),
      ]);
    });
  }

  String _percent(double value) => '${(value * 100).round()}%';
}
