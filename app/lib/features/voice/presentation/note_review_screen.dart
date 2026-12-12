import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/domain/models.dart';
import '../../../core/l10n/gen/app_localizations.dart';
import '../../../core/money/money.dart';
import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/components.dart';
import '../data/extraction_repository.dart';

/// Result of UI 37: the note text to keep and the reviewed items.
class NoteReview {
  const NoteReview(this.text, this.items);
  final String text;
  final List<DetectedItem> items;
}

const kUnits = ['kg', 'g', 'l', 'piece', 'tray', 'pack', 'box', 'bottle'];

String unitLabel(AppLocalizations l, String unit) => switch (unit) {
  'kg' => l.unit_kg,
  'g' => l.unit_g,
  'l' => l.unit_l,
  'piece' => l.unit_piece,
  'tray' => l.unit_tray,
  'pack' => l.unit_pack,
  'box' => l.unit_box,
  'bottle' => l.unit_bottle,
  _ => unit,
};

/// "1.5" → "1,5 kg" in French; the decimal mark follows the language.
String quantityLabel(BuildContext context, DetectedItem i) {
  final l = AppLocalizations.of(context);
  if (i.quantity == null) return '?';
  final fr = Localizations.localeOf(context).languageCode == 'fr';
  final q = fr ? i.quantity!.replaceAll('.', ',') : i.quantity!;
  return i.unit == null ? q : '$q ${unitLabel(l, i.unit!)}';
}

/// UI 37: recognized text and detected purchases, editable; the amount is never touched.
class NoteReviewScreen extends ConsumerStatefulWidget {
  const NoteReviewScreen({
    super.key,
    required this.customer,
    required this.text,
    this.amount,
    this.replay,
  });

  final Customer customer;
  final Money? amount;
  final String text;

  /// "Réécouter le vocal" button, provided by the voice module.
  final Widget? replay;

  @override
  ConsumerState<NoteReviewScreen> createState() => _NoteReviewScreenState();
}

class _NoteReviewScreenState extends ConsumerState<NoteReviewScreen> {
  late final _text = TextEditingController(text: widget.text);
  bool _editing = false;
  bool _loading = true;
  String? _error;
  List<DetectedItem> _items = const [];

  @override
  void initState() {
    super.initState();
    _extract();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _extract() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await ref
          .read(extractionRepositoryProvider)
          .extract(_text.text);
      if (mounted) setState(() => _items = items);
    } catch (e) {
      // Extraction is a help, never a blocker: the note stays usable.
      if (mounted) {
        setState(
          () => _error = ApiError.from(e).message(AppLocalizations.of(context)),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit(int index) async {
    final edited = await showDialog<DetectedItem>(
      context: context,
      builder: (_) => _ItemDialog(item: _items[index]),
    );
    if (edited != null) setState(() => _items = [..._items]..[index] = edited);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final visible = [
      for (var i = 0; i < _items.length; i++)
        if (_items[i].state != ReviewState.removed) i,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l.checkVoice)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            widget.amount == null
                ? widget.customer.name
                : '${widget.customer.name} • ${l.addCredit} ${widget.amount!.format()} ${l.currency}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Text(l.recognizedText),
          const SizedBox(height: 4),
          TextField(
            controller: _text,
            readOnly: !_editing,
            minLines: 2,
            maxLines: 5,
            maxLength: 1000,
          ),
          if (widget.replay != null) widget.replay!,
          const SizedBox(height: 8),
          Text(
            l.detectedPurchases,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_error != null)
            StatusNotice(kind: NoticeKind.warning, message: _error!)
          else if (visible.isEmpty)
            Text(l.noDetected)
          else
            for (final i in visible)
              Card(
                child: ListTile(
                  minTileHeight: KSizes.tap + 8,
                  onTap: () => _edit(i),
                  leading: const Icon(Icons.receipt_long_outlined),
                  title: Text(
                    (ar ? _items[i].nameAr : _items[i].nameFr) ??
                        _items[i].source,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    _items[i].productId == null
                        ? l.unknownProduct
                        : _items[i].needsReview &&
                              _items[i].state == ReviewState.toReview
                        ? l.toCheck
                        : l.quantityAndUnit,
                    style: TextStyle(
                      color: _items[i].needsReview ? KColors.warning : null,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        quantityLabel(context, _items[i]),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      IconButton(
                        tooltip: l.ignoreItem,
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(
                          () => _items = [..._items]
                            ..[i] = _items[i].copyWith(
                              state: ReviewState.removed,
                            ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () {
              if (_editing) _extract();
              setState(() => _editing = !_editing);
            },
            child: Text(_editing ? l.save : l.editText),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            icon: const Icon(Icons.check),
            label: Text(l.useThisNote),
            onPressed: () =>
                Navigator.of(context)
                    .pop(NoteReview(_text.text.trim(), _items)),
          ),
          const SizedBox(height: 8),
          Text(l.amountUnchanged, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _ItemDialog extends StatefulWidget {
  const _ItemDialog({required this.item});
  final DetectedItem item;

  @override
  State<_ItemDialog> createState() => _ItemDialogState();
}

class _ItemDialogState extends State<_ItemDialog> {
  late final _qty = TextEditingController(
    text: widget.item.quantity?.replaceAll('.', ','),
  );
  late String? _unit = widget.item.unit;
  String? _error;

  @override
  void dispose() {
    _qty.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.item.nameFr ?? widget.item.source),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _qty,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l.quantity,
              errorText: _error,
            ),
          ),
          DropdownButtonFormField<String?>(
            initialValue: _unit,
            decoration: InputDecoration(labelText: l.unit),
            items: [
              DropdownMenuItem(value: null, child: Text(l.noUnit)),
              for (final u in kUnits)
                DropdownMenuItem(value: u, child: Text(unitLabel(l, u))),
            ],
            onChanged: (v) => setState(() => _unit = v),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: () {
            final q = parseQuantity(_qty.text);
            if (q == null) {
              setState(() => _error = l.quantityInvalid);
              return;
            }
            Navigator.of(context).pop(
              widget.item.copyWith(
                quantity: q,
                unit: _unit,
                clearUnit: _unit == null,
                state: ReviewState.confirmed,
              ),
            );
          },
          child: Text(l.save),
        ),
      ],
    );
  }
}
