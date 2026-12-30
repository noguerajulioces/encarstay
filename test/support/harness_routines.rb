module HarnessRoutines
  private
    def connected_bot(role = "research", user: users(:admin))
      @credential ||= Harness::Credential.create!(provider: "anthropic", name: "Editorial", api_key: "local-test")
      bot = Harness::Bot.team_for(user).find { |candidate| candidate.role == role }
      bot.update!(credential: @credential, model_id: "claude-sonnet-5-6") unless bot.configured?
      bot
    end

    def routine(role = "research", user: users(:admin), **fields)
      user.harness_routines.create!(name: "Eventos de la semana", prompt: "Buscá eventos.", days: [ 1 ], hour: 7,
        bot: connected_bot(role, user:), **fields)
    end

    def deliver(routine, *proposals, answer: "Listo", kind: nil)
      turn = routine.run_now!
      turn.update!(status: :completed, answer:)
      kind ||= Array(Harness::Proposal::KINDS.fetch(turn.role)).first
      turn.keep(proposals.map { |data| { kind:, data: } })
      turn
    end

    def event_data(**fields)
      { "title" => "Festival del río", "starts_at" => "2027-02-12T19:00:00-03:00", "address" => "Playa San José",
        "summary" => "Música en vivo.", "description" => "Un encuentro junto al Paraná.",
        "source_url" => "https://agenda.example.org/febrero", "source_title" => "Agenda municipal" }.merge(fields.stringify_keys)
    end

    def attraction_data(**fields)
      { "title" => "Molino de Hohenau", "area" => "Hohenau", "address" => "Ruta 6, km 38", "summary" => "Un molino histórico.",
        "description" => "Se visita de mañana.", "source_url" => "https://turismo.example.org/molino",
        "source_title" => "Turismo de Itapúa" }.merge(fields.stringify_keys)
    end

    def article_data(**fields)
      { "title" => "Tres días en Encarnación", "excerpt" => "A pie y en colectivo.", "body" => "Primer día.",
        "meta_description" => "Un recorrido de tres días." }.merge(fields.stringify_keys)
    end
end
