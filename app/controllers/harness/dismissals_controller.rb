class Harness::DismissalsController < Harness::BaseController
  before_action :set_proposal

  def create
    @proposal.dismiss!
    redirect_to harness_inbox_path(dismissed: @proposal.id), status: :see_other
  end

  def destroy
    @proposal.restore!
    redirect_to harness_inbox_path, status: :see_other
  end

  private
    def set_proposal
      @proposal = own_proposals.find(params[:proposal_id])
    end
end
