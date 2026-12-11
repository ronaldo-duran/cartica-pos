/// Medios de pago de la fase 1 (RF-003-07). El datafono es externo: la caja
/// solo anota el valor (pagos integrados en la spec 014).
enum PaymentMethod {
  cash('Efectivo'),
  transfer('Transferencia'),
  card('Datafono');

  const PaymentMethod(this.label);

  final String label;
}
