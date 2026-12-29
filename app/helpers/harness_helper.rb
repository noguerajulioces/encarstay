module HarnessHelper
  PROFILES = {
    "research" => {
      label: "Eventos y fuentes", heading: "¿Qué pasa en Encarnación?",
      description: "Busco próximos eventos en la web y preparo fichas para la guía de la ciudad.",
      prompts: [
        "Buscá eventos para este fin de semana y verificá fechas y lugares.",
        "Investigá los próximos conciertos en la Costanera.",
        "Buscá actividades para familias durante los próximos 30 días."
      ]
    },
    "writing" => {
      label: "Artículos del blog", heading: "¿Sobre qué escribimos?",
      description: "Preparo artículos para viajeros a partir de un evento, tus notas o lo que ya conversamos.",
      prompts: [
        "Escribí una guía para quienes vienen por primera vez a Encarnación.",
        "Proponé tres enfoques para una nota sobre la playa San José.",
        "Convertí el evento seleccionado en un artículo para el blog."
      ]
    },
    "seo" => {
      label: "Visibilidad en buscadores", heading: "¿Qué querés posicionar?",
      description: "Reviso la portada, los alojamientos, el blog y la guía para ayudarte a aparecer en buscadores y respuestas de IA.",
      prompts: [
        "Revisá el sitio y priorizá tres mejoras con ejemplos concretos.",
        "¿Qué preguntas de los viajeros todavía faltan por responder?",
        "Mejorá el extracto y la metadescripción del artículo seleccionado."
      ]
    },
    "assistant" => {
      label: "Asistente de texto", heading: "¿En qué te ayudo?",
      description: "Trabajo con tus mensajes y las instrucciones que me diste. Solo puedo responder en el chat.",
      prompts: [ "Contame qué podés hacer y qué datos necesitás para empezar." ]
    }
  }.freeze

  def chat_path(bot, proposal: nil)
    return harness_root_path(bot: bot.key) unless @conversation&.persisted?

    if proposal&.for_bot?(bot)
      harness_conversation_path(@conversation, bot: bot.key, proposal_id: proposal.id, anchor: dom_id(proposal))
    else
      harness_conversation_path(@conversation, bot: bot.key)
    end
  end

  def bot_icon(role)
    work_icon({ "research" => :calendar, "writing" => :article, "seo" => :trend }.fetch(role, :chat))
  end

  def provider_name(credential)
    Harness::Provider.fetch(credential.provider).name
  end

  def credential_options
    credentials.map do |credential|
      provider = Harness::Provider.fetch(credential.provider)
      [ "#{credential.name} · #{provider.name}", credential.selection_token,
        { data: { provider: provider.id, models: provider.models, search: provider.web_search? } } ]
    end
  end

  def article_options(posts = Post.select(:id, :title_es, :published).order(:published, updated_at: :desc))
    choices = posts.map do |post|
      [ "#{post.published? ? 'Publicado' : 'Borrador'} · #{post.title_es}", post.id, { id: dom_id(post, :choice) } ]
    end
    options_for_select(choices, params[:post_id])
  end

  def proposal_prompt(proposal)
    if proposal.kind == "event"
      "Escribí un artículo sobre este evento para quienes visitan Encarnación. Usá los datos de la ficha y mencioná la fuente."
    else
      "Revisá este artículo para buscadores y respuestas de IA. Proponé un extracto y una metadescripción."
    end
  end
end
