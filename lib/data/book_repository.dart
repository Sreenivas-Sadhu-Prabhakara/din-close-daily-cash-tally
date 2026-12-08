import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/book.dart';

/// Reads and writes the whole book as one JSON document on the phone.
///
/// A year of nightly closes is a few hundred small records; a database engine
/// would be more moving parts for nothing. No server, no sync: nothing in this
/// class opens a socket.
class BookRepository {
  BookRepository(SharedPreferences prefs) : _prefs = prefs;

  /// For a phone that would not hand over storage. The app still runs and
  /// still adds up; it says it cannot keep anything.
  BookRepository.unavailable() : _prefs = null;

  static const String storageKey = 'dinclose.book.v1';

  final SharedPreferences? _prefs;

  bool get isPersistent => _prefs != null;

  /// Set when the stored book could not be read, so the UI can warn instead
  /// of silently starting empty. The unreadable copy is kept under
  /// [storageKey]`.unreadable` and is never overwritten by [load].
  String? loadError;

  Book load(String today) {
    final raw = _prefs?.getString(storageKey);
    if (raw == null || raw.isEmpty) return Book.start(today);
    try {
      return Book.fromJson(jsonDecode(raw));
    } on FormatException catch (e) {
      loadError = 'The saved book could not be read (${e.message}).';
      _prefs?.setString('$storageKey.unreadable', raw);
      return Book.start(today);
    }
  }

  Future<bool> save(Book book) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    return prefs.setString(storageKey, jsonEncode(book.toJson()));
  }
}
