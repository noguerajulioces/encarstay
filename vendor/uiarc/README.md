# UIArc para Encar Stays

Este directorio contiene el [registro de UIArc](https://github.com/kuratlielia/uiarc/tree/963a958c16ff3300c671851ad593e439d42a6bad) de Elia Kuratli bajo [licencia MIT](LICENSE). La copia incluye `registry.json`, `package.json` y los archivos originales que declaran los 124 componentes, los 15 bloques y las dos entradas base de esa revisión.

El panel y el chat adaptan las piezas a ERB, CSS y Stimulus. Los archivos TypeScript sirven de referencia, de base para las demostraciones y para reutilizar los originales en un proyecto React. Las fuentes TypeScript quedan fuera de los recursos de Rails, del escaneo de Tailwind y de la imagen de producción.

## Probar las piezas en el panel

Entrá en **Administración → Galería UIArc** (`/admin/uiarc`). Buscá por el nombre de UIArc o por una función en español. **En la app** muestra las adaptaciones de la tabla de abajo. **Sin usar** muestra las demás piezas del catálogo. Abrí una tarjeta para probar el ejemplo, cambiar su tema, simular un ancho de 390 px en escritorio o reiniciar la prueba. Las flechas del diálogo recorren los resultados del filtro.

El marcador de cada tarjeta agrega la pieza a **Guardados**. La selección se conserva por cuenta en el navegador actual. **Copiar lista** copia los nombres y los identificadores de los resultados guardados visibles. Las acciones dentro de la demostración usan datos ficticios y se descartan al reiniciar, cerrar o pasar a otro ejemplo.

La galería incluye los 124 componentes y los 15 bloques. Las dos entradas base del registro son dependencias compartidas. El [directorio de ejemplos](../uiarc-gallery/README.md) explica cómo volver a compilar la galería y actualizar las miniaturas.

## Consultar el catálogo

Ejecutá desde la raíz del proyecto con la versión de Ruby que usa la app.

```shell
bin/uiarc
bin/uiarc chat-thread
bin/uiarc --check
bin/uiarc export chat-thread tmp/chat-thread
```

El primer comando lista las piezas. El segundo indica dónde ver el [ejemplo original](https://uiarc.dev/components/chat-thread) y qué archivos y paquetes necesita. La comprobación recorre las dependencias locales y los imports estáticos de esta versión, sin conexión a internet. La exportación crea una carpeta nueva con las fuentes, sus dependencias locales y la licencia. Si la carpeta ya existe, el comando se detiene.

Para usar la versión original en React, configurá el alias `@/` en la carpeta exportada, instalá los paquetes indicados y cargá `@/registry/foundation.css` una vez. Los comandos no instalan paquetes ni ejecutan los ejemplos.

## Adaptaciones de Encar Stays

[arc.css](../../app/assets/stylesheets/arc.css) define los colores, la tipografía, las superficies y los tiempos de transición dentro de `.workspace`. La clase `.work-dark` activa el modo oscuro y las preferencias del sistema reducen el movimiento. Los nombres `--arc-text-*` permiten mantener los tamaños de Tailwind. Los rellenos azules del modo oscuro se ajustaron para mejorar el contraste del texto blanco.

Las 51 piezas de esta tabla se adaptaron a las pantallas actuales. Los controles conservan la semántica de Rails y del navegador. Por ejemplo, las tablas usan el diseño visual de `sortable-data-table` y mantienen las opciones de orden que tenía cada listado. La vista de inicio de sesión conserva el formulario de email y contraseña.

| Pantalla | Piezas de UIArc |
|---|---|
| [Sesión y navegación](../../app/assets/stylesheets/workspace.css) | `login-centered`, `user-menu`, `avatar`, `switch`, `drawer`, `dropdown-menu`, `kbd`, `scroll-area`, `toast` |
| [Formularios](../../app/assets/stylesheets/workspace.css) | `button`, `input`, `form-field`, `checkbox`, `radio-group`, `select`, `textarea`, `rich-text-editor`, `alert` |
| [Panel](../../app/assets/stylesheets/host.css) | `page-header`, `stats-band`, `metric-card`, `empty-states`, `empty-state`, `card`, `badge`, `status-dot`, `tabs`, `chip-group`, `progress`, `usage-meter`, `calendar`, `activity-heatmap`, `sortable-data-table` |
| [Chat](../../app/assets/stylesheets/harness.css) | `chat-thread`, `command-palette`, `search-field`, `dialog`, `accordion`, `copy-button` |
| [Calendario · Mantenimiento y uso propio](../../app/views/admin/calendar/_maintenance.html.erb) | `date-range-picker`, `confirm-morph` |
| [Chat · Elegir evento o artículo](../../app/views/harness/conversations/_material_picker.html.erb) | `combobox` |
| [SEO y GEO · Comparar versiones](../../app/views/harness/turns/_proposal.html.erb) | `segmented-control` |
| [Agenda local · Eventos por día](../../app/views/harness/turns/_agenda.html.erb) | `timeline` |
| [Reservas · Filtros activos](../../app/views/admin/reservations/index.html.erb) | `filter-toolbar` |
| [Editar propiedad · Agregar fotos](../../app/views/admin/properties/_photo_dropzone.html.erb) | `file-dropzone` |
| [Ingresos · Informe mensual de Airbnb](../../app/views/admin/income/_income_chart.html.erb) | `bar-chart` |
| [Crear y editar bots · Perfil y permisos](../../app/views/harness/bots/_form.html.erb) | `radio-cards` |
| [Claves de API · Estado de los bots](../../app/views/harness/credentials/index.html.erb) | `onboarding-checklist` |
| [Configurar modelo · Proveedores](../../app/views/harness/_provider_comparison.html.erb) | `comparison-table` |
| [Resumen · Avisos de sincronización](../../app/views/admin/dashboard/_notifications.html.erb) | `notification-center` |

[workspace_controller.js](../../app/javascript/controllers/workspace_controller.js) conserva las preferencias y controla la barra lateral. [harness_controller.js](../../app/javascript/controllers/harness_controller.js) gestiona la búsqueda por teclado, el copiado y el chat.

Las fuentes variables [Inter](../licenses/inter-OFL.txt) y [Geist](../licenses/geist-OFL.txt) proceden de los paquetes latinos de Fontsource 6.0.1, bajo SIL Open Font License 1.1.

## Actualizar la referencia

Para actualizar la copia, revisá la licencia, la lista de archivos y los cambios en los estilos antes de reemplazarla. Conservá las personalizaciones de Encar Stays en `app/`.

Al cambiar de versión, actualizá la revisión de GitHub en este archivo y los conteos esperados en `bin/uiarc`. Ejecutá `bin/uiarc --check` y `bin/rails test test/tools/uiarc_test.rb`. Comprobá los formularios y ambos temas antes de trasladar cambios visuales a Rails.
