class Harness::RoutinesController < Harness::BaseController
  before_action :set_routine, only: %i[ show edit update destroy ]

  def index
    @routines = routines
    @budget = Current.user.harness_budget
  end

  def show
    render partial: "harness/routines/routine", locals: { routine: @routine }
  end

  def new
    @routine = Current.user.harness_routines.new(days: [ 1 ], hour: 7)
  end

  def create
    @routine = Current.user.harness_routines.new
    save_routine("Creaste la tarea. Primera ejecución") || render(:new, status: :unprocessable_entity)
  end

  def edit
  end

  def update
    save_routine("Se guardaron los cambios. Próxima ejecución") || render(:edit, status: :unprocessable_entity)
  end

  def destroy
    @routine.destroy!
    redirect_to harness_routines_path, notice: "Se eliminó la tarea. Sus borradores siguen en la bandeja.", status: :see_other
  end

  private
    def set_routine
      @routine = routines.find(params[:id])
    end

    def save_routine(message)
      fields = params.expect(routine: [ :name, :bot, :prompt, :hour, days: [] ])
      @routine.assign_attributes(fields.except(:bot))
      @routine.bot = find_bot(fields[:bot]) if fields[:bot].present?
      if @routine.save
        run_at = helpers.l(@routine.next_run_at, format: "%A %-d de %B a las %H:%M")
        redirect_to harness_routines_path, notice: "#{message}: #{run_at}.", status: :see_other
      end
    end
end
