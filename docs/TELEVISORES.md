# Preparar las TV de Encar Stays

Configurá un solo televisor y probá cómo se enciende antes de repetir los pasos en los demás. El objetivo es que el equipo de limpieza lo prenda y vea el nombre del alojamiento con el QR. La TV recibe el primer nombre del huésped cuando hay una reserva identificada y vigente.

La dirección de la TV es `https://encarstays.com/tv`. Primero hay que publicar la versión nueva de Encar Stays. La app de Android y el navegador usan el mismo sitio. No requieren una suscripción de cartelería.

## Preparar la propiedad una sola vez

1. En el panel, abrí **Propiedades**, elegí el alojamiento y entrá a **Editar**.
2. Para usar la foto del anuncio, pegá su enlace completo de Airbnb con `/rooms/` y el número de anuncio en **Enlace público para reservar**. Si ya está identificado por el calendario individual, podés omitir este paso. En **Bienvenida en TV**, dejá marcada **Portada automática de Airbnb**, elegí idioma, horarios, anticipación, texto y nombre del wifi y guardá. La hora es la de Paraguay.
3. En la ficha de la propiedad, abrí **Manual de la casa**. Agregá las normas, cómo usar los equipos y qué hacer antes de salir. Podés traducir cada sección a portugués e inglés. Cuando falta una traducción se usa el español.
4. En **Guía de la ciudad**, asociá a esa propiedad los lugares y eventos que quieras recomendar. Publicá las entradas y revisá **Ver guía** desde un celular.
5. Seguí la [configuración de calendarios y Gmail](INTEGRACION_TV.md) para recibir los datos de Airbnb. El historial local queda fuera del saludo. Cuando falta una coincidencia vigente, la TV muestra una bienvenida sin nombre.

En la ficha de la propiedad, tocá **Ver en TV**. Esta vista usa un nombre y una salida de ejemplo, incluso cuando la casa está desocupada. La TV de los huéspedes toma los datos de la reserva vigente.

En producción se revisa la portada una vez al día. Para verla antes, tocá **Actualizar desde Airbnb**. Si el anuncio no responde, se mantiene la última foto de esa unidad. Si todavía no se importó ninguna, se muestra la primera de la galería o la ilustración del Paraná. Para fijar otra foto, elegila en **Cambiar fondo** y guardá los cambios. Volvé a seleccionar la opción automática para reanudar las actualizaciones.

**Quien guarde el enlace puede volver a abrir el manual.** Evitá incluir claves, documentos, teléfonos privados, contraseñas o códigos de acceso. En **Cambiar el enlace de la guía → Generar otro enlace** podés invalidar los QR anteriores sin cambiar la vinculación de la TV.

## Vincular cada televisor

1. En el equipo, abrí **Encar Stays TV** o ingresá a `https://encarstays.com/tv` desde el navegador normal. Usá siempre el mismo método. La TV muestra un código de seis dígitos.
2. En tu celular, entrá a `https://encarstays.com/admin/screens` con tu cuenta del panel.
3. Escribí el código, elegí la propiedad y poné un nombre reconocible, por ejemplo **Sala 3**. Tocá **Vincular**. Cada código sirve una vez y vence en diez minutos.
4. Comprobá el nombre de la propiedad en la pantalla. Escaneá el QR con el celular y revisá el manual. El código de vinculación y el QR para el huésped cumplen funciones distintas.
5. Cerrá y abrí la aplicación. Si vuelve a pedir un código, revisá las cookies, el modo privado y cualquier opción de borrar datos al cerrar. El navegador y la app instalada conservan vínculos independientes.

La cuenta administradora se usa en el celular. **Nunca inicies sesión como administrador en una TV compartida.**

## Elegir cómo se enciende

### Identificar el televisor JVC

[JVC Latinoamérica](https://www.jvcelectronics.com/post/jvc-paraguay-oficial-distribuidores) menciona equipos con Android TV y Google TV en Paraguay. Comprobá qué sistema trae la unidad antes de instalar el APK.

1. En el televisor, buscá **Ajustes → Sistema → Acerca de** o **Información**. En algunos modelos, buscá **Preferencias del dispositivo** dentro de Ajustes. Los nombres pueden variar. [Ayuda de Google TV](https://support.google.com/googletv/answer/12364331?hl=es-419).
2. Anotá el modelo y la versión del sistema. También podés leer el modelo en la etiqueta trasera. Si mandás una foto, alcanza con esos dos datos. Ocultá el número de serie, las cuentas y cualquier código QR.
3. Cuando la web esté publicada, probá primero una sola unidad. Si tiene Android TV o Google TV y permite instalar el APK, verificá por separado qué pasa al volver del reposo y al reiniciar por completo. Si los televisores son de distintos modelos, repetí la prueba en uno de cada modelo.

| Lo que permite el equipo | Configuración que conviene probar |
|---|---|
| Android TV o Google TV con instalación de aplicaciones propias | Instalá el APK piloto en una unidad compatible. Abrilo, vinculalo y dejalo en primer plano antes de poner la TV en reposo. |
| Elección de app de inicio | Dentro de Encar Stays pulsá **OK → Inicio y reposo**. Ahí podés ver qué app tiene asignada la tecla Inicio. En **Elegir inicio**, elegí **Encar Stays TV** si aparece. Reiniciá el equipo y comprobá si respeta la elección. |
| Protector de pantalla personalizable | Probá **Ajustes → Preferencias del dispositivo → Protector de pantalla → Encar Stays TV**. Elegí el menor intervalo disponible y probá **Iniciar ahora**. Al pulsar una tecla se sale del protector. |
| Navegador con página de inicio o recuperación de la última app | Guardá `https://encarstays.com/tv` como inicio y activá la opción de reabrir el navegador. Si ofrece instalar la web, el acceso se llama **Encar Stays TV**. |
| Sistema cerrado que siempre abre el menú del fabricante | Fijá el acceso de Encar Stays entre los favoritos. La alternativa de mínimo esfuerzo es abrir ese acceso con el control. Si ya contás con una computadora dedicada por HDMI, también podés probar la última entrada y el navegador a pantalla completa. |

**El arranque automático depende del equipo.** En el emulador Android TV 14, el sistema abrió su menú de fábrica tras reiniciar. La selección como inicio no bastó. Con la app abierta, volver del reposo sí recuperó la bienvenida. En este equipo el protector ofreció un mínimo de cinco minutos. Los menús y tiempos pueden variar.

Comprobá también que el protector arranque solo. En el emulador, **Iniciar ahora** mostró la bienvenida, pero con los ajustes originales de reposo la pantalla se apagó tras la espera. Al habilitar el protector durante la inactividad, la bienvenida apareció sola. Si tu TV permite elegir entre apagar la pantalla y activar el protector, seleccioná el protector y revisá el intervalo después de reiniciar. Si no, mantené la aplicación entre los favoritos.

En la aplicación, **OK**, **Menú** o **Atrás** muestran las aplicaciones disponibles y los ajustes. Para deshacer un cambio de inicio, volvé a elegir la pantalla del fabricante. Para quitar el protector, elegí el protector anterior en los ajustes de la TV.

## Probar el modelo real antes de instalar las demás

- [ ] En reposo con Encar Stays abierto, pulsá encendido y verificá que vuelva a la propiedad correcta.
- [ ] Dejá otra aplicación abierta, poné el equipo en reposo y encendelo. Anotá si vuelve a la bienvenida, queda en esa aplicación o se activa el protector tras la espera.
- [ ] Reiniciá el sistema. Comprobá si hace falta abrir un favorito. Verificá el mismo QR sin volver a ingresar un código.
- [ ] Apagá el wifi de prueba y volvé a conectarlo. El nombre debe ocultarse durante el fallo y regresar solo cuando haya una reserva vigente.
- [ ] Escaneá desde el lugar donde se sienta el huésped. Comprobá que la guía corresponde a esa unidad.
- [ ] Revisá un cambio de huésped. Al llegar la hora de salida, el nombre y la fecha anteriores deben desaparecer.

## Si algo no coincide

| Lo que ves | Qué hacer |
|---|---|
| Saludo general | Mirá **Integraciones** y **Pantallas**. Si aún falta para la entrada, hubo una cancelación o faltan datos confiables, el saludo general es intencional. El QR sigue disponible. |
| El nombre necesita una corrección | En **Pantallas → Administrar pantalla** escribí solo el primer nombre. Se aplica a esa reserva. Dejá el campo vacío para restaurar el original. |
| No se actualiza | Revisá el wifi y la última señal del panel. Probá **Recargar TV** cuando esté en línea. |
| La TV quedó en otra propiedad o se vendió | Usá **Desvincular**. Volvé a vincular el equipo únicamente si sigue en uso. |
| El QR no abre desde el teléfono | Comprobá que la TV use el dominio publicado. Una dirección que empieza con `127.0.0.1` apunta al propio dispositivo. En la demo se abre la guía al hacer clic en el QR. |

El personal de limpieza puede dejar la pantalla con el saludo general si todavía no empezó la ventana de bienvenida. Si aparece el nombre de otra propiedad, debe apagar esa pantalla y avisar al administrador.
