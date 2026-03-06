# School Bot - WhatsApp Translation Bot

Bot per gruppo WhatsApp scolastico che traduce automaticamente i messaggi dei contatti autorizzati in **Italiano**, **Arabo Standard Moderno** e **Urdu**.

## Requisiti

- Ruby 3.x
- Docker e Docker Compose
- API key Anthropic (Claude)

## Setup

### 1. Installa le dipendenze Ruby

```bash
bundle install
```

### 2. Configura le variabili d'ambiente

```bash
export ANTHROPIC_API_KEY="sk-ant-..."
```

### 3. Modifica `config.yml`

- Inserisci l'ID del gruppo WhatsApp in `group_id`
- Aggiungi i numeri autorizzati in `authorized_contacts` (formato: `39XXXXXXXXXX@c.us`)

> Per trovare l'ID del gruppo, avvia il bot con `LOG_LEVEL=DEBUG` e invia un messaggio nel gruppo: l'ID apparirà nei log.

### 4. Avvia WAHA

```bash
docker-compose up -d
```

### 5. Collega WhatsApp

Apri http://localhost:3000/dashboard e scansiona il QR code con WhatsApp sul telefono.

### 6. Avvia il bot

```bash
ruby app.rb
```

## Come funziona

1. Un contatto autorizzato (es. una maestra) invia un messaggio nel gruppo
2. WAHA riceve il messaggio e lo inoltra al bot via webhook
3. Il bot verifica che il mittente sia nella lista autorizzati
4. Il messaggio viene inviato a Claude API per la traduzione
5. Le traduzioni vengono inviate nel gruppo

## Esempio di output

```
📚 *Traduzione / Translation*

🇮🇹 *Italiano:*
Domani non c'è scuola per lo sciopero dei trasporti.

🇸🇦 *العربية:*
غداً لا توجد مدرسة بسبب إضراب وسائل النقل.

🇵🇰 *اردو:*
کل ٹرانسپورٹ کی ہڑتال کی وجہ سے سکول نہیں ہوگا۔
```

## Note

- Il bot traduce solo i messaggi dei contatti nella lista `authorized_contacts`
- Supporta testo, immagini e PDF
- Per documenti e immagini, il bot fa prima un riassunto e poi lo traduce
- WAHA usa WhatsApp Web: il telefono deve rimanere connesso a internet
