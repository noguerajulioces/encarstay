# frozen_string_literal: true

class UiarcGallery
  Piece = Data.define(:slug, :title, :kind, :group, :purpose, :area, :source, :position)
  REVISION = "963a958c16ff3300c671851ad593e439d42a6bad"
  FEATURED = %w[ card bar-chart chat-thread calendar command-palette donut-chart stats-band image-compare metric-card ].freeze
  GROUPS = {
    "actions" => "Acciones", "feedback" => "Avisos", "blocks" => "Bloques", "data" => "Datos",
    "special" => "Especiales", "inputs" => "Formularios", "disclosure" => "Navegación", "text" => "Texto"
  }.freeze
  KINDS = { "registry:ui" => "ui", "registry:block" => "block" }.freeze
  AREAS = {
    **%w[ login-centered user-menu avatar switch drawer dropdown-menu kbd scroll-area toast ].index_with("Sesión y navegación"),
    **%w[ button input form-field checkbox radio-group select textarea rich-text-editor alert ].index_with("Formularios"),
    **%w[
      page-header stats-band metric-card empty-states empty-state card badge status-dot tabs chip-group
      progress usage-meter calendar activity-heatmap sortable-data-table
    ].index_with("Panel"),
    **%w[ chat-thread command-palette search-field dialog accordion copy-button ].index_with("Chat"),
    **%w[ date-range-picker confirm-morph ].index_with("Calendario"),
    "combobox" => "Chat · Redacción, SEO y GEO",
    "segmented-control" => "SEO y GEO",
    "timeline" => "Agenda local",
    "filter-toolbar" => "Reservas",
    "file-dropzone" => "Editar propiedad",
    "bar-chart" => "Ingresos",
    "radio-cards" => "Crear y editar bots",
    "onboarding-checklist" => "Claves de API",
    "comparison-table" => "Configurar modelo",
    "notification-center" => "Resumen"
  }.freeze

  def self.pieces
    @pieces ||= load_pieces.sort_by { |piece| [ FEATURED.index(piece.slug) || FEATURED.size, piece.title ] }.freeze
  end

  def self.load_pieces
    registry = JSON.parse(Rails.root.join("vendor/uiarc/registry.json").read, freeze: true)
    descriptions = JSON.parse(Rails.root.join("vendor/uiarc-gallery/descriptions.json").read, freeze: true)
    items = registry.fetch("items").reject { it.fetch("type") == "registry:item" }

    items.map.with_index do |item, position|
      slug = item.fetch("name")
      source = item.fetch("files").find { it.fetch("path").end_with?(".tsx") }
      Piece.new(slug:, title: item.fetch("title"), kind: KINDS.fetch(item.fetch("type")),
        group: item.fetch("categories").fetch(0), purpose: descriptions.fetch(slug),
        area: AREAS[slug], source: source.fetch("path"), position:)
    end
  end
  private_class_method :load_pieces
end
