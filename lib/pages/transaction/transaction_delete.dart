import 'dart:async';

import 'package:beecount_ui/beecount_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../providers/budget_providers.dart';
import '../../services/billing/post_processor.dart';
import '../shared/dialogs/app_dialogs.dart';

bool canWriteTransaction(Transaction tx, Ledger ledger) =>
    const {'expense', 'income', 'transfer'}.contains(tx.type) &&
    (!ledger.isShared || const {'owner', 'editor'}.contains(ledger.myRole));

class DeleteTransactionRow extends StatelessWidget {
  const DeleteTransactionRow({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: BeeMenuRow(
            title: l.transactionDeleteAction,
            subtitle: l.transactionDeleteHint,
            danger: true,
            leading: BeeLineIcon('Trash2',
                size: 20, color: Theme.of(context).colorScheme.error),
            onTap: onTap));
  }
}

/// A transaction can be moved, deleted or made read-only while the dialog is open.
Future<bool> confirmTransactionDeletion(
    BuildContext context, WidgetRef ref, Transaction original) async {
  final l = AppLocalizations.of(context);
  final confirmed = await AppDialog.confirm<bool>(context,
      title: l.deleteConfirmTitle, message: l.deleteConfirmMessage);
  if (confirmed != true || !context.mounted) return false;
  final repo = ref.read(repositoryProvider);
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    final tx = await repo.getTransactionById(original.id);
    final ledger = await repo.getLedgerById(original.ledgerId);
    if (!context.mounted) return false;
    if (tx == null ||
        ledger == null ||
        tx.ledgerId != original.ledgerId ||
        tx.syncId != original.syncId ||
        !canWriteTransaction(tx, ledger)) {
      showBeeToast(context, l.transactionDeleteUnavailable,
          tone: BeeTone.warning);
      return false;
    }
    await repo.deleteTransaction(tx.id);
  } catch (_) {
    if (context.mounted) {
      showBeeToast(context, l.commonFailed, tone: BeeTone.error);
    }
    return false;
  }
  container.invalidate(countsForLedgerProvider(original.ledgerId));
  container.read(budgetRefreshProvider.notifier).state++;
  unawaited(PostProcessor.runC(container,
      ledgerId: original.ledgerId, tags: true, attachments: true));
  if (context.mounted) {
    unawaited(updateAppWidget(ref));
    showBeeToast(context, l.ledgersDeleted, tone: BeeTone.success);
  }
  return true;
}
