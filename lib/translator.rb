# frozen_string_literal: true

require "anthropic"
require "base64"
require "logger"

class Translator
  def initialize(languages:, logger: Logger.new($stdout))
    @client = Anthropic::Client.new
    @languages = languages
    @logger = logger
  end

  def translate_text(text)
    @logger.info "Translating text message (#{text.length} chars)"
    call_claude(text_content(text))
  end

  def translate_media(media_bytes, mime_type, caption: nil)
    @logger.info "Translating media (#{mime_type}, #{media_bytes.bytesize} bytes)"
    content = media_content(media_bytes, mime_type, caption)
    call_claude(content)
  end

  private

  def call_claude(content)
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

  def system_prompt
    lang_list = @languages.map { |l| "#{l["flag"]} #{l["name"]} (#{l["code"]})" }.join(", ")

    <<~PROMPT
      Sei un traduttore per un gruppo WhatsApp scolastico. Il tuo compito è tradurre i messaggi nelle seguenti lingue: #{lang_list}.

      Regole:
      - Traduci il messaggio in TUTTE le lingue indicate, anche se il messaggio originale è già in una di esse.
      - Usa un linguaggio semplice e chiaro, adatto a genitori che potrebbero non avere un livello avanzato di istruzione.
      - Se il contenuto è un documento o un'immagine, fai prima un riassunto chiaro e conciso, poi traduci il riassunto.
      - Se il messaggio contiene date, orari o informazioni pratiche, mettile in evidenza.
      - NON aggiungere commenti o spiegazioni tue. Fornisci solo le traduzioni.

      Formato di output (usa esattamente questo formato):
      #{@languages.map { |l| "#{l["flag"]} *#{l["name"]}:*\n[traduzione]" }.join("\n\n")}
    PROMPT
  end

  def text_content(text)
    [{ type: "text", text: "Traduci questo messaggio:\n\n#{text}" }]
  end

  def media_content(media_bytes, mime_type, caption)
    content = []

    if mime_type.start_with?("image/")
      content << {
        type: "image",
        source: {
          type: "base64",
          media_type: mime_type,
          data: Base64.strict_encode64(media_bytes)
        }
      }
    elsif mime_type == "application/pdf"
      content << {
        type: "document",
        source: {
          type: "base64",
          media_type: mime_type,
          data: Base64.strict_encode64(media_bytes)
        }
      }
    else
      content << {
        type: "text",
        text: "[Documento allegato: #{mime_type}]"
      }
    end

    prompt = "Riassumi il contenuto di questo documento/immagine e traduci il riassunto."
    prompt += "\n\nDidascalia originale: #{caption}" if caption && !caption.empty?
    content << { type: "text", text: prompt }

    content
  end
end
