class Harness::Proposal < ApplicationRecord
  class Conflict < StandardError; end

  KINDS = { "research" => "event", "writing" => "article", "seo" => "seo" }.freeze
  NEXT_ROLES = { "event" => "writing", "article" => "seo" }.freeze

  self.filter_attributes += [ :data ]

  belongs_to :turn

  validates :kind, inclusion: { in: ->(proposal) { Array(KINDS[proposal.turn&.role]) } }
  validates :data, presence: true

  def for_bot?(bot)
    NEXT_ROLES[kind] == bot.role
  end

  def record
    return unless record_id

    kind == "event" ? GuideEntry.events.find_by(id: record_id) : Post.find_by(id: record_id)
  end

  def source_article
    return unless kind == "seo" && turn.reference["proposal_id"]

    @source_article ||= turn.conversation.proposals.find_by(kind: "article", id: turn.reference["proposal_id"])
  end

  def save_draft!
    with_lock do
      raise Conflict, "La propuesta no está disponible." unless turn.completed? && valid?
      if record_id
        record || raise(Conflict, "El borrador se eliminó. Pedí una nueva propuesta.")
      else
        draft = case kind
        when "event" then create_event!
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

    def create_event!
      starts_at = Time.zone.rfc3339(field("starts_at"))
      raise Conflict, "El evento ya empezó. Pedí una nueva búsqueda." unless starts_at.future?

      GuideEntry.events.create!(title_es: field("title"), starts_at:, address: field("address"),
        summary_es: field("summary"), description_es: field("description"), published: false)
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
