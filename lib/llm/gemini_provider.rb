# frozen_string_literal: true

require "gemini-ai"
require "base64"

class GeminiProvider
  def initialize(logger:)
    @client = Gemini.new(
      credentials: {
        service: "generative-language-api",
        api_key: ENV.fetch("GEMINI_API_KEY")
      },
      options: { model: "gemini-2.0-flash", server_sent_events: true }
    )
    @logger = logger
  end

  def call(system_prompt:, text:)
    result = @client.stream_generate_content({
      system_instruction: { parts: { text: system_prompt } },
      contents: { role: "user", parts: { text: text } }
    })
    extract_text(result)
  rescue => e
    @logger.error "Gemini API error: #{e.message}"
    nil
  end

  def call_with_media(system_prompt:, media_bytes:, mime_type:, text:)
    parts = [
      { text: text },
      { inline_data: { mime_type: mime_type, data: Base64.strict_encode64(media_bytes) } }
    ]

    result = @client.stream_generate_content({
      system_instruction: { parts: { text: system_prompt } },
      contents: { role: "user", parts: parts }
    })
    extract_text(result)
  rescue => e
    @logger.error "Gemini API error: #{e.message}"
    nil
  end

  private

  def extract_text(result)
    result.filter_map { |r| r.dig("candidates", 0, "content", "parts", 0, "text") }.join
  end
end
