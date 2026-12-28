class Admin::GuideLinksController < Admin::BaseController
  def create
    property = Property.find_by!(slug: params[:property_id])
    property.regenerate_guide_token
    redirect_to admin_property_stay_sections_path(property), notice: "Enlace renovado. El QR anterior dejó de funcionar."
  end
end
