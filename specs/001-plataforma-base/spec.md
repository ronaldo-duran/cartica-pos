# 001 · Plataforma base

- **Estado:** Implementada (PR de la spec 001)
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-10
- **Depende de:** constitucion 0.1.0, ADR 0001, 0002

> Esta spec describe **que** debe pasar y **por que**. El como esta en
> `plan.md` y el orden en `tasks.md`.

## 1. Resumen

La base sobre la que se monta todo lo demas: la cuenta del comercio, el dueno
que entra al panel web, las personas que usan la caja con un PIN y un rol, y
las cajas registradas con su propio token. Sin esto no hay donde guardar una
carta ni a quien atribuirle una venta.

## 2. Objetivos

- Un dueno crea su comercio y vincula su primera caja en menos de 5 minutos.
- Ningun comercio puede ver ni tocar datos de otro, y hay pruebas que lo
  demuestran.
- Cada accion de la caja queda atribuida a una persona y a una caja.

### Fuera de alcance

- Varios locales bajo una misma cuenta (sucursales). Una cuenta es un local.
- Entrada con Google u otros proveedores.
- Segundo factor de autenticacion.
- Una sola cuenta con Cartica. El inicio de sesion del POS es propio y
  separado del de Cartica (PA-001-02). La conexion con Cartica va por token en
  la spec 008.
- Cobro de la membresia del POS (lo decide PA-001-03).

## 3. Historias de usuario

### HU-001-01 · Crear la cuenta del comercio

Como **dueno** quiero crear la cuenta de mi comercio para empezar a usar el
POS.

### HU-001-02 · Entrar al panel

Como **dueno** quiero entrar al panel web con mi correo y contrasena para
administrar mi comercio desde cualquier lugar.

### HU-001-03 · Dar acceso a mi gente

Como **dueno** quiero crear usuarios con un PIN y un rol para que cada uno
entre a la caja y se sepa quien hizo que.

### HU-001-04 · Vincular una caja

Como **dueno** quiero vincular un celular, una tablet o un PC como caja con un
codigo para que empiece a trabajar con los datos de mi comercio.

### HU-001-05 · Entrar a la caja

Como **cajero** quiero entrar a la caja con mi PIN, aunque no haya internet,
para empezar a vender rapido.

### HU-001-06 · Quitar acceso

Como **dueno** quiero desactivar a una persona o revocar una caja perdida para
que no pueda seguir usando mi comercio.

## 4. Requisitos funcionales

| ID | Requisito | Historia | Prioridad |
| --- | --- | --- | --- |
| RF-001-01 | El dueno crea la cuenta con nombre del comercio, su nombre, correo, telefono y contrasena, y acepta de forma expresa terminos y politica de datos con su version. | HU-001-01 | Alta |
| RF-001-02 | La cuenta queda activa solo cuando el dueno verifica su correo. | HU-001-01 | Alta |
| RF-001-03 | El dueno entra al panel con correo y contrasena; hay recuperacion de contrasena por correo y limite de intentos. | HU-001-02 | Alta |
| RF-001-04 | El comercio guarda nombre, NIT o cedula opcional, direccion, telefono y zona horaria (por omision `America/Bogota`). El logo se sube con las fotos de la carta (spec 002). | HU-001-01 | Media |
| RF-001-05 | El dueno crea usuarios de caja con nombre, PIN de 4 a 6 digitos y rol: dueno, cajero o cocina. | HU-001-03 | Alta |
| RF-001-06 | El PIN es unico dentro del comercio y nunca se muestra despues de crearlo; el dueno puede cambiarlo. | HU-001-03 | Alta |
| RF-001-07 | El dueno registra una caja con nombre y prefijo de dos a tres caracteres unico en el comercio (`C1`, `BAR`). | HU-001-04 | Alta |
| RF-001-08 | Registrar una caja genera un codigo de vinculacion de 8 caracteres que vence a los 15 minutos y sirve una sola vez. | HU-001-04 | Alta |
| RF-001-09 | La app, con el codigo, recibe un token propio de esa caja, los datos del comercio y la lista de usuarios con su PIN en hash. | HU-001-04 | Alta |
| RF-001-10 | La caja permite entrar con PIN sin internet, con los usuarios que tenia en su ultima sincronizacion. | HU-001-05 | Alta |
| RF-001-11 | Tras 5 PIN errados seguidos la caja se bloquea 5 minutos. | HU-001-05 | Alta |
| RF-001-12 | El dueno puede desactivar un usuario y revocar una caja; la caja revocada no sincroniza mas y avisa que debe vincularse de nuevo, sin borrar lo pendiente. | HU-001-06 | Alta |
| RF-001-13 | El panel registra en una auditoria quien crea, cambia o desactiva usuarios, cajas y datos del comercio. | HU-001-06 | Media |

## 5. Requisitos no funcionales

| ID | Requisito | Como se mide |
| --- | --- | --- |
| RNF-001-01 | Toda consulta de la nube queda filtrada por comercio con un global scope, nunca con `where` manuales. | Prueba de arquitectura |
| RNF-001-02 | Ningun endpoint deja leer ni escribir datos de otro comercio. | Pruebas de seguridad (IDOR) |
| RNF-001-03 | Contrasena minimo 8 caracteres y comprobada contra filtraciones; PIN y contrasena con hash. | Pruebas |
| RNF-001-04 | El token de la caja vive en el almacenamiento seguro del sistema operativo y en la nube solo su hash. | Revision de codigo y prueba |
| RNF-001-05 | Limite de peticiones en registro, entrada, recuperacion y vinculacion. | Pruebas |

## 6. Modelo conceptual

- **Comercio:** la cuenta y el local.
- **Dueno:** usuario del panel web. Puede ser tambien usuario de caja.
- **Usuario de caja:** persona con PIN y rol dentro de un comercio.
- **Caja:** dispositivo vinculado, con nombre, prefijo y token.
- **Codigo de vinculacion:** temporal, de un solo uso.

## 7. Criterios de aceptacion

### CA-001-01 · Aislamiento (RNF-001-02)

- **Dado** dos comercios A y B
- **Cuando** una caja de A pide datos con el identificador de un recurso de B
- **Entonces** la nube responde 404 y no revela que el recurso existe.

### CA-001-02 · Vinculacion de un solo uso (RF-001-08, RF-001-09)

- **Dado** un codigo de vinculacion ya usado o vencido
- **Cuando** otra app intenta usarlo
- **Entonces** la nube lo rechaza y no entrega token.

### CA-001-03 · PIN sin internet (RF-001-10)

- **Dado** una caja vinculada que perdio la conexion
- **Cuando** un cajero digita su PIN
- **Entonces** entra y queda registrado como autor de lo que haga.

### CA-001-04 · Caja revocada (RF-001-12)

- **Dado** una caja revocada desde el panel con eventos pendientes
- **Cuando** intenta sincronizar
- **Entonces** la nube la rechaza, la caja avisa y conserva sus eventos.

## 8. Consideraciones de seguridad y privacidad

- Datos personales: nombre, correo y telefono del dueno; nombre de cada
  usuario de caja. Nunca se registran PIN, contrasenas ni tokens en logs.
- La aceptacion de terminos guarda texto, version, fecha e IP, como en
  Cartica.
- Terminos y politica de datos propios del POS, revisados por un abogado antes
  del piloto (spec 010).

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-001-01 | ¿Como se llama el producto para el comercio? | Ronaldo y Laura | Resuelta 2026-12-10: **Cartica POS** |
| PA-001-02 | ¿Una cuenta de Cartica y una del POS son la misma (un solo login) o separadas? | Ronaldo | Resuelta 2026-12-10: **separadas**. El POS tiene su propio inicio de sesion |
| PA-001-03 | ¿El POS se cobra aparte o va incluido en un plan de Cartica? ¿Cuanto? | Ronaldo y Laura | Abierta (Ronaldo aun no lo define) |

## 10. Cambios al implementar

- El logo del comercio pasa a la spec 002, que es donde se suben y
  recodifican imagenes.
- El token de la caja usa un middleware propio y no Sanctum (ADR 0008).
- Reactivar a una persona exige un PIN nuevo: con solo hashes no se puede
  saber si su PIN viejo lo tomo otra persona mientras estaba inactiva.
- Los documentos legales tienen version y se guarda el SHA-256 del texto
  aceptado. Siguen en borrador hasta la revision del abogado (spec 010).
- La prueba de punta a punta (T-001-14) se hace en dos mitades: Pest para la
  nube y una prueba de widgets en la app contra el contrato. Playwright no
  entra todavia: el panel es Filament de fabrica y lo cubren las pruebas de
  Livewire.

## 11. Referencias

- Constitucion, principios 4 y 7.
- ADR 0001, 0002, 0008.
