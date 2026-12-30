class Harness::CredentialsController < Harness::BaseController
  before_action :set_credential, only: %i[ edit update destroy ]
  before_action :set_bot, only: %i[ new create ], if: -> { params[:bot].present? }

  def index
    @metric_sources = Harness::MetricSource.all.index_by(&:name)
  end

  def new
    @credential = Harness::Credential.new(provider: "anthropic")
  end

  def create
    @credential = Harness::Credential.new(params.expect(credential: %i[ name provider api_key ]))
    @credential.save!
    if @bot
      redirect_to edit_harness_bot_configuration_path(@bot.key, credential_id: @credential.id), status: :see_other
    else
      redirect_to harness_credentials_path, notice: "Guardaste la clave. Ya podés elegirla en tus bots.", status: :see_other
    end
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
    @credential.errors.add(:name, :taken) if @credential.errors.empty?
    render :new, status: :unprocessable_entity
  end

  def edit
  end

  def update
    @credential.api_key = params.expect(credential: [ :api_key ])[:api_key]
    @credential.save!
    redirect_to harness_credentials_path, notice: "Se reemplazó la clave para todo el equipo.", status: :see_other
  rescue ActiveRecord::RecordInvalid
    render :edit, status: :unprocessable_entity
  end

  def destroy
    @credential.revoke!
    redirect_to harness_credentials_path, notice: "Se eliminó la clave para todo el equipo.", status: :see_other
  end

  rescue_from ActiveRecord::StaleObjectError do
    redirect_to harness_credentials_path, alert: "Otra persona modificó la clave. Revisá los cambios.", status: :see_other
  end

  private
    def set_bot
      @bot = find_bot(params.expect(:bot))
    end

    def set_credential
      @credential = Harness::Credential.active.find(params[:id])
      return if action_name == "edit"
      raise ActiveRecord::StaleObjectError unless params[:lock_version].to_s == @credential.lock_version.to_s
    end
end
