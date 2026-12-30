# 018 · Plan de implementacion

- **Spec:** `./spec.md`
- **Estado:** Borrador
- **Fecha:** 2026-12-30

## 1. Arquitectura

Solo cambia `app/lib/src/ui/`. Repositorios, eventos, sincronizacion, LAN y
Bre-B quedan igual. Ahi mismo:

- `ui/theme/`: `CarticaTheme` (un `ThemeData` completo) y `CarticaColors`, una
  `ThemeExtension` con los colores de estado. Ninguna pantalla escribe un color
  a mano.
- `ui/widgets/`: piezas compartidas por caja y mesero: `AppShell` (navegacion),
  `ProductTile`, `OrderTile`, `Keypad`, `StatusNotice`, `MoneyText`.
- `HomeScreen` pasa a ser el `AppShell` con sus cuatro secciones. Las pantallas
  de hoy se mueven a su seccion, sin duplicar logica.

Corte entre angosto y ancho: 700 dp, el que ya usa el pedido.

## 2. Modelo de datos

Sin cambios. Los totales y conteos salen de `OrderView` y `ShiftSummary`.

## 3. Pantallas

| Pantalla | De donde sale | Requisitos |
| --- | --- | --- |
| Mesas | `FloorPlanView` y `OpenOrdersList` | RF-018-03, RF-018-04 |
| Pedido y adicionales | `OrderScreen`, `ItemDialog` | RF-018-05, RF-018-06 |
| Cobro y espera Bre-B | `PayScreen`, `BrebWaitScreen` | RF-018-07, RF-018-08 |
| Carta | `MenuScreen` | RF-018-01 |
| Turno y cierre | `ShiftPanel`, `PaidOrdersScreen`, `CloseShiftScreen` | RF-018-10, RF-018-11 |
| PIN y vincular | `PinScreen`, `LinkScreen` | RF-018-01 |
| Mesero | `waiter_screens.dart` | RF-018-13 |

- Buscar compara nombres en minuscula y sin tildes, en memoria.
- Los atajos de efectivo son una funcion pura: el total redondeado hacia
  arriba a 5.000, 10.000, 20.000, 50.000 y 100.000, sin repetir ni incluir el
  exacto, y se toman tres. Si salen mas, se conservan los dos menores y el
  mayor. Para $65.000 da $70.000, $80.000 y $100.000.
- El teclado en pantalla escribe en los mismos campos del cobro: el teclado
  fisico del PC sigue sirviendo.

## 4. Letra

Instrument Sans (licencia SIL OFL) en `app/assets/fonts/`, con el texto de la
licencia. Se declara en `pubspec.yaml`; no se agrega ningun paquete.

## 5. Seguridad

Sin cambios de permisos. La prueba CA-018-06 recorre los cuatro roles.

## 6. Riesgos

| Riesgo | Impacto | Mitigacion |
| --- | --- | --- |
| Romper un flujo de venta al mover pantallas | Alto | Se conservan las `Key` de los widgets y pasan las pruebas de flujo existentes; si una cambia de camino se ajusta la navegacion, nunca lo que comprueba |
| Pantallas viejas de 1024 x 600 | Medio | RNF-018-03 con prueba por tamano |
| La pila de PR sin fusionar crece | Medio | Un PR por bloque, encima del de la spec 016 |

## 7. Estrategia de pruebas

| Nivel | Que cubre | Requisitos |
| --- | --- | --- |
| Unitaria | Atajos de efectivo, busqueda, orden de pedidos, contraste | RF-018-03, RF-018-05, RF-018-07, RNF-018-02 |
| Widget | Flujos existentes, tamanos, botones de 48 dp, roles | CA-018-01 a CA-018-06, RNF-018-01, RNF-018-03 |
| Arquitectura | Sin `Color(0x...)` ni `Colors.*` fuera de `ui/theme/` | RF-018-01 |
| Manual | Demo en Windows y un Android del piloto | RNF-018-04 |

## 8. Entrega

Tres pull requests apilados, cada uno usable: tema y navegacion con mesas;
pedido y cobro; turno, cierre, PIN y mesero. Al final se actualiza la demo de
Windows. No hay migracion de datos.
