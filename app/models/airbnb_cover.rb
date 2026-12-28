require "net/http"
require "nokogiri"
require "vips"

# Only public listing metadata and its matching photo. No session, iCal URL or
# reservation data is sent to the listing page or used in the image filename.
class AirbnbCover
  class Unavailable < StandardError; end
  CDN = /\Aa\d+\.muscache\.com\z/i
  WIDTHS = [ 1920, 2560, 1680, 1440, 1200, 1080, 960, 720 ].freeze

  def initialize(property, http: Net::HTTP)
    @property, @http = property, http
  end

  def refresh
    @listing = @property.cover_listing_id
    return :skipped unless @listing && @property.active? && !@property.selected_welcome_photo

    previous_blob_id = @property.airbnb_cover_attachment&.blob_id
    uri = cover_uri
    key = uri.path
    return :unchanged if stored?(key)

    image = download(uri, limit: 12.megabytes, type: %r{\Aimage/(?:jpeg|webp|png)\z}i)
    save(jpeg_for_tv(image), key, previous_blob_id)
  rescue Unavailable, URI::Error, Vips::Error, IOError, SystemCallError, SocketError, Net::ProtocolError,
    Net::HTTPBadResponse, Timeout::Error, OpenSSL::SSL::SSLError, EncodingError, ArgumentError
    :unavailable
  end

  private
    def cover_uri
      page = URI("https://www.airbnb.com.py/rooms/#{@listing}")
      html = download(page, limit: 4.megabytes, type: %r{\Atext/html\z}i)
      doc = Nokogiri::HTML(html, nil, "UTF-8")
      canonical = doc.at_css('meta[property="og:url"]')&.[]("content")
      raise Unavailable unless canonical.to_s.match?(%r{#{CalendarSource::AIRBNB_ORIGIN}rooms/#{@listing}(?:[/?#]|\z)})

      cover = image_uri(doc.at_css('meta[property="og:image"]')&.[]("content"))
      raise Unavailable unless cover
      # The share thumbnail is often 720 px. Choose a larger size only when
      # Airbnb lists it for the very same image, never another gallery photo.
      sizes = {}
      doc.css("picture source[srcset], img[srcset]").each do |source|
        source["srcset"].split(",").each do |candidate|
          url = image_uri(candidate.strip.split(/\s+/).first)
          next unless url && url.host == cover.host && url.path == cover.path
          width = URI.decode_www_form(url.query.to_s).to_h["im_w"].to_i
          sizes[width] ||= url
        end
      end
      sizes.values_at(*WIDTHS).compact.first || cover
    end

    def image_uri(value)
      uri = URI.parse(value.to_s)
      return unless uri.is_a?(URI::HTTPS) && uri.port == 443 && uri.userinfo.nil? && uri.host&.match?(CDN)
      return unless uri.path.start_with?("/im/pictures/") && !uri.path.include?("..")
      return if uri.path.include?("/airbnb-platform-assets/") || uri.path.include?("/user/")
      embedded = uri.path[%r{/Hosting-(\d+)/}i, 1]
      uri if embedded.nil? || embedded == @listing
    rescue URI::Error
      nil
    end

    def download(uri, limit:, type:)
      body = +"".b
      @http.start(uri.host, 443, use_ssl: true, open_timeout: 5, read_timeout: 12) do |client|
        request = Net::HTTP::Get.new(uri.request_uri, "Accept-Language" => "es-PY,es;q=0.9")
        client.request(request) do |reply|
          raise Unavailable unless reply.code == "200" && reply["content-type"].to_s.split(";").first&.match?(type)
          raise Unavailable if reply["content-length"].to_i > limit
          reply.read_body do |chunk|
            raise Unavailable if body.bytesize + chunk.bytesize > limit
            body << chunk
          end
        end
      end
      body
    end

    def jpeg_for_tv(bytes)
      raise Unavailable unless bytes.start_with?("\xFF\xD8\xFF".b, "\x89PNG\r\n\x1A\n".b) ||
        (bytes.start_with?("RIFF") && bytes.byteslice(8, 4) == "WEBP")
      source = Vips::Image.new_from_buffer(bytes, "", access: :sequential, fail_on: :error)
      raise Unavailable if source.width < 600 || source.height < 330 || source.width * source.height > 32_000_000
      Vips::Image.thumbnail_buffer(bytes, 1920, height: 1080, crop: :centre, fail_on: :error)
        .jpegsave_buffer(Q: 88, strip: true, optimize_coding: true)
    end

    def stored?(key)
      blob = @property.current_airbnb_cover&.blob
      blob && blob.metadata["picture"] == key && blob.service.exist?(blob.key)
    end

    def save(jpeg, key, previous_blob_id)
      @property.with_lock do
        next :skipped unless @property.active? && @property.cover_listing_id == @listing && !@property.selected_welcome_photo
        next :unchanged if stored?(key)
        next :skipped if @property.airbnb_cover_attachment&.blob_id != previous_blob_id
        # Upload before switching the reference. A disk write failure must not
        # replace the last usable background for the current listing.
        blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(jpeg), filename: "portada-tv.jpg", content_type: "image/jpeg",
          identify: false, metadata: { "listing_id" => @listing, "picture" => key })
        @property.airbnb_cover = blob
        @property.save!
        :updated
      end
    end
end
