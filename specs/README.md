# Especificaciones de Cartica POS

El POS se construye con Spec-Driven Development, igual que Cartica: **la
especificacion manda, el codigo la implementa y las pruebas la verifican**.

## El flujo

```text
constitucion -> spec -> plan -> tasks -> implementacion -> verificacion
```

1. **Constitucion** (`.specify/memory/constitution.md`): los principios que
   ninguna spec puede contradecir.
2. **Spec** (`spec.md`): que debe pasar y por que, con requisitos
   identificados, criterios de aceptacion y preguntas abiertas.
3. **Plan** (`plan.md`): como se construye.
4. **Tareas** (`tasks.md`): pasos pequenos y ordenados, cada uno con el
   requisito que cubre.
5. **Implementacion**: solo con la spec aprobada y el plan escrito.
6. **Verificacion**: linters y pruebas en verde.

Las plantillas estan en `_templates/`.

## Las specs

El orden de trabajo y las fases estan en [la hoja de ruta](../docs/roadmap.md).

| Spec | Tema | Fase | Estado |
| --- | --- | --- | --- |
| [001-plataforma-base](./001-plataforma-base/spec.md) | Cuenta, panel, usuarios con PIN y cajas vinculadas (con plan y tareas) | 1 | Implementada |
| [002-carta-en-la-nube](./002-carta-en-la-nube/spec.md) | Carta por versiones, agotados e importacion de Cartica | 1 | Implementada |
| [003-pedido-y-cobro](./003-pedido-y-cobro/spec.md) | Mesas, mostrador, domicilio, pagos mixtos y numeracion por caja | 1 | Implementada |
| [004-sincronizacion](./004-sincronizacion/spec.md) | Eventos con ULID, bandeja de salida e idempotencia | 1 | Implementada |
| [005-impresion](./005-impresion/spec.md) | Comanda por estacion y ticket en impresoras termicas | 1 | Implementada |
| [006-turnos-y-cierre-de-caja](./006-turnos-y-cierre-de-caja/spec.md) | Apertura, movimientos de efectivo, anulaciones y cuadre | 1 | Implementada |
| [007-reportes-del-dueno](./007-reportes-del-dueno/spec.md) | Ventas, productos, control y resumen al cierre | 1 | Implementada |
| [008-publicar-en-cartica](./008-publicar-en-cartica/spec.md) | Carta y agotados publicados en Cartica | 1 | Implementada (falta la API en Cartica) |
| [009-instalacion-y-actualizacion](./009-instalacion-y-actualizacion/spec.md) | APK, instalador de Windows y aviso de version | 1 | Implementada |
| [010-puesta-en-produccion](./010-puesta-en-produccion/spec.md) | Repositorio privado, VPS, copias, vigilancia y textos legales | 1 | Implementada (faltan los pasos de Ronaldo) |
| [011-caja-principal](./011-caja-principal/spec.md) | Caja principal en la red local: los celulares le mandan los pedidos | 2 | Implementada |
| [012-meseros-con-celular](./012-meseros-con-celular/spec.md) | Pedido desde la mesa y cuenta pedida | 2 | Implementada |
| [013-pedidos-de-cartica-a-la-caja](./013-pedidos-de-cartica-a-la-caja/spec.md) | Pedidos de la carta digital en la caja | 2 | Idea |
| [014-cobro-breb-por-sms](./014-cobro-breb-por-sms/spec.md) | Cobro por QR Bre-B confirmado con el SMS del banco | 3 | Implementada |
| [015-facturacion-electronica-dian](./015-facturacion-electronica-dian/spec.md) | Factura electronica con proveedor autorizado | 3 | Idea |
| [016-inventario-basico](./016-inventario-basico/spec.md) | Existencias y recetas simples | 3 | Implementada |
| [017-plano-del-restaurante](./017-plano-del-restaurante/spec.md) | Salones y mesas dibujados en el panel | 2 | Implementada |
| [018-rediseno-de-la-caja](./018-rediseno-de-la-caja/spec.md) | Marca de Cartica y pantallas mas rapidas en la caja y el mesero | 2 | Borrador |

Estados: **Idea** (alcance a la vista), **Borrador** (completa, espera
revision), **Aprobada** (se puede planear e implementar), **Implementada**.
