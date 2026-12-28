module TvsHelper
  def tv_background(property, thumbnail: false)
    image = property.welcome_image
    return image if !image || image == property.airbnb_cover
    return image.variant(:card) if thumbnail

    image.variant(resize_to_fill: [ 1920, 1080 ], format: :jpg, saver: { quality: 82 })
  end

  def guide_qr(property, locale)
    options = { token: property.guide_token, locale: locale.to_s == "es" ? nil : locale }
    url = stay_url(**options)
    qr = RQRCode::QRCode.new(url, level: :m)
    svg = qr.as_svg(module_size: 1, offset: 4, viewbox: true, use_path: true, color: "102e23")
    link_to stay_path(**options), class: "scan" do
      image_tag("data:image/svg+xml;base64,#{Base64.strict_encode64(svg)}", class: "guide-code", alt: t("tv.guide")) +
        tag.b(t("tv.guide")) + tag.span(t("tv.scan"))
    end
  end
end
