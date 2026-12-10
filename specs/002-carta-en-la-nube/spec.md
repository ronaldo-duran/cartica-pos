# 002 · Carta en la nube y en la caja

- **Estado:** Borrador
- **Autor:** Claude, para Ronaldo Duran
- **Fecha:** 2026-12-10
- **Depende de:** 001, ADR 0002, 0004

> Esta spec describe **que** debe pasar y **por que**. El como va en
> `plan.md`.

## 1. Resumen

El dueno arma la carta en el panel web (o la trae de Cartica) y cada caja la
descarga y la usa aunque se quede sin internet. La carta es la misma idea que
en Cartica: categorias, productos y adicionales, con precios en pesos
enteros.

## 2. Objetivos

- Un comercio con carta en Cartica la tiene en el POS en menos de un minuto.
- Un cambio de precio en el panel llega a todas las cajas en linea en menos
  de 1 minuto.
- La caja nunca vende con una carta a medio descargar.

### Fuera de alcance

- Editar productos o precios desde la caja (solo agotado o disponible).
- Precios distintos por tipo de pedido o por hora (happy hour).
- Inventario y recetas (spec 016).
- Combos con reglas propias; en la fase 1 un combo es un producto con
  adicionales.

## 3. Historias de usuario

### HU-002-01 · Armar la carta

Como **dueno** quiero crear categorias, productos y adicionales para venderlos
en la caja.

### HU-002-02 · Traer la carta de Cartica

Como **dueno** con carta en Cartica quiero importarla para no digitarla de
nuevo.

### HU-002-03 · Carta siempre disponible en la caja

Como **cajero** quiero tener la carta al dia aunque se caiga el internet.

### HU-002-04 · Marcar agotado

Como **cajero** quiero marcar un producto agotado desde la caja para no
venderlo, aun sin internet.

## 4. Requisitos funcionales

| ID | Requisito | Historia | Prioridad |
| --- | --- | --- | --- |
| RF-002-01 | El dueno crea categorias con nombre, orden y estado activo. | HU-002-01 | Alta |
| RF-002-02 | El dueno crea productos con nombre, descripcion corta, precio entero en pesos, categoria, orden, estado activo y una estacion de destino (cocina, bar u otra) para la comanda. | HU-002-01 | Alta |
| RF-002-03 | El dueno crea grupos de adicionales con nombre, minimo, maximo y opciones con precio (cero o mas), y los asigna a uno o varios productos. | HU-002-01 | Alta |
| RF-002-04 | El panel permite duplicar un producto y reordenar categorias y productos arrastrando. | HU-002-01 | Media |
| RF-002-05 | Cada cambio de la carta aumenta su numero de version en uno. | HU-002-03 | Alta |
| RF-002-06 | La caja pide a la nube los cambios desde su version y los aplica completos o ninguno. | HU-002-03 | Alta |
| RF-002-07 | La caja revisa la carta al arrancar, al volver la conexion y cada minuto mientras esta en linea. | HU-002-03 | Alta |
| RF-002-08 | Un producto desactivado o borrado en la nube desaparece de la caja; los pedidos viejos lo siguen mostrando con su nombre y precio de ese momento. | HU-002-03 | Alta |
| RF-002-09 | La caja marca un producto agotado o disponible con o sin internet; se guarda como evento y al sincronizar gana el mas reciente. | HU-002-04 | Alta |
| RF-002-10 | El dueno importa una vez la carta de Cartica pegando el token que genera alla; se traen categorias, productos, adicionales y precios. | HU-002-02 | Media |
| RF-002-11 | La importacion no duplica: si se repite, avisa que la carta ya fue importada. | HU-002-02 | Media |

## 5. Requisitos no funcionales

| ID | Requisito | Como se mide |
| --- | --- | --- |
| RNF-002-01 | Una carta de 300 productos y 50 grupos de adicionales se descarga completa en menos de 5 s con 4G. | Prueba de carga |
| RNF-002-02 | Los precios nunca usan `float` ni `double`, ni en la nube ni en la app. | Prueba de arquitectura en los dos lados |

## 6. Modelo conceptual

- **Categoria** contiene **productos**.
- **Producto** tiene precio, estacion de destino y cero o mas **grupos de
  adicionales**.
- **Grupo de adicionales** tiene minimo, maximo y **opciones** con precio.
- **Version de la carta**: numero que sube con cada cambio.

## 7. Criterios de aceptacion

### CA-002-01 · Cambio de precio (RF-002-05, RF-002-06)

- **Dado** una caja en linea con la carta en la version 10
- **Cuando** el dueno cambia un precio en el panel
- **Entonces** la caja pasa a la version 11 en menos de 1 minuto y muestra el
  precio nuevo.

### CA-002-02 · Descarga cortada (RF-002-06)

- **Dado** una descarga de la carta que se corta a la mitad
- **Cuando** la caja vuelve a abrir la carta
- **Entonces** sigue con la version anterior completa, nunca con una mezcla.

### CA-002-03 · Agotado sin internet (RF-002-09)

- **Dado** una caja sin internet
- **Cuando** el cajero marca "Empanada" como agotada
- **Entonces** la caja no deja venderla, y al volver la conexion el panel y
  las demas cajas la ven agotada.

## 8. Consideraciones de seguridad y privacidad

- La carta no tiene datos personales.
- El token de Cartica se usa una vez para importar y no se guarda en claro.

## 9. Preguntas abiertas

| ID | Pregunta | Quien decide | Estado |
| --- | --- | --- | --- |
| PA-002-01 | ¿Las fotos de producto se suben en el POS y viajan a Cartica, o se siguen subiendo en Cartica? La caja no las necesita para vender. | Ronaldo | Abierta |
| PA-002-02 | ¿Se necesitan estaciones de destino distintas a cocina desde la fase 1 (bar, parrilla)? | Ronaldo, con el piloto | Abierta |

## 10. Referencias

- ADR 0002 (carta por versiones), ADR 0004 (la carta nace en el POS).
- Spec 008 (publicar en Cartica).
