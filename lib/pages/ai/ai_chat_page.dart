import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/database_providers.dart';
import 'chat/bindings/ai_chat_controls.dart';

export 'chat/bindings/ai_chat_controls.dart' show AIChatEntry;

class AIChatPage extends ConsumerWidget {
  const AIChatPage({super.key, this.entry, this.view = const {}});
  final AIChatEntry? entry;
  final Map<String, Object?> view;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ledgerId = ref.watch(currentLedgerIdProvider);
    return AIChatControls(key: ValueKey(ledgerId), view: view, entry: entry);
  }
}
