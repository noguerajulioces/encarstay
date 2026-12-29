class Harness::BotsController < Harness::BaseController
  before_action :set_bot, only: %i[ edit update destroy ]

  def new
    @bot = Current.user.harness_bots.new(role: "assistant")
  end

  def create
    @bot = Current.user.harness_bots.new(bot_params)
    if @bot.save
      redirect_to harness_root_path(bot: @bot.key), notice: "Agregaste a #{@bot.name} al equipo.", status: :see_other
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @bot.update(bot_params)
      redirect_to harness_root_path(bot: @bot.key), notice: "Se guardaron los cambios.", status: :see_other
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @bot.destroy!
    redirect_to harness_root_path, notice: "Se eliminó el bot. Tus conversaciones siguen en el historial.", status: :see_other
  end

  private
    def set_bot
      @bot = Current.user.harness_bots.find(params[:id])
    end

    def bot_params
      params.expect(bot: %i[ name instructions role ])
    end
end
