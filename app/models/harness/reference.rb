module Harness::Reference
  def self.from_proposal(proposal)
    if proposal.kind == "article" && proposal.record_id?
      return from_post(Post.find(proposal.record_id))
    end

    { "kind" => proposal.kind, "data" => proposal.data, "proposal_id" => proposal.id }
  end

  def self.from_post(post)
    {
      "kind" => "article", "post_id" => post.id, "post_version" => post.updated_at.utc.iso8601(6),
      "published" => post.published?,
      "data" => {
        "title" => post.title_es, "excerpt" => post.excerpt_es,
        "meta_description" => post.meta_description_es, "body" => post.body_es.to_plain_text.truncate(12_000)
      }
    }
  end

  def self.from_event(entry)
    {
      "kind" => "event", "event_id" => entry.id,
      "data" => {
        "title" => entry.title_es, "summary" => entry.summary_es, "description" => entry.description_es.to_s.truncate(6000),
        "starts_at" => entry.starts_at&.iso8601, "area" => entry.area, "address" => entry.address,
        "source_url" => entry.source_url
      }
    }
  end
end
