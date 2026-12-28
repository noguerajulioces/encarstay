# Feed the original Gmail download on stdin. This never imports a reservation.
require "mail"
require "base64"

abort "La prueba está disponible únicamente en desarrollo y test." unless Rails.env.development? || Rails.env.test?
abort "Usá la confirmación original de Gmail como entrada estándar." if STDIN.tty?

begin
  raw = STDIN.binmode.read(2.megabytes + 1)
  raise AirbnbPreview::Invalid if raw.blank? || raw.bytesize > 2.megabytes
  sent_at = Mail.read_from_string(raw).date
  raise AirbnbPreview::Invalid unless sent_at

  trial = AirbnbPreview.prepare!("raw" => Base64.urlsafe_encode64(raw), "internalDate" => (sent_at.to_time.to_i * 1000).to_s)
  puts "Prueba preparada en /admin/airbnb_preview. Disponible hasta las #{trial.expires_at.strftime('%H:%M')} de Paraguay."
rescue StandardError
  abort "No se pudo leer una confirmación vigente. Usá el correo original en español de Airbnb, sin reenviar."
end
