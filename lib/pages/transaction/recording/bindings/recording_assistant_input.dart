import 'package:beecount_business_ui/beecount_business_ui.dart';
import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../providers/database_providers.dart';
import '../../../../utils/image_billing_helper.dart';
import '../../../ai/ai_chat_page.dart';
import '../../../ai/chat/widgets/agent_empty_conversation.dart';

/// An entry point, not another conversation. The editor owns the draft so
/// changing transaction type doesn't discard partially composed messages.
class RecordingAssistantInput extends ConsumerStatefulWidget {
  const RecordingAssistantInput(
      {super.key,
      required this.controller,
      required this.ledgerId,
      required this.keyboardVisible});
  final TextEditingController controller;
  final int ledgerId;
  final bool keyboardVisible;

  @override
  ConsumerState<RecordingAssistantInput> createState() =>
      _RecordingAssistantInputState();
}

class _RecordingAssistantInputState
    extends ConsumerState<RecordingAssistantInput> {
  bool _opening = false;
  bool get _active =>
      mounted &&
      !_opening &&
      ModalRoute.of(context)?.isCurrent == true &&
      ref.read(currentLedgerIdProvider) == widget.ledgerId;

  Future<void> _open(String text,
      {bool readOnly = false,
      bool review = false,
      bool draft = false,
      bool typed = false}) async {
    if (!_active || text.trim().isEmpty) return;
    _opening = true;
    FocusScope.of(context).unfocus();
    final entry = AIChatEntry(
        ledgerId: widget.ledgerId,
        text: text.trim(),
        readOnly: readOnly,
        review: review,
        draft: draft);
    try {
      await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => AIChatPage(entry: entry)));
      if (mounted &&
          typed &&
          entry.sent &&
          widget.controller.text.trim() == text.trim()) {
        widget.controller.clear();
      }
    } finally {
      _opening = false;
    }
  }

  Future<void> _images() async {
    if (!_active) return;
    final l = AppLocalizations.of(context);
    final camera = await showBeeSheet<bool>(context,
        title: l.smartBillingImageBilling,
        child: Builder(
            builder: (sheet) =>
                ListView(shrinkWrap: true, padding: EdgeInsets.zero, children: [
                  BeeMenuRow(
                      leading: const BeeLineIcon('Camera'),
                      title: l.attachmentTakePhoto,
                      onTap: () => Navigator.pop(sheet, true)),
                  BeeMenuRow(
                      leading: const BeeLineIcon('Image'),
                      title: l.attachmentChooseFromGallery,
                      onTap: () => Navigator.pop(sheet, false)),
                ])));
    if (!mounted || camera == null || !_active) return;
    _opening = true;
    try {
      if (camera) {
        await ImageBillingHelper.openCameraForBilling(context, ref);
      } else {
        await ImageBillingHelper.pickImageForBilling(context, ref);
      }
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return BeeConversationInput(
      controller: widget.controller,
      hint: l.aiChatComposerHint,
      sendLabel: l.v4AIChatSend,
      stopLabel: l.agentRunStop,
      busy: false,
      onStop: () {},
      onSend: () => _open(widget.controller.text, typed: true),
      quickActionsLabel: l.aiChatStartQuickActions,
      onQuickActions: () => showAgentQuickActions(context,
          view: const {},
          onPrompt: (text, {required readOnly, required review}) =>
              _open(text, readOnly: readOnly, review: review),
          onRecord: () => _open(l.aiChatStartRecordDraft, draft: true)),
      maxLines: widget.keyboardVisible ? 4 : 1,
      padding: const EdgeInsets.fromLTRB(13, 0, 13, 12),
      imageLabel: l.smartBillingImageBilling,
      onImage: _images,
    );
  }
}
