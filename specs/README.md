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

| Spec | Tema | Estado |
| --- | --- | --- |
| [001-caja-que-vende-sin-internet](./001-caja-que-vende-sin-internet/spec.md) | Fase 1: carta, cajas, pedido, cobro, impresion, anulacion, cierre, ventas sin internet, reporte del dia y conexion con Cartica | Borrador |
