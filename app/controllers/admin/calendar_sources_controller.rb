class Admin::CalendarSourcesController < Admin::BaseController
  before_action :set_property

  def create
    connect(@property.calendar_sources.build)
  end

  def update
    connect(@property.calendar_sources.find(params[:id]))
  end

  def destroy
    @property.calendar_sources.find(params[:id]).destroy
    redirect_to admin_property_path(@property, anchor: "calendarios"), notice: "Calendario eliminado."
  end

  private
    def connect(source)
      source.assign_attributes(calendar_source_params)
      source.ical_url = source.ical_url.to_s.strip
      path = admin_property_path(@property, anchor: "calendarios")
      if source.save(context: :airbnb_setup)
        ImportCalendarJob.perform_later(source) if source.active?
        redirect_to path, notice: source.active? ? "Calendario guardado. Sincronizando con Airbnb…" : "Calendario desactivado."
      else
        redirect_to path, alert: source.errors.full_messages.to_sentence
      end
    end

    def set_property
      @property = Property.find_by!(slug: params[:property_id])
    end

    def calendar_source_params
      params.permit(:name, :ical_url, :active)
    end
end
