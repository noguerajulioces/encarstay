# Ejemplos de la galería del admin

Rails lee las fichas de [registry.json](../uiarc/registry.json) y sus textos de [descriptions.json](descriptions.json). [UiarcGallery](../../app/models/uiarc_gallery.rb) conserva la posición de cada pieza en las miniaturas y las áreas de Encar Stays que adaptaron su diseño. El orden de presentación puede variar sin alterar esas posiciones.

## Ejecución

El servidor de Rails necesita el registro, los textos y los cuatro archivos de `dist/`. El repositorio ya los incluye. La aplicación funciona sin instalar Node ni paquetes de npm en producción.

Las miniaturas, las licencias y el documento de las demos se sirven desde [Admin::UiarcController](../../app/controllers/admin/uiarc_controller.rb) con la sesión del panel. La vista carga su propio CSS y su módulo de Stimulus. Al abrir el primer ejemplo, el módulo solicita una plantilla de texto comprimida y la reutiliza durante esa visita.

Cada ejemplo recibe su identificador, categoría y tema en un marco nuevo con `sandbox="allow-scripts"`. La política del documento autoriza el script compilado por su huella SHA-256, bloquea conexiones y envíos de formularios y permite los recursos locales necesarios. El marco intercambia únicamente avisos de carga, cierre y tema con el panel. El enlace **Código** abre la revisión de UIArc en GitHub.

## Actualizar ejemplos

Desde la raíz del proyecto, con Node y npm disponibles, ejecutá los siguientes comandos cuando cambien los ejemplos, sus fuentes o las dependencias.

```sh
bin/uiarc --check
npm ci --prefix vendor/uiarc-gallery --ignore-scripts
npm run build --prefix vendor/uiarc-gallery
bin/rails test test/tools/uiarc_test.rb test/integration/admin_uiarc_test.rb
```

La compilación comprueba los tipos, las descripciones y las fuentes incluidas en el paquete. Genera `dist/preview.html.gz` y `dist/licenses.txt`. Revisá y versioná ambos junto con los cambios. Si cambiás la versión de UIArc, actualizá la revisión y las adaptaciones en el modelo y en la [referencia local](../uiarc/README.md).

## Regenerar miniaturas

Repetí este paso cuando cambien la apariencia o el orden del registro. [thumbnails.html](thumbnails.html) arma siete páginas de ejemplos por tema a partir de la plantilla compilada. Para servir solamente los archivos que necesita, ejecutá desde la raíz del proyecto en un equipo de desarrollo.

```sh
mkdir -p tmp/uiarc-shots/uiarc tmp/uiarc-shots/uiarc-gallery/dist
cp vendor/uiarc/registry.json tmp/uiarc-shots/uiarc/
cp vendor/uiarc-gallery/thumbnails.html tmp/uiarc-shots/uiarc-gallery/
cp vendor/uiarc-gallery/dist/preview.html.gz tmp/uiarc-shots/uiarc-gallery/dist/
python3 -m http.server 4935 --bind 127.0.0.1 --directory tmp/uiarc-shots
```

Abrí [la primera página](http://127.0.0.1:4935/uiarc-gallery/thumbnails.html?sheet=0&theme=light). Usá los índices de 0 a 6 con `theme=light` y `theme=dark`. Esperá a que el título empiece por «Lista». Capturá el área de 1536 × 1080 píxeles a escala 1 y guardá cada página como `tmp/uiarc-shots/light-0.png`, `light-1.png` y así sucesivamente. Repetí con el prefijo `dark`. Detené el servidor con Ctrl+C.

Con ImageMagick, uní las páginas de cada tema desde la raíz del proyecto.

```sh
for theme in light dark; do
  magick tmp/uiarc-shots/"$theme"-[0-6].png -append -strip -quality 91 "vendor/uiarc-gallery/dist/$theme.webp"
done
magick identify vendor/uiarc-gallery/dist/*.webp
```

Cada hoja debe medir 1536 × 7560 píxeles, con cuatro columnas y 35 filas. La última celda queda vacía. Si cambia la cantidad de piezas, ajustá la cuadrícula de [uiarc.css](../../app/assets/stylesheets/uiarc.css) y comprobá ambas versiones con sesión iniciada. Revisá la posición de la primera y última tarjeta, las búsquedas, los guardados y la apertura de un bloque en celular y escritorio.
