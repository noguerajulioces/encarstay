class Harness::BaseController < Admin::BaseController
  layout "harness"
  helper_method :team, :conversations, :credentials, :eligible_credentials, :routines, :inbox
  around_action { |_, action| Harness.without_query_logging(&action) }

  private
    def team
      @team ||= Harness::Bot.team_for(Current.user)
    end

    def conversations
      Current.user.harness_conversations.order(updated_at: :desc, id: :desc)
    end

    def credentials
      @credentials ||= Harness::Credential.active.order(:provider, :name).to_a
    end

    def eligible_credentials(bot)
      return credentials unless bot.role == "research"

      credentials.select { |credential| Harness::Provider.fetch(credential.provider).web_search? }
    end

    def turns
      Harness::Turn.where(conversation: Current.user.harness_conversations)
    end

    def own_proposals
      Harness::Proposal.where(turn: turns)
    end

    def routines
      Current.user.harness_routines.includes(bot: :credential).alphabetically
    end

    def inbox
      Current.user.harness_inbox
    end

    def find_bot(key)
      team.find { |bot| bot.key == key } || raise(ActiveRecord::RecordNotFound)
    end

    def assign_model!(bot, selection)
      return unless selection.key?(:credential_token)

      if selection[:credential_token].blank?
        bot.assign_attributes(credential: nil, model_id: nil)
      else
        credential = credentials.find { |item| item.selection_token == selection[:credential_token] }
        unless credential
          bot.errors.add(:base, "La clave cambió. Elegí de nuevo la conexión.")
          raise ActiveRecord::RecordInvalid.new(bot)
        end
        bot.assign_attributes(credential:, model_id: selection[:model_id].to_s.strip)
      end
    end

    def open_chat(id)
      @conversation = id.present? ? conversations.find(id.to_s) : conversations.new
      @bot = if params[:bot].present?
        find_bot(params[:bot])
      else
        key = @conversation.turns.last&.bot_key
        key ? team.find { |bot| bot.key == key } : team.first
      end

      if params[:proposal_id].present?
        @proposal = @conversation.proposals.find(params[:proposal_id].to_s)
        raise ActiveRecord::RecordNotFound unless @bot && @proposal.for_bot?(@bot)
      end
    end
end
