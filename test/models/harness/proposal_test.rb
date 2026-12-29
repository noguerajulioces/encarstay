require "test_helper"

class Harness::ProposalTest < ActiveSupport::TestCase
  setup do
    @user = users(:admin)
    @credential = Harness::Credential.create!(provider: "anthropic", name: "Editorial", api_key: "local-test")
    @conversation = @user.harness_conversations.new
  end

  test "saving an event twice keeps a single unpublished local event with the supplied local time" do
    starts_at = 2.days.from_now.change(hour: 19)
    proposal = propose("research", "event", {
      title: "Festival del Paraná", starts_at: starts_at.iso8601, address: "Plaza de Armas",
      summary: "Música en la plaza", description: "Presentaciones en vivo.",
      source_url: "https://example.org/agenda", source_title: "Agenda"
    })
    duplicate = Harness::Proposal.find(proposal.id)

    assert_difference "GuideEntry.events.count", 1 do
      entry = proposal.save_draft!
      assert_equal entry, duplicate.save_draft!
      assert_equal "Festival del Paraná", entry.title_es
      assert_equal starts_at, entry.starts_at
      assert_equal "Plaza de Armas", entry.address
      assert_nil entry.external_url
      assert_not entry.published?
    end
    assert_equal "https://example.org/agenda", proposal.reload.data["source_url"]
  end

  test "expired events and missing article text do not create partial drafts" do
    expired = propose("research", "event", {
      title: "Feria", starts_at: 1.day.ago.iso8601, address: "Plaza",
      summary: "Puestos", description: "Feria de libros"
    })
    missing = propose("writing", "article", article.except(:body))
    assert_no_difference [ "Post.count", "GuideEntry.count" ] do
      assert_raises(Harness::Proposal::Conflict) { expired.save_draft! }
      assert_raises(Harness::Proposal::Conflict) { missing.save_draft! }
    end
  end

  test "article text is literal, with paragraphs and no model-controlled HTML or publication" do
    proposal = propose("writing", "article", article.merge(
      published: true, slug: "overwrite", body: "Visita\n\n<script>fake()</script> & <img src='x'>"
    ))

    post = proposal.save_draft!
    assert_equal post, proposal.record
    assert_equal "planes-en-enero", post.slug
    assert_not post.published?
    assert_nil post.published_at
    html = Nokogiri::HTML.fragment(post.reload.body_es.body.to_html)
    assert_equal [ "Visita", "<script>fake()</script> & <img src='x'>" ], html.css("p").map(&:text)
    assert_empty html.css("script, img, action-text-attachment")
    post.destroy!
    assert_no_difference "Post.count" do
      assert_raises(Harness::Proposal::Conflict) { proposal.save_draft! }
    end
  end

  test "a duplicate slug cannot replace an article" do
    published = posts(:verano)
    proposal = propose("writing", "article", article.merge(title: published.title_es))
    assert_no_difference "Post.count" do
      assert_raises(Harness::Proposal::Conflict) { proposal.save_draft! }
    end
    assert_nil proposal.reload.record_id
    assert_equal "Playas, costanera y planes para tu verano.", published.reload.excerpt_es
  end

  test "SEO edits only the selected draft metadata and never reapplies over later edits" do
    post = posts(:borrador)
    post.update!(body_es: "Texto original.")
    proposal = seo_for(post)
    assert_no_difference "Post.count" do
      assert_equal post, proposal.save_draft!
    end
    post.reload
    assert_equal "Planes en familia.", post.excerpt_es
    assert_equal "Qué hacer con chicos.", post.meta_description_es
    assert_equal "Artículo en borrador", post.title_es
    assert_equal "Texto original.", post.body_es.to_plain_text
    assert_not post.published?
    post.update!(excerpt_es: "Edición humana.")
    assert_equal post, proposal.save_draft!
    assert_equal "Edición humana.", post.reload.excerpt_es
  end

  test "SEO rejects a stale, deleted or published target" do
    post = posts(:borrador)
    stale = seo_for(post)
    post.update!(excerpt_es: "Cambios del editor.")
    assert_raises(Harness::Proposal::Conflict) { stale.save_draft! }
    assert_equal "Cambios del editor.", post.reload.excerpt_es

    published = seo_for(post)
    post.update!(published: true)
    assert_raises(Harness::Proposal::Conflict) { published.save_draft! }
    assert_raises(Harness::Proposal::Conflict) { seo_for(post).save_draft! }

    post.update!(published: false)
    deleted = seo_for(post)
    post.destroy!
    assert_raises(Harness::Proposal::Conflict) { deleted.save_draft! }
  end

  test "SEO cannot overwrite a proposal saved while its review was in progress" do
    original = propose("writing", "article", article)
    reference = Harness::Reference.from_proposal(original)
    review = propose("seo", "seo", { excerpt: "Cambio", meta_description: "Resumen nuevo." }, reference:)
    draft = original.save_draft!
    draft.update!(excerpt_es: "Editado antes de la revisión")
    assert_no_difference "Post.count" do
      assert_raises(Harness::Proposal::Conflict) { review.save_draft! }
    end
    assert_equal "Editado antes de la revisión", draft.reload.excerpt_es
    assert_nil review.reload.record_id
  end

  test "an invalid metadata suggestion rolls back the new article with it" do
    original = propose("writing", "article", article)
    review = propose("seo", "seo", { excerpt: "Cambio" }, reference: Harness::Reference.from_proposal(original))
    assert_no_difference [ "Post.count", "ActionText::RichText.count" ] do
      assert_raises(Harness::Proposal::Conflict) { review.save_draft! }
    end
    assert_nil review.reload.record_id
    assert_nil original.reload.record_id
  end

  private
    def article
      { title: "Planes en enero", excerpt: "En familia", body: "Visita", meta_description: "Verano junto al río." }
    end

    def propose(role, kind, data, reference: {})
      bot = Harness::Bot.team_for(@user).find { |candidate| candidate.role == role }
      bot.update!(credential: @credential, model_id: "claude-sonnet-5-6") unless bot.configured?
      turn = @conversation.ask!(bot:, prompt: "Prepará una propuesta", request_id: SecureRandom.uuid, reference:)
      turn.update!(status: :completed, answer: "Lista")
      turn.proposals.create!(kind:, data:)
    end

    def seo_for(post)
      reference = { kind: "article", post_id: post.id, post_version: post.updated_at.utc.iso8601(6), published: post.published? }
      data = { excerpt: "Planes en familia.", meta_description: "Qué hacer con chicos.", title: "Inválido", post_id: posts(:verano).id }
      propose("seo", "seo", data, reference:)
    end
end
