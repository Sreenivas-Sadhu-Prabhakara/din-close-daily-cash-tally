import 'package:flutter/material.dart';

import '../domain/money.dart';
import 'common.dart';
import 'scope.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final m = store.market;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Country', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<Market>(
            segments: const [
              ButtonSegment(value: Market.india, label: Text('India ₹')),
              ButtonSegment(
                value: Market.philippines,
                label: Text('Philippines ₱'),
              ),
            ],
            selected: {m},
            onSelectionChanged: (s) => store.setMarket(s.first),
          ),
          const SizedBox(height: 8),
          Text(
            'Sets the currency, the notes and coins in the drawer count, and '
            'the words (${m.digitalLabel}, ${m.creditWord}). Changing it clears '
            "tonight's count. Closed days keep their figures but are shown "
            'in the new currency.',
          ),
          const SizedBox(height: 24),
          AmountField(
            key: ValueKey('tolerance${m.name}'),
            label: 'Allowed difference',
            helper:
                'A gap this small or smaller counts as balanced. '
                '0 = every paisa / centavo.',
            value: store.book.tolerance,
            onChanged: store.setTolerance,
          ),
          const SizedBox(height: 24),
          const Text(
            'Everything stays on this phone. The app has no account, no '
            'server and makes no network calls. Export the closed days from '
            'the history screen now and then — it is your only backup.',
          ),
        ],
      ),
    );
  }
}
