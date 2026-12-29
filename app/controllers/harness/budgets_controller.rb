class Harness::BudgetsController < Harness::BaseController
  before_action :set_budget

  def edit
  end

  def update
    if @budget.update(params.expect(budget: [ :limit ]))
      redirect_to harness_routines_path, notice: "Se actualizó el tope mensual.", status: :see_other
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private
    def set_budget
      @budget = Current.user.harness_budget
    end
end
