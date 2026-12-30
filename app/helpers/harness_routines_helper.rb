module HarnessRoutinesHelper
  BLOCKERS = { key: "Sin clave", price: "Sin precio", budget: "Frenada" }.freeze
  DRAFT_KINDS = { "event" => "Evento", "attraction" => "Lugar", "article" => "Nota", "seo" => "Extracto y metadescripción" }.freeze
  DRAFT_FILTERS = { "event" => "Eventos", "attraction" => "Lugares", "article" => "Notas", "seo" => "SEO" }.freeze

  def routine_schedule(routine)
    days = if routine.days == Harness::Routine::EVERY_DAY
      "todos los días"
    else
      routine.days.map { |day| day_name(day) }.to_sentence(locale: :es)
    end
    "#{days.upcase_first} a las #{format("%02d:00", routine.hour)}"
  end

  def day_name(day)
    t("date.day_names", locale: :es)[day % 7].downcase
  end

  def near_date(time)
    case time.to_date
    when Date.current then "hoy"
    when Date.tomorrow then "mañana"
    when Date.yesterday then "ayer"
    else l(time, format: "%-d de %B")
    end
  end

  def usd(amount)
    number_to_currency(amount, unit: "US$", format: "%u %n", separator: ",", delimiter: ".", precision: 2)
  end

  def failing_routines
    @failing_routines ||= routines.reject(&:paused?).count { |routine| routine.last_turn&.failed? }
  end

  def draft_title(proposal)
    proposal.data["title"] || proposal.turn.reference.dig("data", "title")
  end

  def draft_summary(proposal)
    parts = [ DRAFT_KINDS.fetch(proposal.kind) ]
    parts << l(proposal.starts_at, format: "%-d de %B, %H:%M") if proposal.kind == "event"
    parts << proposal.data["area"] if proposal.kind == "attraction"
    parts << "#{proposal.turn.bot_name}, #{near_date(proposal.created_at)}"
    parts.compact_blank.join(" · ")
  end

  def entry_place(proposal)
    address, area = proposal.data.values_at("address", "area")
    area.blank? || address.to_s.include?(area) ? address : "#{address}, #{area}"
  end

  def editor_path(record)
    record.is_a?(GuideEntry) ? edit_admin_guide_entry_path(record) : edit_admin_post_path(record)
  end
end
