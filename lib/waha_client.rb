# frozen_string_literal: true

require "faraday"
require "json"
require "logger"

class WahaClient
  def initialize(config:, logger: Logger.new($stdout))
    @api_url = config.dig("waha", "api_url")
    @session_name = config.dig("waha", "session_name")
    @logger = logger
    @conn = Faraday.new(url: @api_url) do |f|
      f.request :json
      f.response :json
      f.response :raise_error
    end
  end

  def setup(webhook_url:)
    @logger.info "Starting WAHA session '#{@session_name}' with webhook #{webhook_url}"
    @conn.post("/api/sessions", {
      name: @session_name,
      start: true,
      config: {
        webhooks: [
          { url: webhook_url, events: ["message"] }
        ]
      }
    })
  rescue Faraday::ConflictError
    @logger.info "Session '#{@session_name}' already exists, updating webhook..."
    @conn.put("/api/sessions/#{@session_name}", {
      config: {
        webhooks: [
          { url: webhook_url, events: ["message"] }
        ]
      }
    })
  end

  def send_message(chat_id:, text:)
    @logger.info "Sending message to #{chat_id} (#{text.length} chars)"
    @conn.post("/api/sendText", {
      session: @session_name,
      chatId: chat_id,
      text: text
    })
  end

  def download_media(media_url)
    @logger.info "Downloading media from #{media_url}"
    Faraday.get(media_url).body
  end

  def parse_webhook(raw_body)
    return nil unless raw_body["event"] == "message"

    payload = raw_body["payload"]
    return nil unless payload
    return nil if payload["fromMe"]

    sender = payload.dig("_data", "author") || payload["from"]
    # Normalize: strip @c.us suffix to match config format
    sender = sender.sub(/@c\.us\z/, "") if sender

    {
      sender: sender,
      chat_id: payload["to"] || payload["from"],
      body: payload["body"],
      has_media: payload["hasMedia"] && payload["media"],
      media_ref: payload.dig("media", "url"),
      mime_type: payload.dig("media", "mimetype"),
      from_me: payload["fromMe"]
    }
  end

  # WAHA does not use Meta-style webhook verification
  def verify_webhook?(params)
    false
  end
end
