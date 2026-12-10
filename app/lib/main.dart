import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const CarticaPosApp());
}

/// Raiz de la app de caja. Las pantallas llegan con la spec 001.
class CarticaPosApp extends StatelessWidget {
  const CarticaPosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cartica POS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFC0392B)),
      ),
      home: const Scaffold(body: Center(child: Text('Cartica POS'))),
    );
  }
}
