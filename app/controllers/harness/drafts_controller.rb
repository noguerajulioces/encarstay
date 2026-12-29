class Harness::DraftsController < Harness::BaseController
  def create
    proposal = Harness::Proposal.where(turn: turns).find(params[:proposal_id])
    begin
      draft = proposal.save_draft!
    rescue Harness::Proposal::Conflict => conflict
      error = conflict.message
    end

    respond_to do |format|
      format.turbo_stream do
        updates = [ actions_for(proposal, error) ]
        updates << actions_for(proposal.source_article) if proposal.source_article
        if draft.is_a?(Post) && (proposal.kind == "article" || proposal.source_article)
          updates << turbo_stream.append("post_id", helpers.article_options([ draft ]))
        end
        render turbo_stream: updates
      end
      format.html do
        flash[error ? :alert : :notice] = error || "Borrador guardado. Podés revisarlo en el panel."
        redirect_to harness_conversation_path(proposal.turn.conversation, anchor: helpers.dom_id(proposal)), status: :see_other
      end
    end
  end

  private
    def actions_for(proposal, error = nil)
      turbo_stream.replace(helpers.dom_id(proposal, :actions),
        partial: "harness/turns/actions", locals: { proposal:, turn: proposal.turn, error: })
    end
end
