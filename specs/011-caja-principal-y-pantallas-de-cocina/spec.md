# 011 · Caja principal y pantallas de cocina

- **Estado:** Idea (fase posterior)
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-10
- **Depende de:** 001 a 007, ADR 0002 punto 8

> Borrador corto para dejar el alcance a la vista. Se completa con requisitos,
> criterios de aceptacion y plan cuando su fase este por empezar.

## 1. Resumen

Varias pantallas trabajando juntas dentro del local aunque no haya internet: una caja hace de principal en el wifi del local, las demas cajas y las pantallas de cocina le hablan a ella, y las comandas se rutean por estacion con estados (nueva, en preparacion, lista).

## 2. Objetivos

- Las comandas llegan a la pantalla de cocina en menos de 2 segundos por la red del local, sin internet.
- Si la caja principal se apaga, cada caja sigue vendiendo sola e imprimiendo como en la fase 1.

## 3. Historias de usuario

### HU-011-01

Como **cocinero** quiero ver las comandas en una pantalla y marcarlas listas.

### HU-011-02

Como **cajero** quiero saber cuando un pedido esta listo para entregarlo.

### HU-011-03

Como **dueno** quiero mezclar pantallas e impresoras segun la estacion.

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-011-01 | ¿Que tan comun es en los comercios objetivo tener varias pantallas? Decide si esta fase va antes que meseros. | Ronaldo | Abierta |
| PA-011-02 | ¿La caja principal puede ser una tablet Android o exige un PC? Requiere prototipo (ADR nuevo). | Ronaldo | Abierta |
