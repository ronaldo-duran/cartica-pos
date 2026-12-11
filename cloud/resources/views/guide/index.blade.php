<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Guia de arranque · Cartica POS</title>
    <style>
        :root { color-scheme: light dark; --accent: #c0392b; }
        body { font-family: system-ui, sans-serif; max-width: 44rem; margin: 0 auto; padding: 1rem; line-height: 1.5; }
        h1 { margin-bottom: .25rem; }
        section { border: 1px solid #8884; border-radius: .75rem; padding: 1rem; margin: 1rem 0; }
        .button { display: inline-block; background: var(--accent); color: #fff; padding: .75rem 1.25rem; border-radius: .5rem; text-decoration: none; font-weight: 600; }
        code { word-break: break-all; font-size: .85rem; }
        small { opacity: .8; }
    </style>
</head>
<body>
<main>
    <h1>Guia de arranque</h1>
    <p>Lo que hay que hacer para vender el primer dia con Cartica POS. Toma unos 30 minutos.</p>

    <section id="cuenta">
        <h2>1. Crea la cuenta y la carta</h2>
        <ol>
            <li>Entra al <a href="{{ url('/panel') }}">panel</a> y crea tu cuenta. Confirma el correo.</li>
            <li>Revisa los datos del comercio (nombre, NIT, direccion y logo).</li>
            <li>Crea las categorias y los productos, o trae tu carta de Cartica en la seccion Cartica.</li>
            <li>Revisa las estaciones (la cuenta nace con "Cocina") y asigna a cada producto la suya.</li>
            <li>Crea al personal con su rol y su PIN de 4 a 6 digitos.</li>
        </ol>
    </section>

    <section id="instalar">
        <h2>2. Instala la app en la caja</h2>
        <ol>
            <li>Desde el equipo de la caja abre la <a href="{{ route('downloads.index') }}">pagina de descarga</a> y sigue los pasos de Android o Windows.</li>
            <li>En el panel, en Cajas, crea la caja y toca "Codigo de vinculacion".</li>
            <li>Abre la app, escribe el codigo y espera a que baje la carta.</li>
        </ol>
    </section>

    <section id="impresora">
        <h2>3. Conecta la impresora</h2>
        <ol>
            <li>Termica de 80 mm con ESC/POS, por red o por USB en Windows.</li>
            <li>Por red: dale IP fija y escribela en la app (Impresoras) con el puerto 9100.</li>
            <li>USB en Windows: comparte la impresora con un nombre corto, por ejemplo <code>POS80</code>, y escribelo en la app.</li>
            <li>Elige que estaciones imprime cada una y toca "Pagina de prueba".</li>
        </ol>
    </section>

    <section id="turno">
        <h2>4. Abre y cierra el turno</h2>
        <ol>
            <li>Entra con tu PIN, toca "Abrir turno" y cuenta la base en efectivo.</li>
            <li>Vende: mostrador, mesa o domicilio. Las comandas salen solas a su estacion.</li>
            <li>Al final del dia toca "Cerrar turno", cuenta el efectivo y revisa la diferencia.</li>
            <li>El resumen llega al correo del dueno y queda en el panel.</li>
        </ol>
    </section>

    <section id="sin-internet">
        <h2>Si se va el internet</h2>
        <p>Sigue vendiendo. La app guarda todo y lo sube sola cuando vuelve la conexion. En el panel, en Cajas, se ve la ultima sincronizacion de cada una.</p>
    </section>
</main>
</body>
</html>
