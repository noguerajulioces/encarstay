class Admin::PropertiesController < Admin::BaseController
  before_action :set_property, only: %i[ show edit update destroy ]

  def index
    @properties = Property.alphabetically.with_attached_photos.with_attached_airbnb_cover.includes(:calendar_sources)
  end

  def show
    register = AirbnbReservationRegister.new
    @listing = register.listing_for(@property)
    @stays = register.stays.select { |stay| stay.listing == @listing }
    @upcoming = register.upcoming(@stays).first(5)
  end

  def new
    @property = Property.new
  end

  def create
    @property = Property.new(property_params)
    if @property.save
      attach_photos
      redirect_to admin_property_path(@property), notice: "Propiedad creada."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @property.update(property_params)
      attach_photos
      redirect_to admin_property_path(@property), notice: "Cambios guardados."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    if @property.destroy
      redirect_to admin_properties_path, notice: "Propiedad eliminada."
    else
      redirect_to admin_property_path(@property), alert: "Esta propiedad tiene reservas históricas. Podés desactivarla en Editar."
    end
  end

  private
    def set_property
      @property = Property.find_by!(slug: params[:id])
    end

    def attach_photos
      Array(params[:photos]).reject(&:blank?).each do |file|
        content_type = Marcel::MimeType.for(file.tempfile) if file.is_a?(ActionDispatch::Http::UploadedFile)
        unless ActiveStorage.variable_content_types.include?(content_type)
          flash[:alert] = "Se omitieron los archivos vacíos o de formato no admitido."
          next
        end

        image = { io: file.tempfile, filename: file.original_filename, content_type:, identify: false }
        @property.photos.create!(image:, position: @property.photos.count)
      end
    end

    def property_params
      params.require(:property).permit(:name, :property_type, :description, :address_area, :latitude, :longitude,
        :distance_center_km, :distance_costanera_km,
        :capacity, :bedrooms, :beds, :bathrooms,
        :arrival_time, :departure_time, :welcome_lead_minutes, :welcome_locale, :welcome_text, :welcome_photo_id, :wifi_name,
        :active, :airbnb_listing_url, :airbnb_public_url, amenity_ids: [])
    end
end
