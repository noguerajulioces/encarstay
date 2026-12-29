class Harness::BotsController < Harness::BaseController
  before_action :set_bot, only: %i[ edit update destroy ]

  def new
    @bot = Current.user.harness_bots.new(role: "assistant")
  end

  def create
    @bot = Current.user.harness_bots.new
    save_bot!
    redirect_to harness_root_path(bot: @bot.key), notice: "Agregaste a #{@bot.name} al equipo.", status: :see_other
  rescue ActiveRecord::RecordInvalid
    render :new, status: :unprocessable_entity
  end

  def edit
  end

  def update
    save_bot!
    redirect_to harness_root_path(bot: @bot.key), notice: "Se guardaron los cambios.", status: :see_other
  rescue ActiveRecord::RecordInvalid
    render :edit, status: :unprocessable_entity
  end

  def destroy
    @bot.destroy!
    redirect_to harness_root_path, notice: "Se eliminó el bot. Tus conversaciones siguen en el historial.", status: :see_other
  end

  private
    def set_bot
      @bot = Current.user.harness_bots.where(built_in: false).find(params[:id])
    end

    def save_bot!
      fields = params.expect(bot: %i[ name instructions role credential_token model_id ])
      @bot.assign_attributes(fields.slice(:name, :instructions, :role))
      assign_model!(@bot, fields)
      @bot.save!
    end
end
