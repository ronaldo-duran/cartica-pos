# CLAUDE.md

Guia para agentes que trabajen en este repositorio. Leela completa antes de
tocar nada.

## Que es

Cartica POS: punto de venta para comercios de comida en Colombia. Una app de
caja en Flutter (Android y Windows) que vende sin internet y sincroniza con una
nube en Laravel. Se conecta con Cartica (repositorio `cartica-online`) por API
como un plus. Pagos integrados y facturacion electronica DIAN van al final.

## Regla numero uno: la especificacion manda

```text
constitucion -> spec -> plan -> tasks -> implementacion -> verificacion
```

- `.specify/memory/constitution.md`: principios no negociables. Leelos antes
  de proponer nada.
- **No se escribe codigo de una funcionalidad sin spec aprobada y plan.**
- Cada tarea y cada pull request referencian requisitos (`RF-001-01`).
- Si al implementar aparece algo que la spec no previo, se actualiza la spec en
  el mismo pull request.
- Decisiones que cambian alcance, costo o seguridad: ADR en `docs/adr/`.

## Reglas que no se discuten

- **La caja vende sin internet.** Nada en el camino de una venta puede exigir
  red (constitucion, principio 1).
- **Las ventas son eventos inmutables con ULID.** Nunca se edita ni se borra
  una venta; se agrega un evento (principio 2, ADR 0002).
- **Repositorio publico temporal (ADR 0003):** sin secretos, sin datos reales,
  sin licencia de codigo abierto. La llave de firma del APK nunca entra aqui.
- Commits con el correo `119707867+ronaldo-duran@users.noreply.github.com`,
  nunca con un correo personal.
- Conventional Commits (`feat:`, `fix:`, `docs:`, `chore:`, `test:`,
  `refactor:`, `ci:`). Repositorio solo con squash.
- No se empuja a git entre semana de 7:00 a 16:30 hora de Colombia (UTC-5).
  Sabados y domingos, libre.
- Dinero en enteros de pesos colombianos, sin decimales ni float.
- Fechas en UTC en las bases.
- Codigo en ingles, interfaz y documentacion en espanol (`docs/glossary.md`).
- No ejecutes despliegues reales ni crees etiquetas de version: las crea
  Ronaldo.

## Comandos

| Que | Donde | Comando |
| --- | --- | --- |
| Linter de markdown | raiz | `npm run lint:md` |
| Formato PHP | `cloud/` | `composer lint` / `composer fix` |
| Analisis estatico PHP (nivel max) | `cloud/` | `composer analyse` |
| Pruebas rapidas (SQLite) | `cloud/` | `composer test` |
| Pruebas con cobertura en PostgreSQL | `cloud/` | `composer test:pgsql` |
| Formato Dart | `app/` | `dart format lib test` |
| Analisis Dart | `app/` | `flutter analyze --fatal-infos` |
| Pruebas con cobertura | `app/` | `flutter test --coverage` y `../scripts/lcov-min.sh coverage/lcov.info 80` |

Antes de cerrar una tarea, todo lo anterior en verde. El CI corre ademas la
nube en PHP 8.3 y 8.4, el APK y la compilacion para Windows (ADR 0005).

## Estructura (ADR 0007)

```text
.specify/memory/constitution.md   principios no negociables
specs/                            specs, planes y tareas
docs/adr/                         decisiones de arquitectura
docs/roadmap.md                   fases y orden de las specs
docs/contracts/                   contrato de la API y de los eventos
cloud/                            nube en Laravel
app/                              app de la caja en Flutter
```

## Stack (ADR 0001)

- Nube: PHP 8.3, Laravel 12, PostgreSQL 18, Filament 5 para el panel del
  dueno, Pest para pruebas.
- App: Flutter estable, Dart, SQLite local, impresion ESC/POS.
- Integracion continua (ADR 0005): todo mientras el repositorio sea publico;
  a dieta cuando pase a privado.

## Lo que no debes hacer

- Escribir codigo de negocio sin spec aprobada.
- Agregar un tercer lenguaje o un servicio externo sin ADR.
- Hacer que la app hable con Cartica directamente: solo la nube lo hace.
- Desactivar, saltar o marcar como pendiente una prueba para conseguir verde.
- Subir secretos o ejecutar un despliegue.
