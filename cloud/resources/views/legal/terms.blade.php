@php($contact = config('legal.contact_email') ?: 'el correo de soporte que aparece en el panel')
<h2>Terminos y condiciones de Cartica POS (borrador)</h2>
<p>Version {{ config('legal.version') }}. Este texto es un borrador y lo revisara un abogado antes del piloto.</p>

<h3>1. El servicio</h3>
<p>Cartica POS es un punto de venta para comercios de comida: una app de caja que vende sin internet y una nube donde el dueno administra la carta, las cajas, el personal y los reportes. La conexion con Cartica es opcional.</p>

<h3>2. La cuenta</h3>
<p>Quien crea la cuenta declara que representa al comercio. Debe cuidar su contrasena, los PIN del personal y los dispositivos vinculados, y revocar en el panel una caja perdida o robada.</p>

<h3>3. Lo que es responsabilidad del comercio</h3>
<ul>
    <li>Sus precios, su carta y la informacion que registra.</li>
    <li>Sus obligaciones tributarias. Mientras la facturacion electronica no este integrada, el recibo de la caja no es una factura electronica.</li>
    <li>El tratamiento de los datos de sus propios clientes, conforme a la politica de datos.</li>
    <li>Tener los equipos, la impresora y el papel funcionando.</li>
</ul>

<h3>4. Disponibilidad</h3>
<p>La caja sigue vendiendo sin internet y sincroniza cuando vuelve la conexion. La nube se presta sin garantia de disponibilidad continua durante el piloto; hacemos copias diarias cifradas de sus datos.</p>

<h3>5. Precio</h3>
<p>Durante el piloto el servicio no tiene costo. Antes de cobrar se avisa el precio con al menos 30 dias y el comercio decide si continua.</p>

<h3>6. Terminacion</h3>
<p>El comercio puede dejar de usar el servicio cuando quiera y pedir una copia de sus datos en CSV. Podemos suspender una cuenta que use el servicio para algo ilegal.</p>

<h3>7. Contacto</h3>
<p>Escribenos a {{ $contact }}.</p>
