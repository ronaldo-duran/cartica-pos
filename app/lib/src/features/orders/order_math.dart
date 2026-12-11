/// Cuentas del pedido en pesos enteros (RF-003-03, RNF-003-03). Funciones
/// puras: la caja y las pruebas usan las mismas.
library;

/// Tipo de pedido (RF-003-01).
enum OrderKind {
  table('Mesa'),
  counter('Mostrador'),
  takeout('Para llevar'),
  delivery('Domicilio');

  const OrderKind(this.label);

  final String label;
}

/// Adicional elegido, con nombre y precio del momento.
class ChosenModifier {
  const ChosenModifier({
    required this.optionId,
    required this.name,
    required this.price,
  });

  factory ChosenModifier.fromJson(Map<String, Object?> json) => ChosenModifier(
    optionId: json['option_id']! as String,
    name: json['name']! as String,
    price: json['price']! as int,
  );

  final String optionId;
  final String name;
  final int price;

  Map<String, Object?> toJson() => {
    'option_id': optionId,
    'name': name,
    'price': price,
  };
}

/// (precio + adicionales) x cantidad.
int lineTotal({
  required int unitPrice,
  required List<ChosenModifier> modifiers,
  required int quantity,
}) {
  final extras = modifiers.fold(0, (sum, m) => sum + m.price);
  return (unitPrice + extras) * quantity;
}

enum DiscountKind { amount, percent }

/// Descuento en pesos sobre el subtotal. El porcentaje se redondea hacia
/// abajo y nunca pasa del subtotal.
int discountAmount({
  required int subtotal,
  required DiscountKind kind,
  required int value,
}) {
  final raw = kind == DiscountKind.percent ? subtotal * value ~/ 100 : value;
  if (raw < 0) {
    return 0;
  }
  return raw > subtotal ? subtotal : raw;
}

/// Total a cobrar: subtotal menos descuento mas domicilio. Nunca negativo.
int orderTotal({
  required int subtotal,
  required int discount,
  required int deliveryFee,
}) {
  final total = subtotal - discount + deliveryFee;
  return total < 0 ? 0 : total;
}

/// Reparto del cobro (RF-003-07, CA-003-02): lo que no se pago por otros
/// medios sale del efectivo entregado y el resto son vueltas.
class Settlement {
  const Settlement({
    required this.total,
    required this.transfer,
    required this.card,
    required this.cashTendered,
    this.breb = 0,
  });

  final int total;
  final int transfer;
  final int card;
  final int cashTendered;

  /// Bre-B (spec 014).
  final int breb;

  int get nonCash => transfer + card + breb;

  /// Efectivo que queda en la caja por este pedido.
  int get cash {
    final rest = total - nonCash;
    return rest < 0 ? 0 : rest;
  }

  int get change => cashTendered - cash;

  /// Por que no se puede cobrar, o null si se puede.
  String? get problem {
    if (transfer < 0 || card < 0 || breb < 0 || cashTendered < 0) {
      return 'Los valores no pueden ser negativos.';
    }
    if (nonCash > total) {
      return 'Transferencia, datafono y Bre-B pasan del total.';
    }
    if (cashTendered < cash) {
      return 'Falta efectivo para cubrir el total.';
    }
    return null;
  }
}

/// Numero visible: prefijo de la caja y secuencia de 4 digitos o mas
/// (RF-003-04).
String orderNumber(String prefix, int sequence) =>
    '$prefix-${sequence.toString().padLeft(4, '0')}';
