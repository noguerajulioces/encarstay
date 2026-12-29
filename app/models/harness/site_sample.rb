class Harness::SiteSample
  include Rails.application.routes.url_helpers

  def to_h
    {
      portada: { ruta: root_path, titulo: I18n.t("site.default_title"), meta: I18n.t("site.default_description") },
      secciones: [ posts_path, events_path, attractions_path, properties_path ],
      idiomas: I18n.available_locales,
      articulos: articles,
      eventos: GuideEntry.events.published.upcoming.limit(8).map { |entry| guide_entry(entry) },
      atractivos: GuideEntry.attractions.published.ordered.limit(8).map { |entry| guide_entry(entry) },
      alojamientos: properties
    }
  end

  private
    def articles
      Post.published.recent.limit(8).map do |post|
        { ruta: post_path(slug: post.slug), titulo: post.title_es.truncate(180), extracto: post.excerpt_es.to_s.truncate(300),
          meta: post.meta_description_es.to_s.truncate(200), idiomas_del_titulo: title_locales(post) }
      end
    end

    def guide_entry(entry)
      { ruta: entry.event? ? event_path(slug: entry.slug) : attraction_path(slug: entry.slug), titulo: entry.title_es.truncate(180),
        fecha: entry.starts_at, resumen: entry.summary_es.to_s.truncate(300), idiomas_del_titulo: title_locales(entry) }.compact
    end

    def properties
      Property.alphabetically.for_guests.first(8).map do |property|
        { ruta: property_path(slug: property.slug), nombre: property.name.truncate(180),
          descripcion: property.description.to_s.truncate(150), capacidad: property.capacity }
      end
    end

    def title_locales(record)
      I18n.available_locales.select { |locale| record["title_#{locale}"].present? }
    end
end
