# frozen_string_literal: true

require "faraday"
require "json"
require "logger"

class MetaCloudClient
  BASE_URL = "https://graph.facebook.com"

  def initialize(config:, logger: Logger.new($stdout))
    meta = config["meta_cloud"]
    @phone_number_id = meta["phone_number_id"]
    @verify_token = meta["verify_token"]
    @api_version = meta.fetch("api_version", "v21.0")
    @access_token = ENV.fetch("WHATSAPP_ACCESS_TOKEN")
    @logger = logger

    @conn = Faraday.new(url: BASE_URL) do |f|
      f.request :json
      f.response :json
      f.response :raise_error
      f.headers["Authorization"] = "Bearer #{@access_token}"
    end
  end

  def setup(webhook_url:)
    # Webhook is configured in Meta Developer Dashboard, not programmatically
    @logger.info "Meta Cloud API: webhook must be configured in Meta Developer Dashboard"
    @logger.info "Use verify_token: '#{@verify_token}' when registering the webhook URL"
  end

  def send_message(chat_id:, text:)
    @logger.info "Sending message to #{chat_id} (#{text.length} chars)"
    @conn.post("/#{@api_version}/#{@phone_number_id}/messages", {
      messaging_product: "whatsapp",
      to: chat_id,
      type: "text",
      text: { body: text }
    })
  end

  def download_media(media_id)
    @logger.info "Downloading media #{media_id}"

    # Step 1: get media URL
    meta = @conn.get("/#{@api_version}/#{media_id}").body
    media_url = meta["url"]

    # Step 2: download binary content
    response = Faraday.get(media_url) do |req|
      req.headers["Authorization"] = "Bearer #{@access_token}"
    end
    response.body
  end

  def parse_webhook(raw_body)
    return nil unless raw_body["object"] == "whatsapp_business_account"

    entry = raw_body.dig("entry", 0, "changes", 0, "value")
    return nil unless entry

    message = entry.dig("messages", 0)
    return nil unless message

    sender = message["from"]
    msg_type = message["type"]

    has_media = %w[image document video audio].include?(msg_type)
    media_obj = has_media ? message[msg_type] : nil

    {
      sender: sender,
      chat_id: sender, # Meta Cloud API: reply to sender
      body: has_media ? (media_obj&.dig("caption") || "") : message.dig("text", "body"),
      has_media: has_media,
      media_ref: media_obj&.dig("id"),
      mime_type: media_obj&.dig("mime_type"),
      from_me: false
    }
  end

  def verify_webhook?(params)
    mode = params["hub.mode"]
    token = params["hub.verify_token"]
    mode == "subscribe" && token == @verify_token
  end

  def webhook_challenge(params)
    params["hub.challenge"]
  end
end
