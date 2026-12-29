class Harness::RunsController < Harness::BaseController
  def create
    routines.find(params[:routine_id]).run_now!
    redirect_to harness_routines_path, status: :see_other
  end
end
