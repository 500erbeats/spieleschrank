import 'package:flutter/material.dart';
import 'db/game_db.dart';
import 'screens/game_list_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initStorage();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Spieleschrank',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.deepPurple, useMaterial3: true),
        darkTheme: ThemeData(
            colorSchemeSeed: Colors.deepPurple,
            brightness: Brightness.dark,
            useMaterial3: true),
        home: const GameListPage(),
      );
}