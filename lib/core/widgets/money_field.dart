import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../money/currency.dart';
import '../money/money.dart';

/// Amount input in major units ("1,500" or "250.50"). Validation uses [parseMoney].
class MoneyField extends StatelessWidget {
  const MoneyField({
    super.key,
    required this.controller,
    required this.currency,
    required this.label,
    this.required = true,
    this.onChanged,
    this.helper,
  });

  final TextEditingController controller;
  final Currency currency;
  final String label;
  final bool required;
  final VoidCallback? onChanged;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      decoration: InputDecoration(
        labelText: label,
        prefixText: '${currency.symbol} ',
        helperText: helper,
      ),
      onChanged: (_) => onChanged?.call(),
      validator: (v) {
        if ((v ?? '').trim().isEmpty) {
          return required ? 'Enter an amount' : null;
        }
        final m = parseMoney(v!, currency);
        if (m == null) return 'Enter a valid amount';
        if (m.minor <= 0) return 'Must be more than zero';
        return null;
      },
    );
  }
}
