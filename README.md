# Bitácora TI

App para Android de soporte informático: casos, inventario de equipos con historial, pendientes y mantenciones, notas, contactos, informe del mes, exportación a Excel (CSV) y respaldo.

Sin dependencias. Se instala desde Chrome cuando la carpeta está publicada con HTTPS. Los datos quedan en cada aparato, sin cifrar: no anotar contraseñas ni datos de pacientes. La sincronización es opcional: sube una copia cifrada (AES-GCM) a un repositorio privado de GitHub con un código de acceso limitado a ese repositorio.

## APK

`bash android/build.sh` crea `BitacoraTI.apk` (requiere Java y el SDK de Android en `~/android-tools`). Guarda `android/firma.jks` y `android/firma.pass`: sin ellos no se puede actualizar la app sin desinstalarla.
