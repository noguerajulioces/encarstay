require "test_helper"

class AdminFlowTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    @property = properties(:lago)
    @check_in = Date.current + 40
    @check_out = @check_in + 3
  end

  test "the admin area requires signing in" do
    get admin_root_path
    assert_redirected_to new_admin_session_path
    follow_redirect!
    assert_select "link[rel=stylesheet][href*='/arc-']", count: 1
    assert_select "[role=status]", "Iniciá sesión para continuar."
    assert_select "form[action=?]", admin_session_path do
      assert_select "input[type=email][autocomplete=username][required]"
      assert_select "input[type=password][autocomplete=current-password][required]"
    end
  end

  test "sign-in errors keep the email and clear the password" do
    post admin_session_path, params: { email: users(:admin).email, password: "incorrect" }
    assert_response :unprocessable_entity
    assert_select "[role=alert]", "Email o contraseña incorrectos."
    assert_select "input[type=email][value=?]", users(:admin).email
    assert_select "input[type=password][value]", count: 0
  end

  test "the horizontal Encar Stays logo links to the right home from each private area" do
    get new_admin_session_path
    assert_select "a.work-mark[href=?] img[alt='Encar Stays'][src*='encar-stays-lockup-green']", root_path

    sign_in
    [ admin_root_path, harness_root_path ].each do |path|
      get path
      assert_select ".work-sidebar a.work-mark[href=?]", path, text: "" do
        assert_select "img[alt='Encar Stays'][src*='encar-stays-lockup-green']", count: 1
      end
    end
  end

  test "workspace preferences apply on the first render of both private areas only" do
    sign_in
    get admin_root_path
    assert_select "body.work-dark, .work-layout.is-compact", count: 0

    cookies[:work_theme] = "dark"
    cookies[:work_sidebar] = "compact"
    [ admin_root_path, harness_root_path, harness_credentials_path ].each do |path|
      get path
      assert_response :success
      assert_includes response.headers.fetch("Cache-Control"), "no-store"
      assert_select "meta[name=turbo-cache-control][content=no-cache]"
      assert_select "link[rel=stylesheet][href*='/arc-']", count: 1
      assert_select "body.workspace.work-dark .work-layout.is-compact" do
        assert_select "button[role=switch][aria-checked=true]", text: /Modo oscuro/
        assert_select "a[href=?]", harness_credentials_path, text: /Claves de API/
      end
    end
    get root_path
    assert_response :success
    assert_select "body.workspace, .work-layout, link[rel=stylesheet][href*=workspace], link[rel=stylesheet][href*='/arc-']", count: 0
  end

  test "saving and deleting in admin editors use separate forms in the browser" do
    sign_in
    category = Category.create!(name_es: "Festivales")
    user = User.create!(name: "Otra", email: "otra@example.org", password: "secret123", password_confirmation: "secret123")

    [ edit_admin_category_path(category), edit_admin_user_path(user) ].each do |path|
      get path
      assert_response :success
      forms = Nokogiri::HTML5(response.body).css("main form")
      assert_equal [ [ "patch" ], [ "delete" ] ], forms.map { |form| form.css("input[name=_method]").map { |input| input["value"] } }
      assert_equal forms.first["action"], forms.last["action"]
      assert forms.last["data-turbo-confirm"].present?
    end
  end

  test "every admin page renders" do
    sign_in
    booking = create_booking
    @property.seasonal_rates.create!(name: "Alta", starts_on: Date.new(2026, 12, 15), ends_on: Date.new(2027, 2, 28), price_per_night_cents: 60_000_000)
    @property.blocks.create!(starts_on: Date.current + 2, ends_on: Date.current + 4, reason: "Mantenimiento")

    [ admin_root_path, admin_calendar_path, admin_bookings_path,
      admin_booking_path(booking), admin_properties_path, new_admin_property_path,
      admin_property_path(@property), edit_admin_property_path(@property),
      admin_property_reviews_path(@property), new_admin_property_review_path(@property),
      admin_posts_path, new_admin_post_path, edit_admin_post_path(posts(:verano)),
      admin_subscribers_path, admin_campaigns_path, new_admin_campaign_path,
      admin_users_path, new_admin_user_path, edit_admin_user_path(users(:admin)) ].each do |path|
      get path
      assert_response :success, "Expected #{path} to render, got #{response.status}"
    end
  end

  test "admin can create, update, and remove another admin user" do
    sign_in

    assert_difference "User.count", 1 do
      post admin_users_path, params: { user: {
        name: "Ana Administradora", email: " ANA@EXAMPLE.COM ",
        password: "secret456", password_confirmation: "secret456"
      } }
    end

    user = User.find_by!(email: "ana@example.com")
    assert_redirected_to admin_users_path

    patch admin_user_path(user), params: { user: {
      name: "Ana Actualizada", email: "ana@example.com",
      password: "", password_confirmation: ""
    } }

    assert_redirected_to admin_users_path
    assert_equal "Ana Actualizada", user.reload.name
    assert user.authenticate("secret456"), "blank password fields should preserve the current password"

    assert_difference "User.count", -1 do
      delete admin_user_path(user)
    end
    assert_redirected_to admin_users_path
  end

  test "admin cannot remove their own user" do
    sign_in

    assert_no_difference "User.count" do
      delete admin_user_path(users(:admin))
    end

    assert_redirected_to admin_users_path
    assert_equal "No podés eliminar el usuario con el que estás conectado.", flash[:alert]
  end

  test "admin subscribers screen filters and exports CSV" do
    sign_in
    get admin_subscribers_path(status: "confirmed")
    assert_response :success

    get admin_subscribers_path(format: :csv)
    assert_response :success
    assert_equal "text/csv", response.media_type
    assert_match "email,status,source", response.body
  end

  test "admin can create a campaign, preview it, and launch delivery" do
    sign_in
    assert_difference "Campaign.count", 1 do
      post admin_campaigns_path, params: { campaign: { subject: "Ofertas de verano", body: "<div>Hola</div>" } }
    end
    campaign = Campaign.last
    assert_redirected_to admin_campaign_path(campaign)

    get admin_campaign_path(campaign)
    assert_response :success
    get edit_admin_campaign_path(campaign)
    assert_response :success

    assert_enqueued_with(job: CampaignDeliveryJob) do
      post deliver_admin_campaign_path(campaign)
    end
    assert campaign.reload.sending?
  end

  test "admin can invite past guests" do
    sign_in
    @property.book!(check_in: Date.current + 80, check_out: Date.current + 83, guests_count: 2,
      guest_name: "Vieja Clienta", guest_email: "old-guest@example.com", locale: "es")

    assert_enqueued_emails 1 do
      post admin_guest_invitations_path
    end
    assert_redirected_to admin_subscribers_path
  end

  test "admin can add a review and it refreshes the property rating" do
    sign_in
    bosque = properties(:bosque)
    assert_difference "bosque.reviews.count", 1 do
      post admin_property_reviews_path(bosque), params: { review: {
        reviewer_name: "Marta", reviewer_location: "Encarnación", rating: 5, body: "Genial", stayed_on: Date.current
      } }
    end
    assert_redirected_to admin_property_reviews_path(bosque)
    assert bosque.reload.rated?
    assert_in_delta 5.0, bosque.rating_cache, 0.001
  end

  test "the blog editor loads Trix CSS but public pages do not" do
    sign_in
    get new_admin_post_path
    assert_select "link[rel=stylesheet][href*=?]", "trix", { count: 1 }, "the blog editor should load Trix CSS"
    assert_select "trix-editor", 3, "the blog editor should render one Trix editor per locale (es/en/pt)"

    get posts_path
    assert_select "link[rel=stylesheet][href*=?]", "trix", false, "public pages must not load the Trix editor CSS"
  end

  test "creating a blog post generates a slug and redirects to edit" do
    sign_in
    assert_difference "Post.count", 1 do
      post admin_posts_path, params: { post: {
        title_es: "Nuevo artículo de prueba", body_es: "<div>Contenido</div>", published: "1"
      } }
    end
    assert_redirected_to edit_admin_post_path(Post.last)
    assert_equal "nuevo-articulo-de-prueba", Post.last.slug
    assert Post.last.published?
  end

  test "signing in reaches the dashboard, bad credentials do not" do
    post admin_session_path, params: { email: "admin@example.com", password: "wrong" }
    assert_response :unprocessable_entity

    sign_in
    get admin_root_path
    assert_response :success
    assert_select "h1", /Hola/
  end

  test "earlier local stays are read only and retired endpoints cannot create or change them" do
    sign_in
    booking = create_booking
    get admin_bookings_path
    assert_response :success
    assert_select "h1", /Historial/
    assert_select "a[href='/admin/bookings/new']", count: 0
    get admin_booking_path(booking)
    assert_response :success
    assert_includes response.body, booking.code
    refute_match(/wa\.me|whatsapp|Confirmar reserva|Cancelar reserva/i, response.body)
    get "/admin/bookings/new"
    assert_response :not_found
    assert_no_enqueued_emails do
      assert_no_difference "Booking.count" do
        post "/admin/bookings", params: { booking: { property_id: @property.id, guest_name: "Ana",
          check_in: @check_out, check_out: @check_out + 3, guests_count: 2, guest_email: "guest@example.org" } }
        assert_response :not_found
        %w[confirmation cancellation].each do |action|
          post "/admin/bookings/#{booking.id}/#{action}"
          assert_response :not_found
        end
      end
    end
    assert booking.reload.pending?
  end

  test "the host manages calendars while old local pricing endpoints stay closed" do
    sign_in

    assert_no_difference "@property.seasonal_rates.count" do
      post "/admin/properties/#{@property.slug}/seasonal_rates", params: {
        name: "Alta", starts_on: "2026-12-15", ends_on: "2027-02-28", price_per_night: "600000", min_nights: 3
      }
      assert_response :not_found
    end

    @property.update!(airbnb_public_url: "https://www.airbnb.com/rooms/4101")
    post_source = ->(url) { post admin_property_calendar_sources_path(@property), params: { name: "Airbnb", ical_url: url } }
    assert_no_enqueued_jobs only: ImportCalendarJob do
      assert_no_difference "CalendarSource.count" do
        post_source.call("https://www.airbnb.com/rooms/4101")
        post_source.call("https://www.airbnb.com/calendar/ical/5102.ics")
      end
    end
    feed = "https://www.airbnb.com/calendar/ical/4101.ics?s=mock-credential"
    assert_enqueued_with job: ImportCalendarJob do
      assert_difference "@property.calendar_sources.count", 1 do
        post_source.call(feed)
      end
    end
    assert_redirected_to admin_property_path(@property, anchor: "calendarios")
    assert_no_difference "CalendarSource.count" do
      post_source.call(feed)
    end
    follow_redirect!
    refute_includes response.body, feed
  end

  test "triggering a manual sync enqueues an import job" do
    sign_in
    source = calendar_sources(:lago_airbnb)
    assert_enqueued_with job: ImportCalendarJob do
      post admin_property_calendar_source_sync_path(@property, source)
    end
  end

  test "the calendar blocks nights up to the release date and asks before removing the block" do
    sign_in
    start = Date.current.next_month.change(day: 12)
    finish = start + 2
    post admin_blocks_path, params: { property_id: @property.id, starts_on: start, ends_on: finish }
    block = @property.blocks.last

    get admin_calendar_path(month: start.strftime("%Y-%m"))
    assert_select "form[action=?]", admin_blocks_path do
      assert_select "input[type=date][name=starts_on][required]"
      assert_select "input[type=date][name=ends_on][required]"
      assert_select "label[for=ends_on]", /sin incluir/
      assert_select "table[role=grid][aria-multiselectable=true]"
    end
    assert_select "tr[data-property=?]", @property.slug do
      assert_select "td[data-night=maintenance][data-date=?]", start.iso8601
      assert_select "td[data-night=maintenance][data-date=?]", (start + 1).iso8601
      assert_select "td[data-night=maintenance][data-date=?]", finish.iso8601, count: 0
    end
    assert_select "li", /2 noches/
    assert_select "li details:not([open])" do
      assert_select "summary", /Cancelar/
      assert_select "form[action=?]", admin_block_path(block) do
        assert_select "input[name=_method][value=delete]"
        assert_select "button[type=submit]", "Confirmar eliminación"
      end
    end
  end

  test "blocking and unblocking dates" do
    sign_in
    assert_difference "Block.count", 1 do
      post admin_blocks_path, params: { property_id: @property.id, starts_on: @check_in, ends_on: @check_out, reason: "Uso personal" }
    end
    assert_not @property.available?(@check_in, @check_out)

    block = Block.last
    assert_difference "Block.count", -1 do
      delete admin_block_path(block)
    end
  end

  test "the owner adds multiple photos in order with the property edit form" do
    sign_in
    get new_admin_property_path
    assert_select 'input[name="photos[]"], script[src*="/photo_dropzone-"]', count: 0

    get edit_admin_property_path(@property)
    assert_select 'script[type="module"][src*="/photo_dropzone-"]', count: 1
    assert_select 'form[enctype="multipart/form-data"][action=?]', admin_property_path(@property) do
      assert_select "label[for=property_photos]", "Agregar fotos"
      assert_select 'input#property_photos[type=file][name="photos[]"][multiple][accept=?]:not([hidden])', ActiveStorage.variable_content_types.join(",")
    end

    photos = %w[ icon.png icon-192.png ].map { |name| file_fixture_upload(Rails.public_path.join(name), "image/png") }
    patch admin_property_path(@property), params: { property: { name: @property.name }, photos: }
    assert_redirected_to admin_property_path(@property)
    assert_equal %w[ icon.png icon-192.png ], @property.reload.photos.ordered.map { |photo| photo.image.filename.to_s }
    follow_redirect!
    assert_select "#flash [role=alert]", count: 0
    assert_select 'button[aria-label="Eliminar foto"]', count: 2
  end

  test "a disguised SVG cannot break the admin or guest gallery when submitted with a PNG" do
    sign_in
    @property.update!(airbnb_public_url: "https://www.airbnb.com/rooms/4101")
    svg = Rack::Test::UploadedFile.new(Rails.public_path.join("icon.svg"), "image/png", original_filename: "room.png")
    png = file_fixture_upload(Rails.public_path.join("icon.png"), "image/png")
    blobs = ActiveStorage::Blob.count
    patch admin_property_path(@property), params: { property: { name: "Casa junto al lago" }, photos: [ svg, png ] }
    assert_redirected_to admin_property_path(@property)
    follow_redirect!
    assert_response :success
    assert_select "#flash [role=alert]", /Se omitieron/
    assert_select 'button[aria-label="Eliminar foto"]', count: 1
    assert_equal "Casa junto al lago", @property.reload.name
    assert_equal blobs + 1, ActiveStorage::Blob.count
    image = @property.photos.sole.image
    assert_equal Rails.public_path.join("icon.png").binread, image.download

    get property_path(@property)
    assert_response :success
    assert_select '[data-controller="gallery"]'
    get edit_admin_property_path(@property)
    assert_response :success
    get rails_storage_proxy_path(image.variant(:card_small))
    assert_response :success
    assert_equal "image/webp", response.media_type
  end

  test "unsupported and empty uploads create no blobs and do not undo a valid property update" do
    sign_in
    svg = file_fixture_upload(Rails.public_path.join("icon.svg"), "image/svg+xml")
    invalid = Rack::Test::UploadedFile.new(StringIO.new("not a photo"), "image/jpeg", original_filename: "room.jpg")
    empty = Rack::Test::UploadedFile.new(StringIO.new, "image/png", original_filename: "empty.png")
    assert_no_difference [ "Photo.count", "ActiveStorage::Blob.count" ] do
      patch admin_property_path(@property), params: { property: { capacity: 7 }, photos: [ svg, invalid, empty ] }
    end
    assert_redirected_to admin_property_path(@property)
    assert_equal 7, @property.reload.capacity
    follow_redirect!
    assert_select "#flash [role=alert]", /Se omitieron/
  end

  test "an invalid property edit leaves the gallery unchanged and still offers the photo field" do
    sign_in
    photo = file_fixture_upload(Rails.public_path.join("icon.png"), "image/png")
    assert_no_difference [ "Photo.count", "ActiveStorage::Blob.count" ] do
      patch admin_property_path(@property), params: { property: { name: "" }, photos: [ photo ] }
    end
    assert_response :unprocessable_entity
    assert_select 'label[for="property_photos"]', "Agregar fotos"
    assert_select 'input[name="photos[]"][multiple]'
  end

  test "the owner links a guest listing without changing historical pricing" do
    sign_in
    get edit_admin_property_path(@property)
    assert_select "#airbnb input[name='property[airbnb_public_url]']"
    assert_select "input[name='property[base_price]'],input[name='property[cleaning_fee]']", count: 0
    old_prices = @property.slice(:base_price_cents, :cleaning_fee_cents, :min_nights)
    patch admin_property_path(@property), params: { property: {
      name: @property.name, base_price: "4200", cleaning_fee: "700", min_nights: 99,
      airbnb_public_url: "https://www.airbnb.com/hosting/listings/editor/4587/?private=remove"
    } }

    assert_redirected_to admin_property_path(@property)
    assert_equal old_prices, @property.reload.slice(:base_price_cents, :cleaning_fee_cents, :min_nights)
    assert_equal "https://www.airbnb.com.py/rooms/4587", @property.airbnb_public_url
    follow_redirect!
    assert_select "a[href=?]", @property.airbnb_url
    assert_select "#calendarios"
    refute_match(/Tarifas por temporada|Precio.noche|private=remove/, response.body)
    patch admin_property_path(@property), params: { property: {
      airbnb_public_url: "https://airbnb.com.example/rooms/123"
    } }
    assert_response :unprocessable_entity
    assert_equal "https://www.airbnb.com.py/rooms/4587", @property.reload.airbnb_public_url
  end

  test "a property with historical bookings cannot be deleted by a stale form" do
    sign_in
    booking = create_booking
    assert_no_difference [ "Booking.count", "Property.count" ] do
      delete admin_property_path(@property)
    end
    assert_redirected_to admin_property_path(@property)
    assert booking.reload
  end

  test "the public iCal feed serves calendar data for a valid token" do
    create_booking
    get calendar_feed_path(calendar_token: @property.calendar_token, slug: @property.slug)
    assert_response :success
    assert_equal "text/calendar", response.media_type
    assert_match "BEGIN:VCALENDAR", response.body
  end

  test "the iCal feed 404s for an unknown token" do
    get calendar_feed_path(calendar_token: "nope", slug: "x")
    assert_response :not_found
  end

  private
    def sign_in
      post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    end

    def create_booking
      @property.book!(check_in: @check_in, check_out: @check_out, guests_count: 2,
        guest_name: "Ana", guest_email: "ana@example.com")
    end
end
