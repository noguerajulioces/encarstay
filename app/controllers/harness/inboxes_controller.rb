class Harness::InboxesController < Harness::BaseController
  def show
    @kind = params[:kind] if Harness::Proposal.kinds.include?(params[:kind])
    @proposals = inbox.includes(turn: :user).order(id: :desc)
    @proposals = @proposals.where(kind: @kind) if @kind
    @dismissed = own_proposals.where.not(dismissed_at: nil).find_by(id: params[:dismissed]) if params[:dismissed]
    @next_routine = Current.user.harness_routines.where(paused_at: nil).order(:next_run_at).first
  end
end
