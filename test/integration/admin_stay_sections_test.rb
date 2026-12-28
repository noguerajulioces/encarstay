require "test_helper"

class AdminStaySectionsTest < ActionDispatch::IntegrationTest
  setup do
    @property = properties(:lago)
    @other = properties(:bosque)
    @path = admin_property_stay_sections_path(@property)
    @data = { title_es: "Estacionamiento", body_es: "Usá el espacio marcado.", position: 2, published: true }
  end

  test "anonymous visitors cannot read or change the manual" do
    get @path
    assert_redirected_to new_admin_session_path
    assert_no_difference "StaySection.count" do
      post @path, params: { stay_section: @data }
    end
    assert_redirected_to new_admin_session_path
  end

  test "an admin can create, translate, unpublish, and delete a section" do
    sign_in
    get @path
    assert_response :success
    assert_select "a[href=?]", stay_path(token: @property.guide_token)
    assert_select "form[action=?][data-turbo-confirm]", admin_property_guide_link_path(@property)

    get new_admin_property_stay_section_path(@property)
    assert_response :success
    assert_select "form[action=?]", @path
    assert_select "input[name='stay_section[title_es]'][required]"
    assert_select "textarea[name='stay_section[body_pt]']"
    assert_difference "StaySection.count" do
      post @path, params: { stay_section: @data.merge(property_id: @other.id, title_pt: "Garagem",
        body_pt: "Use a vaga demarcada.", link_url: "https://example.org/mapa") }
    end
    assert_redirected_to @path
    section = @property.stay_sections.find_by!(title_es: "Estacionamiento")
    assert_predicate section, :published?
    assert_equal "https://example.org/mapa", section.link_url
    assert_equal "Garagem", I18n.with_locale(:pt) { section.title }

    get edit_admin_property_stay_section_path(@property, section)
    assert_response :success
    assert_select "input[name='stay_section[title_pt]'][value='Garagem']"
    member_path = admin_property_stay_section_path(@property, section)
    patch member_path, params: { stay_section: { published: "0", title_en: "Parking", body_en: "Use the marked spot." } }
    assert_redirected_to @path
    refute_predicate section.reload, :published?
    assert_equal "Parking", I18n.with_locale(:en) { section.title }
    follow_redirect!
    assert_select "span", text: "Borrador"
    assert_difference "StaySection.count", -1 do
      delete member_path
    end
    assert_redirected_to @path
  end

  test "the guide only lists and edits its own sections in display order" do
    sign_in
    @property.stay_sections.create!(@data)
    @property.stay_sections.create!(@data.merge(position: 1, title_es: "Llegada"))
    other = @other.stay_sections.create!(@data.merge(title_es: "Terraza"))
    get @path
    assert_equal [ "Llegada", "Estacionamiento" ], css_select("article h2").map(&:text)
    path = admin_property_stay_section_path(@property, other)
    get edit_admin_property_stay_section_path(@property, other)
    assert_response :not_found
    patch path, params: { stay_section: @data }
    assert_response :not_found
    delete path
    assert_response :not_found
    assert_equal "Terraza", other.reload.title_es
  end

  test "invalid submissions keep the editor open and never overwrite saved text" do
    sign_in
    assert_no_difference "StaySection.count" do
      post @path, params: { stay_section: @data.merge(link_url: "http://example.org") }
    end
    assert_response :unprocessable_entity
    assert_select "[role=alert]"
    assert_select "input[name='stay_section[title_es]'][value='Estacionamiento']"
    section = @property.stay_sections.create!(@data)
    patch admin_property_stay_section_path(@property, section), params: { stay_section: { body_es: "" } }
    assert_response :unprocessable_entity
    assert_equal @data[:body_es], section.reload.body_es
  end

  private
    def sign_in
      post admin_session_path, params: { email: "admin@example.com", password: "secret123" }
    end
end
