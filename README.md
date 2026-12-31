<img src="assets/icon-192.png" width="72" height="72" alt="">

# Bitácora TI

Bitácora para soporte informático, en el PC y en Android.

- **Web:** https://geskritch.github.io/bitacora-ti/
- **APK:** en [Releases](https://github.com/GESkritch/bitacora-ti/releases)

## Funciones
- **Casos** de soporte con historial, programados y mantenciones repetidas. Al anotar o cerrar uno, muestra cómo se resolvió algo parecido.
- **Equipos** con ficha: datos, garantía, historial de casos y aviso si repite IP o número de serie.
- **Importar el inventario** desde Excel (.xlsx), CSV, celdas pegadas o MeshCentral. Muestra qué cambiará antes de guardar y se puede deshacer.
- **Buscar en todo** desde Inicio, sin importar tildes.
- **Informe** de cualquier mes: tipos de problema, lugares, equipos con más casos y tiempo de solución. Se copia o se imprime (PDF).
- Notas, contactos, documentos, exportación a Excel (CSV), respaldo, colores y modo oscuro.
- Lo escrito a medias se recupera si la app se cierra.

En el PC: `/` va al buscador y `Ctrl+Enter` guarda.

### Importar desde MeshCentral
1. En MeshCentral marca los equipos y toca **Group Action** (Acción de Grupo) → **Export device information**.
2. Marca **Include device details** (agrega serie, marca, procesador y memoria) y baja el CSV o el JSON. El JSON trae más: modelo, discos y usuario conectado.
3. En la app: **Equipos → Importar desde Excel o MeshCentral**.

Al importar de nuevo se actualizan los mismos equipos (por su identificador, serie o nombre). Solo se cambia lo que puso MeshCentral o está vacío: lo escrito a mano se respeta y nada se borra. Las claves de BitLocker que pudiera traer el archivo no se guardan.

## Encender, suspender y apagar el PC
Desde la app, incluso fuera de casa. La orden va firmada con un código secreto por un servidor MQTT gratuito (`broker.hivemq.com`) hasta un ESP8266 en la casa, que despierta el PC por la red (Wake-on-LAN). Un programa pequeño en el PC avisa que está encendido y lo suspende. El servidor es público y sin garantía: puede ver que hay órdenes, pero no puede crearlas sin el código.

Instalación (una vez):
1. En el PC: `powershell -ExecutionPolicy Bypass -File pc\instalar.ps1`. El código queda en `%LOCALAPPDATA%\BitacoraPC\clave.txt`.
2. En el ESP: graba `pc/esp_pc/esp_pc.ino` (placa NodeMCU 1.0, librería PubSubClient) y envíale por USB a 115200 la línea `CFG<tab>red<tab>clave WiFi<tab>código<tab>MAC del PC` (la MAC con guiones).
3. En la app: **Más → Mi PC → Poner código**. Se sincroniza con tus otros aparatos.

Con el programa instalado el PC no se duerme solo (la pantalla sí se apaga): queda encendido hasta tocar **Suspender** o suspenderlo desde Windows.

**Apagar** cierra los programas. Para que **Encender** funcione con el PC apagado, activa en la BIOS el encendido por red (en ASUS: *Advanced → APM → Power On By PCI-E*; *ErP* desactivado). Tras apagar desde la app, Windows vuelve a entrar en la sesión bloqueada y abre T3.

Para que T3 quede disponible al encender sin tocar el PC, activa el inicio de sesión automático con [Autologon](https://learn.microsoft.com/sysinternals/downloads/autologon) de Microsoft (`winget install Microsoft.Sysinternals.Autologon`); el programa bloquea la pantalla al arrancar.

Requisitos: PC por cable de red, con *Reactivar en Magic Packet* activado, y el ESP siempre con corriente (mejor un cargador de celular).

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
- **2.2:** si dos aparatos editan el mismo registro sin conexión, se juntan los cambios de ambos; solo si tocan el mismo campo gana el más nuevo.
- **2.1:** importar inventario desde Excel y MeshCentral, ficha del equipo, buscar en todo, informe por mes, soluciones anteriores, borradores y deshacer. Sincronización más segura: junta los cambios de dos aparatos campo por campo, gasta menos datos y avisa en Inicio si deja de funcionar. Abre rápido con mala conexión y se actualiza sola también después de usarse sin internet.
- **2.0:** los pendientes ahora son casos (se convierten solos): fecha "Para cuándo", mantenciones repetidas y vista de Programados.
- **1.9:** la app confirma que el ESP recibió cada orden; el programa del PC se reabre solo y el ESP se reinicia si pierde la conexión.
- **1.8:** botón Apagar; Encender también prende el PC apagado si la BIOS lo permite.
- **1.7:** el estado del PC y del ESP se consulta solo con **Mi PC** abierto y se actualiza en unos 10 segundos; despertado a distancia, el PC ya no se vuelve a dormir solo.
- **1.6:** encender y suspender el PC de la casa desde la app (ESP8266).
- **1.5:** respaldos cifrados en GitHub (`respaldos/` del repositorio privado), semanal y a mano; enlaces a documentos de Drive u OneDrive.
- **1.4:** colores más vivos; la barra de Android sigue el color elegido.
- **1.3:** diseño más simple, editor a pantalla completa, importar sumando datos, número de versión.
- **1.2:** botón Listo, casos anteriores y actualización automática.
- **1.1:** sincronización cifrada entre PC y celular.
- **1.0:** primera versión.
