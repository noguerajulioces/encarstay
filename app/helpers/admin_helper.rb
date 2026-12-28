module AdminHelper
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
