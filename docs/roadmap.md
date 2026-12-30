# Hoja de ruta

El POS se construye por fases. Cada fase deja algo que un comercio real puede
usar, y ninguna empieza sin sus specs aprobadas.

## Fase 1 · Piloto: la caja que vende sin internet

Meta: el comercio piloto vende una semana completa con el POS, incluido un
corte de internet, sin perder ni duplicar una venta.

| Orden | Spec | Que entrega | Depende de |
| --- | --- | --- | --- |
| 1 | [001 Plataforma base](../specs/001-plataforma-base/spec.md) | Cuenta, panel, usuarios con PIN, cajas vinculadas | — |
| 2 | [002 Carta en la nube](../specs/002-carta-en-la-nube/spec.md) | Carta por versiones en la caja, agotados, importacion de Cartica | 001 |
| 3 | [004 Sincronizacion](../specs/004-sincronizacion/spec.md) | Eventos, bandeja de salida, idempotencia | 001 |
| 4 | [006 Turnos y cierre](../specs/006-turnos-y-cierre-de-caja/spec.md) | Apertura, movimientos, anulaciones, cuadre | 004 |
| 5 | [003 Pedido y cobro](../specs/003-pedido-y-cobro/spec.md) | Mesas, mostrador, domicilio, pagos mixtos | 002, 006 |
| 6 | [005 Impresion](../specs/005-impresion/spec.md) | Comanda por estacion y ticket | 003 |
| 7 | [007 Reportes](../specs/007-reportes-del-dueno/spec.md) | Ventas, productos, control | 004, 006 |
| 8 | [009 Instalacion y actualizacion](../specs/009-instalacion-y-actualizacion/spec.md) | APK, instalador, aviso de version | 001 |
| 9 | [008 Publicar en Cartica](../specs/008-publicar-en-cartica/spec.md) | Carta y agotados en Cartica | 002 y la spec de `cartica-online` |
| 10 | [010 Puesta en produccion](../specs/010-puesta-en-produccion/spec.md) | Repo privado, VPS, copias, legal | todas |

La 004 va antes que la 003 a proposito: el pedido nace como eventos, asi que
la bandeja de salida tiene que existir primero. La 008 puede ir antes si el
piloto ya usa Cartica.

## Fase 2 · Varias estaciones

| Spec | Que entrega |
| --- | --- |
| [017 Plano del restaurante](../specs/017-plano-del-restaurante/spec.md) | Salones y mesas en su lugar |
| [011 Caja principal](../specs/011-caja-principal/spec.md) | Los celulares le mandan los pedidos por el wifi del local |
| [012 Meseros con celular](../specs/012-meseros-con-celular/spec.md) | Pedido desde la mesa y cuenta pedida |
| [013 Pedidos de Cartica a la caja](../specs/013-pedidos-de-cartica-a-la-caja/spec.md) | La carta digital entrega pedidos a la caja |
| [018 Rediseno de la caja](../specs/018-rediseno-de-la-caja/spec.md) | Marca de Cartica y pantallas mas rapidas en la caja y el mesero |

## Fase 3 · Dinero y ley

| Spec | Que entrega |
| --- | --- |
| [014 Cobro Bre-B por SMS](../specs/014-cobro-breb-por-sms/spec.md) | QR Bre-B confirmado con el SMS del banco |
| [015 Facturacion electronica DIAN](../specs/015-facturacion-electronica-dian/spec.md) | Factura o documento equivalente POS con proveedor autorizado |
| [016 Inventario basico](../specs/016-inventario-basico/spec.md) | Existencias y recetas simples |

El orden de las fases 2 y 3 se decide con lo que pidan los comercios del
piloto. El 2026-12-11 Ronaldo pidio para el piloto, en este orden: 017, 011
y 012 juntas, 014 y 016. Las pantallas de cocina quedan para despues: el
piloto usa una impresora por estacion.

## Sobre el plazo

El acuerdo de socios habla de un MVP en unos 15 dias. Con un solo
desarrollador y la regla de pruebas de la constitucion, es realista para las
specs 001, 002 y una version minima de 004, 006 y 003 (vender y cerrar caja
sin internet, sin impresora). La fase 1 completa toma mas; la estimacion por
spec sale de cada plan.
