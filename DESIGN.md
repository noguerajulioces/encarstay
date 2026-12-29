# DESIGN.md · Encar Stays, panel y equipo de bots

> Si este archivo y el código se contradicen, vale el código hasta que Julio decida. Anotá la diferencia en Preguntas abiertas.

## Product

Panel privado donde los anfitriones de Encar Stays administran alojamientos, contenido y bots en Encarnación, Paraguay. Se usa en computadora y en teléfono (el código contempla 390 px). En `/harness`, la tarea principal es revisar lo que proponen los bots y decidir qué se publica.

El sitio público para viajeros tiene su propio estilo y queda fuera de este archivo.

## Audience and voice

Administradores del alojamiento, sin conocimientos técnicos (supuesto). Español rioplatense con voseo, frases cortas y verbos concretos: «Guardar borrador», «Reintentar». Hora de Paraguay en formato de 24 horas. Fechas como «12 de febrero de 2027».

## Mood

Palabras: tranquilo, claro, directo (supuesto, a partir de la interfaz actual). Nunca: sin definir, ver Preguntas abiertas.

## Brand

- Design system source: `app/assets/stylesheets/arc.css`, con piezas en `workspace.css` y `harness.css`.
- 51 piezas adaptadas de UIArc. El inventario está en `vendor/uiarc/README.md`.
- Tipografías: Geist en títulos e Inter en el texto. Un solo color de acento, azul (`--link-accent`).
- Los colores de estado son verde, ámbar y rojo (`v2-badge`). El logo es `encar-stays-lockup-green.png`.

## References

- UIArc. Tomar: superficies planas, bordes finos, un acento, listas sobrias. Evitar: animaciones decorativas (supuesto).
- Pantallas «Claves de API» e «Historial» de `/harness`. Tomar: el título con su acción, las filas `settings-row` y el vacío `studio-empty`.

## Constraints

- Temas claro y oscuro, con la clase `work-dark`.
- Controles de 44 px en pantallas táctiles, foco visible con teclado y movimiento reducido según el sistema.
- Íconos de `work_icon`.
- Los bots nunca publican. Cada borrador lo publica una persona.

## Decisions log

- 2026-12-29: las tareas programadas guardan borradores y no publican. Una fecha equivocada perjudica al viajero.
- 2026-12-29: las tareas eligen días con casillas en lugar de un solo día, porque las pantallas aprobadas incluyen «Martes y viernes».
- 2026-12-29: la bandeja es privada de cada cuenta, igual que los chats. Lo publicado por otra persona aparece como posible duplicado.
- 2026-12-29: cada dato de una nota se muestra con su enlace, y el que no salió de la búsqueda queda marcado en ámbar. Ocultarlo dejaría una afirmación sin respaldo en el texto.
- 2026-12-29: los atractivos se llaman «Lugar» en la bandeja, igual que en el editor de la guía.

## Open questions

- ¿Qué no debería parecer nunca el panel?
- ¿Hay otros productos que Julio quiera como referencia, además de UIArc?
- ¿Los supuestos de audiencia, mood y referencias son correctos?
