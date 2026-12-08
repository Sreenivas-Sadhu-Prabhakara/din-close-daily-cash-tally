import 'package:flutter/foundation.dart';

import '../domain/book.dart';
import '../domain/money.dart';
import '../domain/tally.dart';
import 'book_repository.dart';

/// Holds the book on screen and writes every change straight to the phone.
/// The rules live in `lib/domain`; this class decides when to save.
class TallyStore extends ChangeNotifier {
  TallyStore(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    _book = _repository.load(today);
  }

  final BookRepository _repository;
  final DateTime Function() _clock;

  late Book _book;
  Book get book => _book;
  DayTally get draft => _book.draft;
  Market get market => _book.market;

  /// Bumped when the draft is replaced wholesale (a close), so the form's
  /// text fields rebuild from the new figures instead of keeping old text.
  int _generation = 0;
  int get generation => _generation;

  String get today => dayKey(_clock());

  String? get loadError => _repository.loadError;
  bool get isPersistent => _repository.isPersistent;

  String? _saveError;
  String? get saveError => _saveError;

  Future<void> _commit(Book next) async {
    _book = next;
    notifyListeners();
    final ok = await _repository.save(next);
    final err = ok ? null : 'This phone would not store the last change.';
    if (err != _saveError) {
      _saveError = err;
      notifyListeners();
    }
  }

  Future<void> _draft(DayTally d) => _commit(_book.copyWith(draft: d));

  Future<void> setDay(DateTime d) => _draft(draft.copyWith(day: dayKey(d)));
  Future<void> setOpening(int v) => _draft(draft.copyWith(opening: v));
  Future<void> setTotalSales(int v) => _draft(draft.copyWith(totalSales: v));
  Future<void> setClosedBy(String v) => _draft(draft.copyWith(closedBy: v));
  Future<void> setNote(String v) => _draft(draft.copyWith(note: v));

  Future<void> addLine(Section s, String label, int amount) =>
      _draft(draft.withLine(s, Line(label.trim(), amount)));

  Future<void> removeLine(Section s, int index) =>
      _draft(draft.withoutLine(s, index));

  DrawerCount get _count => draft.count ?? const DrawerCount();

  Future<void> setPieces(int denomination, int n) =>
      _draft(draft.copyWith(count: _count.withPieces(denomination, n)));

  Future<void> setOtherCash(int v) =>
      _draft(draft.copyWith(count: _count.withOther(v)));

  Future<void> clearCount() {
    _generation++;
    return _draft(draft.copyWith(clearCount: true));
  }

  /// Closes tonight. Returns an error sentence, or null when closed.
  Future<String?> closeDay({int? carryForward}) async {
    final (next, err) = _book.close(today: today, carryForward: carryForward);
    if (next == null) return err;
    _generation++;
    await _commit(next);
    return null;
  }

  Future<void> deleteClosed(String day) => _commit(_book.withoutClosed(day));

  Future<void> setMarket(Market m) {
    _generation++;
    return _commit(_book.withMarket(m));
  }

  Future<void> setTolerance(int v) => _commit(_book.copyWith(tolerance: v));
}
