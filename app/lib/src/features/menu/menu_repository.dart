import 'dart:convert';

import 'package:drift/drift.dart';

import '../../data/api/breb_models.dart';
import '../../data/api/floor_models.dart';
import '../../data/api/menu_models.dart';
import '../../data/db/database.dart';
import '../events/event_recorder.dart';

/// Opcion de un adicional en la caja.
class MenuOption {
  const MenuOption({required this.id, required this.name, required this.price});

  final String id;
  final String name;
  final int price;
}

/// Grupo de adicionales de un producto.
class MenuModifierGroup {
  const MenuModifierGroup({
    required this.id,
    required this.name,
    required this.minChoices,
    required this.maxChoices,
    required this.options,
  });

  final String id;
  final String name;
  final int minChoices;
  final int maxChoices;
  final List<MenuOption> options;
}

/// Producto como lo ve la caja, con el agotado ya resuelto.
class MenuProduct {
  const MenuProduct({
    required this.id,
    required this.name,
    required this.price,
    required this.isSoldOut,
    required this.stationId,
    required this.modifierGroups,
    this.description,
  });

  final String id;
  final String name;
  final String? description;
  final int price;
  final bool isSoldOut;
  final String? stationId;
  final List<MenuModifierGroup> modifierGroups;
}

class MenuCategory {
  const MenuCategory({
    required this.id,
    required this.name,
    required this.products,
  });

  final String id;
  final String name;
  final List<MenuProduct> products;
}

/// La carta en la caja (spec 002).
class MenuRepository {
  MenuRepository(this._db, this._events);

  static const versionKey = 'menu_version';
  static const floorKey = 'menu_floor';
  static const brebKey = 'menu_breb';
  static const eventSoldOut = 'product.availability_changed';

  final AppDatabase _db;
  final EventRecorder _events;

  /// Version local; -1 si nunca se descargo.
  Future<int> version() async =>
      int.tryParse(await _db.readSetting(versionKey) ?? '') ?? -1;

  /// Reemplaza la carta entera en una transaccion: o queda la nueva completa
  /// o la anterior intacta (CA-002-02).
  Future<void> apply(MenuDto menu) {
    return _db.transaction(() async {
      await _db.delete(_db.productModifierGroups).go();
      await _db.delete(_db.modifierOptions).go();
      await _db.delete(_db.modifierGroups).go();
      await _db.delete(_db.products).go();
      await _db.delete(_db.categories).go();
      await _db.delete(_db.stations).go();

      await _db.batch((b) {
        b
          ..insertAll(_db.stations, [
            for (final s in menu.stations)
              StationsCompanion.insert(id: s.id, name: s.name),
          ])
          ..insertAll(_db.categories, [
            for (final c in menu.categories)
              CategoriesCompanion.insert(
                id: c.id,
                name: c.name,
                position: c.position,
              ),
          ])
          ..insertAll(_db.products, [
            for (final p in menu.products)
              ProductsCompanion.insert(
                id: p.id,
                categoryId: p.categoryId,
                stationId: Value(p.stationId),
                name: p.name,
                description: Value(p.description),
                price: p.price,
                position: p.position,
                isSoldOut: p.isSoldOut,
                soldOutChangedAt: Value(p.soldOutChangedAt),
              ),
          ])
          ..insertAll(_db.productModifierGroups, [
            for (final p in menu.products)
              for (final (i, g) in p.modifierGroupIds.indexed)
                ProductModifierGroupsCompanion.insert(
                  productId: p.id,
                  groupId: g,
                  position: i,
                ),
          ])
          ..insertAll(_db.modifierGroups, [
            for (final g in menu.modifierGroups)
              ModifierGroupsCompanion.insert(
                id: g.id,
                name: g.name,
                minChoices: g.minChoices,
                maxChoices: g.maxChoices,
              ),
          ])
          ..insertAll(_db.modifierOptions, [
            for (final g in menu.modifierGroups)
              for (final (i, o) in g.options.indexed)
                ModifierOptionsCompanion.insert(
                  id: o.id,
                  groupId: g.id,
                  name: o.name,
                  price: o.price,
                  position: i,
                ),
          ]);
      });

      // Un agotado local que la nube ya conoce (o supero) deja de mandar.
      for (final p in menu.products) {
        final changedAt = p.soldOutChangedAt;
        if (changedAt != null) {
          await (_db.delete(_db.soldOutOverrides)..where(
                (o) =>
                    o.productId.equals(p.id) &
                    o.changedAt.isSmallerOrEqualValue(changedAt),
              ))
              .go();
        }
      }
      // El plano es de solo lectura en la caja: viaja entero como JSON.
      await _db.writeSetting(
        floorKey,
        jsonEncode([for (final a in menu.floor) a.toJson()]),
      );
      final breb = menu.breb;
      if (breb == null) {
        await _db.deleteSetting(brebKey);
      } else {
        await _db.writeSetting(brebKey, jsonEncode(breb.toJson()));
      }
      await _db.writeSetting(versionKey, '${menu.version}');
    });
  }

  /// Llave, QR y reglas del SMS de Bre-B; null si no cobra por Bre-B.
  Future<BrebConfig?> brebConfig() async {
    final raw = await _db.readSetting(brebKey);
    return raw == null
        ? null
        : BrebConfig.fromJson(jsonDecode(raw) as Map<String, Object?>);
  }

  /// La carta como la entrega la nube (`GET /api/v1/menu`), con los agotados
  /// de esta caja ya aplicados. La caja principal se la da a los celulares
  /// de los meseros (RF-011-04).
  Future<Map<String, Object?>> snapshotJson() async {
    final effective = {
      for (final c in await load())
        for (final p in c.products) p.id: p.isSoldOut,
    };
    final links = await (_db.select(
      _db.productModifierGroups,
    )..orderBy([(l) => OrderingTerm.asc(l.position)])).get();
    final options = await (_db.select(
      _db.modifierOptions,
    )..orderBy([(o) => OrderingTerm.asc(o.position)])).get();
    return {
      'version': await version(),
      'changed': true,
      'stations': [
        for (final s in await _db.select(_db.stations).get())
          {'id': s.id, 'name': s.name},
      ],
      'categories': [
        for (final c in await _db.select(_db.categories).get())
          {'id': c.id, 'name': c.name, 'position': c.position},
      ],
      'products': [
        for (final p in await _db.select(_db.products).get())
          {
            'id': p.id,
            'category_id': p.categoryId,
            'station_id': p.stationId,
            'name': p.name,
            'description': p.description,
            'price': p.price,
            'position': p.position,
            'is_sold_out': effective[p.id] ?? p.isSoldOut,
            'sold_out_changed_at': null,
            'modifier_group_ids': [
              for (final l in links)
                if (l.productId == p.id) l.groupId,
            ],
          },
      ],
      'modifier_groups': [
        for (final g in await _db.select(_db.modifierGroups).get())
          {
            'id': g.id,
            'name': g.name,
            'min_choices': g.minChoices,
            'max_choices': g.maxChoices,
            'options': [
              for (final o in options)
                if (o.groupId == g.id)
                  {'id': o.id, 'name': o.name, 'price': o.price},
            ],
          },
      ],
      'floor': [for (final a in await floor()) a.toJson()],
      'breb': (await brebConfig())?.toJson(),
    };
  }

  /// Plano del restaurante (spec 017). Vacio si no hay (RF-017-06).
  Future<List<FloorArea>> floor() async {
    final raw = await _db.readSetting(floorKey);
    if (raw == null || raw.isEmpty) {
      return const [];
    }
    return (jsonDecode(raw) as List<Object?>)
        .cast<Map<String, Object?>>()
        .map(FloorArea.fromJson)
        .toList();
  }

  /// La carta para vender, ordenada y con el agotado mas reciente.
  Future<List<MenuCategory>> load() async {
    final categories = await (_db.select(
      _db.categories,
    )..orderBy([(c) => OrderingTerm.asc(c.position)])).get();
    final products = await (_db.select(
      _db.products,
    )..orderBy([(p) => OrderingTerm.asc(p.position)])).get();
    final overrides = {
      for (final o in await _db.select(_db.soldOutOverrides).get())
        o.productId: o,
    };
    final groups = {
      for (final g in await _db.select(_db.modifierGroups).get()) g.id: g,
    };
    final options = await (_db.select(
      _db.modifierOptions,
    )..orderBy([(o) => OrderingTerm.asc(o.position)])).get();
    final links = await (_db.select(
      _db.productModifierGroups,
    )..orderBy([(l) => OrderingTerm.asc(l.position)])).get();

    MenuModifierGroup group(String id) {
      final g = groups[id]!;
      return MenuModifierGroup(
        id: g.id,
        name: g.name,
        minChoices: g.minChoices,
        maxChoices: g.maxChoices,
        options: [
          for (final o in options.where((o) => o.groupId == id))
            MenuOption(id: o.id, name: o.name, price: o.price),
        ],
      );
    }

    MenuProduct product(Product p) {
      final local = overrides[p.id];
      final remoteAt = p.soldOutChangedAt;
      final soldOut =
          local != null &&
              (remoteAt == null || local.changedAt.isAfter(remoteAt))
          ? local.isSoldOut
          : p.isSoldOut;
      return MenuProduct(
        id: p.id,
        name: p.name,
        description: p.description,
        price: p.price,
        isSoldOut: soldOut,
        stationId: p.stationId,
        modifierGroups: [
          for (final l in links.where(
            (l) => l.productId == p.id && groups.containsKey(l.groupId),
          ))
            group(l.groupId),
        ],
      );
    }

    return [
      for (final c in categories)
        MenuCategory(
          id: c.id,
          name: c.name,
          products: [
            for (final p in products.where((p) => p.categoryId == c.id))
              product(p),
          ],
        ),
    ];
  }

  /// Marca agotado o disponible, con o sin internet (RF-002-09): cambio
  /// local mas evento en la misma transaccion.
  Future<void> setSoldOut({
    required String productId,
    required bool soldOut,
    required String staffId,
  }) {
    return _db.transaction(() async {
      final now = _events.clock();
      await _db
          .into(_db.soldOutOverrides)
          .insertOnConflictUpdate(
            SoldOutOverridesCompanion.insert(
              productId: productId,
              isSoldOut: soldOut,
              changedAt: now,
            ),
          );
      await _events.record(
        type: eventSoldOut,
        staffId: staffId,
        payload: {
          'product_id': productId,
          'is_sold_out': soldOut,
          'changed_at': now.toIso8601String(),
        },
      );
    });
  }
}
