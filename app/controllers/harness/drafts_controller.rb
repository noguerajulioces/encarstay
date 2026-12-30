class Harness::DraftsController < Harness::BaseController
  def create
    proposal = own_proposals.find(params[:proposal_id])
    return open_editor(proposal) if params[:open]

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
    def open_editor(proposal)
      draft = proposal.save_draft!(allow_past: true)
      redirect_to helpers.editor_path(draft), notice: "El borrador pasó al panel. Publicalo cuando esté listo.", status: :see_other
    rescue Harness::Proposal::Conflict => conflict
      redirect_to harness_inbox_path, alert: conflict.message, status: :see_other
    end

    def actions_for(proposal, error = nil)
      turbo_stream.replace(helpers.dom_id(proposal, :actions),
        partial: "harness/turns/actions", locals: { proposal:, turn: proposal.turn, error: })
    end
end
