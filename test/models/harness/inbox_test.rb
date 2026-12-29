require "test_helper"
require "support/harness_routines"

class Harness::InboxTest < ActiveSupport::TestCase
  include HarnessRoutines

  setup do
    travel_to Time.zone.local(2026, 12, 29, 10)
    @admin = users(:admin)
    @routine = routine
  end

  test "publishing an event keeps its source and leaves the inbox" do
    proposal = deliver(@routine, event_data).proposals.sole
    entry = proposal.publish!
    assert_predicate entry, :published?
    assert_equal "https://agenda.example.org/febrero", entry.source_url
    assert_nil entry.external_url
    assert_empty @admin.harness_inbox
    assert_no_difference("GuideEntry.count") { assert_equal entry, proposal.publish! }
  end

  test "the same source and day flag a possible duplicate, among guide entries and waiting drafts" do
    first = deliver(@routine, event_data).proposals.sole
    second = deliver(@routine, event_data(title: "Gran festival costero", starts_at: "2027-02-12T20:00:00-03:00")).proposals.sole
    other_day = deliver(@routine, event_data(title: "Cierre", starts_at: "2027-02-13T19:00:00-03:00")).proposals.sole
    assert_nil first.duplicate
    assert_equal first, second.duplicate
    assert_nil other_day.duplicate
    entry = first.publish!
    assert_equal entry, second.duplicate
    assert_predicate second.publish!, :published?
  end

  test "a proposal already seen for that day is not left twice, even when it was discarded" do
    seen = deliver(@routine, event_data).proposals.sole
    seen.dismiss!
    again = deliver(@routine, event_data(title: "FESTIVAL DEL RIO", source_url: "https://otra.example.org"),
      event_data(title: "Feria"), event_data(title: "Feria"))
    assert_equal [ "Feria" ], again.proposals.map { |proposal| proposal.data["title"] }
    GuideEntry.events.create!(title_es: "Carnaval", starts_at: Time.zone.local(2027, 2, 6, 21))
    assert_empty deliver(@routine, event_data(title: "Carnaval", starts_at: "2027-02-06T20:00:00-03:00")).proposals
  end

  test "publishing a place keeps its town and source, without a date" do
    proposal = deliver(@routine, attraction_data, kind: "attraction").proposals.sole
    assert_not proposal.expired?
    entry = proposal.publish!
    assert_equal [ "attraction", "Hohenau", "Ruta 6, km 38", nil ], entry.values_at(:kind, :area, :address, :starts_at)
    assert_equal "https://turismo.example.org/molino", entry.source_url
    assert_equal entry, proposal.record
    assert_empty @admin.harness_inbox
  end

  test "a place already loaded or proposed is not left twice, and a similar name is flagged" do
    GuideEntry.attractions.create!(title_es: "Playa San José")
    seen = deliver(@routine, attraction_data, kind: "attraction").proposals.sole
    seen.dismiss!
    again = deliver(@routine, attraction_data, attraction_data(title: "PLAYA SAN JOSE"), attraction_data(title: "Playa San José de Encarnación"),
      attraction_data(title: "Playa Mboi Ka'ê"), kind: "attraction").proposals
    assert_equal [ "Playa San José de Encarnación", "Playa Mboi Ka'ê" ], again.map { |proposal| proposal.data["title"] }
    assert_equal "Playa San José", again.first.duplicate.title_es
    assert_nil again.last.duplicate
  end

  test "a note keeps its sources at hand after it is saved" do
    sources = [ { "fact" => "Abre a las 8.", "url" => "https://turismo.example.org/molino", "title" => "Turismo" } ]
    post = deliver(routine("writing"), article_data(sources:)).proposals.sole.save_draft!
    assert_equal sources, Harness::Proposal.sources_for(post)
    assert_empty Harness::Proposal.sources_for(posts(:verano))
  end

  test "next year's edition gets its own address" do
    GuideEntry.events.create!(title_es: "Carnaval Encarnaceno", starts_at: Time.zone.local(2026, 2, 7, 21), published: true)
    entry = deliver(@routine, event_data(title: "Carnaval Encarnaceno")).proposals.sole.publish!
    assert_equal "carnaval-encarnaceno-2027", entry.slug
  end

  test "a past event cannot be published but can be moved to the editor" do
    proposal = deliver(@routine, event_data).proposals.sole
    travel_to Time.zone.local(2027, 2, 13)
    assert_predicate proposal, :expired?
    assert_no_difference("GuideEntry.count") { assert_raises(Harness::Proposal::Conflict) { proposal.publish! } }
    entry = proposal.save_draft!(allow_past: true)
    assert_not entry.published?
    assert_empty @admin.harness_inbox
  end

  test "a discarded draft can be restored, and an old tab cannot publish it" do
    proposal = deliver(@routine, event_data).proposals.sole
    proposal.dismiss!
    assert_empty @admin.harness_inbox
    assert_raises(Harness::Proposal::Conflict) { Harness::Proposal.find(proposal.id).publish! }
    proposal.restore!
    assert_equal [ proposal ], @admin.harness_inbox.to_a
  end

  test "SEO suggestions never publish the draft they improve" do
    proposal = deliver(routine("seo"), { "excerpt" => "Planes en familia.", "meta_description" => "Qué hacer." }).proposals.sole
    post = proposal.publish!
    assert_equal [ posts(:borrador), false, "Planes en familia." ], [ post, post.published?, post.excerpt_es ]
  end

  test "an article sharing a title is flagged and nothing is overwritten" do
    proposal = deliver(routine("writing"), article_data(title: posts(:verano).title_es)).proposals.sole
    assert_equal posts(:verano), proposal.duplicate
    assert_no_difference("Post.count") { assert_raises(Harness::Proposal::Conflict) { proposal.publish! } }
  end

  test "chats and other hosts stay out of the inbox" do
    turn = @admin.harness_conversations.new.ask!(bot: connected_bot, prompt: "Hola", request_id: SecureRandom.uuid)
    turn.update!(status: :completed, answer: "Listo")
    turn.keep([ { kind: "event", data: event_data } ])
    other = User.create!(name: "Ana", email: "ana@example.org", password: "secret123", password_confirmation: "secret123")
    deliver(routine(user: other), event_data(title: "Ajeno"))
    assert_equal 1, turn.proposals.count
    assert_empty @admin.harness_inbox
  end
end
