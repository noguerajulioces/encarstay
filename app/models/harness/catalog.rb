# What a scheduled bot should not propose again, because nobody is there to tell it.
class Harness::Catalog
  LIMIT = 50

  def initialize(turn)
    @turn = turn
  end

  def to_a
    case @turn.role
    when "research" then events + attractions
    when "writing" then articles
    else []
    end
  end

  private
    def events
      loaded = GuideEntry.events.upcoming.limit(LIMIT).map { |entry| { titulo: entry.title_es, fecha: entry.starts_at.iso8601 } }
      loaded | proposed("event").map { |data| { titulo: data["title"], fecha: data["starts_at"] } }
    end

    def attractions
      loaded = GuideEntry.attractions.order(id: :desc).limit(LIMIT).map { |entry| { titulo: entry.title_es, lugar: entry.area } }
      loaded | proposed("attraction").map { |data| { titulo: data["title"], lugar: data["area"] } }
    end

    def articles
      loaded = Post.order(id: :desc).limit(LIMIT).pluck(:title_es)
      loaded | proposed("article").pluck("title")
    end

    def proposed(kind)
      Harness::Proposal.scheduled_for(@turn.user).where(kind:, record_id: nil).order(id: :desc).limit(LIMIT).pluck(:data)
    end
end
