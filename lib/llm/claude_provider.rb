# frozen_string_literal: true

require "anthropic"
require "base64"

class ClaudeProvider
  def initialize(logger:)
    @client = Anthropic::Client.new
    @logger = logger
  end

  def call(system_prompt:, text:)
    content = [{ type: "text", text: text }]
    do_request(system_prompt, content)
  end

  def call_with_media(system_prompt:, media_bytes:, mime_type:, text:)
    content = []

    if mime_type.start_with?("image/")
      content << {
        type: "image",
        source: { type: "base64", media_type: mime_type, data: Base64.strict_encode64(media_bytes) }
      }
    elsif mime_type == "application/pdf"
      content << {
        type: "document",
        source: { type: "base64", media_type: mime_type, data: Base64.strict_encode64(media_bytes) }
      }
    else
      content << { type: "text", text: "[Documento allegato: #{mime_type}]" }
    end

    content << { type: "text", text: text }
    do_request(system_prompt, content)
  end

  private

  def do_request(system_prompt, content)
    response = @client.messages(
      model: "claude-sonnet-4-20250514",
      max_tokens: 4096,
      system: system_prompt,
      messages: [{ role: "user", content: content }]
    )
    response.dig("content", 0, "text")
  rescue => e
    @logger.error "Claude API error: #{e.message}"
    nil
  end
end
