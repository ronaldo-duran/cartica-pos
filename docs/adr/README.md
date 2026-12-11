# Decisiones de arquitectura (ADR)

Un ADR registra una decision que cambia el alcance, el costo o la seguridad
del proyecto. **Si una decision se puede discutir, se escribe aqui en vez de
decidirse en silencio.**

| ADR | Decision | Estado |
| --- | --- | --- |
| [0001](0001-stack.md) | Laravel en la nube y Flutter en la caja | propuesta |
| [0002](0002-offline-por-eventos.md) | Cada caja vende sola y sincroniza eventos que solo se agregan | propuesta |
| [0003](0003-repositorio-publico-hasta-produccion.md) | Repositorio publico durante la construccion, privado antes de produccion | aceptada |
| [0004](0004-carta-nace-en-el-pos.md) | Con el POS conectado, la carta nace en el POS y se publica en Cartica | aceptada |
| [0005](0005-ci-a-dieta.md) | Integracion continua a dieta desde el primer dia | propuesta |
| [0006](0006-instalacion-sin-tienda.md) | La app se instala sin tienda mientras haya pocos comercios | propuesta |
| [0007](0007-monorepo.md) | Un solo repositorio con la nube y la app en carpetas separadas | aceptada |
| [0008](0008-token-de-caja-propio.md) | Token de caja con middleware propio, sin Sanctum | aceptada |
| [0009](0009-firma-y-publicacion-de-la-app.md) | Firma y publicacion de la app sin tienda | aceptada |
| [0010](0010-vps-copias-y-vigilancia.md) | VPS, copias cifradas y vigilancia de la nube | aceptada |
| [0011](0011-caja-principal-en-la-red-local.md) | Caja principal en la red local | aceptada |

## Formato

Cada ADR es un archivo `NNNN-titulo-corto.md` con:

```markdown
# NNNN. Titulo

- **Estado:** propuesta | aceptada | reemplazada por ADR-NNNN | descartada
- **Fecha:** AAAA-MM-DD
- **Decide:** quien

## Contexto
## Decision
## Consecuencias
## Alternativas consideradas
```

Un ADR aceptado no se edita para cambiar de opinion: se escribe uno nuevo que
lo reemplace y se marca el viejo como reemplazado.
