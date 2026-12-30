import 'package:cartica_pos/src/data/api/menu_models.dart';
import 'package:cartica_pos/src/data/api/models.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/data/secure/token_store.dart';
import 'package:cartica_pos/src/features/events/event_recorder.dart';
import 'package:cartica_pos/src/features/menu/menu_repository.dart';
import 'package:cartica_pos/src/features/printing/printers.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:cartica_pos/src/features/session/providers.dart';
import 'package:cartica_pos/src/ui/home_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/printing/print_service_test.dart' show FakeTransport;
import '../helpers.dart';
import 'shift_flow_test.dart' show settle;

/// Configurar una impresora e imprimir sin frenar la venta (spec 005).
void main() {
  late AppDatabase db;
  late FakeTransport transport;
  String? clipboard;

  const info = RegisterInfo(
    merchantName: 'Fritos',
    registerName: 'Caja 1',
    prefix: 'C1',
  );
  const owner = Staff(
    id: '01JF0000000000000000000002',
    name: 'Ana',
    role: 'owner',
    pinHash: '',
  );
  const empanada = Key('add-01JF0000000000000000000012');

  setUp(() async {
    db = memoryDatabase();
    transport = FakeTransport();
    clipboard = null;
    await LocalStore(db).saveBootstrap(
      BootstrapDto.fromJson(bootstrapJson()),
      now: DateTime.utc(2026),
    );
    await MenuRepository(
      db,
      EventRecorder(db),
    ).apply(MenuDto.fromJson(contractExample('menu')));
  });
  tearDown(() => db.close());

  Future<void> show(WidgetTester tester, Staff staff) async {
    tester.view.physicalSize = const Size(1366, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard =
              (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
          httpClientProvider.overrideWithValue(
            (FakeCloud()..offline = true).client,
          ),
          printerTransportProvider.overrideWithValue(transport),
        ],
        child: MaterialApp(
          home: HomeScreen(staff: staff, info: info),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(key));
    await settle(tester);
  }

  /// Deja pasar los avisos que ya se mostraron.
  Future<void> dismissToasts(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 11));
    await settle(tester);
  }

  testWidgets('el dueno configura la impresora y la caja imprime', (
    tester,
  ) async {
    await show(tester, owner);
    await tap(tester, const Key('nav-shift'));
    await tap(tester, const Key('open-printers'));
    expect(find.textContaining('Sin impresoras'), findsOneWidget);

    await tap(tester, const Key('printer-add'));
    await tap(tester, const Key('printer-save'));
    expect(find.byKey(const Key('printer-error')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('printer-name')), 'Cocina');
    await tester.enterText(
      find.byKey(const Key('printer-address')),
      '192.168.1.50',
    );
    await tester.enterText(find.byKey(const Key('printer-port')), '0');
    await tap(tester, const Key('printer-save'));
    expect(find.textContaining('65535'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('printer-port')), '9100');
    await tester.tap(find.text('58 mm'));
    await settle(tester);
    await tap(tester, const Key('printer-drawer'));
    await tap(tester, const Key('printer-courier'));
    await tap(tester, const Key('printer-station-01JF0000000000000000000010'));
    await tap(tester, const Key('printer-save'));
    expect(find.text('Cocina'), findsOneWidget);
    expect(find.textContaining('58 mm · tickets · 1 estacion'), findsOneWidget);

    final saved = (await tester.runAsync(() => PrinterStore(db).all()))!.single;
    expect(saved.openDrawer, isTrue);
    expect(saved.courierCopy, isTrue);

    await tap(tester, Key('printer-test-${saved.id}'));
    expect(find.text('Prueba enviada'), findsOneWidget);
    expect(transport.text(saved.id), contains('Pagina de prueba'));
    transport.sent.clear();

    // Editar: pasar a USB compartida en Windows.
    await tap(tester, Key('printer-${saved.id}'));
    await tester.tap(find.text('USB en Windows'));
    await settle(tester);
    expect(find.byKey(const Key('printer-port')), findsNothing);
    await tester.enterText(find.byKey(const Key('printer-address')), 'POS58');
    await tap(tester, const Key('printer-save'));
    expect(find.textContaining('USB en Windows · POS58'), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    await dismissToasts(tester);

    // Vender: la comanda sale al enviar.
    await tap(tester, const Key('nav-tables'));
    await tester.enterText(find.byKey(const Key('opening-cash')), '0');
    await tap(tester, const Key('open-shift'));
    await tap(tester, const Key('new-order'));
    await tap(tester, const Key('order-create'));
    await tap(tester, empanada);
    await tap(tester, const Key('option-01JF0000000000000000000014'));
    await tap(tester, const Key('item-add'));
    await tap(tester, const Key('order-send'));
    expect(transport.text(saved.id), contains('1 x Empanada'));
    await dismissToasts(tester);
    transport.sent.clear();
    await tap(tester, const Key('order-reprint'));
    expect(transport.text(saved.id), contains('*** COPIA ***'));

    // Al cobrar con la impresora apagada el pedido queda cobrado y avisa.
    transport
      ..sent.clear()
      ..off.add(saved.id);
    await tap(tester, const Key('order-pay'));
    await tap(tester, const Key('pay-confirm'));
    expect(find.text('No hay pedidos abiertos.'), findsOneWidget);
    await dismissToasts(tester);
    expect(find.byKey(const Key('print-failed')), findsOneWidget);
    transport.off.clear();
    await tester.tap(find.text('Reintentar'));
    await settle(tester);
    expect(transport.text(saved.id), contains('no es una factura'));

    // Reimprimir como COPIA y copiar el texto.
    transport.sent.clear();
    await tap(tester, const Key('nav-shift'));
    await tap(tester, const Key('paid-orders'));
    await tap(tester, const Key('reprint-C1-0001'));
    expect(transport.text(saved.id), contains('*** COPIA ***'));
    await tap(tester, const Key('copy-C1-0001'));
    expect(find.textContaining('Ticket copiado'), findsOneWidget);
    expect(clipboard, contains('C1-0001'));

    // Quitar la impresora.
    await tester.pageBack();
    await settle(tester);
    await tap(tester, const Key('open-printers'));
    await tap(tester, Key('printer-delete-${saved.id}'));
    expect(find.textContaining('Sin impresoras'), findsOneWidget);
  });

  testWidgets('el cajero no ve la configuracion de impresoras', (tester) async {
    const cashier = Staff(id: 'S1', name: 'Luz', role: 'cashier', pinHash: '');
    await show(tester, cashier);
    await tap(tester, const Key('nav-shift'));
    expect(find.byKey(const Key('open-printers')), findsNothing);
  });
}
