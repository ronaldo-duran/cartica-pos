# Constitucion de Cartica POS

Esta es la capa mas alta de la metodologia: ningun plan, tarea, pull request o
decision puede contradecirla. Si algo la contradice, se cambia la constitucion
primero, con un ADR que explique por que.

Version: 0.1.0 · Propuesta: 2026-12-09

## Principio 1 · La caja nunca deja de vender

Un punto de venta que se cae deja al comercio sin vender. Todo lo demas se
subordina a esto.

- La app de la caja vende, cobra, anula, imprime y cierra caja **sin
  internet**. La conexion sirve para sincronizar, no para operar.
- Cada dispositivo guarda en su propia base local lo que necesita para
  trabajar solo: la carta vigente, la caja abierta y las ventas pendientes de
  subir.
- Ninguna funcionalidad nueva puede exigir conexion para completar una venta.
  Si la exige, va detras de una bandera y con su ADR.

## Principio 2 · Las ventas son hechos que solo se agregan

- Un pedido, un pago, una anulacion o un cierre de caja son **eventos
  inmutables**. Nada se edita ni se borra: una correccion es un evento nuevo
  con su motivo.
- Cada evento nace en el dispositivo con un identificador unico global (ULID)
  y la hora del dispositivo. Subirlo dos veces no lo duplica.
- Los numeros que ve la gente (pedido, turno) llevan el prefijo de su caja,
  para que dos cajas sin internet nunca repitan.
- La nube es el registro historico. El reporte del dueno sale de los eventos
  sincronizados, nunca de un total guardado aparte.

## Principio 3 · La especificacion manda

No se escribe codigo de una funcionalidad sin una spec aprobada y un plan.

El flujo es siempre: **constitucion -> spec -> plan -> tasks -> implementacion
-> verificacion**.

- Cada requisito tiene un identificador (`RF-001-01`, `RNF-001-01`).
- Cada tarea referencia los identificadores que cubre.
- Si al implementar aparece algo que la spec no previo, se actualiza la spec en
  el mismo pull request. El codigo nunca es la fuente de la verdad.
- Toda decision que cambie el alcance, el costo o la seguridad va como ADR en
  `docs/adr/`.

## Principio 4 · Seguridad y aislamiento por comercio

Se toma **OWASP ASVS nivel 2** como referencia en la nube y **OWASP MASVS L1**
en la app.

- Un comercio nunca lee ni escribe datos de otro, ni en la nube ni en la
  sincronizacion, y hay pruebas que lo demuestran.
- Cada dispositivo se registra con su propio token, revocable desde el panel.
  El token vive en el almacenamiento seguro del sistema operativo, nunca en
  texto plano.
- Los usuarios de la caja entran con un PIN corto y un rol (dueno, cajero,
  cocina). El dueno entra al panel web con usuario, contrasena y correo
  verificado.
- Nunca hay secretos en el repositorio. Mientras el repositorio sea publico
  (ADR 0003), tampoco hay datos reales de comercios, ni siquiera de prueba.
- Los logs y la sincronizacion nunca llevan PIN, contrasenas ni tokens.

## Principio 5 · Pruebas antes de fusionar

- Cobertura minima del 80 % en la nube y en la logica de la app (dominio y
  sincronizacion).
- Las reglas de los principios 1 y 2 tienen pruebas propias: vender sin red,
  sincronizar dos veces, dos cajas offline a la vez, reloj del dispositivo
  desfasado.
- Pruebas de arquitectura que vigilan que la interfaz de la app no hable
  directo con la red y que la nube no cruce comercios.
- Nunca se desactiva, se salta ni se marca como pendiente una prueba para
  conseguir verde.

## Principio 6 · Simplicidad y costo bajo

El producto le tiene que servir a un puesto de comidas rapidas con un celular,
y le tiene que costar poco a la empresa.

- Dos lenguajes y nada mas: PHP (Laravel) en la nube y Dart (Flutter) en la
  app (ADR 0001). Un tercero exige ADR.
- No se agrega una libreria para algo que el framework ya hace.
- No se vende hardware. Se publica una lista de equipos e impresoras probados.
- Integracion continua medida: todo mientras el repositorio sea publico, a
  dieta cuando sea privado (ADR 0005).

## Principio 7 · Privacidad

Se tratan los datos personales minimos, bajo la Ley 1581 de 2012 de Colombia.

- El POS guarda ventas. Del cliente final solo guarda lo que el pedido
  necesita (nombre, telefono o direccion para un domicilio), y solo si el
  comercio lo pide.
- Esos datos son del comercio: el POS los trata como encargado, y la politica
  de datos lo dice.
- Todo titular puede pedir conocer, actualizar, rectificar y suprimir sus
  datos por el canal publicado.

## Principio 8 · Cartica es un plus, no una dependencia

- El POS funciona completo sin Cartica, y Cartica funciona completo sin el
  POS.
- Con los dos conectados, la carta nace en el POS y se publica en Cartica por
  API (ADR 0004). El nodo de la caja nunca habla con Cartica: solo la nube.

## Gobernanza

- Codigo, tablas, columnas, variables y rutas internas en **ingles**.
  Interfaz, specs y documentacion en **espanol** (ver `docs/glossary.md`).
- Dinero en enteros de pesos colombianos, sin decimales ni float, en la nube y
  en la app.
- Fechas en UTC en las bases; la zona de presentacion es la del comercio.
- Commits con Conventional Commits. Repositorio solo con squash.
- `main` protegida: sin empujes directos, con revision y checks obligatorios.
