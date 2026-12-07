import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/evaluator.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class DebtsScreen extends StatelessWidget {
  const DebtsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final sorted = [...store.debts]
      ..sort((a, b) {
        final settled = (a.settled ? 1 : 0).compareTo(b.settled ? 1 : 0);
        return settled != 0 ? settled : b.createdAt.compareTo(a.createdAt);
      });
    var owed = 0.0;
    var owing = 0.0;
    String? currency;
    for (final debt in store.debts) {
      if (debt.settled) continue;
      currency ??= debt.currency;
      if (debt.isOwed) {
        owed += debt.amount;
      } else {
        owing += debt.amount;
      }
    }
    final hasAny = owed != 0 || owing != 0;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.chevron_left, size: 24, color: colors.text),
          tooltip: t.t('a11y.back'),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          t.t('debts.title'),
          style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w800, fontSize: 18, color: colors.text),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: t.t('debts.add'),
            icon: Icon(Icons.add, size: 22, color: colors.text),
            onPressed: () {
              HapticFeedback.selectionClick();
              showDebtForm(context);
            },
          ),
        ],
        backgroundColor: colors.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: colors.divider),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          if (hasAny)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(12)),
              child: Row(
                children: [
                  _TotalCell(label: t.t('debts.totalOwed'), value: formatCurrency(owed, currency, store.showCents), color: colors.income),
                  _TotalCell(label: t.t('debts.totalOwing'), value: formatCurrency(owing, currency, store.showCents), color: colors.danger),
                  _TotalCell(label: t.t('debts.balance'), value: formatCurrency(owed - owing, currency, store.showCents), color: colors.text),
                ],
              ),
            ),
          if (sorted.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Text(
                t.t('debts.adjustHint'),
                style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.textSecondary),
              ),
            ),
          if (sorted.isEmpty)
            EmptyState(icon: Icons.payments_outlined, message: t.t('debts.empty')),
          ...sorted.map((debt) => _DebtRow(debt: debt)),
          SizedBox(height: 20 + MediaQuery.paddingOf(context).bottom),
        ],
      ),
    );
  }
}

class _TotalCell extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _TotalCell({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Expanded(
      child: Column(
        children: [
          Text(label, style: TextStyle(fontFamily: 'Manrope', fontSize: 11, color: colors.textSecondary)),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: 'JetBrainsMono', fontWeight: FontWeight.w700, fontSize: 14, color: color),
          ),
        ],
      ),
    );
  }
}

class _DebtRow extends StatelessWidget {
  final Debt debt;
  const _DebtRow({required this.debt});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final t = store.strings;
    final colors = AppTheme.of(context).colors;
    final isOwed = debt.isOwed;
    final amount = formatCurrency(debt.amount, debt.currency, store.showCents).replaceAll('-', '−');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.divider))),
      child: Row(
        children: [
          InkResponse(
            onTap: () {
              HapticFeedback.selectionClick();
              store.toggleDebtSettled(debt.id);
            },
            radius: 20,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: debt.settled ? colors.accent : Colors.transparent,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: debt.settled ? colors.accent : colors.border, width: 2),
              ),
              child: debt.settled ? Icon(Icons.check, size: 14, color: colors.white) : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  debt.person,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: debt.settled ? colors.textSecondary : colors.text,
                    decoration: debt.settled ? TextDecoration.lineThrough : null,
                  ),
                ),
                Text(
                  '${isOwed ? t.t('debts.owed') : t.t('debts.owing')}${debt.note.isNotEmpty ? ' · ${debt.note}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 12,
                    color: colors.textSecondary,
                    decoration: debt.settled ? TextDecoration.lineThrough : null,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${isOwed ? '+' : '−'}$amount',
            style: TextStyle(
              fontFamily: 'JetBrainsMono',
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: debt.settled ? colors.textSecondary : (isOwed ? colors.income : colors.danger),
              decoration: debt.settled ? TextDecoration.lineThrough : null,
            ),
          ),
          IconButton(
            tooltip: t.t('debts.adjust'),
            icon: Icon(Icons.edit_outlined, size: 17, color: colors.textSecondary),
            onPressed: () {
              HapticFeedback.selectionClick();
              showDebtAdjust(context, debt);
            },
          ),
          IconButton(
            tooltip: t.t('debts.remove'),
            icon: Icon(Icons.delete_outline, size: 18, color: colors.textSecondary),
            onPressed: () {
              HapticFeedback.mediumImpact();
              store.deleteDebt(debt.id);
            },
          ),
        ],
      ),
    );
  }
}

Future<void> showDebtForm(BuildContext context) {
  final store = context.read<AppStore>();
  final t = store.strings;
  final person = TextEditingController();
  final amount = TextEditingController();
  final note = TextEditingController();
  var direction = 'owed';
  return showAppSheet(
    context,
    StatefulBuilder(
      builder: (context, setState) {
        final colors = AppTheme.of(context).colors;
        final parsed = double.tryParse(amount.text.replaceAll(',', '.'));
        final canSave = person.text.trim().isNotEmpty && parsed != null && parsed > 0;
        return SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 18,
              bottom: 20 + (MediaQuery.viewInsetsOf(context).bottom > 0 ? MediaQuery.viewInsetsOf(context).bottom : MediaQuery.paddingOf(context).bottom),
            ),
            child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(
                title: t.t('debts.add'),
                closeLabel: t.t('sheet.close'),
                onClose: () => Navigator.pop(context),
              ),
              const SizedBox(height: 4),
              _Segmented(
                left: t.t('debts.owed'),
                right: t.t('debts.owing'),
                leftSelected: direction == 'owed',
                onLeft: () => setState(() => direction = 'owed'),
                onRight: () => setState(() => direction = 'owing'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: person,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: _inputDecoration(colors, t.t('debts.personPlaceholder')),
                style: _inputStyle(colors),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: _inputDecoration(colors, t.t('debts.amountPlaceholder')),
                style: _inputStyle(colors).copyWith(
                  fontFamily: 'JetBrainsMono',
                  fontWeight: FontWeight.w700,
                  fontSize: 20,
                  color: direction == 'owed' ? colors.income : colors.danger,
                ),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: note,
                onChanged: (_) => setState(() {}),
                decoration: _inputDecoration(colors, t.t('debts.notePlaceholder')),
                style: _inputStyle(colors),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) {
                  if (canSave) _saveDebt(context, store, person.text, note.text, parsed, direction);
                },
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: PrimaryButton(
                      label: t.t('debts.cancel'),
                      secondary: true,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PrimaryButton(
                      label: t.t('debts.save'),
                      onPressed: canSave
                          ? () => _saveDebt(context, store, person.text, note.text, parsed, direction)
                          : null,
                    ),
                  ),
                ],
              ),
            ],
          ),
          ),
        );
      },
    ),
  );
}

void _saveDebt(
  BuildContext context,
  AppStore store,
  String person,
  String note,
  double amount,
  String direction,
) {
  store.addDebt(
    person: person.trim(),
    note: note.trim(),
    amount: (amount.abs() * 100).round() / 100,
    direction: direction,
  );
  Navigator.pop(context);
}

Future<void> showDebtAdjust(BuildContext context, Debt debt) {
  final store = context.read<AppStore>();
  final t = store.strings;
  final controller = TextEditingController(
    text: debt.amount == debt.amount.truncateToDouble()
        ? debt.amount.toInt().toString()
        : debt.amount.toStringAsFixed(2),
  );
  return showAppSheet(
    context,
    StatefulBuilder(
      builder: (context, setState) {
        final colors = AppTheme.of(context).colors;
        final parsed = double.tryParse(controller.text.replaceAll(',', '.'));
        final valid = parsed != null;
        final next = valid ? ((parsed < 0 ? 0 : parsed) * 100).round() / 100 : 0.0;
        final willSettle = valid && next == 0;
        void bump(double delta) {
          final current = double.tryParse(controller.text.replaceAll(',', '.')) ?? 0;
          final value = current + delta < 0 ? 0.0 : current + delta;
          controller.text = value == value.truncateToDouble() ? value.toInt().toString() : value.toStringAsFixed(2);
          setState(() {});
          HapticFeedback.selectionClick();
        }

        return SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 18,
              bottom: 20 + (MediaQuery.viewInsetsOf(context).bottom > 0 ? MediaQuery.viewInsetsOf(context).bottom : MediaQuery.paddingOf(context).bottom),
            ),
            child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetHeader(
                title: t.t('debts.adjust'),
                subtitle: debt.person,
                closeLabel: t.t('sheet.close'),
                onClose: () => Navigator.pop(context),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  children: [
                    Text(
                      t.t('debts.currentDebt'),
                      style: TextStyle(fontFamily: 'Manrope', fontSize: 13, color: colors.textSecondary),
                    ),
                    const Spacer(),
                    Text(
                      '${debt.isOwed ? t.t('debts.owed') : t.t('debts.owing')} ${formatCurrency(debt.amount, debt.currency, store.showCents)}',
                      style: TextStyle(fontFamily: 'JetBrainsMono', fontWeight: FontWeight.w700, fontSize: 14, color: colors.text),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                t.t('debts.newTotal').toUpperCase(),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  letterSpacing: 0.5,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  _StepButton(icon: Icons.remove, onTap: () => bump(-1), tooltip: t.t('debts.decrease')),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      textAlign: TextAlign.center,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontWeight: FontWeight.w700,
                        fontSize: 40,
                        color: colors.text,
                      ),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        hintText: '0',
                      ),
                    ),
                  ),
                  _StepButton(icon: Icons.add, onTap: () => bump(1), tooltip: t.t('debts.increase')),
                ],
              ),
              if (valid) ...[
                Text(
                  formatCurrency(next, debt.currency, store.showCents),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'JetBrainsMono', fontWeight: FontWeight.w700, fontSize: 14, color: colors.textSecondary),
                ),
                if (willSettle)
                  Text(
                    t.t('debts.willSettle'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'Manrope', fontWeight: FontWeight.w700, fontSize: 12, color: colors.income),
                  ),
              ],
              const SizedBox(height: 6),
              Text(
                t.t('debts.editAmountHint'),
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Manrope', fontSize: 12, color: colors.textSecondary),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: PrimaryButton(
                      label: t.t('debts.cancel'),
                      secondary: true,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PrimaryButton(
                      label: t.t('sheet.save'),
                      onPressed: valid
                          ? () {
                              store.updateDebt(debt.id, amount: next, settled: willSettle);
                              Navigator.pop(context);
                            }
                          : null,
                    ),
                  ),
                ],
              ),
            ],
            ),
          ),
        );
      },
    ),
  );
}

class _StepButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  const _StepButton({required this.icon, required this.onTap, required this.tooltip});

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: 28,
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: colors.surface,
            shape: BoxShape.circle,
            border: Border.all(color: colors.border),
          ),
          child: Icon(icon, size: 26, color: colors.text),
        ),
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  final String left;
  final String right;
  final bool leftSelected;
  final VoidCallback onLeft;
  final VoidCallback onRight;
  const _Segmented({
    required this.left,
    required this.right,
    required this.leftSelected,
    required this.onLeft,
    required this.onRight,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.of(context).colors;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onLeft,
              borderRadius: BorderRadius.circular(9),
              child: Container(
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: leftSelected ? colors.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  left,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: leftSelected ? colors.white : colors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: onRight,
              borderRadius: BorderRadius.circular(9),
              child: Container(
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: !leftSelected ? colors.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  right,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: !leftSelected ? colors.white : colors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

InputDecoration _inputDecoration(AppColors colors, String hint) => InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontFamily: 'Manrope', color: colors.textSecondary),
      filled: true,
      fillColor: colors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: colors.accent, width: 1.4),
      ),
    );

TextStyle _inputStyle(AppColors colors) => TextStyle(
      fontFamily: 'Manrope',
      fontSize: 16,
      color: colors.text,
    );
