# Equipo de bots

Entrá en **Equipo de bots** desde el panel del anfitrión o abrí `/harness`.
Usá la misma cuenta que en `/admin`. Cada administrador tiene sus propios
bots y conversaciones. Cuando guardás una propuesta, el borrador pasa al
panel compartido.

## De una búsqueda a una nota

1. Abrí **Agenda local**. Probá con «Buscá conciertos en Encarnación para el
   próximo fin de semana. Priorizá fuentes de los organizadores».
2. Abrí el enlace de cada ficha y comprobá el lugar, la fecha, la hora y
   quién organiza el evento. La ficha solo admite una URL HTTPS devuelta por
   esa búsqueda. Que la URL exista entre los resultados no confirma los datos.
3. Usá **Guardar borrador** si querés agregar el evento a la guía. También
   podés pasar directamente la ficha elegida a **Redacción**. Revisá el mensaje
   sugerido antes de enviarlo. Pedile que incluya la fuente y explique cómo
   llegar sin inventar horarios ni precios.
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
El bot trabaja con una muestra de páginas. No mide posiciones ni tráfico.

## Crear un bot

Elegí **Crear bot**, escribí su nombre y seleccioná un perfil. Las
instrucciones definen cómo trabaja. El perfil fija sus permisos.

| Perfil | Qué puede proponer |
| --- | --- |
| Eventos y fuentes | Hasta cinco eventos futuros con una fuente por ficha. Es el único perfil con búsqueda web. |
| Artículos del blog | Una nota en español con cuerpo, extracto y metadescripción. |
| Visibilidad en buscadores | Recomendaciones para el sitio y metadatos si elegís una nota. |
| Asistente de texto | Respuestas en el chat. |

Por ejemplo, creá **Agenda familiar** con el perfil **Eventos y fuentes**
y la instrucción «Priorizá talleres y actividades para chicos. Indicá si la
entrada es gratuita o falta confirmar el precio».

Cambiar de bot conserva el hilo. Si pasás una ficha a Redacción y después
elegís otro redactor en el equipo, la ficha sigue adjunta. También funciona
entre bots de SEO. Elegí **Nueva conversación** para empezar otro tema.
Eliminar un bot conserva sus mensajes. Desde **Ver todas** podés
borrar una conversación y sus propuestas. Los borradores guardados siguen
en el panel. Conservá la fuente del evento antes de borrar el hilo.

## Conectar Anthropic

1. Con el Ruby indicado en `.ruby-version`, ejecutá `bundle install` y
   `bin/rails db:prepare`.
2. Definí `ANTHROPIC_API_KEY` en el entorno de Rails y del proceso que ejecuta
   las tareas. También se admite `anthropic.api_key` en las credenciales
   cifradas de Rails. Evitá pegar la clave en un mensaje o guardarla en Git.
3. Verificá que la cuenta permita la [búsqueda web de Anthropic](https://platform.claude.com/docs/en/agents-and-tools/tool-use/web-search-tool).
   El modelo predeterminado es `claude-sonnet-5-6`. Si elegís otro mediante
   `HARNESS_MODEL`, comprobá que admita la búsqueda web y las
   [salidas estructuradas](https://platform.claude.com/docs/en/build-with-claude/structured-outputs).
4. Iniciá o reiniciá la aplicación con `bin/dev`. En producción, el flujo de
   GitHub Actions entrega el secreto `ANTHROPIC_API_KEY` a Kamal. El proceso
   de Solid Queue corre con Puma. Al cambiar el secreto, hacé un nuevo despliegue.

Sin clave podés gestionar bots, leer el historial y revisar propuestas
guardadas. Para comprobar la conexión, enviá una consulta breve a Agenda
local y revisá el enlace de un resultado. Las solicitudes y búsquedas pueden
generar cargos en tu cuenta. El límite configurado es de cuatro búsquedas
por pedido de investigación. Las consultas usan Encarnación, Itapúa, como
ubicación fija para orientar los resultados.

## Qué recibe Anthropic

Cada mensaje incluye el pedido, el nombre y las instrucciones del bot, la
selección adjunta y hasta seis intercambios anteriores completados del mismo
hilo. Los textos largos se recortan. Si elegís un borrador, se envía su
contenido en español. SEO recibe también el título y la descripción de la
portada y hasta ocho fichas públicas por sección. No se adjuntan reservas,
calendarios privados ni datos de acceso de los alojamientos.

No incluyas nombres de huéspedes, códigos de reserva ni secretos en los
mensajes o instrucciones. Las conversaciones y propuestas se guardan en la
base de datos de Rails. Los bots no tienen acceso a una terminal, al correo
ni a la publicación automática.

## Si un pedido falla

El pedido sigue en segundo plano si cerrás la página. Volvé al historial
para ver la respuesta. Si falló, revisá el aviso y elegí **Reintentar**. Si
lleva cinco minutos sin avanzar, revisá el proceso de tareas. Reintentar
puede generar otra consulta a Anthropic. Volver a guardar la misma propuesta
no duplica el borrador.

Las pruebas usan RubyLLM con respuestas HTTP simuladas. Se pueden ejecutar
sin una clave y sin consumir crédito.

```sh
bin/rails test test/models/harness test/jobs/harness test/integration/harness_test.rb
```
