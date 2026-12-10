# 0001. Laravel en la nube y Flutter en la caja

- **Estado:** propuesta
- **Fecha:** 2026-12-09
- **Decide:** Ronaldo Duran

## Contexto

El POS tiene que servirle a comercios muy distintos: un puesto con un solo
celular, un restaurante con caja y cocina, comercios con pantallas o con
impresoras, unos con internet estable y otros sin el (ver el documento de
arquitectura). Tiene que vender sin internet, imprimir en impresoras termicas
por Bluetooth, red o USB, y correr en Android y en Windows.

Cartica ya existe en Laravel, con su metodologia (constitucion, specs, ADRs,
Pest, Playwright). El unico desarrollador es Claude, dirigido por Ronaldo.

## Decision

- **Nube:** Laravel 12 con PostgreSQL 18, en un VPS. Ahi viven la API de
  sincronizacion, el panel web del dueno (Filament 5) y la conexion con
  Cartica.
- **App de la caja, la cocina y el mesero:** Flutter (Dart), con SQLite local.
  Un solo codigo para Android y Windows.
- iPhone y iPad quedan fuera hasta que un comercio lo pida (ADR 0006).

## Consecuencias

### A favor

- La nube comparte lenguaje, pruebas y metodologia con Cartica.
- Flutter trae base local, librerias maduras de impresion ESC/POS y compila
  para Android, Windows e iOS desde el mismo codigo.
- La app no depende de un navegador, que no puede hablar con una impresora
  termica ni guardar una caja de forma confiable.

### En contra

- Son dos lenguajes y dos cadenas de herramientas que mantener.
- La app hay que distribuirla y actualizarla (ADR 0006); no basta con
  desplegar un servidor.
- La nube necesita un VPS (del orden de 6 a 15 USD al mes, por confirmar):
  Hostinger compartido no permite procesos permanentes ni websockets.

## Alternativas consideradas

- **Todo en Laravel, con la app empaquetada con NativePHP.** Un solo lenguaje,
  pero en tablets Android esta inmaduro. Descartada para la caja de un
  negocio.
- **Aplicacion web instalable (PWA).** No imprime de forma confiable en
  termicas y el navegador puede borrar su almacenamiento. Descartada.
- **Rust con Tauri.** Rapido y seguro, pero la interfaz igual se hace en
  TypeScript, Tauri en Android esta verde y el desarrollo es mas lento. Un POS
  no necesita esa velocidad. Queda como opcion para una caja principal o un
  agente de impresion en una fase posterior.
- **Dentro de `cartica-online`.** Descartada el 2026-11-20: el POS es un
  producto propio, con necesidades que el hosting de Cartica no cubre.
