require "net/http"

module Ai
  class GoogleAdapter
    ENDPOINT = "https://generativelanguage.googleapis.com/v1beta"
    READ_TIMEOUT = 300

    def text(model:, prompt:, schema:)
      raise Error, "Google adapter only draws images"
    end

    def image(model:, prompt:)
      body = post("models/#{model}:generateContent",
                  contents: [ { parts: [ { text: prompt } ] } ],
                  generationConfig: { responseModalities: [ "IMAGE" ], imageConfig: { aspectRatio: "1:1" } })

      usage = { images: 1, **body.fetch("usageMetadata", {}).slice("promptTokenCount", "candidatesTokenCount").symbolize_keys }
      part = body.dig("candidates", 0, "content", "parts")&.find { |candidate| candidate["inlineData"] }
      return Reply.new(content: nil, usage: usage) unless part

      Reply.new(content: Base64.decode64(part["inlineData"]["data"]), usage: usage)
    end

    private

      def post(path, payload)
        uri = URI("#{ENDPOINT}/#{path}")
        request = Net::HTTP::Post.new(uri)
        request["x-goog-api-key"] = ENV.fetch("GEMINI_API_KEY")
        request["content-type"] = "application/json"
        request.body = JSON.generate(payload)

        response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, read_timeout: READ_TIMEOUT) { |http| http.request(request) }
        raise Error, "Google returned #{response.code}: #{response.body.to_s.first(300)}" unless response.is_a?(Net::HTTPSuccess)

        JSON.parse(response.body)
      end
  end
end
