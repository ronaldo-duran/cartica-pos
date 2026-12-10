# 0003. Repositorio publico durante la construccion, privado antes de produccion

- **Estado:** aceptada
- **Fecha:** 2026-12-09
- **Decide:** Ronaldo Duran y Laura, socios

## Contexto

Los minutos de GitHub Actions de la cuenta (3.000 al mes) se comparten entre
todos los repositorios privados y ya van justos. En los repositorios publicos
los minutos son gratis.

## Decision

`cartica-pos` es **publico mientras se construye** y pasa a **privado antes
del primer despliegue a produccion**. Mientras sea publico:

1. **Sin licencia de codigo abierto.** Sin licencia, nadie tiene permiso legal
   de usar, copiar ni distribuir el codigo.
2. **Commits con el correo `noreply` de GitHub**, nunca con un correo
   personal, para no vincular a nadie con la marca.
3. **Ni secretos ni datos reales**, tampoco de prueba. Datos de ejemplo
   inventados, `.env` fuera del repositorio y escaneo de secretos de GitHub
   encendido.
4. Pasar a privado es una tarea obligatoria de la spec del primer despliegue.

## Consecuencias

### A favor

- Integracion continua sin costo durante la etapa que mas la usa.

### En contra

- **Lo que estuvo publico no se puede retirar del todo.** Clones, forks y
  archivos automaticos (Software Heritage, GH Archive) conservan su copia. El
  nucleo del producto (offline, sincronizacion, modelo de datos) queda
  expuesto. Los socios lo aceptan.
- Quien lea el codigo ve como funcionan la sincronizacion y los tokens. Se
  compensa con las reglas de seguridad de la constitucion, que no dependen de
  que el codigo sea secreto.

## Alternativas consideradas

- **Privado desde el principio**, con integracion continua minima o un runner
  propio. Era la recomendacion tecnica; los socios prefirieron ahorrar los
  minutos.
