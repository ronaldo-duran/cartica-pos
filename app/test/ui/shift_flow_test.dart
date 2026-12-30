import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/data/secure/token_store.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:cartica_pos/src/features/session/providers.dart';
import 'package:cartica_pos/src/ui/home_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

/// Abrir, mover efectivo y cerrar el turno sin internet (spec 006).
void main() {
  late AppDatabase db;

  setUp(() => db = memoryDatabase());
  tearDown(() => db.close());

  const info = RegisterInfo(
    merchantName: 'Fritos',
    registerName: 'Caja 1',
    prefix: 'C1',
  );

  Future<void> show(WidgetTester tester, Staff staff) async {
    tester.view.physicalSize = const Size(1200, 2000);
    addTearDown(tester.view.resetPhysicalSize);
    final cloud = FakeCloud()..offline = true;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
          httpClientProvider.overrideWithValue(cloud.client),
        ],
        child: MaterialApp(
          home: HomeScreen(staff: staff, info: info),
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('abre, registra una salida y cierra con diferencia', (
    tester,
  ) async {
    const ana = Staff(id: 'S1', name: 'Ana', role: 'cashier', pinHash: '');
    await show(tester, ana);

    expect(find.textContaining('No hay turno abierto'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('opening-cash')), 'abc');
    await tester.tap(find.byKey(const Key('open-shift')));
    await settle(tester);
    expect(find.textContaining('sin decimales'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('opening-cash')), '50.000');
    await tester.tap(find.byKey(const Key('open-shift')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('nav-shift')));
    await settle(tester);
    expect(find.textContaining(r'base $ 50.000'), findsOneWidget);

    await tester.tap(find.byKey(const Key('cash-move')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('cash-save')));
    await settle(tester);
    expect(find.byKey(const Key('cash-error')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('cash-amount')), '10000');
    await tester.tap(find.byKey(const Key('cash-save')));
    await settle(tester);
    expect(find.text('Escribe el motivo.'), findsOneWidget);
    await tester.tap(find.text('Entrada'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salida'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('cash-reason')), 'Hielo');
    await tester.tap(find.byKey(const Key('cash-save')));
    await settle(tester);
    expect(find.text('Movimiento guardado'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('close-shift')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('close-shift')));
    await settle(tester);
    expect(find.textContaining(r'Esperado: $ 40.000'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('counted-cash')), '');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('close-confirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('close-confirm')));
    await settle(tester);
    expect(find.byKey(const Key('close-error')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('counted-cash')), '39000');
    await tester.pump();
    // La diferencia se ve mientras se cuenta (RF-018-11).
    expect(find.text(r'Faltan $ 1.000'), findsOneWidget);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('close-confirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('close-confirm')));
    await settle(tester);

    expect(find.text('Turno cerrado'), findsOneWidget);
    final diff = tester.widget<Text>(find.byKey(const Key('difference-cash')));
    expect(diff.data, r'Faltan $ 1.000');

    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    await tester.ensureVisible(find.byKey(const Key('close-copy')));
    await tester.tap(find.byKey(const Key('close-copy')));
    await settle(tester);
    expect(copied, startsWith('Cierre de '));
    expect(copied, contains(r'Efectivo: esperado $ 40.000'));
    expect(copied, contains(r'diferencia -$ 1.000'));
    expect(
      copied,
      contains('Transferencia: esperado \$ 0, contado \$ 0, cuadra'),
    );

    await tester.ensureVisible(find.byKey(const Key('close-done')));
    await tester.tap(find.byKey(const Key('close-done')));
    await settle(tester);
    expect(find.byKey(const Key('shift-closed')), findsOneWidget);
    await tester.tap(find.byKey(const Key('nav-tables')));
    await settle(tester);
    expect(find.textContaining('No hay turno abierto'), findsOneWidget);

    final types = await tester.runAsync(
      () async =>
          (await db.select(db.outbox).get()).map((e) => e.type).toList(),
    );
    expect(types, ['shift.opened', 'cash.moved', 'shift.closed']);
  });

  testWidgets('la cocina no maneja turnos', (tester) async {
    await show(
      tester,
      const Staff(id: 'S2', name: 'Luis', role: 'kitchen', pinHash: ''),
    );
    expect(find.text('Tu rol no abre ni cierra turnos.'), findsOneWidget);
  });
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pumpAndSettle();
  }
}
