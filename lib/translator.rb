# frozen_string_literal: true

require "logger"

class Translator
  def initialize(llm:, languages:, logger: Logger.new($stdout))
    @llm = llm
    @languages = languages
    @logger = logger
  end

  def translate_text(text)
    @logger.info "Translating text message (#{text.length} chars)"
    @llm.call(system_prompt: system_prompt, text: "Traduci questo messaggio:\n\n#{text}")
  end

  def translate_media(media_bytes, mime_type, caption: nil)
    @logger.info "Translating media (#{mime_type}, #{media_bytes.bytesize} bytes)"
    prompt = "Riassumi il contenuto di questo documento/immagine e traduci il riassunto."
    prompt += "\n\nDidascalia originale: #{caption}" if caption && !caption.empty?
    @llm.call_with_media(system_prompt: system_prompt, media_bytes: media_bytes, mime_type: mime_type, text: prompt)
  end

  private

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
end
