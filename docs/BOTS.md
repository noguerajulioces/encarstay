# Equipo de bots

Entrá en **Equipo de bots** desde el panel del anfitrión o abrí `/harness`.
Usá la misma cuenta que en `/admin`. Cada administrador tiene sus propios
bots y conversaciones. Cuando guardás una propuesta, el borrador pasa al
panel compartido.

## Conectar los bots

1. Abrí **Claves de API** en la barra lateral del panel o del chat. Elegí
   **Agregar clave**, seleccioná **Anthropic** y dale un nombre reconocible,
   como «Equipo editorial». Todos los administradores verán ese nombre.
2. Pegá la clave únicamente en el campo **Clave de API** y elegí **Guardar
   clave**. Si empezaste desde el chat, se abre el selector de modelo.
   Desde **Claves de API**, buscá **Modelos de tus bots** y elegí
   **Configurar** junto a **Agenda local**.
3. Elegí la clave y un modelo, por ejemplo `claude-sonnet-5-6`. Marcá **Usar
   también en mis otros bots compatibles sin configurar** si querés empezar
   con la misma conexión en todo tu equipo. Elegí **Guardar modelo**.
4. Para cambiar un solo bot, abrilo y tocá el modelo en la caja de mensaje.
   Podés elegir otra clave del mismo proveedor o pasar a otro proveedor.
   Podés guardar varias claves por proveedor, cada una con su propio nombre.

| Proveedor | Búsqueda web para Agenda local y Redacción | Redacción, SEO y chat |
| --- | --- | --- |
| [Anthropic](https://platform.claude.com/docs/en/agents-and-tools/tool-use/web-search-tool) | Sí | Sí |
| [OpenAI](https://developers.openai.com/api/docs/guides/tools-web-search) | Sí | Sí |
| [Google Gemini](https://ai.google.dev/gemini-api/docs/structured-output) | No | Sí |
| [OpenRouter](https://openrouter.ai/docs/guides/features/structured-outputs) | No | Sí |

Para investigar eventos y lugares, usá uno de los modelos del selector y verificá
que tu cuenta tenga acceso a la búsqueda web. Cada pedido permite hasta
cuatro búsquedas con Encarnación, Itapúa, como ubicación de referencia.
**Redacción** también busca con esos modelos. Con los demás escribe solo con
lo que le pases.
Para los demás perfiles, **Otro modelo…** acepta un identificador de texto
que admita respuestas estructuradas. En OpenRouter usá `proveedor/modelo`.
La aplicación verifica el formato. El proveedor confirma el acceso cuando
enviás el primer mensaje. Las consultas, búsquedas y reintentos pueden
consumir crédito.

## Compartir y reemplazar claves

Todos los administradores pueden usar, reemplazar o eliminar una clave
compartida. Después de guardarla, el panel solo muestra su nombre, proveedor
y fecha de actualización. Cada administrador elige su propia configuración
para los bots. Los demás no ven sus conversaciones ni sus instrucciones.

- **Reemplazar** conserva el nombre, el proveedor y las asignaciones de
  todos los bots. Los próximos mensajes usarán la nueva clave.
- **Eliminar** borra la clave cifrada del registro y conserva los chats.
  Los bots afectados necesitan otra clave. Para volver a agregar una clave
  del mismo proveedor, elegí un nombre nuevo.
- Para invalidar la clave en el servicio de origen, revocala también en la
  consola del proveedor. El panel no puede cancelar una consulta ya enviada.

## De una búsqueda a una nota

1. Abrí **Agenda local**. Probá con «Buscá conciertos en Itapúa para el
   próximo fin de semana. Priorizá fuentes de los organizadores» o con
   «Proponé lugares para visitar cerca de Trinidad y Jesús».
2. Abrí el enlace de cada ficha y comprobá el lugar, la fecha, la hora y
   quién organiza el evento. La ficha solo admite una URL HTTPS devuelta por
   esa búsqueda. Que la URL exista entre los resultados no confirma los datos.
3. Usá **Guardar borrador** si querés agregar el evento o el lugar a la guía. También
   podés pasar directamente la ficha elegida a **Redacción**. Revisá el mensaje
   sugerido antes de enviarlo. El bot busca cómo llegar, horarios y precios.
   **Datos y fuentes** muestra cada dato con el enlace de donde salió. Uno
   marcado **Sin fuente comprobada** no corresponde a ninguna página de esa
   búsqueda: confirmalo por tu cuenta o quitalo de la nota.
4. En la nota, elegí **Revisar con SEO y GEO**. El bot propone un extracto y
   una metadescripción en español. Si todavía no guardaste la nota, **Guardar
   borrador con mejoras** crea un único artículo con ambas propuestas.
5. Abrí el borrador en el panel. Revisá el contenido, las fuentes, las
   imágenes y las traducciones. Para hacerlo público, marcá **Publicado**
   en el editor y guardá.

También podés empezar en **Redacción** con un evento publicado de la guía o
con tus propias notas. En **SEO y GEO**, elegí un artículo existente o dejá
**Revisar el sitio** para pedir recomendaciones sobre la portada, las fichas
de alojamientos, el blog y la guía. Una buena consulta es «¿Qué preguntas
de los viajeros podría responder cada página y qué enlaces internos conviene
agregar? Indicá las rutas».

SEO puede cambiar el extracto y la metadescripción de un borrador si sigue
igual que cuando lo seleccionaste. Si alguien lo editó o publicó, pedí otra
revisión. En artículos publicados, las sugerencias se aplican a mano.
El bot trabaja con una muestra de páginas y con las mediciones que conectes.
Sin ellas, sus prioridades son opiniones.

## Conectar las mediciones para SEO

En **Claves de API**, buscá **Mediciones para SEO**. Las conexiones son
compartidas por todos los administradores. En cada pedido, el bot de SEO recibe
las cifras de los últimos 28 días. Cada respuesta las conserva en **Mediciones
que recibió el bot**, para que compares lo que dice con lo medido. Un guion
significa que no hay dato, no que sea cero.

| Fuente | Qué aporta |
| --- | --- |
| Plausible | Visitantes, páginas vistas y clics hacia Airbnb por página |
| Google Search Console | Apariciones, clics, posición media y las cinco búsquedas más vistas de cada página. Llega con tres días de demora |

### Plausible

1. En Plausible, abrí la configuración de tu cuenta, entrá en **API keys** y
   creá una clave para la API de estadísticas.
2. En el panel, elegí **Conectar** junto a **Plausible** y pegala. Se guarda
   solo si Plausible responde.
3. Para ver los clics hacia Airbnb, creá en Plausible el objetivo
   `Airbnb listing click`, como explica [PLAUSIBLE.md](PLAUSIBLE.md). Sin él,
   esa columna queda sin dato.

Se conecta desde el servidor, porque la aplicación usa `PLAUSIBLE_BACKEND_URL`
y `PLAUSIBLE_DOMAIN`. En desarrollo esas variables no están.

### Google Search Console

Usa el mismo proyecto de Google Cloud que Gmail, con un permiso aparte y solo de
lectura. Antes de conectar:

1. En Search Console, verificá que tu cuenta de Google tenga acceso a
   `encarstays.com`.
2. En Google Cloud, activá **Google Search Console API**.
3. En los permisos de la pantalla de consentimiento, agregá
   `https://www.googleapis.com/auth/webmasters.readonly`.
4. En el cliente de OAuth, agregá la dirección de retorno
   `https://encarstays.com/harness/search_console/callback`.

Después elegí **Conectar** junto a **Google Search Console** y aceptá el permiso.
El panel busca la propiedad de `encarstays.com` entre las de esa cuenta.

Si una fuente deja de responder, el bot sigue sin esas cifras y lo aclara.
**Claves de API** marca que falló la última lectura.

## Programar una tarea

1. Abrí **Tareas** y elegí **Nueva tarea**. Escribí un nombre, seleccioná un
   bot con clave y explicá qué tiene que hacer. El perfil **Asistente de
   texto** no crea borradores, así que no aparece en la lista.
2. Elegí los días y la hora de Paraguay. El formulario muestra la próxima
   ejecución antes de guardar.
3. Revisá los resultados en **Bandeja**. Nada se publica sin que lo elijas.

Los pedidos salen dentro de los cinco minutos posteriores a la hora elegida.
Si el servidor estuvo caído, cada tarea pendiente corre una sola vez al volver.
Una tarea en pausa no recupera las ejecuciones que se perdió.

| Bot | Qué recibe en cada ejecución |
| --- | --- |
| Agenda local | Los próximos eventos, los lugares cargados y lo que ya propuso, para no repetirlos |
| Redacción | El próximo evento publicado sin nota y los títulos del blog |
| SEO y GEO | El próximo borrador sin extracto o metadescripción. Si no hay, revisa el sitio y responde en el historial |

### Revisar la bandeja

Cada cuenta ve los borradores de sus propias tareas. Abrí uno para leerlo
completo y consultar la fuente.

- **Publicar evento**, **Publicar lugar** y **Publicar nota** lo muestran en el sitio.
  **Aplicar al borrador** guarda las mejoras de SEO sin publicar el artículo.
- **Editar** pasa el borrador al panel sin publicarlo.
- **Descartar** lo saca de la bandeja. Podés deshacerlo en el momento.

Si un evento tiene el mismo título y día que otro cargado o ya propuesto,
no llega a la bandeja. Si coincide en fuente y día con otro título, aparece como
**Posible duplicado** y vos decidís. Un lugar con el mismo nombre que otro
tampoco llega. Si el nombre se parece, como «Playa San José» y «Playa San José de
Encarnación», también aparece como posible duplicado. Un evento que ya empezó no se puede
publicar desde la bandeja. Eliminar una tarea conserva sus borradores. Borrar
su conversación del historial también borra los que sigan pendientes.

### Cuidar el gasto

**Tareas** muestra el consumo del mes de tu cuenta, con chats y tareas. El
tope inicial es de US$ 10 y lo cambiás en **Cambiar tope**. Al alcanzarlo, las
tareas se frenan hasta el mes siguiente o hasta que lo subas. El chat sigue
disponible.

El monto es una estimación con los precios de cada modelo, más US$ 0,01 por
búsqueda web. El último pedido puede pasar el tope. Las tareas necesitan un
modelo con precio conocido. Confirmá el gasto real en la consola del proveedor y
configurá también un límite ahí.

## Crear un bot

Elegí **Crear bot**, escribí su nombre y seleccioná un perfil. Las
instrucciones definen cómo trabaja. El perfil fija sus permisos.

| Perfil | Qué puede proponer |
| --- | --- |
| Eventos y lugares | Eventos futuros y lugares de Itapúa, con una fuente por ficha. Necesita un modelo con búsqueda web. |
| Artículos del blog | Una nota en español con cuerpo, extracto, metadescripción y las fuentes de los datos que buscó en la web. |
| Visibilidad en buscadores | Recomendaciones para el sitio, con las mediciones conectadas, y metadatos si elegís una nota. |
| Asistente de texto | Respuestas en el chat. |

Por ejemplo, creá **Agenda familiar** con el perfil **Eventos y lugares**
y la instrucción «Priorizá talleres y actividades para chicos. Indicá si la
entrada es gratuita o falta confirmar el precio».

Cambiar de bot conserva el hilo. Si pasás una ficha a Redacción y después
elegís otro redactor en el equipo, la ficha sigue adjunta. También funciona
entre bots de SEO. Elegí **Nuevo chat** para empezar otro tema.
**Buscar chats** (⌘K o Ctrl+K) busca en los títulos, mensajes y respuestas de
tu cuenta. En el menú de tu cuenta podés activar **Modo oscuro** para el
chat y el panel. El navegador recuerda el tema y el estado de la barra lateral.

Eliminar un bot borra sus tareas y conserva sus mensajes. Desde **Ver historial** podés
borrar una conversación y sus propuestas. Los borradores guardados siguen
en el panel. Los eventos y lugares conservan su fuente. Las fuentes de una nota se
borran con el hilo, así que comprobá sus datos antes.

## Qué recibe el proveedor

Cada mensaje incluye el pedido, el nombre y las instrucciones del bot, la
selección adjunta y hasta seis intercambios anteriores completados del mismo
hilo. Los textos largos se recortan. Si elegís un borrador, se envía su
contenido en español. SEO recibe también el título y la descripción de la
portada, hasta ocho fichas públicas por sección y, si conectaste las mediciones, las
cifras y búsquedas de hasta 25 páginas públicas. Los enlaces privados, como los de
reseñas o reservas, se quitan antes de enviarlas. No se adjuntan reservas,
calendarios privados ni datos de acceso de los alojamientos. Las tareas
agregan hasta 50 títulos ya cargados de cada tipo, borradores incluidos, y hasta 50
propuestas anteriores.

Si cambiás de bot o de proveedor dentro del mismo chat, el próximo pedido
incluye ese contexto. Con OpenRouter, también lo recibe el proveedor que
ejecuta el modelo elegido. Para empezar sin el historial, usá **Nuevo chat**.

No incluyas nombres de huéspedes, códigos de reserva ni secretos en los
mensajes o instrucciones. Las conversaciones y propuestas se guardan en la
base de datos de Rails. Los bots no tienen acceso a una terminal, al correo
ni a la publicación. Eso lo decide una persona desde la bandeja o el panel.

## Si un pedido falla

El pedido sigue en segundo plano si cerrás la página. Volvé al historial
para ver la respuesta. Si falló, revisá el aviso y elegí **Reintentar**.
Si lleva cinco minutos sin avanzar, revisá el proceso de tareas. Volver
a guardar la misma propuesta no duplica el borrador.

Si el servidor se reinicia a mitad de una respuesta, el pedido se retoma solo
una vez, pasados diez minutos. Una tarea que falla vuelve a intentarlo a los
cinco minutos. Si falla de nuevo, **Tareas** muestra el motivo y el botón
**Reintentar**. Cada intento puede consumir crédito.

Cada pedido usa la conexión y el modelo elegidos al enviarlo, incluso si
cambiás el bot después. Si alguien reemplazó o eliminó la clave antes de
que se procese, el pedido se detiene. Revisá la conexión y enviá un mensaje
nuevo. Los pedidos anteriores a la incorporación de las claves en la base
de datos tampoco se reenvían automáticamente.

## Instalación y respaldos

Con el Ruby de `.ruby-version`, ejecutá `bundle install`, `bin/rails db:prepare`
y `bin/dev`. En producción Solid Queue corre con Puma. Las claves de los
proveedores se cargan desde el panel y los cambios se aplican sin reiniciar
Rails ni desplegar de nuevo. Si venís de la versión con una clave global,
cargala una vez desde **Claves de API** y configurá tus bots. El sistema
no importa claves del entorno ni de las credenciales de Rails.

Rails cifra cada clave con [Active Support MessageEncryptor](https://api.rubyonrails.org/classes/ActiveSupport/MessageEncryptor.html)
(AES-256-GCM) antes de guardarla. El servidor web y los procesos de tareas
necesitan el mismo `secret_key_base` estable. Guardá un respaldo de ese
secreto separado de la base. Si usás las credenciales cifradas de Rails,
conservá también su clave maestra. En desarrollo, Rails puede usar
`tmp/local_secret.txt`. Si perdés o cambiás el secreto sin volver a cifrar
las claves, vas a tener que reemplazarlas desde el panel.

Las pruebas usan RubyLLM con respuestas HTTP simuladas. Se pueden ejecutar
sin una clave y sin consumir crédito.

```sh
bin/rails tailwindcss:build
bin/rails test test/models/harness test/jobs/harness test/integration/harness*_test.rb
```
