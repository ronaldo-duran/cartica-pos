# 0007. Un solo repositorio con la nube y la app en carpetas separadas

- **Estado:** aceptada
- **Fecha:** 2026-12-09
- **Decide:** Ronaldo Duran

## Contexto

El POS tiene dos partes que se construyen con lenguajes distintos (ADR 0001)
pero comparten el contrato de sincronizacion: si cambia la forma de un
evento, cambian las dos.

## Decision

Un solo repositorio, `cartica-pos`, con `cloud/` (Laravel) y `app/`
(Flutter). La constitucion, los ADRs, las specs y el CLAUDE.md viven en la
raiz y valen para las dos.

- Ninguna parte importa codigo de la otra. Solo comparten el contrato
  documentado en `docs/contracts/`, con ejemplos JSON que prueban los dos
  lados.
- Versiones independientes con etiquetas con prefijo: `cloud-vX.Y.Z`
  despliega la nube y `app-vX.Y.Z` compila la app (las crea Ronaldo).
- La nube acepta las versiones de app que siguen siendo compatibles (ADR
  0006).

## Consecuencias

### A favor

- Un cambio del contrato es un solo pull request, probado junto.
- Una spec cubre los dos lados sin partirse ni duplicarse.
- Una sola decision de visibilidad y una sola configuracion de CI.

### En contra

- El CI tiene que distinguir que parte cambio cuando el repositorio sea
  privado (ADR 0005).
- Dos cadenas de herramientas en el mismo entorno de desarrollo.

## Alternativas consideradas

- **Dos repositorios.** Tiene sentido con equipos separados o si la nube
  empieza a servir a otras apps (Hovix, el contable). En ese caso se extrae
  `cloud/` con su historial.
