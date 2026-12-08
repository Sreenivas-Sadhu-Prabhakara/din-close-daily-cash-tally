import 'package:flutter/widgets.dart';

import '../data/tally_store.dart';

/// Hands the book down the tree and rebuilds what reads it. One piece of
/// shared state, so no state-management package.
class StoreScope extends InheritedNotifier<TallyStore> {
  const StoreScope({
    required TallyStore super.notifier,
    required super.child,
    super.key,
  });

  static TallyStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  /// For callbacks that act without rebuilding.
  static TallyStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
