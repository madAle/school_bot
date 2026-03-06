# frozen_string_literal: true

require "sinatra"
require "json"
require "yaml"
require "logger"

require_relative "lib/waha_client"
require_relative "lib/meta_cloud_client"
require_relative "lib/llm/claude_provider"
require_relative "lib/llm/gemini_provider"
require_relative "lib/translator"
require_relative "lib/message_handler"

# Load configuration
CONFIG = YAML.load_file(File.join(__dir__, "config.yml"))
LOGGER = Logger.new($stdout)
LOGGER.level = ENV.fetch("LOG_LEVEL", "INFO")

# WhatsApp provider
WA_PROVIDER = CONFIG.fetch("provider", "waha")
LOGGER.info "Using WhatsApp provider: #{WA_PROVIDER}"

client = case WA_PROVIDER
when "waha"
  WahaClient.new(config: CONFIG, logger: LOGGER)
when "meta_cloud"
  MetaCloudClient.new(config: CONFIG, logger: LOGGER)
else
  raise "Unknown WhatsApp provider: #{WA_PROVIDER}. Use 'waha' or 'meta_cloud'."
end

# LLM provider
LLM_PROVIDER = CONFIG.fetch("llm_provider", "claude")
LOGGER.info "Using LLM provider: #{LLM_PROVIDER}"

llm = case LLM_PROVIDER
when "claude"
  ClaudeProvider.new(logger: LOGGER)
when "gemini"
  GeminiProvider.new(logger: LOGGER)
else
  raise "Unknown LLM provider: #{LLM_PROVIDER}. Use 'claude' or 'gemini'."
end

translator = Translator.new(
  llm: llm,
  languages: CONFIG["languages"],
  logger: LOGGER
)

handler = MessageHandler.new(
  client: client,
  translator: translator,
  config: CONFIG,
  logger: LOGGER
)

# Configure Sinatra
set :port, CONFIG.fetch("server_port", 4567)
set :bind, "0.0.0.0"
set :handler, handler
set :whatsapp_client, client

# Setup session on startup (WAHA needs this; Meta Cloud is a no-op)
Thread.new do
  sleep 2
  begin
    webhook_url = "http://host.docker.internal:#{CONFIG.fetch("server_port", 4567)}/webhook"
    settings.whatsapp_client.setup(webhook_url: webhook_url)
    if WA_PROVIDER == "waha"
      LOGGER.info "Scan QR code at #{CONFIG.dig("waha", "api_url")}/dashboard to connect WhatsApp"
    end
  rescue => e
    LOGGER.error "Failed to setup WhatsApp session: #{e.message}"
  end
end

# Webhook verification (Meta Cloud API sends GET to verify the endpoint)
get "/webhook" do
  if settings.whatsapp_client.verify_webhook?(params)
    LOGGER.info "Webhook verified successfully"
    status 200
    content_type :text
    settings.whatsapp_client.webhook_challenge(params)
  else
    status 403
    "Forbidden"
  end
end

# Webhook endpoint - receives messages from WAHA or Meta Cloud
post "/webhook" do
  request.body.rewind
  body = JSON.parse(request.body.read)
  LOGGER.debug "Webhook received: #{body}"

  Thread.new { settings.handler.handle(body) }

  status 200
  content_type :json
  { status: "ok" }.to_json
end

# Health check
get "/health" do
  content_type :json
  { status: "ok", whatsapp: WA_PROVIDER, llm: LLM_PROVIDER, timestamp: Time.now.iso8601 }.to_json
end

LOGGER.info "School Bot starting on port #{CONFIG.fetch("server_port", 4567)}"
