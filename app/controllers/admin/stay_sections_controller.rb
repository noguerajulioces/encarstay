class Admin::StaySectionsController < Admin::BaseController
  before_action :set_property
  before_action :set_section, only: %i[ edit update destroy ]

  def index
    @sections = @property.stay_sections.ordered
  end

  def new
    @section = @property.stay_sections.new(position: @property.stay_sections.maximum(:position).to_i + 1)
  end

  def create
    @section = @property.stay_sections.new(section_params)
    if @section.save
      redirect_to admin_property_stay_sections_path(@property), notice: "Sección creada."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @section.update(section_params)
      redirect_to admin_property_stay_sections_path(@property), notice: "Sección actualizada."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @section.destroy!
    redirect_to admin_property_stay_sections_path(@property), notice: "Sección eliminada."
  end

  private
    def set_property
      @property = Property.find_by!(slug: params[:property_id])
    end

    def set_section
      @section = @property.stay_sections.find(params[:id])
    end

    def section_params
      params.require(:stay_section).permit(:title_es, :body_es, :title_pt, :body_pt,
        :title_en, :body_en, :link_url, :position, :published)
    end
end
