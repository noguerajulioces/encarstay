class Harness::BaseController < Admin::BaseController
  layout "harness"
  helper_method :team, :conversations
  around_action { |_, action| Harness.without_query_logging(&action) }

  private
    def team
      @team ||= Harness::Bot.team_for(Current.user)
    end

    def conversations
      Current.user.harness_conversations.order(updated_at: :desc, id: :desc)
    end

    def turns
      Harness::Turn.where(conversation: Current.user.harness_conversations)
    end

    def open_chat(id)
      @conversation = id.present? ? conversations.find(id.to_s) : conversations.new
      @bot = if params[:bot].present?
        team.find { |bot| bot.key == params[:bot] } || raise(ActiveRecord::RecordNotFound)
      else
        key = @conversation.turns.last&.bot_key
        team.find { |bot| bot.key == key } || team.first
      end

      if params[:proposal_id].present?
        @proposal = @conversation.proposals.find(params[:proposal_id].to_s)
        raise ActiveRecord::RecordNotFound unless @proposal.for_bot?(@bot)
      end
    end
end
