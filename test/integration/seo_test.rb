require "test_helper"

class SeoTest < ActionDispatch::IntegrationTest
  setup do
    @property = properties(:lago)
    @property.update!(airbnb_public_url: "https://www.airbnb.com/rooms/4101")
  end

  test "sitemap lists home and property urls as xml" do
    get sitemap_path
    assert_response :success
    assert_equal "application/xml", response.media_type
    assert_match "<urlset", response.body
    assert_match @property.slug, response.body
  end

  test "robots points to the production sitemap and keeps the bot workspace out of the crawl" do
    get "/robots.txt"
    assert_response :success
    assert_includes response.body.lines.map(&:strip), "Sitemap: https://encarstays.com/sitemap.xml"
    assert_includes response.body.lines.map(&:strip), "Disallow: /harness"
  end

  test "event metadata only describes known dates and never assumes the host organized it" do
    entry = GuideEntry.events.create!(title_es: "Concierto municipal", starts_at: 2.days.from_now, published: true)
    get event_path(entry)
    assert_response :success
    event = event_metadata
    assert_equal entry.starts_at.iso8601, event.fetch("startDate")
    refute event.key?("organizer")
    refute event.key?("endDate")

    entry.update!(ends_at: entry.starts_at + 2.hours)
    get event_path(entry)
    assert_equal entry.ends_at.iso8601, event_metadata.fetch("endDate")
  end

  test "home exposes canonical, description and organization structured data" do
    get root_path
    assert_select "link[rel=canonical]"
    assert_select "meta[name=description]"
    assert_select "meta[property='og:title']"
    assert_match '"@type":"Organization"', response.body
  end

  test "property metadata points to the public listing without a local offer" do
    get property_path(@property)
    assert_select "meta[property='og:type'][content=website]"
    assert_match '"@type":"Accommodation"', response.body
    assert_match '"sameAs":"https://www.airbnb.com.py/rooms/4101"', response.body
    refute_match '"offers"', response.body
    assert_match '"@type":"BreadcrumbList"', response.body
  end

  test "the canonical drops query params" do
    get property_path(@property, check_in: "2026-08-10", check_out: "2026-08-14")
    assert_select "link[rel=canonical]" do |links|
      assert_no_match(/check_in/, links.first["href"])
    end
  end

  test "blog post exposes BlogPosting structured data and article og:type" do
    get post_path(posts(:verano))
    assert_response :success
    assert_select "meta[property='og:type'][content=article]"
    assert_select "meta[property='article:published_time']"
    assert_match '"@type":"BlogPosting"', response.body
    assert_match '"@type":"BreadcrumbList"', response.body
  end

  test "blog post keeps a single top-level h1" do
    post = posts(:verano)
    post.update!(body_es: "<h1>Sección uno</h1><p>Texto</p><h1>Sección dos</h1>")
    get post_path(post)
    assert_select "article h1", 1, "the article title must be the only h1; Trix body headings demote to h2"
    assert_select "article .article-body h2", 2
  end

  test "sitemap lists published blog posts but not drafts" do
    get sitemap_path
    assert_match posts(:verano).slug, response.body
    assert_no_match(/#{posts(:borrador).slug}/, response.body)
  end

  test "events and places outside Encarnación are not located there" do
    event = GuideEntry.events.create!(title_es: "Expo Itapúa", area: "Hohenau", starts_at: 3.days.from_now, published: true)
    place = GuideEntry.attractions.create!(title_es: "Ruinas", area: "Trinidad", address: "Trinidad, Itapúa", published: true)
    [ event_path(event), attraction_path(place) ].each do |page|
      get page
      assert_includes response.body, '"addressRegion":"Itapúa"'
      refute_includes response.body, '"addressLocality":"Encarnación"'
    end
  end

  private
    def event_metadata
      css_select("script[type='application/ld+json']").map { |node| JSON.parse(node.text) }
        .find { |item| item["@type"] == "Event" }
    end
end
