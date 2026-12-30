require "zlib"

class Admin::UiarcController < Admin::BaseController
  DIST = Rails.root.join("vendor/uiarc-gallery/dist")
  TEXT = "text/plain; charset=utf-8".freeze
  THUMBNAILS = { "light" => "light.webp", "dark" => "dark.webp" }.freeze

  def show
    @pieces = UiarcGallery.pieces
  end

  def preview
    response.headers["Vary"] = "Accept, Accept-Encoding"
    response.headers["X-Content-Type-Options"] = "nosniff"
    return head :not_acceptable if params[:format] == "html" || request.accepts == [ Mime[:html] ]

    file = DIST.join("preview.html.gz")
    encodings = Rack::Utils.q_values(request.accept_encoding.to_s.downcase)
    case Rack::Utils.select_best_encoding(%w[ gzip identity ], encodings)
    when "gzip"
      response.headers["Content-Encoding"] = "gzip"
      send_file file, type: TEXT, disposition: "inline", filename: "preview.txt"
    when "identity"
      send_data Zlib.gunzip(file.binread), type: TEXT, disposition: "inline", filename: "preview.txt"
    else
      head :not_acceptable
    end
  end

  def licenses
    send_file DIST.join("licenses.txt"), type: TEXT, disposition: "inline"
  end

  def thumbnails
    filename = THUMBNAILS[params[:theme]]
    return head :not_found unless filename

    send_file DIST.join(filename), type: "image/webp", disposition: "inline"
  end
end
