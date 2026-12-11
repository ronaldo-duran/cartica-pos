# 005 · Tareas

- **Spec:** `./spec.md`
- **Plan:** `./plan.md`

| ID | Tarea | Requisitos | Estado | Verificacion |
| --- | --- | --- | --- | --- |
| T-005-01 | Texto de comanda y ticket con funciones puras | RF-005-04, RF-005-05, RF-005-06, RNF-005-02 | Hecha | `test/features/printing/slips_test.dart` |
| T-005-02 | Bytes ESC/POS con tildes, corte y cajon | RF-005-01, PA-005-02 | Hecha | `slips_test.dart` |
| T-005-03 | Impresoras por red y USB compartida en Windows | RF-005-01, RF-005-02 | Hecha | `test/features/printing/print_service_test.dart` |
| T-005-04 | Pantalla de impresoras y pagina de prueba | RF-005-02, RF-005-03 | Hecha | `test/ui/print_flow_test.dart` |
| T-005-05 | Comanda por estacion al enviar y al cobrar | RF-005-04, CA-005-01 | Hecha | `print_service_test.dart`, `print_flow_test.dart` |
| T-005-06 | Ticket al cobrar y copia del domiciliario | RF-005-05, seccion 8 | Hecha | `print_service_test.dart` |
| T-005-07 | Reimpresion marcada como copia | RF-005-07 | Hecha | `print_flow_test.dart` |
| T-005-08 | Falla sin perder el pedido y reintento | RF-005-08, RNF-005-01, CA-005-02 | Hecha | `print_service_test.dart`, `print_flow_test.dart` |
| T-005-09 | Copiar el ticket como texto | RF-005-09 (cambio) | Hecha | `print_flow_test.dart` |
| T-005-10 | Bluetooth y USB directo en Android | RF-005-01 | Pendiente (impresora del piloto) | |
| T-005-11 | Probar con tres modelos reales y medir menos de 3 s | Objetivos | Pendiente (impresoras reales) | `docs/hardware.md` |
