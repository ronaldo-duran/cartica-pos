# Nube de Cartica POS

API de sincronizacion, panel web del dueno y conexion con Cartica. Laravel 12
con PostgreSQL 18 (ADR 0001).

| Que | Comando |
| --- | --- |
| Instalar | `composer install && cp .env.example .env && php artisan key:generate` |
| Formato | `composer lint` / `composer fix` |
| Analisis estatico | `composer analyse` |
| Pruebas rapidas (SQLite en memoria) | `composer test` |
| Pruebas con cobertura en PostgreSQL | `composer test:pgsql` |
