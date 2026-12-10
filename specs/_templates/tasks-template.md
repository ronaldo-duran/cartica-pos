# NNN · Tareas

- **Spec:** `./spec.md`
- **Plan:** `./plan.md`

> Tareas pequenas (media jornada o menos), en orden de ejecucion, cada una con
> trazabilidad al requisito y con su verificacion. Una tarea sin requisito
> asociado no se implementa: o falta en la spec, o la tarea no hace falta.

## Convenciones

- `[ ]` pendiente · `[~]` en curso · `[x]` terminada
- Cada tarea indica como se verifica (comando o prueba).
- Las tareas que pueden ir en paralelo se marcan con `(paralela)`.

## Tareas

### Bloque 1 · Titulo del bloque

- [ ] **T-NNN-001** Descripcion de la tarea.
  - **Cubre:** RF-NNN-01
  - **Verificacion:** `composer test:mysql` y `composer test:pgsql`
  - **Entrega:** archivos o migraciones que toca

- [ ] **T-NNN-002** Descripcion de la tarea. (paralela)
  - **Cubre:** RF-NNN-02, RNF-NNN-01
  - **Verificacion:**

## Trazabilidad

| Requisito | Tareas | Pruebas |
| --- | --- | --- |
| RF-NNN-01 | T-NNN-001 | |
