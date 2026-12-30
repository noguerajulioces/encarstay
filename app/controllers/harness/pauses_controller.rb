class Harness::PausesController < Harness::BaseController
  before_action :set_routine

  def create
    @routine.pause!
    redirect_to harness_routines_path, status: :see_other
  end

  def destroy
    @routine.resume!
    redirect_to harness_routines_path, status: :see_other
  end

  private
    def set_routine
      @routine = routines.find(params[:routine_id])
    end
end
