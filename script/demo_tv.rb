abort "Solo se puede usar en desarrollo con las propiedades de ejemplo." unless Rails.env.development? && User.exists?(email: "admin@reservas.test")

homes = [
  "quinta-privada-con-entorno-natural",
  "cabana-amplia-con-piscina",
  "depto-con-balcon-y-vista-al-rio",
  "loft-con-piscina-privada",
  "estudio-costanera-demo"
]

sections = [
  {
    title_es: "Normas de la casa", title_pt: "Regras da casa", title_en: "House rules",
    body_es: "Te pedimos que respetes el descanso de los vecinos entre las 22:00 y las 08:00. El alojamiento es un espacio libre de humo.",
    body_pt: "Respeite o descanso dos vizinhos entre 22h e 8h. Não é permitido fumar na acomodação.",
    body_en: "Please keep noise down between 10 pm and 8 am. The property is smoke-free."
  },
  {
    title_es: "Cómo usar el aire acondicionado", title_pt: "Ar-condicionado", title_en: "Using the air conditioning",
    body_es: "Cerrá las ventanas antes de encenderlo. Al salir, apagalo con el control remoto.",
    body_pt: "Feche as janelas antes de ligar o aparelho. Ao sair, desligue-o com o controle remoto.",
    body_en: "Close the windows before turning it on. Use the remote to turn it off when you leave."
  },
  {
    title_es: "Antes de salir", title_pt: "Antes de sair", title_en: "Before you leave",
    body_es: "Revisá tus pertenencias, apagá las luces y dejá las llaves en el lugar acordado.",
    body_pt: "Confira seus pertences, apague as luzes e deixe as chaves no local combinado.",
    body_en: "Check your belongings, switch off the lights and leave the keys where arranged."
  }
]

Property.transaction do
  Property.find_or_create_by!(slug: "estudio-costanera-demo") do |home|
    home.assign_attributes(name: "Estudio junto a la Costanera", property_type: "departamento",
      capacity: 2, bedrooms: 1, beds: 1, bathrooms: 1, min_nights: 1,
      base_price_cents: 25_000_000, currency: "PYG", active: true, address_area: "Encarnación")
  end

  homes.each do |slug|
    home = Property.find_by!(slug:)
    home.update!(wifi_name: "Encar Stays") if home.wifi_name.blank?
    sections.each_with_index do |section, position|
      entry = home.stay_sections.find_or_initialize_by(title_es: section[:title_es])
      entry.position = position if entry.new_record?
      section.each { |field, text| entry[field] = text if entry[field].blank? }
      entry.save! if entry.changed?
    end
    GuideEntry.published.attractions.where(title_es: [ "Costanera de Encarnación", "Playa San José" ]).each do |entry|
      home.property_recommendations.find_or_create_by!(guide_entry: entry)
    end
    puts "#{home.name} · #{home.stay_sections.count} secciones"
  end
end
