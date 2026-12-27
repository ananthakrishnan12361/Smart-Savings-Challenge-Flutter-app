import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../money/currency.dart';
import '../money/money.dart';

/// Asks for one positive amount. The text controller lives inside the dialog
/// state, so it is disposed only after the closing animation has finished.
Future<Money?> showAmountDialog(
  BuildContext context, {
  required String title,
  required String message,
  required Currency currency,
  required String label,
  required String confirmLabel,
  Money? max,
}) => showDialog<Money>(
  context: context,
  builder: (_) => _AmountDialog(
    title: title,
    message: message,
    currency: currency,
    label: label,
    confirmLabel: confirmLabel,
    max: max,
  ),
);

class _AmountDialog extends StatefulWidget {
  const _AmountDialog({
    required this.title,
    required this.message,
    required this.currency,
    required this.label,
    required this.confirmLabel,
    this.max,
  });
  final String title, message, label, confirmLabel;
  final Currency currency;
  final Money? max;

  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  final _form = GlobalKey<FormState>();
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.message),
            const SizedBox(height: 12),
            TextFormField(
              controller: _ctrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: InputDecoration(
                labelText: widget.label,
                prefixText: '${widget.currency.symbol} ',
              ),
              validator: (v) {
                final m = parseMoney(v ?? '', widget.currency);
                if (m == null || m.minor <= 0) return 'Enter an amount';
                if (widget.max != null && m > widget.max!) {
                  return 'Only ${widget.max!.format()} is available';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          onPressed: () {
            if (_form.currentState!.validate()) {
              Navigator.pop(context, parseMoney(_ctrl.text, widget.currency));
            }
          },
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
