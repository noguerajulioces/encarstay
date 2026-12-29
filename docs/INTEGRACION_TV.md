# Encar Stays con reservas en Airbnb

La integración usa la aplicación Rails, la base SQLite y los trabajos de Solid Queue del sitio. El sitio sirve la pantalla, el panel y la guía. El APK opcional abre la misma pantalla. No se necesita D1 ni un servicio de cartelería.

## Publicar un alojamiento

1. Abrí **Propiedades** y elegí **Vincular anuncio** o **Editar enlace del anuncio**. En **Enlace público para reservar**, pegá la dirección que contiene `/rooms/` y el número de la propiedad. Guardá la ficha activa.
2. Comprobá **Abrir anuncio en Airbnb** desde una ventana sin sesión de anfitrión. Revisá la foto, el nombre y la ubicación. Los enlaces antiguos al editor se convierten en enlaces para huéspedes. Los parámetros privados se descartan.
3. En **Ver sitio web**, buscá el alojamiento. Elegí fechas y adultos. El botón **Reservar en Airbnb** abre ese anuncio en una pestaña nueva. El precio final, el pago, la confirmación y los cambios de estadía se hacen en Airbnb.
4. Si falta el enlace o hay distintos números de anuncio para la misma propiedad, la ficha queda fuera del catálogo. Revisá el anuncio y sus calendarios. Un calendario numérico o la dirección individual del anfitrión pueden identificar la unidad. Un iCal con clave opaca necesita también el número del anuncio.

El enlace público permite reservar aunque Gmail y el calendario sigan desconectados. Para sacar un alojamiento de la web, desmarcá **Activa** y guardá. Esto también suspende la bienvenida personalizada de esa propiedad.

## Leer el panel

- **Resumen** muestra las llegadas, salidas y alojamientos ocupados esta noche en los calendarios actualizados. El guion indica que faltan datos. La agenda incluye hoy y los seis días siguientes. Si hay una salida y una entrada el mismo día en una propiedad, **Tiempo para limpieza** muestra el intervalo o avisa si se superponen.
- **Calendario** separa noches de estadía, bloqueos de Airbnb y uso propio. El día de salida queda libre de la estadía anterior. Las fechas sin eventos registrados no garantizan disponibilidad en Airbnb. Un bloqueo de uso propio se refleja allí solo si Airbnb importa el calendario de salida de esta web.
- **Mis alojamientos** da acceso al anuncio público, la vista previa de TV y el manual de la casa. **Guía de la ciudad** permite editar los lugares y eventos recomendados.
- **Integraciones** permite revisar los calendarios privados, el estado de Gmail y las confirmaciones importadas. **Pantallas** permite vincular una TV o retirar su acceso.
- En **Más opciones → Historial local** se pueden consultar las reservas anteriores. No se crean ni se modifican reservas desde el sitio. Si había compromisos pendientes, revisalos antes de publicar el cambio. El historial no se transfiere automáticamente a Airbnb.

Los formularios anteriores descartan nombre, teléfono, correo y notas. Los enlaces de una reserva nueva envían al anuncio o, si falta uno válido, al catálogo. Los enlaces antiguos de consulta abren [Mis viajes de Airbnb](https://www.airbnb.com/trips). Ahí solo figuran las reservas hechas en Airbnb.

## Probar en una copia local

Usá una copia de desarrollo sin datos reales. El archivo `.ruby-version` del proyecto marca Ruby 4.0.10. También hacen falta Bundler, SQLite y libvips. Desde la raíz del repositorio, ejecutá los siguientes comandos.

```bash
bundle install
bin/rails db:prepare
bin/rails db:seed
bin/rails runner script/demo_tv.rb
bin/rails tailwindcss:build
bin/rails server -b 127.0.0.1 -p 4389
```

1. Abrí [la TV local](http://127.0.0.1:4389/tv) en una ventana de la Mac. Dejala abierta.
2. En otra ventana, abrí [el panel local](http://127.0.0.1:4389/admin/screens). En desarrollo, los datos de ejemplo usan `admin@reservas.test` y `password`. Nunca uses esas credenciales en producción.
3. Ingresá el código y elegí la propiedad. Sin una coincidencia de Airbnb se muestra el saludo sin nombre. Para revisar una bienvenida personalizada, abrí **Resumen → Mis alojamientos → Ver TV**. Ahí se usa el nombre ficticio Valentina.
4. En la Mac, hacé clic en el QR. Para abrir la guía desde un teléfono necesitás una dirección accesible para ese teléfono. No expongas el servidor de desarrollo a internet.
5. Para retirar el acceso, elegí **Administrar pantalla → Desvincular**.

El script prepara cinco alojamientos y sus manuales en desarrollo. No crea reservas locales. En una instalación nueva, el catálogo queda vacío hasta identificar cada anuncio de Airbnb. Los datos privados y las asociaciones de la Mac no se distribuyen con el código.

## Probar una confirmación real en la Mac

Esta comprobación puntual sirve antes de autorizar la sincronización continua. Solo funciona en desarrollo, con el servidor restringido a esta Mac y la sesión local del administrador iniciada. La pantalla de prueba se mantiene separada de `/tv` y de la disponibilidad.

1. Desde Gmail, descargá el mensaje original de una **Reservación confirmada** vigente de Airbnb en español. Usá el archivo `.eml` original, sin reenviar y sin editar. Guardalo fuera del repositorio. Si ya hay una prueba preparada, podés pasar directamente al panel.
2. Desde el proyecto, prepará la vista privada con este comando. Cambiá el nombre del archivo según corresponda.

   ```bash
   bin/rails runner script/preview_airbnb.rb < "$HOME/Downloads/confirmacion.eml"
   ```

3. Abrí [la prueba local](http://127.0.0.1:4389/admin/airbnb_preview) y verificá el primer nombre, el anuncio, la entrada y la salida. La hora corresponde a Paraguay.
4. En el calendario individual del anuncio, elegí **Disponibilidad → Vinculá los calendarios → Vincular con otro sitio web**. Usá el enlace de exportación de Airbnb en **Comprobar una vez**. No completes el formulario para importar en Airbnb.
5. Si coincide una única reserva por código y fechas, pulsá **Ver como en la TV**. Cuando la propiedad está vinculada al anuncio, la aplicación ofrece su propia guía y fondo. Si todavía no se vinculó, podés elegir una guía de ejemplo sin anuncio. El QR apunta al servidor local. En la Mac, hacé clic en él. La pantalla representa una comprobación puntual y no detecta cambios posteriores hasta que se repita la prueba.
6. Usá **Borrar prueba** al terminar y eliminá tu copia descargada si ya no la necesitás. La aplicación conserva temporalmente un resumen cifrado en `tmp` con el primer nombre, título, número del anuncio, fechas, horarios, huella del código y resultado. Vence a las seis horas o a la salida, lo que ocurra antes. Al consultar el panel después del vencimiento, el archivo se retira. Esta comprobación no conserva el enlace iCal, el mensaje completo ni el código original.

El archivo local se usa únicamente para probar el formato. Los encabezados de un archivo descargado pueden editarse. La operación continua requiere el acceso directo autorizado a Gmail y su calendario correspondiente.

## Preparar el servidor

1. Revisá el cambio en una rama. Este repositorio despliega automáticamente cuando un cambio en `main` pasa el flujo de CI. La publicación debe coordinarse con la persona responsable del sitio.
2. Respaldá el volumen persistente de SQLite y los archivos de la aplicación. Comprobá la recuperación en una copia. Conservá la clave de Rails que cifra las credenciales. Revisá que no existan cuentas de ejemplo habilitadas en producción.
3. Confirmá `APP_HOST=encarstays.com` y HTTPS. El QR usa el dominio de la solicitud de la TV. Todos los equipos deben usar la misma dirección. Evitá caché compartida en `/tv`, `/tv/status`, `/stay/*`, `/pt/stay/*`, `/en/stay/*` y `/admin/*`.
4. Prepará las credenciales de Google antes de activar la conexión. Podés comprobar el catálogo y la vista previa de la TV antes de conectar Gmail.
5. En el despliegue autorizado, ejecutá las migraciones y compilá los recursos por el flujo habitual del repositorio. El contenedor del proyecto ya incluye la preparación de la base y compilación de recursos. No cargues las semillas de desarrollo en producción.
6. Revisá que esté funcionando Solid Queue con el proceso recurrente en producción. El proyecto usa `SOLID_QUEUE_IN_PUMA=true` y `config/recurring.yml`.
7. Antes de conectar el resto de las pantallas, verificá la ruta `/tv`, el panel y la lectura del QR en un teléfono con datos móviles.

## Conectar la cuenta de correo

1. Habilitá la API de Gmail en Google Cloud y creá un cliente de tipo **Aplicación web**. Si solo vas a conectar tu propia cuenta, el [modo personal](https://support.google.com/cloud/answer/15544987) limita el acceso al creador del proyecto. Elegí la cuenta que recibe las reservas al crear el cliente.
2. Registrá exactamente `https://encarstays.com/admin/gmail/callback`. Para probar en la Mac, podés registrar también `http://127.0.0.1:4389/admin/gmail/callback` en un cliente de desarrollo. [Google exige que la dirección coincida con la registrada](https://developers.google.com/identity/protocols/oauth2/web-server).
3. En GitHub Actions, guardá `GOOGLE_CLIENT_ID` y `GOOGLE_CLIENT_SECRET` como secretos del entorno `production`. El flujo de despliegue los entrega a Kamal al publicar. Para despliegues manuales, exportá las dos variables desde un gestor de secretos. Rails también admite `gmail.client_id` y `gmail.client_secret` en las credenciales cifradas. Mantené los valores y el archivo descargado fuera de Git y del APK.
4. En el panel, abrí **Integraciones → Conectar Gmail**. Elegí la cuenta que recibe las confirmaciones originales de Airbnb. Esta versión admite un único buzón. El acceso de Gmail de otras aplicaciones no autoriza al servidor de Encar Stays.
5. Revisá el permiso antes de aceptar. [El alcance restringido de Google `gmail.readonly`](https://developers.google.com/workspace/gmail/api/auth/scopes) permite leer el buzón completo. Encar Stays limita las búsquedas a avisos de reserva en español de `automated@airbnb.com`. No solicita enviar, editar ni borrar correos. Si usás un buzón dedicado, debe recibir los avisos originales y conservar las cabeceras de autenticación.
6. La primera lectura consulta hasta un año de avisos en tandas de hasta 30 mensajes. La siguiente tanda se programa 30 segundos después. Ante un límite temporal de Gmail, la aplicación reintenta la página pendiente al minuto. Comprobá **Última lectura completa** y revisá los avisos sin interpretar. Las siguientes consultas se ejecutan cada cinco minutos y vuelven a cubrir diez minutos previos a la última lectura completa.
7. Para el uso continuo, revisá la configuración y los requisitos de Google. En una aplicación externa con estado **Testing** que usa este permiso, [el permiso de renovación expira a los siete días](https://developers.google.com/identity/protocols/oauth2#expiration). Completá los pasos de publicación o verificación que Google indique para tu caso antes de depender del proceso diario.

La aplicación comprueba el remitente y el dictamen DKIM de Gmail para Airbnb. Guarda el permiso de renovación cifrado y campos de la reserva como el primer nombre, el código, el anuncio, las fechas y los horarios. No guarda el texto del correo. Conservá el secreto de Rails al actualizar el servidor. Si se pierde, será necesario autorizar Gmail de nuevo.

## Conectar los calendarios

1. En Airbnb, elegí un anuncio y obtené su URL privada de exportación según la [guía de sincronización de Airbnb](https://www.airbnb.com/help/article/99).
2. En **Propiedades → Editar**, registrá la URL del calendario individual del anfitrión, con ruta `/multicalendar/123456`, o la del anuncio público, con ruta `/rooms/123456`. Sustituí el ejemplo por el número de tu anuncio. Si completás ambas, deben corresponder a la misma unidad. El enlace público se muestra a los huéspedes. Nunca pegues allí el enlace iCal privado.
3. En la ficha de esa misma unidad, en **Calendario de Airbnb**, pegá la URL privada de exportación de Airbnb. Usá una sola fuente activa por anuncio. El calendario de salida de Encar Stays sirve para el sentido inverso.
4. Al guardar, se inicia la primera lectura. Podés repetirla con **Sincronizar ahora**. En **Integraciones**, comprobá que el número de anuncio y la propiedad correspondan. Repetí el proceso con las demás unidades. Evitá enviar URLs iCal privadas por chat.
5. Confirmá que aparezcan las próximas reservas. Se aceptan enlaces de Airbnb en los dominios `.com` y `.com.py`. Algunos usan la ruta `/calendar/ical/123456.ics` y otros `/calendar/ical/t/CLAVE_PRIVADA.ics`. En el segundo caso, la aplicación necesita el número del anuncio del paso 2 y exige el código de confirmación en el evento antes de mostrar un nombre.

## Traer la portada de Airbnb a la TV

En **Propiedades → Editar → Bienvenida en TV**, dejá seleccionada **Portada automática de Airbnb**. Guardá el enlace del anuncio con `/rooms/123456` o el calendario individual con `/multicalendar/123456`. Reemplazá el número por el de la unidad. También funciona un iCal de Airbnb ya conectado con número de anuncio. Un enlace privado que solo contiene una clave necesita uno de los otros dos campos. Si hay dos números distintos en la misma ficha, corregí la asociación antes de importar.

La aplicación consulta la página pública al guardar el vínculo y cuando volvés al modo automático. En producción, Solid Queue ejecuta `SyncAirbnbCoverJob` una vez al día para las propiedades activas. En desarrollo podés comprobarlo con **Actualizar desde Airbnb** en la ficha de la propiedad. **Ver en TV** usa los ajustes guardados, un nombre y una fecha de salida de ejemplo. El personal de limpieza no tiene que actualizar la foto.

La aplicación lee la imagen pública que el anuncio ofrece para compartir y busca una versión de la misma foto en alta resolución. El servidor guarda un JPEG de 1920 × 1080, recortado al centro. La foto queda separada de la galería y la guía. El televisor la recibe de Encar Stays. La consulta a Airbnb usa el número público del anuncio y se hace sin enviar los datos del huésped, las cookies ni el enlace iCal.

La importación depende de que Airbnb siga ofreciendo los metadatos públicos de la portada. Un bloqueo, una página distinta o una imagen inválida conservan la última foto válida del mismo anuncio. Al cambiar de anuncio, la TV descarta el fondo anterior. Si todavía no hay portada, muestra la primera foto de la propiedad o la ilustración del Paraná. Elegir una foto fija de la galería pausa la actualización automática.

## Entender una bienvenida general

| Condición | Comportamiento |
|---|---|
| Registro local anterior | Se conserva en el historial y no activa la TV. |
| Airbnb | El calendario aporta la ocupación. El correo aporta el primer nombre y los horarios. Se usa el idioma base del alojamiento. |
| Coincidencia sin código | Solo se admite en enlaces iCal que incluyen el número del anuncio. Se exige un evento **Reserved** sin enlace de reserva, con anuncio y fechas exactos, una única confirmación y un calendario leído después de esa confirmación. |
| Cambio comunicado por Airbnb | Se requiere el código exacto en un calendario actualizado después del cambio. Si la fecha se modifica, la salida sigue la nueva fecha del calendario. |
| Cancelación identificada, varias estadías posibles o datos incompletos | Al actualizarse, la TV retira el nombre. No se crea una segunda reserva en el sistema. |
| Lecturas atrasadas | Para Airbnb se requiere Gmail al día en los últimos 20 minutos y un calendario válido en los últimos 75 minutos. Los calendarios se importan cada 30 minutos. Las demoras de Airbnb pueden sumarse a esos intervalos. |
| Horarios normales | Por defecto se muestra el nombre desde 90 minutos antes de las 14:00 hasta las 10:00 del día de salida. Los horarios confirmados de Airbnb tienen prioridad. La anticipación se puede ajustar entre 0 y 180 minutos, dentro del día de entrada. |
| Conexión interrumpida | El navegador oculta nombre y salida al detectar el fallo. La consulta habitual se hace cada 15 segundos, o cada 4 segundos mientras se vincula. El APK reintenta el arranque si el servidor no contesta. |

Las plantillas de correo pueden cambiar. Si falta una confirmación, revisá primero el formato del mensaje y los dos estados de sincronización. La guía se comparte entre personas con el enlace y no lleva datos de la reserva. El contenido de la guía se carga al abrirla.

## Preparar el APK

El APK piloto que apunta a `https://encarstays.com/tv` solo funciona con esa ruta publicada. No incluye datos de Gmail ni una sesión de TV. Probalo primero en una unidad compatible. Para distribuir actualizaciones, firmá con una clave propia y guardala fuera del repositorio. Una instalación con otra firma puede requerir reinstalar y volver a vincular.

Para compilar hacen falta el JDK, Android SDK Platform 34 y Build Tools 34.0.0. El script requiere Bash y `zip`. Definí `ANDROID_HOME` y agregá el JDK al `PATH`.

```bash
android-tv/build
android-tv/build --local
```

El primer comando genera `tmp/android-tv/encar-stays-tv.apk`. Usa conexiones HTTPS y apunta al dominio publicado. El segundo genera `tmp/android-tv/encar-stays-tv-local.apk` con otro identificador. La variante local admite HTTP en la dirección de la prueba. Solo usala en un emulador y con datos ficticios.

Si no definís `TV_KEYSTORE`, el script crea un certificado de prueba en `tmp/android-tv/pilot.p12`. Para firmar una versión de distribución usá `TV_KEYSTORE` y `TV_KEY_ALIAS` con tu clave externa. Incrementá el código de versión para cada entrega.

En un emulador Android TV 14 de desarrollo, con el servidor local abierto y una consola en la raíz del proyecto, indicá el identificador exacto de tu emulador en `TV_EMULATOR`.

```bash
adb -s "$TV_EMULATOR" reverse tcp:4389 tcp:4389
adb -s "$TV_EMULATOR" install -r tmp/android-tv/encar-stays-tv-local.apk
adb -s "$TV_EMULATOR" shell am start -n com.encarstays.tv.local/com.encarstays.tv.WelcomeActivity
```

Tras reiniciar el emulador, volvé a crear el puente de red local. La TV física con la versión HTTPS no requiere ese puente. Usá los pasos de la [guía de instalación](TELEVISORES.md) para probar el control, el reposo y el arranque.

Android distingue entre [una aplicación visible en TV](https://developer.android.com/training/tv/get-started/create), la [actividad de inicio](https://developer.android.com/reference/android/content/Intent#CATEGORY_HOME) y el [protector de pantalla](https://developer.android.com/reference/android/service/dreams/DreamService). El sistema limita [la prioridad de las aplicaciones no privilegiadas](https://developer.android.com/guide/topics/manifest/intent-filter-element) y [los arranques desde segundo plano](https://developer.android.com/guide/components/activities/secure-bal). Ninguna de estas opciones garantiza reemplazar el inicio fijado por el fabricante.

## Verificar y retirar

En el entorno de pruebas, ejecutá la suite, el análisis y la comprobación de carga de Rails.

```bash
RAILS_ENV=test bin/rails test
bundle exec rubocop
bundle exec brakeman --no-pager
RAILS_ENV=test bin/rails zeitwerk:check
```

Para probar cinco perfiles y el reinicio, dejá corriendo la demo local. Instalá Playwright en una carpeta temporal y ejecutá la prueba desde otra terminal. Si ya tenés Chromium, podés indicar su ruta con `TV_TEST_CHROMIUM` y omitir su descarga.

```bash
npm install --prefix tmp/tv-browser playwright-core
tmp/tv-browser/node_modules/.bin/playwright-core install chromium
NODE_PATH="$PWD/tmp/tv-browser/node_modules" node script/check_tv.cjs
```

Si querés suspender el piloto, usá **Desvincular** en cada pantalla y restaurá los ajustes previos de la TV. En **Integraciones**, **Desconectar Gmail** borra la conexión local y los nombres importados. Los calendarios y las reservas directas se mantienen. Retirá también el permiso en la [cuenta de Google](https://myaccount.google.com/connections). Si hay que volver al código anterior, conservá una copia de los datos. Bajar las migraciones borra los nuevos registros y ajustes.
