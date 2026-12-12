# 0011. Caja principal en la red local

- **Estado:** aceptada (Ronaldo acepto lo recomendado el 2026-12-11)
- **Fecha:** 2026-12-11
- **Decide:** Ronaldo Duran

## Contexto

El piloto tiene caja principal, tres estaciones con impresora y meseros con
celular (specs 011 y 012). El ADR 0002 (punto 8) dejo dicho que varias
pantallas sin internet exigen que una caja haga de principal en el wifi del
local, con su propio ADR. El principio 1 pide que nada en el camino de una
venta exija internet.

## Decision

- **Una sola fuente de verdad en el local:** la caja principal. Los
  celulares de los meseros no guardan pedidos: le mandan ordenes ("abrir
  mesa 4", "agregar", "enviar", "pedir cuenta") y ella las aplica con su
  propio repositorio de pedidos, como si las hubiera hecho alguien en la
  caja, con el empleado que las hizo. Asi los eventos, la numeracion, el
  cuadre y la subida a la nube no cambian (ADR 0002).
- **Servidor HTTP con JSON dentro de la app**, con `dart:io`, en el puerto
  8787 de la caja principal, solo mientras el modo principal esta activo.
  Sin dependencias nuevas.
- **Emparejamiento:** la caja muestra su direccion y un codigo de 6 digitos
  que vence en 10 minutos. El celular recibe una llave de 32 bytes que la
  caja guarda con SHA-256. El dueno quita equipos desde la caja.
- **Sesion por PIN:** el mesero entra con su PIN, que la caja principal
  valida con los mismos bloqueos que en la caja, y recibe una sesion de 12
  horas que solo vive en la memoria de la caja.
- **Estado por consulta corta:** el celular pregunta cada 2 segundos si el
  estado cambio (un numero de revision). Sin WebSocket ni descubrimiento
  automatico por ahora: la direccion se escribe una vez.
- **HTTP sin cifrar en la red local.** No viajan contrasenas ni datos de
  tarjetas, solo pedidos, la llave del equipo y una sesion. Cifrar con TLS
  exige certificados en cada equipo y no se justifica para el piloto. Si el
  wifi del local es abierto, el riesgo es que alguien en la misma red vea
  pedidos; se recomienda wifi con clave.

## Consecuencias

- Si la caja principal se apaga, los meseros no pueden pedir: vuelven a
  dictar en la caja hasta que se prenda. La caja sigue vendiendo sola.
- La caja principal debe tener la app abierta. En Android la pantalla puede
  apagarse, pero si el sistema cierra la app se corta el servidor; se
  recomienda dejarla cargando y sin ahorro de bateria para la app.
- El celular del mesero es un control remoto: no cuenta como caja, no tiene
  turno y no sube nada a la nube.
- La direccion de la caja puede cambiar si el router le da otra IP: se
  recomienda fijarla en el router, como con las impresoras.

## Alternativas consideradas

- **Todo por la nube:** sin internet los meseros no podrian pedir.
- **Cada celular como caja que sincroniza con las demas:** pedidos con varios
  duenos y conflictos de mezcla; mucho mas riesgo para el mismo resultado.
- **WebSocket y descubrimiento por mDNS:** mejor experiencia, mas piezas.
  Se puede sumar despues sin cambiar el modelo.
