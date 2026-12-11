<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Descargar · Cartica POS</title>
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
    <h1>Cartica POS</h1>
    <p>Descarga la app de caja. Despues de instalarla, vincula la caja con el codigo que sale en el panel, en Cajas.</p>

    @foreach ($releases as $platform => $release)
        <section id="{{ $platform }}">
            <h2>{{ $platform === 'android' ? 'Android' : 'Windows' }}</h2>
            @if ($release === null)
                <p>Todavia no hay una version publicada.</p>
            @else
                <p>
                    <a class="button" href="{{ route('downloads.file', ['platform' => $platform, 'version' => $release->version]) }}">Descargar version {{ $release->version }}</a>
                    <br><small>{{ number_format($release->size / 1048576, 1, ',', '.') }} MB · publicada el {{ $release->published_at->format('d/m/Y') }}</small>
                </p>
                @if ($release->notes)
                    <p>{{ $release->notes }}</p>
                @endif
                <p><small>Huella SHA-256 para verificar el archivo:</small><br><code>{{ $release->sha256 }}</code></p>
            @endif

            @if ($platform === 'android')
                <h3>Como instalar en Android</h3>
                <ol>
                    <li>Abre el archivo descargado. Si el celular dice que no se permiten apps de origen desconocido, toca <strong>Configuracion</strong> y activa <strong>Permitir de esta fuente</strong> para el navegador.</li>
                    <li>Si aparece <strong>Play Protect</strong> diciendo que no reconoce la app, toca <strong>Mas detalles</strong> y luego <strong>Instalar de todas formas</strong>. Pasa porque la app aun no esta en la Play Store.</li>
                    <li>Abre Cartica POS y escribe el codigo de vinculacion.</li>
                </ol>
            @else
                <h3>Como instalar en Windows</h3>
                <ol>
                    <li>Abre el instalador descargado.</li>
                    <li>Si Windows muestra <strong>Windows protegio su PC</strong>, toca <strong>Mas informacion</strong> y luego <strong>Ejecutar de todas formas</strong>. Pasa porque el instalador aun no tiene firma de pago.</li>
                    <li>Abre Cartica POS desde el menu Inicio y escribe el codigo de vinculacion.</li>
                </ol>
            @endif
        </section>
    @endforeach

    <p><small>Las actualizaciones llegan solas: la caja avisa cuando hay una version nueva.</small></p>
</main>
</body>
</html>
