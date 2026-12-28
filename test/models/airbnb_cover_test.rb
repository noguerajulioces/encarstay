require "test_helper"
require "vips"

class AirbnbCoverTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  class PublicSite
    Reply = Data.define(:code, :type, :body) do
      def [](field)
        type if field.downcase == "content-type"
      end

      def read_body
        yield body
      end
    end

    attr_accessor :page, :image, :status, :before_photo
    attr_reader :requests

    def initialize
      @requests = []
      @status = "200"
      @image = Vips::Image.black(1920, 1440, bands: 3).jpegsave_buffer
    end

    def start(host, port, **options)
      raise unless port == 443 && options[:use_ssl]
      @host = host
      yield self
    end

    def request(request)
      @requests << [ @host, request.path ]
      raise if request["Cookie"] || request["Authorization"]
      reply = if @host == "www.airbnb.com.py"
        Reply.new(status, "text/html;charset=utf-8", page)
      elsif @host == "a0.muscache.com"
        before_photo&.call
        Reply.new("200", "image/jpeg", image)
      else
        raise "unexpected host"
      end
      yield reply
    end
  end

  setup do
    @property = properties(:lago)
    @property.update!(airbnb_public_url: "https://www.airbnb.com.py/rooms/4532?share_id=ignored")
    @site = PublicSite.new
    @image_path = "/im/pictures/hosting/Hosting-4532/original/cover.jpeg"
    @site.page = <<~HTML
      <meta property="og:url" content="https://www.airbnb.com.py/rooms/4532">
      <meta property="og:image" content="https://a0.muscache.com#{@image_path}?im_w=720&amp;auto=webp">
      <picture><source srcset="https://a0.muscache.com/im/pictures/other.jpg?im_w=1920 1920w"></picture>
      <picture>
        <source srcset="https://a0.muscache.com#{@image_path}?im_w=960 960w, https://a0.muscache.com#{@image_path}?im_w=1920 1920w, https://a0.muscache.com#{@image_path}?im_w=2560 2560w">
        <img src="https://a0.muscache.com#{@image_path}?im_w=720">
      </picture>
    HTML
  end

  test "fetches only the public cover in full HD and keeps the website gallery unchanged" do
    assert_no_difference "Photo.count" do
      assert_equal :updated, AirbnbCover.new(@property, http: @site).refresh
      assert_equal [ [ "www.airbnb.com.py", "/rooms/4532" ], [ "a0.muscache.com", "#{@image_path}?im_w=1920" ] ], @site.requests
      image = @property.reload.welcome_image
      assert image.attached?
      assert_equal "image/jpeg", image.blob.content_type
      jpg = Vips::Image.new_from_buffer(image.download, "")
      assert_equal [ 1920, 1080 ], [ jpg.width, jpg.height ]
      assert_nil @property.cover_photo
      assert_equal :unchanged, AirbnbCover.new(@property, http: @site).refresh
      assert_equal 3, @site.requests.size
    end
  end

  test "one daily check per active listing and immediate check on a new link or numeric calendar" do
    clear_enqueued_jobs
    assert_enqueued_with job: SyncAirbnbCoverJob, args: [ @property.id ] do
      SyncAirbnbCoverJob.perform_now
    end
    assert_enqueued_jobs 1, only: SyncAirbnbCoverJob
    assert_no_enqueued_jobs only: SyncAirbnbCoverJob do
      @property.update!(welcome_text: "Qué gusto tenerte aquí")
      @property.update!(airbnb_public_url: nil)
      @property.update!(airbnb_listing_url: "https://www.airbnb.com.example/multicalendar/4532")
    end
    assert_enqueued_with job: SyncAirbnbCoverJob, args: [ @property.id ] do
      @property.update!(airbnb_listing_url: "https://www.airbnb.com.py/multicalendar/4532")
    end
    other = properties(:bosque)
    assert_enqueued_with job: SyncAirbnbCoverJob, args: [ other.id ] do
      other.calendar_sources.create!(name: "Airbnb", ical_url: "https://www.airbnb.com/calendar/ical/123.ics?s=private")
    end
    assert_no_enqueued_jobs only: SyncAirbnbCoverJob do
      other.calendar_sources.sole.update!(last_status: "ok", last_synced_at: Time.current)
      other.update!(active: false)
      @property.update!(active: false)
      SyncAirbnbCoverJob.perform_now
    end
  end

  test "refresh changes the TV revision only for a new cover and never calls Airbnb on a TV read" do
    screen = Screen.new(property: @property)
    sync = AirbnbCover.new(@property, http: @site)
    assert_equal :updated, sync.refresh
    first = @property.welcome_image.blob
    version = screen.display_version
    travel 1.minute
    assert_equal :unchanged, sync.refresh
    assert_equal version, screen.display_version
    @site.page.gsub!("cover.jpeg", "new.jpeg")
    assert_equal :updated, sync.refresh
    refute_equal first, @property.welcome_image.blob
    refute_equal version, screen.display_version
    assert_equal 5, @site.requests.size
    assert_equal 1, @property.airbnb_cover_attachment.class.where(record: @property, name: "airbnb_cover").count
  end

  test "an invalid page, another listing, a bad photo or a failed request leaves the last good cover in place" do
    sync = AirbnbCover.new(@property, http: @site)
    assert_equal :updated, sync.refresh
    first = @property.welcome_image.blob
    page = @site.page
    [ "<html>login</html>", page.sub("/rooms/4532", "/rooms/45321"),
      page.sub("Hosting-4532", "Hosting-888"), page.sub("a0.muscache.com", "a0.muscache.com.invalid"),
      page.sub("https://a0", "http://a0"), page.sub("https://a0", "https://private@a0"),
      page.sub("a0.muscache.com", "127.0.0.1"), page.sub("/im/pictures/hosting", "/im/pictures/user") ].each do |invalid|
      @site.page = invalid
      assert_equal :unavailable, sync.refresh
      assert_equal "www.airbnb.com.py", @site.requests.last.first
    end
    @site.page = page.gsub("cover.jpeg", "new.jpeg")
    @site.status = "302"
    assert_equal :unavailable, sync.refresh
    @site.status = "200"
    @site.image = "<html>wrong type</html>"
    assert_equal :unavailable, sync.refresh
    @site.image = Vips::Image.black(16, 16).pngsave_buffer
    assert_equal :unavailable, sync.refresh
    @site.before_photo = -> { raise Net::ReadTimeout }
    assert_equal :unavailable, sync.refresh
    assert_equal first, @property.reload.welcome_image.blob
  end

  test "never mixes listings and invalidates an old cover when the link or calendar changes" do
    sync = AirbnbCover.new(@property, http: @site)
    assert_equal :updated, sync.refresh
    @property.update!(airbnb_public_url: "https://www.airbnb.com/rooms/9000")
    assert_nil @property.welcome_image
    @property.update!(airbnb_public_url: "https://www.airbnb.com/rooms/4532")
    assert @property.welcome_image
    source = calendar_sources(:lago_airbnb)
    source.update!(ical_url: "https://www.airbnb.com/calendar/ical/9000.ics")
    assert_nil @property.reload.welcome_image
    assert_equal :skipped, sync.refresh
    source.destroy!
    assert @property.reload.welcome_image
    assert_equal 2, @site.requests.size
  end

  test "a slow photo fetch never overwrites a newer refresh or applies to a different listing" do
    newer = PublicSite.new
    newer.page = @site.page.gsub("cover.jpeg", "newer.jpeg")
    @site.before_photo = -> { assert_equal :updated, AirbnbCover.new(Property.find(@property.id), http: newer).refresh }
    sync = AirbnbCover.new(@property, http: @site)
    assert_equal :skipped, sync.refresh
    assert_match %r{/newer.jpeg\z}, @property.reload.current_airbnb_cover.blob.metadata["picture"]
    @site.before_photo = -> { Property.find(@property.id).update!(airbnb_public_url: "https://www.airbnb.com/rooms/234") }
    assert_equal :skipped, sync.refresh
    assert_nil @property.reload.welcome_image
  end

  test "a share photo alone is enough and an oversized download cannot replace it" do
    @site.page = @site.page.split("<picture>").first
    sync = AirbnbCover.new(@property, http: @site)
    assert_equal :updated, sync.refresh
    assert_equal "#{@image_path}?im_w=720&auto=webp", @site.requests.last.last
    first = @property.welcome_image.blob
    @site.page.gsub!("cover.jpeg", "another.jpeg")
    @site.image = "x" * (12.megabytes + 1)
    assert_equal :unavailable, sync.refresh
    assert_equal first, @property.reload.welcome_image.blob
  end

  test "manual photo has priority until deselected and a concurrent change cannot replace it" do
    photo = @property.photos.create!(image: { io: StringIO.new(@site.image), filename: "manual.jpg", content_type: "image/jpeg" })
    sync = AirbnbCover.new(@property, http: @site)
    @site.before_photo = -> { Property.find(@property.id).update!(welcome_photo_id: photo.id) }
    assert_no_difference "ActiveStorage::Blob.count" do
      assert_equal :skipped, sync.refresh
    end
    assert_equal photo.image.blob, @property.reload.welcome_image.blob
    assert_equal :skipped, sync.refresh
    assert_equal 2, @site.requests.size
    @site.before_photo = nil
    assert_enqueued_with job: SyncAirbnbCoverJob, args: [ @property.id ] do
      @property.update!(welcome_photo_id: nil)
    end
    assert_equal :updated, sync.refresh
    refute_equal photo.image.blob, @property.welcome_image.blob
    assert_equal photo, @property.welcome_photo
    @property.update!(welcome_photo_id: photo.id)
    assert_equal photo.image.blob, @property.welcome_image.blob
    photo.destroy!
    assert_equal @property.reload.current_airbnb_cover.blob, @property.welcome_image.blob
    @site.page.gsub!("cover.jpeg", "new.jpeg")
    assert_equal :updated, sync.refresh
  end
end
