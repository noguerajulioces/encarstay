class Harness::PublicationsController < Harness::BaseController
  def create
    proposal = own_proposals.find(params[:proposal_id])
    draft = proposal.publish!
    verb = draft.published? ? "Publicaste" : "Se actualizó el borrador"
    redirect_to harness_inbox_path, notice: "#{verb} «#{draft.title_es}».", status: :see_other
  rescue Harness::Proposal::Conflict => conflict
    redirect_to harness_inbox_path, alert: conflict.message, status: :see_other
  end
end
