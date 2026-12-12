import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import '../money/money.dart';
import '../theme/app_theme.dart';

/// Amount + currency, always LTR digits so "1 250,500 DT" never flips in RTL.
class MoneyText extends StatelessWidget {
  const MoneyText(this.amount, {super.key, this.style, this.sign = ''});

  final Money amount;
  final TextStyle? style;
  final String sign;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Text(
      '$sign${amount.format()} ${l.currency}',
      style: style ?? Theme.of(context).textTheme.titleMedium,
      textDirection: TextDirection.ltr,
    );
  }
}

/// Big amount field; reports parsed Money (or null) on every change.
class MoneyInput extends StatefulWidget {
  const MoneyInput({
    super.key,
    required this.label,
    this.onChanged,
    this.initial,
    this.autofocus = false,
  });

  final String label;
  final ValueChanged<Money?>? onChanged;
  final Money? initial;
  final bool autofocus;

  @override
  State<MoneyInput> createState() => _MoneyInputState();
}

class _MoneyInputState extends State<MoneyInput> {
  late final _ctrl = TextEditingController(text: widget.initial?.format());
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _changed(String text) {
    final l = AppLocalizations.of(context);
    Money? value;
    String? error;
    if (text.trim().isNotEmpty) {
      try {
        value = Money.parse(text);
      } on MoneyFormatException catch (e) {
        error = switch (e.code) {
          'too_many_decimals' => l.amountTooPrecise,
          'out_of_range' => l.amountTooLarge,
          _ => l.amountInvalid,
        };
      }
    }
    setState(() => _error = error);
    widget.onChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return TextField(
      controller: _ctrl,
      autofocus: widget.autofocus,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textDirection: TextDirection.ltr,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩۰-۹.,٫   ]')),
      ],
      style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700),
      decoration: InputDecoration(
        labelText: widget.label,
        suffixText: l.currency,
        errorText: _error,
      ),
      onChanged: _changed,
    );
  }
}

enum CustomerStatus { owes, nearLimit, blocked, paid }

/// One customer line: name, status (icon + text, never color alone), balance.
class CustomerRow extends StatelessWidget {
  const CustomerRow({
    super.key,
    required this.name,
    required this.balance,
    required this.status,
    this.onTap,
  });

  final String name;
  final Money balance;
  final CustomerStatus status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (label, icon, color) = switch (status) {
      CustomerStatus.owes => (l.statusOwes, Icons.schedule, KColors.ink),
      CustomerStatus.nearLimit => (
        l.statusNearLimit,
        Icons.warning_amber_rounded,
        KColors.warning,
      ),
      CustomerStatus.blocked => (l.statusBlocked, Icons.block, KColors.danger),
      CustomerStatus.paid => (
        l.statusPaid,
        Icons.check_circle_outline,
        KColors.primary,
      ),
    };
    final amountText = MoneyText(
      balance,
      style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.w700, color: color),
    );
    // Large text: put the amount under the name instead of squeezing it.
    final stacked = MediaQuery.textScalerOf(context).scale(16) > 24;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(KSizes.radius),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: KColors.cream,
                  foregroundColor: KColors.primaryDeep,
                  child: Text(name.isEmpty ? '?' : name.characters.first),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: Theme.of(context).textTheme.titleMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Row(
                        children: [
                          Icon(icon, size: 16, color: color),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              label,
                              style: TextStyle(color: color, fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                      if (stacked) amountText,
                    ],
                  ),
                ),
                if (!stacked) ...[const SizedBox(width: 8), amountText],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum NoticeKind { info, warning, danger }

class StatusNotice extends StatelessWidget {
  const StatusNotice({super.key, required this.kind, required this.message});

  final NoticeKind kind;
  final String message;

  @override
  Widget build(BuildContext context) {
    final (icon, color, bg) = switch (kind) {
      NoticeKind.info => (
        Icons.info_outline,
        KColors.primaryDeep,
        const Color(0xFFE3F0E9),
      ),
      NoticeKind.warning => (
        Icons.warning_amber_rounded,
        KColors.warning,
        const Color(0xFFFBEFD9),
      ),
      NoticeKind.danger => (
        Icons.block,
        KColors.danger,
        const Color(0xFFF8E1E1),
      ),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(message, style: TextStyle(color: color)),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.action,
  });

  final String message;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: KColors.primary),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    ),
  );
}

/// Returns true only when the user explicitly confirms.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String? confirmLabel,
  bool destructive = false,
}) async {
  final l = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(c).pop(false),
          child: Text(l.cancel),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: KColors.danger,
                  minimumSize: const Size(KSizes.tap * 2, KSizes.tap),
                )
              : FilledButton.styleFrom(
                  minimumSize: const Size(KSizes.tap * 2, KSizes.tap),
                ),
          onPressed: () => Navigator.of(c).pop(true),
          child: Text(confirmLabel ?? l.confirm),
        ),
      ],
    ),
  );
  return ok ?? false;
}

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, this.pending});

  final String? pending;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return StatusNotice(
      kind: NoticeKind.warning,
      message: pending == null
          ? l.offlineBanner
          : '${l.offlineBanner}\n$pending',
    );
  }
}
