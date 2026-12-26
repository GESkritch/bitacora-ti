<img src="assets/icon-192.png" width="72" height="72" alt="">

# Bitácora TI

Bitácora para soporte informático, en el PC y en Android.

- **Web:** https://geskritch.github.io/bitacora-ti/
- **APK:** en [Releases](https://github.com/GESkritch/bitacora-ti/releases)

## Funciones
Casos de soporte con historial por fecha de solución, inventario de equipos, pendientes y mantenciones repetidas, notas, contactos, informe del mes, exportación a Excel (CSV), respaldo, colores y modo oscuro.

## Datos y seguridad
Los datos quedan en cada aparato, sin cifrar. La sincronización es opcional: sube una copia cifrada (AES-GCM) a un repositorio privado de GitHub con un código de acceso limitado a ese repositorio. Este repositorio no contiene datos, claves ni la firma de la APK.

## Recuperar o instalar
1. Instala la APK del último release (o abre la web).
2. En **Más → PC y celular**, conecta con tu código de acceso y tu clave de cifrado.

## Desarrollo
Sin dependencias: la app es `index.html`. La APK muestra la web, así que los cambios publicados llegan solos; solo se crea una APK nueva si cambia `android/`.

`bash android/build.sh` requiere Java 17 y el SDK de Android (build-tools 35.0.0, android-35) en `~/android-tools`. Para actualizar la app ya instalada se necesitan `android/firma.jks` y `android/firma.pass`, que se guardan aparte en privado.

Al publicar una versión: subir `VERSION` en `index.html`, actualizar este archivo y crear el release.

## Versiones
- **1.5:** respaldos cifrados en GitHub (`respaldos/` del repositorio privado), semanal y a mano; enlaces a documentos de Drive u OneDrive.
- **1.4:** colores más vivos; la barra de Android sigue el color elegido.
- **1.3:** diseño más simple, editor a pantalla completa, importar sumando datos, número de versión.
- **1.2:** botón Listo, casos anteriores y actualización automática.
- **1.1:** sincronización cifrada entre PC y celular.
- **1.0:** primera versión.
