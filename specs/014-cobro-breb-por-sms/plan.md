# 014 · Plan de implementacion

- **Spec:** `./spec.md`
- **Estado:** Implementado
- **Fecha:** 2026-12-11

## 1. Nube

- `PaymentMethod::Breb` y migracion que agrega a `payments` la confirmacion
  y los datos minimos del SMS, y a `merchants` la llave, el QR, los
  remitentes y la frase.
- Seccion "Cobro con Bre-B" en el comercio del panel. El QR se recodifica
  con `PhotoStore::storeQr` (PNG sin perdida). Guardar cambia la version de
  la carta una sola vez.
- `MenuSnapshot` agrega `breb` (o `null` si no hay llave ni QR).
- `OrderPaid` valida y guarda `confirmation` y `sms` en los pagos Bre-B.
- El turno del panel muestra el reparto SMS / a mano.

## 2. Caja

- `BrebConfig` lee `breb` de la carta; `MenuRepository` lo guarda en el
  ajuste `menu_breb`. Esquema v8 con las columnas nuevas de `payments`.
- `BrebSmsParser`: remitente permitido, palabras de dinero que entra, valor
  y ultimos 4 de la referencia.
- `BrebWaiter` (Riverpod): esperas en memoria, `BrebMatcher` con las reglas
  de RF-014-02 y RF-014-03, confirmacion manual, cancelacion y cobro con
  `OrderRepository.pay(breb:, brebConfirmation:)`.
- `SmsInbox`: en Android un `EventChannel` con un receptor de
  `SMS_RECEIVED` registrado solo mientras se escucha y un `MethodChannel`
  para el permiso. En Windows no hay SMS.
- `SmsReader`: en la caja confirma; en el celular emparejado reenvia a
  `POST /v1/sms` de la caja principal y reintenta si no responde.
- Interfaz: campo Bre-B al cobrar, pantalla de espera con QR o llave, aviso
  en el inicio, interruptor del lector y reparto en el cierre.

## 3. Contrato

- `docs/contracts/api-v1.md`: campo `breb` de la carta, `confirmation` y
  `sms` en `order.paid` y `breb` en `shift.closed`.
