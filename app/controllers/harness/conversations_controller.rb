class Harness::ConversationsController < Harness::BaseController
  def index
    @page = [ params[:page].to_s.to_i, 1 ].max
    @conversations = conversations.offset((@page - 1) * 30).limit(31).to_a
  end

  def show
    open_chat(params[:id])
  end

  def search
    query = params.permit(:query)[:query].to_s.strip.first(120)
    matches = conversations
    if query.present?
      text = "%#{ActiveRecord::Base.sanitize_sql_like(query, "!")}%"
      messages = turns.where("prompt LIKE :text ESCAPE '!' OR answer LIKE :text ESCAPE '!'", text:)
      matches = matches.where("title LIKE ? ESCAPE '!'", text).or(matches.where(id: messages.select(:conversation_id)))
    end
    render partial: "harness/conversations/results", locals: { results: matches.limit(30) }
  end

  def destroy
    conversations.find(params[:id]).destroy!
    redirect_to harness_root_path, notice: "Se eliminó la conversación.", status: :see_other
  end
end
