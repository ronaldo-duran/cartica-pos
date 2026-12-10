# NNN · Plan de implementacion

- **Spec:** `./spec.md`
- **Estado:** Borrador | Aprobado
- **Fecha:**

> El plan responde **como**. Si el como cambia el alcance, el costo o la
> seguridad, primero va un ADR en `docs/adr/`.

## 1. Arquitectura

Que capas intervienen y que responsabilidad tiene cada una. Diagrama en Mermaid
cuando aporte.

## 2. Modelo de datos

Tablas, columnas, tipos, indices y claves. Reglas que se aplican siempre:

- Nube: solo Schema Builder; sin `ENUM` nativo (string + enum de PHP).
- App: esquema de SQLite con migraciones versionadas.
- Fechas en UTC; dinero en enteros de pesos colombianos.
- Las ventas son eventos inmutables con ULID (ADR 0002).

| Tabla | Columna | Tipo | Notas |
| --- | --- | --- | --- |

## 3. Contratos

Rutas de la API, recursos de Filament, eventos de sincronizacion, pantallas de
la app y comandos. Para cada uno: entrada, salida, autorizacion y limite de peticiones.

| Contrato | Entrada | Salida | Autorizacion |
| --- | --- | --- | --- |

## 4. Compatibilidad con MySQL y PostgreSQL

Que partes del plan podrian comportarse distinto entre motores y como se
resuelve sin SQL crudo.

## 5. Rendimiento y cache

Que se cachea, con que clave, por cuanto tiempo y que evento lo invalida.

## 6. Seguridad

Policies, scopes, validaciones, limites de peticiones, auditoria y datos
personales involucrados.

## 7. Riesgos

| Riesgo | Impacto | Mitigacion |
| --- | --- | --- |

## 8. Estrategia de pruebas

Que se prueba en cada nivel y con que datos.

| Nivel | Que cubre | Requisitos |
| --- | --- | --- |
| Unitaria | | |
| Feature | | |
| Arquitectura | | |
| Seguridad | | |
| End to end | | |

## 9. Entrega

Orden de los pull requests, banderas de funcionalidad y pasos de despliegue o
migracion de datos.
