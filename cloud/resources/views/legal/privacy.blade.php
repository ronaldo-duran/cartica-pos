@php($contact = config('legal.contact_email') ?: 'el correo de soporte que aparece en el panel')
<h2>Politica de tratamiento de datos de Cartica POS (borrador)</h2>
<p>Version {{ config('legal.version') }}. Este texto es un borrador y lo revisara un abogado antes del piloto (Ley 1581 de 2012 y Decreto 1377 de 2013).</p>

<h3>1. Datos del comercio: somos responsables</h3>
<p>Tratamos el nombre, el correo y el telefono del dueno, y el nombre de cada persona que usa la caja, para dar acceso al servicio, atribuir las ventas, avisar del cierre de caja y dar soporte. No los vendemos ni los compartimos con terceros, salvo los proveedores que alojan la nube y envian los correos.</p>

<h3>2. Datos de los clientes del comercio: somos encargados</h3>
<p>Cuando el comercio registra un domicilio, la caja guarda el nombre, el telefono y la direccion de su cliente. El comercio es el responsable de esos datos y de tener la autorizacion de su cliente; Cartica POS los trata solo por cuenta del comercio, para mostrar y reportar sus pedidos. Esos datos nunca viajan a Cartica ni a otro servicio.</p>

<h3>3. Seguridad</h3>
<p>La conexion entre la caja y la nube va cifrada. Las contrasenas y los PIN se guardan con hash. Los registros de errores no llevan datos personales. Las copias diarias de la nube van cifradas y se guardan 30 dias.</p>

<h3>4. Derechos del titular</h3>
<p>El titular puede conocer, actualizar, rectificar y suprimir sus datos, y revocar la autorizacion, escribiendo a {{ $contact }}. Respondemos consultas en maximo 10 dias habiles y reclamos en maximo 15 dias habiles. Si el dato es de un cliente del comercio, le trasladamos la solicitud al comercio.</p>

<h3>5. Vigencia</h3>
<p>Esta politica rige desde su publicacion. Los datos se conservan mientras la cuenta este activa y hasta 1 ano despues, salvo obligacion legal de conservarlos mas tiempo.</p>
