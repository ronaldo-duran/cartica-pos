/// Carta de `GET /api/v1/menu` (docs/contracts/api-v1.md, spec 002).
library;

import 'breb_models.dart';
import 'floor_models.dart';

class MenuDto {
  const MenuDto({
    required this.version,
    required this.changed,
    this.stations = const [],
    this.categories = const [],
    this.products = const [],
    this.modifierGroups = const [],
    this.floor = const [],
    this.breb,
  });

  factory MenuDto.fromJson(Map<String, Object?> json) {
    List<Map<String, Object?>> list(String key) =>
        (json[key] as List<Object?>? ?? const []).cast<Map<String, Object?>>();
    return MenuDto(
      version: json['version']! as int,
      changed: json['changed']! as bool,
      stations: list('stations')
          .map(
            (e) =>
                StationDto(id: e['id']! as String, name: e['name']! as String),
          )
          .toList(),
      categories: list('categories')
          .map(
            (e) => CategoryDto(
              id: e['id']! as String,
              name: e['name']! as String,
              position: e['position']! as int,
            ),
          )
          .toList(),
      products: list('products').map(ProductDto.fromJson).toList(),
      modifierGroups: list('modifier_groups')
          .map(ModifierGroupDto.fromJson)
          .toList(),
      floor: list('floor').map(FloorArea.fromJson).toList(),
      breb: json['breb'] is Map<String, Object?>
          ? BrebConfig.fromJson(json['breb']! as Map<String, Object?>)
          : null,
    );
  }

  final int version;
  final bool changed;
  final List<StationDto> stations;
  final List<CategoryDto> categories;
  final List<ProductDto> products;
  final List<ModifierGroupDto> modifierGroups;

  /// Plano del restaurante (spec 017). Vacio si el comercio no lo dibujo.
  final List<FloorArea> floor;

  /// Cobro por Bre-B (spec 014). Null si el comercio no lo usa.
  final BrebConfig? breb;
}

class StationDto {
  const StationDto({required this.id, required this.name});

  final String id;
  final String name;
}

class CategoryDto {
  const CategoryDto({
    required this.id,
    required this.name,
    required this.position,
  });

  final String id;
  final String name;
  final int position;
}

class ProductDto {
  const ProductDto({
    required this.id,
    required this.categoryId,
    required this.stationId,
    required this.name,
    required this.description,
    required this.price,
    required this.position,
    required this.isSoldOut,
    required this.soldOutChangedAt,
    required this.modifierGroupIds,
  });

  factory ProductDto.fromJson(Map<String, Object?> json) => ProductDto(
    id: json['id']! as String,
    categoryId: json['category_id']! as String,
    stationId: json['station_id'] as String?,
    name: json['name']! as String,
    description: json['description'] as String?,
    price: json['price']! as int,
    position: json['position']! as int,
    isSoldOut: json['is_sold_out']! as bool,
    soldOutChangedAt: json['sold_out_changed_at'] == null
        ? null
        : DateTime.parse(json['sold_out_changed_at']! as String),
    modifierGroupIds: (json['modifier_group_ids']! as List<Object?>)
        .cast<String>(),
  );

  final String id;
  final String categoryId;
  final String? stationId;
  final String name;
  final String? description;
  final int price;
  final int position;
  final bool isSoldOut;
  final DateTime? soldOutChangedAt;
  final List<String> modifierGroupIds;
}

class ModifierGroupDto {
  const ModifierGroupDto({
    required this.id,
    required this.name,
    required this.minChoices,
    required this.maxChoices,
    required this.options,
  });

  factory ModifierGroupDto.fromJson(Map<String, Object?> json) =>
      ModifierGroupDto(
        id: json['id']! as String,
        name: json['name']! as String,
        minChoices: json['min_choices']! as int,
        maxChoices: json['max_choices']! as int,
        options: (json['options']! as List<Object?>)
            .cast<Map<String, Object?>>()
            .map(
              (o) => ModifierOptionDto(
                id: o['id']! as String,
                name: o['name']! as String,
                price: o['price']! as int,
              ),
            )
            .toList(),
      );

  final String id;
  final String name;
  final int minChoices;
  final int maxChoices;
  final List<ModifierOptionDto> options;
}

class ModifierOptionDto {
  const ModifierOptionDto({
    required this.id,
    required this.name,
    required this.price,
  });

  final String id;
  final String name;
  final int price;
}
