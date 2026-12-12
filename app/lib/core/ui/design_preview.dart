import 'package:material_ui/material_ui.dart';

import '../l10n/gen/app_localizations.dart';
import '../money/money.dart';
import '../theme/app_theme.dart';
import 'components.dart';

/// Debug/test-only gallery of the component library (fictitious data).
class DesignPreview extends StatelessWidget {
  const DesignPreview({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    Money m(String s) => Money.parse(s);
    return Scaffold(
      appBar: AppBar(title: Text(l.designPreview)),
      body: ListView(
        padding: const EdgeInsets.all(KSizes.gap),
        children: [
          MoneyText(
            m('1250,500'),
            style: const TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w700,
              color: KColors.primaryDeep,
            ),
          ),
          const SizedBox(height: KSizes.gap),
          FilledButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.add),
            label: Text(l.addCredit),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.payments_outlined),
            label: Text(l.receiveMoney),
          ),
          const SizedBox(height: KSizes.gap),
          MoneyInput(label: l.amountLabel),
          const SizedBox(height: KSizes.gap),
          CustomerRow(
            name: 'Ahmed',
            balance: m('75'),
            status: CustomerStatus.owes,
            onTap: () {},
          ),
          const SizedBox(height: 8),
          CustomerRow(
            name: 'Mohamed',
            balance: m('99,5'),
            status: CustomerStatus.nearLimit,
            onTap: () {},
          ),
          const SizedBox(height: 8),
          CustomerRow(
            name: 'Salah',
            balance: m('105'),
            status: CustomerStatus.blocked,
            onTap: () {},
          ),
          const SizedBox(height: 8),
          CustomerRow(
            name: 'Amira',
            balance: Money.zero,
            status: CustomerStatus.paid,
            onTap: () {},
          ),
          const SizedBox(height: KSizes.gap),
          const OfflineBanner(),
          const SizedBox(height: 8),
          StatusNotice(kind: NoticeKind.danger, message: l.statusBlocked),
          SizedBox(height: 200, child: EmptyState(message: l.emptyCustomers)),
        ],
      ),
    );
  }
}
