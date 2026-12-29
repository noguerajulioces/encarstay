class Harness::ConversationsController < Harness::BaseController
  def index
    @page = [ params[:page].to_s.to_i, 1 ].max
    @conversations = conversations.offset((@page - 1) * 30).limit(31).to_a
  end

  def show
    open_chat(params[:id])
  end

  def destroy
    conversations.find(params[:id]).destroy!
    redirect_to harness_root_path, notice: "Se eliminó la conversación.", status: :see_other
  end
end
