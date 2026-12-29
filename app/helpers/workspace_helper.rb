module WorkspaceHelper
  def dark_workspace?
    cookies[:work_theme] == "dark"
  end

  def workspace_logo_link(path)
    logo = image_tag "encar-stays-lockup-green.png", alt: "Encar Stays", width: 770, height: 300
    link_to logo, path, class: "work-mark"
  end

  STATUS_TONES = {
    confirmed: "green", paid: "green", arrival: "green", sent: "green", published: "green",
    pending: "amber", modified: "amber", unknown: "amber", departure: "amber", sending: "amber",
    expected: "blue", partial: "blue", cancelled: "red"
  }.freeze

  def work_status(status, label)
    tag.span(label, class: "v2-badge", data: { tone: STATUS_TONES[status.to_sym] })
  end

  def campaign_status_badge(campaign)
    labels = { "draft" => "Borrador", "sending" => "Enviando…", "sent" => "Enviada" }
    work_status(campaign.status, labels.fetch(campaign.status))
  end

  def publication_badge(record)
    record.published? ? work_status(:published, "Publicado") : work_status(:draft, "Borrador")
  end

  GLYPHS = {
    bell: "M5.5 10a6.5 6.5 0 1 1 13 0c0 3.5 1 4.5 2 6a1 1 0 0 1-.9 1.5H4.4a1 1 0 0 1-.9-1.5c1-1.5 2-2.5 2-6ZM10 20a2.5 2.5 0 0 0 4 0",
    components: "M9 6 6 3 3 6l3 3 3-3Zm5-3h6v6h-6zM3 14h6v6H3zm18 3a4 4 0 1 1-8 0 4 4 0 0 1 8 0Z",
    bookmark: "M6 21V5a2 2 0 0 1 2-2h8a2 2 0 0 1 2 2v16l-6-4-6 4Z",
    mobile: "M8 2h8a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2Zm3 16.5h2",
    restart: "M3 4v6h6M3.5 10A8.6 8.6 0 1 1 5 17",
    sidebar: "M6 4h12a3 3 0 0 1 3 3v10a3 3 0 0 1-3 3H6a3 3 0 0 1-3-3V7a3 3 0 0 1 3-3ZM9 4v16",
    compose: "M12 4H8a4 4 0 0 0-4 4v8a4 4 0 0 0 4 4h8a4 4 0 0 0 4-4v-4M16.5 4.5l3 3m-1.8-4.2a2.1 2.1 0 0 1 3 3l-8.5 8.5-4 1 1-4Z",
    add: "M12 5v14M5 12h14",
    send: "M12 20V4m-7 7 7-7 7 7",
    chat: "M21 11.5a8.8 8.8 0 0 1-9 8.5 9.7 9.7 0 0 1-4.1-.9L3 21l1.5-4.8A8.2 8.2 0 0 1 3 11.5a9 8.5 0 0 1 18 0Z",
    article: "M6 3h8l5 5v11a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2ZM13 3v6h6M8 13h7m-7 4h5",
    tag: "M3 5v6l9 9a2 2 0 0 0 3 0l5-5a2 2 0 0 0 0-3l-9-9H5a2 2 0 0 0-2 2ZM8 8h.01",
    campaign: "M11 7 20 3v16l-9-4H6a3 3 0 0 1-3-3v-2a3 3 0 0 1 3-3Zm0 0v8m-5 0 2 6h3l-2-6",
    history: "M3 5v5h5M3 10a9 9 0 1 1 .7 6M12 7v5l3 2",
    settings: "M4 7h4m5 0h7M4 17h7m5 0h4M8 7a2.5 2.5 0 1 0 5 0 2.5 2.5 0 1 0-5 0m3 10a2.5 2.5 0 1 0 5 0 2.5 2.5 0 1 0-5 0",
    moon: "M21 13a9 9 0 1 1-10-10 7.5 7.5 0 0 0 10 10Z",
    logout: "M10 4H6a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h4m6-13 5 5-5 5m5-5H9",
    copy: "M8 6V5a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2h-1M5 8h9a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-9a2 2 0 0 1 2-2Z",
    more: "M5 12h.1m6.9 0h.1m6.9 0h.1",
    trash: "M3 6h18m-12 0V3h6v3M5 6l1 13a2 2 0 0 0 2 2h8a2 2 0 0 0 2-2l1-13m-9 4v7m4-7v7",
    trend: "M3 17l6-6 4 4 8-9m-7 0h7v7"
  }.freeze

  def work_icon(name)
    return icon(name, klass: "work-icon") unless GLYPHS.key?(name)

    tag.svg(viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", class: "work-icon",
      "stroke-width": name == :more ? 3.2 : 1.7, "stroke-linecap": "round", "stroke-linejoin": "round",
      "aria-hidden": true) { tag.path(d: GLYPHS.fetch(name)) }
  end
end
