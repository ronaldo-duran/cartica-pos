# 011 · Plan de implementacion

- **Spec:** `./spec.md`
- **Estado:** Implementado
- **Fecha:** 2026-12-11

## 1. Caja (Flutter)

- `features/lan/device_registry.dart`: codigo de 6 digitos por 10 minutos,
  llave de 32 bytes guardada con SHA-256 en la tabla `paired_devices`
  (esquema 7), comparacion en tiempo constante y equipos conectados en los
  ultimos 30 segundos.
- `features/lan/lan_api.dart`: rutas `/v1/pair`, `/v1/session`,
  `/v1/menu`, `/v1/state`, `/v1/tables/open` y `/v1/orders/{id}/...`
  (`items`, `remove`, `send`, `bill`, `move`). Valida llave y sesion en cada
  peticion, aplica todo con `OrderRepository` a nombre del mesero y en fila.
- `features/lan/lan_server.dart`: `HttpServer` de `dart:io` en el puerto
  8787, solo con el modo principal encendido. Cuerpo de hasta 64 KB.
- `features/lan/principal_controller.dart`: enciende y apaga, guarda el
  ajuste, imprime comandas y precuentas con `PrintService` y junta las
  fallas para reimprimir.
- Pantalla "Caja principal" (solo el dueno): interruptor, direccion,
  codigo, celulares emparejados para quitar y fallas de impresion. Aviso en
  el inicio si una comanda no salio.
- `MenuRepository.snapshotJson` arma la carta con el contrato de la nube.

## 2. Sin cambios en la nube

- La nube recibe los eventos de siempre desde la caja principal. Los
  eventos nuevos de la spec 012 se documentan alli.
