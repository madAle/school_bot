# frozen_string_literal: true

require "logger"

class MessageHandler
  def initialize(client:, translator:, config:, logger: Logger.new($stdout))
    @client = client
    @translator = translator
    @group_id = config["group_id"]
    @authorized_contacts = config["authorized_contacts"] || []
    @logger = logger
  end

  def handle(raw_event)
    parsed = @client.parse_webhook(raw_event)
    return unless parsed

    sender = parsed[:sender]
    chat_id = parsed[:chat_id]

    @logger.info "Message from #{sender} in #{chat_id}"

    # Verifica che il messaggio sia nel gruppo corretto
    unless chat_id == @group_id
      @logger.debug "Ignoring message from chat #{chat_id} (not target group)"
      return
    end

    # Verifica che il mittente sia autorizzato
    unless @authorized_contacts.include?(sender)
      @logger.debug "Ignoring message from unauthorized sender #{sender}"
      return
    end

    @logger.info "Processing authorized message from #{sender}"

    translation = if parsed[:has_media] && parsed[:media_ref]
      handle_media(parsed)
    else
      handle_text(parsed[:body])
    end

    if translation
      formatted = format_response(translation)
      @client.send_message(chat_id: @group_id, text: formatted)
      @logger.info "Translation sent to group"
    else
      @logger.warn "No translation produced"
    end
  rescue => e
    @logger.error "Error handling message: #{e.message}\n#{e.backtrace&.first(5)&.join("\n")}"
  end

  private

  def handle_text(body)
    return nil if body.nil? || body.strip.empty?
    @translator.translate_text(body)
  end

  def handle_media(parsed)
    media_bytes = @client.download_media(parsed[:media_ref])
    @translator.translate_media(media_bytes, parsed[:mime_type], caption: parsed[:body])
  end

  def format_response(translation)
    "📚 *Traduzione / Translation*\n\n#{translation}"
  end
end
