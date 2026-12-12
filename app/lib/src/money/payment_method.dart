/// Medios de pago (RF-003-07, RF-014-01). El datafono es externo: la caja
/// solo anota el valor. Bre-B se confirma con el SMS del banco o a mano.
enum PaymentMethod {
  cash('Efectivo'),
  transfer('Transferencia'),
  card('Datafono'),
  breb('Bre-B');

  const PaymentMethod(this.label);

  final String label;
}
