# jcshop_android

App Android (Flutter) creada desde cero con las funcionalidades base de Gestion de Ventas JC.
- Datos locales en el dispositivo (SQLite).
- Sin servidor / sin PHP / sin MySQL.

## Requisitos para compilar el APK
En una PC con Flutter y Android SDK instalados:
```bash
flutter pub get
flutter build apk --release
```
El APK queda en `build/app/outputs/flutter-apk/app-release.apk`.

## Estado inicial incluido
- Login (admin / 12345678 por defecto)
- Dashboard
- POS con modo minorista/mayorista, ofertas por volumen, descuento, credito/mixto
- Productos y categorias (CRUD basico)
- Ventas (historial y anulacion)
- Caja (apertura/cierre/movimientos)
- Clientes (registro basico)
- Ajustes y backup local de la base de datos

> Nota: este entorno no tenia Flutter/Android SDK instalado, por eso aqui se entrega el codigo fuente listo para compilar.
