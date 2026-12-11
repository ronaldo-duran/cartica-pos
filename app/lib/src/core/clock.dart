/// Reloj inyectable, para probar vencimientos sin esperar.
typedef Clock = DateTime Function();

DateTime systemClock() => DateTime.now().toUtc();
