import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/money.dart';
import '../domain/tally.dart';
import 'theme.dart';

/// A money field that reports minor units only when the text is a valid
/// amount, and says so in red when it is not.
class AmountField extends StatefulWidget {
  const AmountField({
    required this.label,
    required this.value,
    required this.onChanged,
    this.helper,
    this.autofocus = false,
    super.key,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final String? helper;
  final bool autofocus;

  @override
  State<AmountField> createState() => _AmountFieldState();
}

class _AmountFieldState extends State<AmountField> {
  late final TextEditingController _c = TextEditingController(
    text: widget.value == 0 ? '' : amountToInput(widget.value),
  );
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _c,
    autofocus: widget.autofocus,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    style: Theme.of(context).textTheme.titleMedium,
    decoration: InputDecoration(
      labelText: widget.label,
      helperText: widget.helper,
      helperMaxLines: 3,
      hintText: '0',
      errorText: _error,
    ),
    onChanged: (text) {
      final v = parseAmount(text);
      setState(() => _error = v == null ? 'Not an amount' : null);
      if (v != null) widget.onChanged(v);
    },
  );
}

/// Whole number of notes or coins.
class PiecesField extends StatefulWidget {
  const PiecesField({
    required this.label,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  State<PiecesField> createState() => _PiecesFieldState();
}

class _PiecesFieldState extends State<PiecesField> {
  late final TextEditingController _c = TextEditingController(
    text: widget.value == 0 ? '' : '${widget.value}',
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _c,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(5),
    ],
    textAlign: TextAlign.end,
    decoration: InputDecoration(
      labelText: widget.label,
      hintText: '0',
      isDense: true,
    ),
    onChanged: (t) => widget.onChanged(int.tryParse(t) ?? 0),
  );
}

Color statusColor(GapStatus s, ColorScheme scheme) => switch (s) {
  GapStatus.short => AppTheme.shortInk,
  GapStatus.over => AppTheme.overInk,
  GapStatus.balanced => AppTheme.okInk,
  GapStatus.notCounted => scheme.onSurfaceVariant,
};

/// One "label ........ amount" row.
class SumRow extends StatelessWidget {
  const SumRow(this.label, this.amount, {this.strong = false, super.key});

  final String label;
  final String amount;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final style = strong ? t.titleMedium : t.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(amount, style: style),
        ],
      ),
    );
  }
}

/// A warning strip that cannot be missed.
class WarningStrip extends StatelessWidget {
  const WarningStrip(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: TextStyle(color: scheme.onErrorContainer)),
    );
  }
}
