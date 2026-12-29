# Ingresos de Airbnb

En /admin/income, Configurar reparto asigna propietario y beneficiario de la limpieza para cada anuncio vinculado. Cambiar los destinatarios recalcula la distribución interna de todo el historial. La tarifa se toma de cada confirmación, también para estancias cortas.

La primera ejecución de SyncAirbnbIncomeJob busca avisos de reserva, cambios, cancelaciones y cobros sin límite inferior de fecha en el Gmail autorizado. Excluye spam y papelera. Después continúa cada cinco minutos con diez minutos de solapamiento. El cursor financiero es independiente de las pantallas. Cada lote procesa hasta 30 mensajes y guarda el cursor y los eventos en una transacción. Se conserva el ID de Gmail para idempotencia y revisión, sin cuerpos, nombres, conversaciones ni cuentas bancarias. Desconectar Gmail borra los eventos locales. Volver a conectar inicia otra lectura.

Los importes se guardan en centavos de USD. El neto previsto suma la parte del anfitrión y la del coanfitrión. La limpieza se asigna una sola vez por reserva. Los informes de reservas usan fecha de entrada y los cobros usan fecha de envío o, si falta, la fecha del aviso. Un cobro agrupado se distribuye por código, con importes negativos para deducciones. Conciliar requiere coincidencia de anuncio, fechas, neto y monto enviado. La ausencia de aviso no prueba un impago. El reparto interno no acredita depósitos bancarios.

Revisar incluye formatos no reconocidos, avisos incompletos y reservas excluidas. Los cambios sin nueva confirmación y las cancelaciones no generan importes previstos. Los ajustes se muestran en cobros. No se deduce una tarifa de limpieza a partir del precio actual ni se convierten otras monedas a USD.

## Informes oficiales

Los informes originales son instantáneas independientes y sobreviven a la desconexión de Gmail. La vista Informe Airbnb compara los avisos de cobro por fecha de envío con la liquidación mensual. Una diferencia no prueba un impago. El escenario conjunto es ilustrativo y no modifica el reparto. Los nombres históricos del PDF no se asignan automáticamente a anuncios actuales.

Para cargar una extracción verificada se usa `bin/rails runner 'AirbnbStatement.import!(STDIN)'` con JSON privado por entrada estándar. Los campos y los centavos enteros aparecen en test/integration/airbnb_statement_test.rb. Omitir identificadores del anfitrión, datos bancarios y nombres de titulares. Cada combinación de inicio, fin y emisión es única. Se validan los meses consecutivos y las sumas de anuncios, tipos de ingreso y métodos en USD antes de guardar.
