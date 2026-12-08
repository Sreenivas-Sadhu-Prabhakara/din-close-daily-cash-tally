import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/book_repository.dart';
import 'data/tally_store.dart';
import 'ui/scope.dart';
import 'ui/tally_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // If the phone will not give the app storage, it still opens and adds up;
  // the main screen says nothing will be kept.
  BookRepository repo;
  try {
    repo = BookRepository(await SharedPreferences.getInstance());
  } on Exception {
    repo = BookRepository.unavailable();
  }
  runApp(DinCloseApp(store: TallyStore(repo)));
}

class DinCloseApp extends StatefulWidget {
  const DinCloseApp({required this.store, super.key});

  final TallyStore store;

  @override
  State<DinCloseApp> createState() => _DinCloseAppState();
}

class _DinCloseAppState extends State<DinCloseApp> {
  @override
  void dispose() {
    widget.store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StoreScope(
    notifier: widget.store,
    child: MaterialApp(
      title: 'Din-Close',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: const TallyScreen(),
    ),
  );
}
