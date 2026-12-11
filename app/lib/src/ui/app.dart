import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/session/session_controller.dart';
import 'home_screen.dart';
import 'link_screen.dart';
import 'pin_screen.dart';
import 'waiter_screens.dart';

/// Raiz de la app de caja: muestra la pantalla que toca segun la sesion.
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
      home: const SessionGate(),
    );
  }
}

class SessionGate extends ConsumerWidget {
  const SessionGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return switch (session) {
      AsyncData(:final value) => switch (value) {
        NeedsLink(:final revoked, :final pendingEvents) => LinkScreen(
          revoked: revoked,
          pendingEvents: pendingEvents,
        ),
        NeedsPin(:final info) => PinScreen(info: info),
        SignedIn(:final staff, :final info) => HomeScreen(
          staff: staff,
          info: info,
        ),
        WaiterPaired(:final link) => WaiterGate(link: link),
      },
      AsyncError(:final error) => Scaffold(
        body: Center(child: Text('No se pudo abrir la caja: $error')),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}
