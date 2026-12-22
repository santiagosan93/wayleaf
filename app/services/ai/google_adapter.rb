require "net/http"

module Ai
  class GoogleAdapter
    ENDPOINT = "https://generativelanguage.googleapis.com/v1beta"
    READ_TIMEOUT = 300
    SAFETY_BLOCKS = %w[ SAFETY PROHIBITED_CONTENT IMAGE_SAFETY IMAGE_PROHIBITED_CONTENT BLOCKLIST SPII ].freeze
    NETWORK_ERRORS = [
      Net::OpenTimeout, Net::ReadTimeout, Net::WriteTimeout, Net::HTTPBadResponse, Net::ProtocolError,
      SocketError, EOFError, IOError, SystemCallError, OpenSSL::SSL::SSLError
    ].freeze

    def text(model:, prompt:, schema:)
      raise Error, "Google adapter only draws images"
    end

    def image(model:, prompt:)
      body = post("models/#{model}:generateContent",
                  contents: [ { parts: [ { text: prompt } ] } ],
                  generationConfig: { responseModalities: [ "IMAGE" ], imageConfig: { aspectRatio: "1:1" } })

      usage = { images: 1, **body.fetch("usageMetadata", {}).slice("promptTokenCount", "candidatesTokenCount").symbolize_keys }
      part = body.dig("candidates", 0, "content", "parts")&.find { |candidate| candidate["inlineData"] }
      return missing_image(body, usage) unless part

      Reply.new(content: Base64.decode64(part["inlineData"]["data"]), usage: usage, content_type: part["inlineData"]["mimeType"])
    end

    private

      def missing_image(body, usage)
        reasons = [ body.dig("candidates", 0, "finishReason"), body.dig("promptFeedback", "blockReason") ].compact
        raise Error, "Google returned no image (#{reasons.presence&.join(", ") || "no reason given"})" if (reasons & SAFETY_BLOCKS).empty?

        Reply.new(content: nil, usage: usage)
      end

      def post(path, payload)
        uri = URI("#{ENDPOINT}/#{path}")
        request = Net::HTTP::Post.new(uri)
        request["x-goog-api-key"] = ENV.fetch("GEMINI_API_KEY")
        request["content-type"] = "application/json"
        request.body = JSON.generate(payload)

        response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, read_timeout: READ_TIMEOUT) { |http| http.request(request) }
        raise Error, "Google returned #{response.code}: #{response.body.to_s.first(300)}" unless response.is_a?(Net::HTTPSuccess)

        JSON.parse(response.body)
      rescue *NETWORK_ERRORS => error
        raise Error, "Google request failed: #{error.class}"
      rescue JSON::ParserError
        raise Error, "Google returned a body that does not parse"
      end
  end
end
