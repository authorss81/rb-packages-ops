# ai_guardrail_pii

AI/LLM PII detector and reversible redactor written in pure Redblue.

## Features

- Detects: `EMAIL`, `PHONE`, `IPV4`, `SSN`, `CREDIT_CARD` (with Luhn checksum verification), `JWT`, and `API_KEY` (`sk-...`, `ghp_...`, `AKIA...`, `AIza...`, `xoxb-...`)
- Span overlap resolution preferring higher-specificity / longer matches
- Configurable redaction modes: `vault` (`[EMAIL_1]`), `mask` (`a***@b.com`), and `category` (`[REDACTED:EMAIL]`)
- Reversible vault map: `redact(text, opts)` and `restore(redacted_text, vault)`
- Audit summary & compliance check (`audit(text)`)
