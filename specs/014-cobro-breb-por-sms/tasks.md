# 014 · Tareas

- **Spec:** `./spec.md`
- **Plan:** `./plan.md`

| ID | Tarea | Requisitos | Estado | Verificacion |
| --- | --- | --- | --- | --- |
| T-014-01 | Medio Bre-B y configuracion en el panel | RF-014-01, RF-014-06 | Hecha | `cloud/tests/Feature/Sync/BrebTest.php`, `cloud/tests/Feature/Api/MenuTest.php` |
| T-014-02 | Pago Bre-B con su confirmacion en la nube | RF-014-07, RNF-014-01 | Hecha | `BrebTest.php`, `cloud/tests/Feature/Reports/ReportsTest.php` |
| T-014-03 | Lectura del SMS del banco | RF-014-06, RNF-014-01, CA-014-02 | Hecha | `app/test/features/breb/sms_parser_test.dart` |
| T-014-04 | Espera, cruce por valor y confirmacion | RF-014-02, RF-014-03, RF-014-04, CA-014-01 | Hecha | `app/test/features/breb/breb_waiter_test.dart` |
| T-014-05 | Lector de SMS en Android y reenvio desde el celular | RF-014-05 | Hecha | `breb_waiter_test.dart`, `app/test/features/lan_test.dart` |
| T-014-06 | Pantallas de cobro, espera y cierre | RF-014-01, RF-014-04, RF-014-07, RNF-014-02 | Hecha | `app/test/ui/breb_flow_test.dart` |
| T-014-07 | Probar con el banco y un SMS real del piloto | RF-014-06, PA-014-01 | Pendiente (Ronaldo) | |
