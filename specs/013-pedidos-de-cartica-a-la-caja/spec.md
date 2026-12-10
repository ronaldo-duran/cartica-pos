# 013 · Pedidos de la carta de Cartica a la caja

- **Estado:** Idea (fase posterior)
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-10
- **Depende de:** 008, y un cambio al principio 7 de la constitucion de Cartica con su ADR

> Borrador corto para dejar el alcance a la vista. Se completa con requisitos,
> criterios de aceptacion y plan cuando su fase este por empezar.

## 1. Resumen

Los pedidos que un cliente arma en la carta digital de Cartica entran a la caja del POS como pedido pendiente, ademas de (o en vez de) salir por WhatsApp. Es el plus mas fuerte de la integracion.

## 2. Objetivos

- Un pedido hecho en Cartica aparece en la caja en menos de 10 segundos con internet.
- El comercio decide aceptarlo o rechazarlo antes de que salga a cocina.

## 3. Historias de usuario

### HU-013-01

Como **cajero** quiero recibir en la caja los pedidos de la carta digital.

### HU-013-02

Como **cliente** quiero saber si el comercio acepto mi pedido.

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-013-01 | Cartica hoy no guarda pedidos (su constitucion, principio 7). ¿Se cambia esa regla? | Ronaldo | Abierta |
| PA-013-02 | ¿Como se le avisa al cliente: WhatsApp, pagina de estado del pedido? | Ronaldo | Abierta |
