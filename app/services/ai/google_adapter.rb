require "net/http"

module Ai
  class GoogleAdapter
    ENDPOINT = "https://generativelanguage.googleapis.com/v1beta"
    READ_TIMEOUT = 300
    BUSY_STATUSES = /\A(408|429|5\d\d)\z/
    OUT_OF_SERVICE_STATUSES = %w[ 401 403 ].freeze
    ACCOUNT_REASONS = /API_KEY_INVALID|FAILED_PRECONDITION/
    NO_CREDIT_429 = /exceeded its monthly spending cap|prepayment credits are depleted/i
    NETWORK_ERRORS = [
      Net::OpenTimeout, Net::ReadTimeout, Net::WriteTimeout, Net::HTTPBadResponse, Net::ProtocolError,
      SocketError, EOFError, IOError, SystemCallError, OpenSSL::SSL::SSLError
    ].freeze

    def text(model:, prompt:, schema:)
      raise Error, "Google adapter only draws images"
    end

    def image(model:, prompt:, references: [])
      parts = references.map { |reference| { inlineData: { mimeType: reference.content_type, data: Base64.strict_encode64(reference.bytes) } } }
      body = post("models/#{model}:generateContent",
                  contents: [ { parts: parts + [ { text: prompt } ] } ],
                  generationConfig: { responseModalities: [ "IMAGE" ], imageConfig: { aspectRatio: "1:1" } })

      usage = { images: 1, **body.fetch("usageMetadata", {}).slice("promptTokenCount", "candidatesTokenCount").symbolize_keys }
      part = body.dig("candidates", 0, "content", "parts")&.find { |candidate| candidate["inlineData"] }
      return Reply.new(content: nil, usage: usage) unless part

      Reply.new(content: Base64.decode64(part["inlineData"]["data"]), usage: usage, content_type: part["inlineData"]["mimeType"])
    end

    private

      def post(path, payload)
        uri = URI("#{ENDPOINT}/#{path}")
        request = Net::HTTP::Post.new(uri)
        request["x-goog-api-key"] = ENV.fetch("GEMINI_API_KEY")
        request["content-type"] = "application/json"
        request.body = JSON.generate(payload)

        response = Timeout.timeout(READ_TIMEOUT + 30, Net::ReadTimeout) do
          Net::HTTP.start(uri.host, uri.port, use_ssl: true, read_timeout: READ_TIMEOUT) { |http| http.request(request) }
        end

        failed(response) unless response.is_a?(Net::HTTPSuccess)

        JSON.parse(response.body)
      rescue *NETWORK_ERRORS => error
        raise Unavailable, "Google request failed: #{error.class}"
      rescue JSON::ParserError
        raise Error, "Google returned a body that does not parse"
      end

      def failed(response)
        status, body = response.code, response.body.to_s
        message = "Google returned #{status}: #{body.first(300)}"
        raise OutOfCredit.new(message, model: "image") if out_of_credit?(status, body)

        raise error_for(status, body), message
      end

      def out_of_credit?(status, body)
        status == "402" || (status == "429" && body.match?(NO_CREDIT_429))
      end

      def error_for(status, body)
        return OutOfService if OUT_OF_SERVICE_STATUSES.include?(status) || (status == "400" && body.match?(ACCOUNT_REASONS))

        status.match?(BUSY_STATUSES) ? Unavailable : Error
      end
  end
end
