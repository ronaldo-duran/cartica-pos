/// Plano del restaurante que llega con la carta (spec 017, campo `floor` de
/// `GET /api/v1/menu`). Solo trae las mesas activas.
library;

class FloorArea {
  const FloorArea({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    this.tables = const [],
    this.elements = const [],
  });

  factory FloorArea.fromJson(Map<String, Object?> json) {
    List<Map<String, Object?>> list(String key) =>
        (json[key] as List<Object?>? ?? const []).cast<Map<String, Object?>>();
    return FloorArea(
      id: json['id']! as String,
      name: json['name']! as String,
      width: json['width']! as int,
      height: json['height']! as int,
      tables: list('tables').map(FloorTable.fromJson).toList(),
      elements: list('elements').map(FloorElement.fromJson).toList(),
    );
  }

  final String id;
  final String name;
  final int width;
  final int height;
  final List<FloorTable> tables;
  final List<FloorElement> elements;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'width': width,
    'height': height,
    'tables': [for (final t in tables) t.toJson()],
    'elements': [for (final e in elements) e.toJson()],
  };
}

/// Lo que ocupa celdas en la cuadricula.
abstract class FloorItem {
  int get x;
  int get y;
  int get width;
  int get height;
}

class FloorTable implements FloorItem {
  const FloorTable({
    required this.id,
    required this.name,
    required this.seats,
    required this.shape,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  factory FloorTable.fromJson(Map<String, Object?> json) => FloorTable(
    id: json['id']! as String,
    name: json['name']! as String,
    seats: json['seats']! as int,
    shape: json['shape']! as String,
    x: json['x']! as int,
    y: json['y']! as int,
    width: json['width']! as int,
    height: json['height']! as int,
  );

  final String id;
  final String name;
  final int seats;

  /// square, round o rect.
  final String shape;
  @override
  final int x;
  @override
  final int y;
  @override
  final int width;
  @override
  final int height;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'seats': seats,
    'shape': shape,
    'x': x,
    'y': y,
    'width': width,
    'height': height,
  };
}

class FloorElement implements FloorItem {
  const FloorElement({
    required this.id,
    required this.kind,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.label,
  });

  factory FloorElement.fromJson(Map<String, Object?> json) => FloorElement(
    id: json['id']! as String,
    kind: json['kind']! as String,
    label: json['label'] as String?,
    x: json['x']! as int,
    y: json['y']! as int,
    width: json['width']! as int,
    height: json['height']! as int,
  );

  final String id;

  /// wall, bar, door, kitchen, restroom o plant.
  final String kind;
  final String? label;
  @override
  final int x;
  @override
  final int y;
  @override
  final int width;
  @override
  final int height;

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind,
    'label': label,
    'x': x,
    'y': y,
    'width': width,
    'height': height,
  };
}
