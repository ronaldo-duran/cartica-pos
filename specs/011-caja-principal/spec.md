# 011 · Caja principal en la red local

- **Estado:** Implementada (falta probarla en el local del piloto)
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-11
- **Depende de:** 001 a 007, ADR 0002 punto 8, ADR 0011

> Esta spec describe **que** debe pasar y **por que**. El como va en
> `plan.md`.

## 1. Resumen

El piloto tiene una caja principal, tres estaciones con su impresora y
meseros. Esta spec convierte la caja en la principal del local: los demas
equipos (los celulares de los meseros, spec 012) le hablan por el wifi del
restaurante, sin internet. La caja principal es la unica que guarda los
pedidos, imprime cada comanda en la impresora de su estacion y sube todo a la
nube como hasta ahora.

## 2. Objetivos

- Un pedido enviado desde un celular sale impreso en su estacion en menos de
  3 segundos por la red del local, con o sin internet.
- La caja principal sigue vendiendo sola como en la fase 1 aunque no haya
  ningun mesero conectado.

### Fuera de alcance

- Pantallas de cocina (KDS): el piloto usa impresoras. Quedan para despues.
- Dos cajas que cobran a la vez sobre los mismos pedidos.
- Que los meseros sigan pidiendo si la caja principal esta apagada: dictan
  en la caja, como en la fase 1.

## 3. Historias de usuario

### HU-011-01 · Encender la caja principal

Como **dueno** quiero que la caja reciba pedidos de los celulares del local.

### HU-011-02 · Emparejar un celular

Como **dueno** quiero autorizar un celular con un codigo para que solo los
equipos del local se conecten.

### HU-011-03 · Ver lo que pasa

Como **cajero** quiero ver en la caja todos los pedidos, vengan de donde
vengan, y saber cuales tienen la cuenta pedida.

## 4. Requisitos funcionales

| ID | Requisito | Historia | Prioridad |
| --- | --- | --- | --- |
| RF-011-01 | El dueno activa "Caja principal" en la caja. La caja muestra su direccion en la red local y un codigo de emparejamiento de 6 digitos que vence en 10 minutos. | HU-011-01 | Alta |
| RF-011-02 | Un equipo se empareja con la direccion y el codigo, y recibe una llave propia. El dueno ve la lista de equipos emparejados y puede quitar cualquiera. | HU-011-02 | Alta |
| RF-011-03 | Cada peticion de un equipo emparejado lleva su llave y el PIN validado de quien la hace; la caja principal aplica los mismos permisos por rol que en la caja. | HU-011-02 | Alta |
| RF-011-04 | La caja principal entrega a los equipos la carta, el plano, el personal (sin PIN en claro) y el estado de las mesas y los pedidos abiertos. | HU-011-03 | Alta |
| RF-011-05 | Los pedidos que llegan de un equipo se guardan en la caja principal como eventos de la caja, con el empleado que los hizo, e imprimen la comanda de cada estacion en su impresora (spec 005). | HU-011-03 | Alta |
| RF-011-06 | Si dos equipos cambian el mismo pedido a la vez, ambos cambios se aplican en orden; si uno abre una mesa ya ocupada, recibe el pedido que ya existe. | HU-011-03 | Alta |
| RF-011-07 | La caja principal muestra cuantos equipos estan conectados y avisa si una impresora de estacion fallo, para reimprimir. | HU-011-03 | Media |

## 5. Requisitos no funcionales

| ID | Requisito | Como se mide |
| --- | --- | --- |
| RNF-011-01 | La comunicacion funciona sin internet, solo con el wifi del local. | Prueba con la nube apagada |
| RNF-011-02 | Un equipo sin llave valida o con la llave revocada no lee ni escribe nada. | Prueba |
| RNF-011-03 | La caja principal atiende 10 equipos con una respuesta en menos de 300 ms en la red local. | Prueba de carga simple |

## 6. Modelo conceptual

- **Equipo emparejado**: id, nombre, llave (guardada con hash), quien lo
  emparejo, ultima conexion.

## 7. Criterios de aceptacion

### CA-011-01 · Sin internet (RNF-011-01)

- **Dado** que el router no tiene internet
- **Cuando** un mesero envia un pedido de la mesa 4 con una hamburguesa
  (estacion Parrilla) y una limonada (estacion Bar)
- **Entonces** la comanda de la hamburguesa sale en la impresora de Parrilla,
  la de la limonada en la de Bar, y el pedido aparece en la caja principal.

### CA-011-02 · Equipo quitado (RF-011-02)

- **Dado** un celular emparejado
- **Cuando** el dueno lo quita en la caja principal
- **Entonces** su siguiente peticion se rechaza y el celular vuelve a la
  pantalla de emparejar.

## 8. Consideraciones de seguridad y privacidad

- La red del local no es de confianza: la llave del equipo y el PIN van en
  cada peticion; sin ellos no hay respuesta. El trafico va en la red local
  sin cifrar (ADR 0011): no lleva datos de tarjetas ni contrasenas, solo
  pedidos y PIN de 4 a 6 digitos que se bloquean por intentos como en la
  caja.
- La llave se guarda en la caja principal con hash, como el token de caja.

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-011-01 | ¿Que tan comun es tener varias pantallas? | Ronaldo | Resuelta 2026-12-11: el piloto tiene caja principal, 3 estaciones con impresora y meseros |
| PA-011-02 | ¿La caja principal puede ser una tablet Android o exige un PC? | Ronaldo | Resuelta 2026-12-11 (recomendado): cualquiera de las dos; mientras sea principal, la app debe quedar abierta y la pantalla puede apagarse |
| PA-011-03 | ¿Las comandas van a pantallas o a impresoras? | Ronaldo | Resuelta 2026-12-11: impresoras, una por estacion |

## 10. Cambios al implementar

- El celular no pide un numero de revision: pide el estado completo cada 2
  segundos (los pedidos de mesa abiertos y la version de la carta). Son
  pocos datos en la red del local y evita estados viejos. Si la version de
  la carta cambio, el celular la vuelve a bajar.
- La carta que reciben los celulares es la misma de la nube
  (`GET /api/v1/menu`), armada desde la copia local de la caja y con sus
  agotados, asi el celular la guarda con el mismo codigo que la caja.
- Los errores de PIN se cuentan **por celular**: un mesero que se equivoca
  no bloquea la caja principal ni a los demas celulares.
- El codigo de emparejamiento sirve una sola vez y tras 5 codigos errados
  deja de servir, para que no se pueda adivinar en los 10 minutos.
- La caja imprime la comanda **despues** de responderle al celular: el
  mesero no espera la impresora. Si una impresora falla, la caja principal
  muestra un aviso con "Reimprimir" (RF-011-07).
- Las ordenes de los celulares se aplican una detras de otra; abrir una
  mesa ocupada devuelve su pedido (RF-011-06).
- El modo principal queda guardado: al abrir la app la caja vuelve a
  recibir meseros sin que el dueno lo active otra vez.
- El servidor no responde rutas de cobro, turno ni anulacion: desde el
  celular solo se toman pedidos (spec 012).

## 11. Referencias

- ADR 0002 (punto 8), ADR 0011. Specs 005, 012, 017.
