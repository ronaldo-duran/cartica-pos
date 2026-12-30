import 'package:cartica_pos/src/data/api/menu_models.dart';
import 'package:cartica_pos/src/data/api/models.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/data/secure/token_store.dart';
import 'package:cartica_pos/src/features/events/event_recorder.dart';
import 'package:cartica_pos/src/features/menu/menu_repository.dart';
import 'package:cartica_pos/src/features/orders/order_math.dart';
import 'package:cartica_pos/src/features/orders/order_repository.dart';
import 'package:cartica_pos/src/features/session/local_store.dart';
import 'package:cartica_pos/src/features/session/providers.dart';
import 'package:cartica_pos/src/features/shift/shift_repository.dart';
import 'package:cartica_pos/src/ui/home_screen.dart';
import 'package:cartica_pos/src/ui/link_screen.dart';
import 'package:cartica_pos/src/ui/pin_screen.dart';
import 'package:cartica_pos/src/ui/theme/cartica_theme.dart';
import 'package:cartica_pos/src/ui/waiter_screens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';
import 'shift_flow_test.dart' show settle;

/// Turno, cierre, carta, ajustes y entrada en todos los tamanos (spec 018).
void main() {
  late AppDatabase db;
  const owner = Staff(
    id: '01JF0000000000000000000002',
    name: 'Ana',
    role: 'owner',
    pinHash: '',
  );
  const info = RegisterInfo(
    merchantName: 'Fritos de la Quinta',
    registerName: 'Caja 1',
    prefix: 'C1',
  );
  const sizes = [
    Size(360, 640),
    Size(1024, 600),
    Size(1366, 768),
    Size(1920, 1080),
  ];

  setUp(() async {
    db = memoryDatabase();
    await LocalStore(db).saveBootstrap(
      BootstrapDto.fromJson(bootstrapJson()),
      now: DateTime.utc(2026),
    );
  });
  tearDown(() => db.close());

  Future<void> show(WidgetTester tester, Widget home, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          databaseProvider.overrideWithValue(db),
          tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
          httpClientProvider.overrideWithValue(
            (FakeCloud()..offline = true).client,
          ),
        ],
        child: MaterialApp(theme: carticaTheme(), home: home),
      ),
    );
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.byKey(Key(key)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key(key)));
    await settle(tester);
  }

  void check(WidgetTester tester, String where) {
    expect(tester.takeException(), isNull, reason: where);
    for (final e in find.bySubtype<ButtonStyleButton>().evaluate()) {
      final s = e.size!;
      expect(
        s.height >= 48 && s.width >= 48,
        isTrue,
        reason: '$where: ${e.widget.key} $s',
      );
    }
  }

  for (final size in sizes) {
    testWidgets('sin desbordes, botones de 48 dp: $size', (tester) async {
      await tester.runAsync(() async {
        final events = EventRecorder(db);
        final menu = MenuRepository(db, events);
        await menu.apply(MenuDto.fromJson(contractExample('menu')));
        await ShiftRepository(db, events).open(staff: owner, openingCash: 5000);
        await OrderRepository(
          db,
          events,
          LocalStore(db),
        ).create(staff: owner, kind: OrderKind.table, tableLabel: '4');
      });
      await show(tester, const HomeScreen(staff: owner, info: info), size);
      await tap(tester, 'open-menu');
      check(tester, 'carta');
      await tap(tester, 'nav-shift');
      check(tester, 'turno');
      // En pantalla ancha los cobrados ya estan a la vista (RF-018-10).
      expect(
        find.byKey(const Key('paid-orders')),
        size.width < 700 ? findsOneWidget : findsNothing,
      );
      for (final screen in [
        'close-shift',
        'cash-move',
        'open-printers',
        'open-principal',
      ]) {
        await tap(tester, screen);
        check(tester, screen);
        if (screen == 'close-shift') {
          expect(find.byKey(const Key('close-open-orders')), findsOneWidget);
        }
        if (screen == 'open-printers') {
          await tap(tester, 'printer-add');
          check(tester, 'impresora');
          await tester.pageBack();
          await settle(tester);
        }
        await tester.pageBack();
        await settle(tester);
      }
      for (final (name, home) in [
        ('pin', const PinScreen(info: info)),
        ('vincular', const LinkScreen(revoked: true, pendingEvents: 3)),
        ('mesero', const WaiterPairScreen()),
      ]) {
        await show(tester, home, size);
        check(tester, name);
      }
    });
  }

  testWidgets('el PIN muestra lo escrito, nunca cuantos digitos tiene', (
    tester,
  ) async {
    await show(tester, const PinScreen(info: info), const Size(360, 640));
    int dots() => find
        .descendant(
          of: find.byKey(const Key('pin-dots')),
          matching: find.byType(Container),
        )
        .evaluate()
        .length;
    expect(dots(), 0);
    await tap(tester, 'pin-1');
    await tap(tester, 'pin-2');
    expect(dots(), 2);
    await tap(tester, 'pin-back');
    expect(dots(), 1);
  });
}
