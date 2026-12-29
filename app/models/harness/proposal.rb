class Harness::Proposal < ApplicationRecord
  class Conflict < StandardError; end

  KINDS = { "research" => %w[ event attraction ], "writing" => "article", "seo" => "seo" }.freeze
  NEXT_ROLES = { "event" => "writing", "attraction" => "writing", "article" => "seo" }.freeze

  self.filter_attributes += [ :data ]

  belongs_to :turn

  scope :pending, -> { where(record_id: nil, dismissed_at: nil) }
  scope :scheduled_for, ->(user) { where(turn: Harness::Turn.scheduled.where(user:)) }
  scope :on_day, ->(date) { where("json_extract(data, '$.starts_at') LIKE ?", "#{date.iso8601}%") }

  validates :kind, inclusion: { in: ->(proposal) { Array(KINDS[proposal.turn&.role]) } }
  validates :data, presence: true

  class << self
    def kinds
      KINDS.values.flatten
    end

    def sources_for(post)
      where(kind: "article", record_id: post.id).last&.sources.to_a
    end

    def unseen(items, user:)
      items.uniq { |item| identity(**item) }.reject { |item| seen?(**item, user:) }
    end

    private
      def seen?(kind:, data:, user:)
        name, day = identity(kind:, data:)
        case kind
        when "event"
          titles = GuideEntry.events.where(starts_at: day.all_day).pluck(:title_es)
          titles += scheduled_for(user).where(kind:).on_day(day).pluck(:data).pluck("title")
        when "attraction"
          titles = GuideEntry.attractions.pluck(:title_es) + scheduled_for(user).where(kind:).pluck(:data).pluck("title")
        end
        titles.to_a.any? { |title| title.parameterize == name }
      end

      def identity(kind:, data:)
        case kind
        when "event" then [ data["title"].parameterize, Time.zone.rfc3339(data["starts_at"]).to_date ]
        when "attraction" then [ data["title"].parameterize ]
        else [ kind, data ]
        end
      end
  end

  def for_bot?(bot)
    NEXT_ROLES[kind] == bot.role
  end

  def guide_entry?
    kind.in?(%w[ event attraction ])
  end

  def record
    (guide_entry? ? GuideEntry : Post).find_by(id: record_id) if record_id
  end

  def sources
    data["sources"].to_a
  end

  def source_article
    return unless kind == "seo" && turn.reference["proposal_id"]

    @source_article ||= turn.conversation.proposals.find_by(kind: "article", id: turn.reference["proposal_id"])
  end

  def starts_at
    Time.zone.rfc3339(data["starts_at"]) if kind == "event"
  end

  def expired?
    kind == "event" && starts_at.past?
  end

  # The published or waiting content this one may repeat.
  def duplicate
    case kind
    when "event" then duplicate_entry || duplicate_proposal
    when "attraction" then similar_attraction
    when "article" then Post.find_by(slug: data["title"].parameterize)
    end
  end

  def publish!
    transaction do
      raise Conflict, "Ya descartaste este borrador." if reload.dismissed_at?

      save_draft!.tap { |draft| draft.update!(published: true) unless kind == "seo" }
    end
  end

  def dismiss!
    update!(dismissed_at: Time.current) unless record_id?
  end

  def restore!
    update!(dismissed_at: nil)
  end

  def save_draft!(allow_past: false)
    with_lock do
      raise Conflict, "La propuesta no está disponible." unless turn.completed? && valid?
      if record_id
        record || raise(Conflict, "El borrador se eliminó. Pedí una nueva propuesta.")
      else
        draft = case kind
        when "event" then create_event!(allow_past:)
        when "attraction" then create_attraction!
        when "article" then create_article!
        when "seo" then update_metadata!
        end
        update!(record_id: draft.id)
        draft
      end
    end
  rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid => error
    if error.is_a?(ActiveRecord::RecordNotUnique) || error.record.errors.of_kind?(:slug, :taken)
      raise Conflict, "Ya existe contenido con ese título. Pedí otro título para el borrador."
    end
    raise Conflict, "No se pudo guardar el borrador. Revisá la propuesta."
  rescue ArgumentError
    raise Conflict, "Revisá la fecha del evento y pedí una nueva propuesta."
  end

  private
    def field(key)
      value = data[key]
      raise Conflict, "La propuesta está incompleta. Pedí una nueva versión." unless value.is_a?(String) && value.present?
      value
    end

    def duplicate_entry
      entries = GuideEntry.events.where(starts_at: starts_at.all_day)
      entries.find { |entry| entry.source_url == data["source_url"] || entry.title_es.parameterize == data["title"].parameterize }
    end

    def duplicate_proposal
      earlier = self.class.scheduled_for(turn.user).pending.where(kind:, id: ...id).on_day(starts_at.to_date)
      earlier.find { |proposal| proposal.data["source_url"] == data["source_url"] }
    end

    # «Playa San José» and «Playa San José de Encarnación» are probably the same place.
    def similar_attraction
      earlier = self.class.scheduled_for(turn.user).pending.where(kind:, id: ...id)
      GuideEntry.attractions.find { |entry| same_place?(entry.title_es) } || earlier.find { |proposal| same_place?(proposal.data["title"]) }
    end

    def same_place?(title)
      ours, theirs = [ data["title"], title ].map { |name| name.parameterize.split("-") }
      (ours - theirs).empty? || (theirs - ours).empty?
    end

    def create_event!(allow_past:)
      starts_at = Time.zone.rfc3339(field("starts_at"))
      raise Conflict, "El evento ya empezó. Pedí una nueva búsqueda." unless allow_past || starts_at.future?

      slug = field("title").parameterize
      slug = "#{slug}-#{starts_at.year}" if GuideEntry.exists?(slug:)
      GuideEntry.events.create!(slug:, starts_at:, **entry_fields)
    end

    def create_attraction!
      GuideEntry.attractions.create!(entry_fields)
    end

    def entry_fields
      { title_es: field("title"), area: data["area"], address: field("address"), summary_es: field("summary"),
        description_es: field("description"), source_url: data["source_url"], published: false }
    end

    def create_article!
      body = ActionController::Base.helpers.simple_format(ERB::Util.html_escape(field("body")))
      Post.create!(title_es: field("title"), body_es: body, excerpt_es: field("excerpt"),
        meta_description_es: field("meta_description"), published: false)
    end

    def update_metadata!
      post = if source_article
        if source_article.lock!.record_id?
          raise Conflict, "Este artículo ya se guardó. Pedí una nueva revisión del borrador."
        end
        source_article.save_draft!
      else
        selected_draft!
      end
      post.update!(excerpt_es: field("excerpt"), meta_description_es: field("meta_description"))
      post
    end

    def selected_draft!
      reference = turn.reference
      post = Post.lock.find_by(id: reference["post_id"], published: false)
      unless post && reference["published"] == false && post.updated_at.utc.iso8601(6) == reference["post_version"]
        raise Conflict, "El borrador cambió o ya no está disponible. Pedí una nueva revisión."
      end
      post
    end
end
