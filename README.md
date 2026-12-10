# Cartica POS

Punto de venta para comercios de comida que **sigue vendiendo sin internet**.
La app de la caja (Flutter, en `app/`) corre en Android y Windows, imprime
comandas y tickets en impresoras termicas y sincroniza con la nube (Laravel,
en `cloud/`) cuando hay conexion. Se conecta con Cartica como un plus: la
carta se arma en el POS y se publica en la carta digital.

Empieza por la [constitucion](.specify/memory/constitution.md), la
[hoja de ruta](docs/roadmap.md) y las [specs](specs/README.md).

| Parte | Donde | Como empezar |
| --- | --- | --- |
| Nube | `cloud/` | [cloud/README.md](cloud/README.md) |
| App de caja | `app/` | [app/README.md](app/README.md) |

## Estructura

```text
.specify/memory/constitution.md   principios no negociables
specs/                            specs, planes y tareas
docs/adr/                         decisiones de arquitectura
docs/roadmap.md                   fases y orden de las specs
docs/glossary.md                  espanol <-> ingles del codigo
cloud/                            nube en Laravel
app/                              app de la caja en Flutter
```

## Licencia

Todos los derechos reservados. Este repositorio es publico de forma temporal
(ADR 0003) y **no** concede permiso para usar, copiar, modificar ni
distribuir su contenido.
