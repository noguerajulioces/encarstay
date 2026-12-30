class Harness::PlausibleConnectionsController < Harness::BaseController
  def new
  end

  def create
    Harness::MetricSource.connect!("plausible", secret: params.expect(:api_key))
    redirect_to harness_credentials_path(anchor: "mediciones"), notice: "Plausible conectado. SEO ya puede usar las visitas.", status: :see_other
  rescue Harness::Metrics::Error, ActiveRecord::RecordNotUnique => error
    @error = error.is_a?(Harness::Metrics::Error) ? error.message : "Otra persona conectó Plausible recién. Recargá la página."
    render :new, status: :unprocessable_entity
  end

  def destroy
    Harness::MetricSource.where(name: "plausible").destroy_all
    redirect_to harness_credentials_path(anchor: "mediciones"),
      notice: "Desconectaste Plausible. Para invalidar la clave, eliminala también en Plausible.", status: :see_other
  end
end
