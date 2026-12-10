# 0005. Integracion continua a dieta desde el primer dia

- **Estado:** propuesta
- **Fecha:** 2026-12-09
- **Decide:** Ronaldo Duran

## Contexto

En Cartica se aprendio que cada trabajo de GitHub Actions cuesta 1 o 2 minutos
solo en arrancar, y que las maquinas Windows cuentan doble y las Mac diez
veces. El repositorio volvera a ser privado (ADR 0003) y entonces sus minutos
saldran del cupo compartido.

## Decision

**Mientras el repositorio sea publico** (ADR 0003) los minutos son gratis y
corre todo en cada pull request y en cada push a `main`: documentacion,
commits, secretos, workflows, la nube en PHP 8.3 y 8.4 sobre PostgreSQL 18 y
SQLite con cobertura, y la app con analisis, pruebas, cobertura y APK. La
compilacion para Windows corre al llegar a `main` y al etiquetar.

**Cuando pase a privado** (spec 010) se aplica la dieta:

- **En un pull request:** un trabajo para la nube (linters, analisis estatico
  y pruebas) y uno para la app (`flutter analyze` y `flutter test`), los dos
  en Linux. Si el pull request solo toca documentacion, solo corre el linter
  de markdown.
- **Al etiquetar una version:** se compila el APK de Android (en Linux) y el
  instalador de Windows (en Windows).
- Nada en Mac mientras iOS este fuera de alcance.
- Antes de abrir un pull request, las pruebas se corren en local.

## Consecuencias

- Poco gasto cuando el repositorio vuelva a ser privado.
- Un fallo que solo aparece en Windows se ve al etiquetar, no en el pull
  request. Se acepta: la logica se prueba en Linux.
