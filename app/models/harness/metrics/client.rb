require "net/http"

class Harness::Metrics::Client
  def initialize(http: Net::HTTP)
    @http = http
  end

  private
    def connect(host, port, use_ssl:, &)
      @http.start(host, port, use_ssl:, open_timeout: 5, read_timeout: 15, &)
    rescue Timeout::Error, SocketError, EOFError, SystemCallError, OpenSSL::SSL::SSLError, Net::ProtocolError
      raise Harness::Metrics::Error, "#{self.class::NAME} no respondió. Volvé a intentar en unos minutos.", cause: nil
    end

    def parse(response)
      reject(response) unless response.code == "200"
      JSON.parse(response.body)
    rescue JSON::ParserError
      raise Harness::Metrics::Error, "#{self.class::NAME} envió una respuesta que no se pudo leer.", cause: nil
    end
end
