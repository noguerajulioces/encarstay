class Harness::TurnsController < Harness::BaseController
  def show
    render partial: "harness/turns/turn", locals: { turn: turns.find(params[:id]) }
  end

  def create
    params.expect(:bot)
    open_chat(params[:conversation_id])
    @prompt = params.permit(:prompt)[:prompt]
    return show_error("Conectá Anthropic para enviar el mensaje.") unless Harness::Assistant.configured?

    turn = @conversation.ask!(
      bot: @bot, prompt: @prompt, request_id: params[:request_id].to_s,
      reference: reference
    )
    redirect_to harness_conversation_path(turn.conversation), status: :see_other
  rescue ActiveRecord::RecordInvalid => error
    show_error(error.record.errors.full_messages.to_sentence)
  rescue Harness::Conversation::Busy
    show_error("Esperá la respuesta del bot antes de enviar otro mensaje.")
  end

  def retry
    turn = turns.find(params[:id])
    if Harness::Assistant.configured?
      turn.retry!
      if request.format.turbo_stream?
        return render turbo_stream: turbo_stream.replace(turn, partial: "harness/turns/turn", locals: { turn: turn })
      end
    else
      flash[:alert] = "Conectá Anthropic antes de reintentar."
    end
    redirect_to harness_conversation_path(turn.conversation), status: :see_other
  end

  private
    def reference
      if @proposal
        Harness::Reference.from_proposal(@proposal)
      elsif @bot.role == "seo" && params[:post_id].present?
        Harness::Reference.from_post(Post.find(params[:post_id].to_s))
      elsif @bot.role == "writing" && params[:event_id].present?
        Harness::Reference.from_event(GuideEntry.events.published.upcoming.find(params[:event_id].to_s))
      else
        {}
      end
    end

    def show_error(message)
      flash.now[:alert] = message
      render "harness/conversations/show", status: :unprocessable_entity
    end
end
