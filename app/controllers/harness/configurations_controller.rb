class Harness::ConfigurationsController < Harness::BaseController
  def edit
    @bot = find_bot(params[:bot_id])
    choices = eligible_credentials(@bot)
    suggested = if params[:credential_id].present?
      choices.find { |credential| credential.id.to_s == params[:credential_id] } || raise(ActiveRecord::RecordNotFound)
    elsif !@bot.credential_id? && choices.one?
      choices.first
    end
    @bot.assign_attributes(credential: suggested, model_id: nil) if suggested
  end

  def update
    selection = params.expect(bot: %i[ credential_token model_id ])
    raise ActionController::ParameterMissing, :credential_token unless selection.key?(:credential_token)

    Harness::Bot.transaction do
      @bot = find_bot(params[:bot_id])
      assign_model!(@bot, selection)
      @bot.save!
      configure_others if params[:apply_to_team] == "1" && @bot.configured?
    end

    if turbo_frame_request?
      render turbo_stream: turbo_stream.replace("chat-route", partial: "harness/conversations/route", locals: { bot: @bot })
    else
      redirect_to harness_root_path(bot: @bot.key), notice: "Se actualizó el modelo de #{@bot.name}.", status: :see_other
    end
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
    @bot.errors.add(:base, "La configuración cambió. Volvé a elegir el modelo.") if @bot.errors.empty?
    render :edit, status: :unprocessable_entity
  end

  private
    def configure_others
      team.each do |other|
        next if other == @bot || other.credential_id?
        next unless @bot.credential.supports?(role: other.role, model_id: @bot.model_id)

        other.update!(credential: @bot.credential, model_id: @bot.model_id)
      end
    end
end
