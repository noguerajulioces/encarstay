# Activar Airbnb, Gmail y las pantallas en Encar Stays

La integración usa la aplicación Rails, la base SQLite y los trabajos de Solid Queue del sitio. El sitio sirve la pantalla, el panel y la guía. El APK opcional abre la misma pantalla. No se necesita D1 ni un servicio de cartelería.

## Probar en una copia local

Usá una copia de desarrollo sin datos reales. El archivo `.ruby-version` del proyecto marca Ruby 4.0.3. También hacen falta Bundler, SQLite y libvips. Desde la raíz del repositorio, ejecutá los siguientes comandos.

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
3. Ingresá el código y elegí **Depto. con Balcón y Vista al Río**. La TV mostrará **¡Hola, Sofía!** mientras esté vigente la reserva de prueba.
4. En la Mac, hacé clic en el QR. Para abrir la guía desde un teléfono necesitás una dirección accesible para ese teléfono. No expongas el servidor de desarrollo a internet.
5. Para retirar el acceso, elegí **Administrar pantalla → Desvincular**.

El script de ejemplo crea cinco estadías ficticias en desarrollo sobre las cuatro propiedades de prueba del proyecto y un estudio adicional. No lo ejecutes sobre reservas operativas. Para volver a comprobar el flujo, usá una copia de desarrollo vacía.

## Preparar el servidor

1. Revisá el cambio en una rama. Este repositorio despliega automáticamente cuando un cambio en `main` pasa el flujo de CI. La publicación debe coordinarse con la persona responsable del sitio.
2. Respaldá el volumen persistente de SQLite y los archivos de la aplicación. Comprobá la recuperación en una copia. Conservá la clave de Rails que cifra las credenciales. Revisá que no existan cuentas de ejemplo habilitadas en producción.
3. Confirmá `APP_HOST=encarstays.com` y HTTPS. El QR usa el dominio de la solicitud de la TV. Todos los equipos deben usar la misma dirección. Evitá caché compartida en `/tv`, `/tv/status`, `/stay/*`, `/pt/stay/*`, `/en/stay/*` y `/admin/*`.
4. Prepará las credenciales de Google antes de activar la conexión. La integración puede permanecer desconectada mientras se prueba la TV con reservas directas.
5. En el despliegue autorizado, ejecutá las migraciones y compilá los recursos por el flujo habitual del repositorio. El contenedor del proyecto ya incluye la preparación de la base y compilación de recursos. No cargues las semillas de desarrollo en producción.
6. Revisá que esté funcionando Solid Queue con el proceso recurrente en producción. El proyecto usa `SOLID_QUEUE_IN_PUMA=true` y `config/recurring.yml`.
7. Antes de conectar el resto de las pantallas, verificá la ruta `/tv`, el panel y la lectura del QR en un teléfono con datos móviles.

## Conectar la cuenta de correo

1. En un proyecto de Google Cloud del propietario, habilitá la API de Gmail y prepará el consentimiento de OAuth. Creá un cliente de tipo **Aplicación web**.
2. Registrá exactamente `https://encarstays.com/admin/gmail/callback`. Para probar en la Mac, podés registrar también `http://127.0.0.1:4389/admin/gmail/callback` en un cliente de desarrollo. [Google exige que la dirección coincida con la registrada](https://developers.google.com/identity/protocols/oauth2/web-server).
3. Guardá el ID y el secreto mediante `bin/rails credentials:edit`, bajo `gmail.client_id` y `gmail.client_secret`, o inyectá `GOOGLE_CLIENT_ID` y `GOOGLE_CLIENT_SECRET` como secretos del entorno del servidor. Si usás Kamal con variables, agregalas a su lista de secretos y al mecanismo de inyección local. El archivo de despliegue actual incluye la clave de Rails. No publiques esos valores en Git ni en el APK.
4. En el panel, abrí **Integraciones → Conectar Gmail**. Elegí la cuenta que recibe las confirmaciones originales de Airbnb. Esta versión admite un único buzón. El acceso de Gmail de otras aplicaciones no autoriza al servidor de Encar Stays.
5. Revisá el permiso antes de aceptar. [El alcance restringido de Google `gmail.readonly`](https://developers.google.com/workspace/gmail/api/auth/scopes) permite leer el buzón completo. Encar Stays limita las búsquedas a avisos de reserva en español de `automated@airbnb.com`. No solicita enviar, editar ni borrar correos. Si usás un buzón dedicado, debe recibir los avisos originales y conservar las cabeceras de autenticación.
6. Esperá la lectura inicial, que consulta hasta un año de avisos. Comprobá **Última lectura completa** y revisá los avisos sin interpretar. En producción la aplicación consulta Gmail cada cinco minutos. **Sincronizar ahora** pone un trabajo en la cola.
7. Para el uso continuo, revisá la configuración y los requisitos de Google. En una aplicación externa con estado **Testing** que usa este permiso, [el permiso de renovación expira a los siete días](https://developers.google.com/identity/protocols/oauth2#expiration). Completá los pasos de publicación o verificación que Google indique para tu caso antes de depender del proceso diario.

La aplicación comprueba el remitente y el dictamen DKIM de Gmail para Airbnb. Guarda el permiso de renovación cifrado y campos de la reserva como el primer nombre, el código, el anuncio, las fechas y los horarios. No guarda el texto del correo. Conservá el secreto de Rails al actualizar el servidor. Si se pierde, será necesario autorizar Gmail de nuevo.

## Conectar los calendarios

1. En Airbnb, elegí un anuncio y obtené su URL privada de exportación según la [guía de sincronización de Airbnb](https://www.airbnb.com/help/article/99).
2. En **Propiedades**, abrí esa misma unidad. En **Calendarios que importamos**, pegá la URL de exportación. Usá una sola fuente activa de Airbnb por anuncio. El campo de URL pública y el calendario de salida de Encar Stays tienen otras funciones.
3. Pulsá **Sincronizar ahora** en esa fuente. En **Integraciones**, comprobá que el número de anuncio y la propiedad correspondan. Repetí el proceso con las demás unidades. Evitá enviar URLs iCal privadas por chat.
4. Confirmá que aparezcan las próximas reservas. El formato reconocido incluye `https://www.airbnb.com/calendar/ical/123456.ics` con sus parámetros privados y la variante de dominio `.com.py`. Cuando hay un número reconocible en la URL pública del anuncio, también debe coincidir.

## Entender una bienvenida general

| Condición | Comportamiento |
|---|---|
| Reserva directa confirmada | Usa el primer nombre y el idioma de la reserva. |
| Airbnb | El calendario aporta la ocupación. El correo aporta el primer nombre y los horarios. Se usa el idioma base del alojamiento. |
| Coincidencia sin código | Solo se admite un evento **Reserved** sin enlace de reserva, con anuncio y fechas exactos, una única confirmación y un calendario leído después de esa confirmación. |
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
