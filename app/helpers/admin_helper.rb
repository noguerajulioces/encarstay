module AdminHelper
  def gmail_status_label(status)
    case status
    when :disconnected then "Conectar"
    when :syncing then "Sincronizando"
    when :fresh then "Al día"
    else "Revisar"
    end
  end

  def sync_notification_details(item)
    case item.kind
    when :calendar
      [ item.property.name, item.issue == :failed ? "Falló la lectura del calendario" : "Calendario sin actualizar",
        "Revisar calendario", admin_property_path(item.property, anchor: "calendarios") ]
    when :gmail
      [ "Gmail", item.issue == :failed ? "Falló la lectura de correos" : "Sincronización atrasada",
        "Revisar Gmail", admin_integrations_path ]
    when :income
      [ "Ingresos de Airbnb", "Falló la importación de ingresos", "Revisar ingresos", admin_income_path ]
    end
  end

  def agenda_day(day)
    return "Hoy" if day.today?
    return "Mañana" if day.tomorrow?

    l(day, format: :long)
  end

  def admin_airbnb_link(property, label = "Airbnb", **options)
    destination = property.airbnb_url
    return unless destination

    link_to destination, target: "_blank", rel: "noopener noreferrer", **options do
      safe_join([ label, icon(:external_link, klass: "size-3.5") ], " ")
    end
  end
end
