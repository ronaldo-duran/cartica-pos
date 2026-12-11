import 'dart:convert';

import 'package:cartica_pos/src/data/api/menu_models.dart';
import 'package:cartica_pos/src/data/db/database.dart';
import 'package:cartica_pos/src/features/events/event_recorder.dart';
import 'package:cartica_pos/src/features/menu/menu_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

MenuDto menu({
  int version = 1,
  bool soldOut = false,
  DateTime? soldOutAt,
  List<Map<String, Object?>>? extraProducts,
}) {
  final json = contractExample('menu');
  json['version'] = version;
  final product =
      (json['products']! as List<Object?>).first! as Map<String, Object?>;
  product['is_sold_out'] = soldOut;
  product['sold_out_changed_at'] = soldOutAt?.toIso8601String();
  if (extraProducts != null) {
    (json['products']! as List<Object?>).addAll(extraProducts);
  }
  return MenuDto.fromJson(json);
}

void main() {
  late AppDatabase db;
  late MenuRepository repo;
  var now = DateTime.utc(2026, 12, 11, 12);

  setUp(() {
    now = DateTime.utc(2026, 12, 11, 12);
    db = memoryDatabase();
    repo = MenuRepository(db, EventRecorder(db, clock: () => now));
  });

  tearDown(() => db.close());

  test('sin carta la version es -1', () async {
    expect(await repo.version(), -1);
    expect(await repo.load(), isEmpty);
  });

  test('aplica la carta del contrato y la lee ordenada', () async {
    await repo.apply(menu(version: 12));

    expect(await repo.version(), 12);
    final categories = await repo.load();
    final product = categories.single.products.single;
    expect(categories.single.name, 'Fritos');
    expect(product.name, 'Empanada');
    expect(product.price, 2500);
    expect(product.description, 'De carne, con aji');
    expect(product.modifierGroups.single.name, 'Salsas');
    expect(product.modifierGroups.single.options.single.name, 'Aji');
    expect(product.modifierGroups.single.maxChoices, 2);
  });

  test('lo que ya no viene desaparece (RF-002-08)', () async {
    await repo.apply(menu());
    final json = contractExample('menu')
      ..['version'] = 2
      ..['products'] = <Object?>[];
    await repo.apply(MenuDto.fromJson(json));

    expect((await repo.load()).single.products, isEmpty);
  });

  test('una carta que falla a la mitad deja la anterior (CA-002-02)', () async {
    await repo.apply(menu());
    final broken = menu(
      version: 2,
      extraProducts: [
        // Mismo id: la insercion falla dentro de la transaccion.
        {
          ...(contractExample('menu')['products']! as List<Object?>).first!
              as Map<String, Object?>,
        },
      ],
    );

    await expectLater(repo.apply(broken), throwsA(anything));
    expect(await repo.version(), 1);
    expect((await repo.load()).single.products.single.name, 'Empanada');
  });

  test('marca agotado sin internet y deja el evento (RF-002-09)', () async {
    await repo.apply(menu());
    final productId = (await repo.load()).single.products.single.id;

    await repo.setSoldOut(productId: productId, soldOut: true, staffId: 'ana');

    expect((await repo.load()).single.products.single.isSoldOut, isTrue);
    final event = await db.select(db.outbox).getSingle();
    expect(event.type, 'product.availability_changed');
    expect(event.staffId, 'ana');
    expect(event.ulid, hasLength(26));
    expect(jsonDecode(event.payload), {
      'product_id': productId,
      'is_sold_out': true,
      'changed_at': now.toIso8601String(),
    });
  });

  test('una carta vieja no pisa el agotado local mas reciente', () async {
    await repo.apply(menu());
    final id = (await repo.load()).single.products.single.id;
    await repo.setSoldOut(productId: id, soldOut: true, staffId: 'ana');

    await repo.apply(
      menu(version: 2, soldOutAt: now.subtract(const Duration(minutes: 1))),
    );

    expect((await repo.load()).single.products.single.isSoldOut, isTrue);
  });

  test('un cambio mas reciente en la nube gana y limpia el local', () async {
    await repo.apply(menu());
    final id = (await repo.load()).single.products.single.id;
    await repo.setSoldOut(productId: id, soldOut: true, staffId: 'ana');

    await repo.apply(
      menu(version: 2, soldOutAt: now.add(const Duration(minutes: 1))),
    );

    expect((await repo.load()).single.products.single.isSoldOut, isFalse);
    expect(await db.select(db.soldOutOverrides).get(), isEmpty);
  });

  test(
    'guarda el plano con la carta y lo devuelve igual (RF-017-04)',
    () async {
      expect(await repo.floor(), isEmpty);
      await repo.apply(menu());
      final floor = await repo.floor();
      expect(floor.single.name, 'Salon');
      expect(floor.single.tables.single.name, '4');
      expect(floor.single.tables.single.shape, 'round');
      expect(floor.single.elements.single.label, 'Barra');

      // Si el dueno borra el plano, la caja vuelve a escribir la mesa.
      final json = contractExample('menu')..['floor'] = <Object?>[];
      json['version'] = 2;
      await repo.apply(MenuDto.fromJson(json));
      expect(await repo.floor(), isEmpty);
    },
  );
}
