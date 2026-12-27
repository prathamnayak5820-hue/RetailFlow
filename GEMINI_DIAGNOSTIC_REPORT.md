# RetailFlow Gemini Diagnostic Report

## Root cause

The deterministic database queries were working. Fallback happened after intent classification, for two separate reasons:

1. The configured default `gemini-3.6-flash` was accepted by Gemini's model metadata endpoint, but real generation requests returned `504 DEADLINE_EXCEEDED` before a business tool ran. The service previously caught every SDK exception and returned `None` without logging it, so the route silently selected its deterministic answer.
2. General wording such as “How is my business performing overall?” did not match the deterministic intent phrase list. The route returned `intent=unsupported` and skipped Gemini entirely.

The old request also used automatic function calling via `models.generate_content`. The SDK logged that this direct AFC path is not recommended and advises using `Chat.send_message`. That warning did not itself prove the cause of the 504, but the integration now uses the recommended chat path.

## Conditions that return deterministic fallback

- `GEMINI_API_KEY` is missing or blank.
- SDK import, client initialization, Gemini request, or a business-tool call raises an exception.
- Gemini returns without calling a registered business tool, or returns an empty response.
- The deterministic intent gate classifies the question as unsupported; Gemini is skipped in that case.
- The generated text introduces a numeric claim not present in the deterministic database answer.

A database query failure is handled separately as HTTP 503, rather than as a successful fallback response.

## Changes made

- Changed the default model to `gemini-3.5-flash-lite`, which completed a real text generation request successfully. `GEMINI_MODEL` can still override the default.
- Switched tool calling to `client.chats.create(...).send_message(...)` and set an explicit 60,000 ms request timeout.
- Added redacted stage diagnostics for missing keys, SDK/client setup, request/tool execution, missing tool calls, empty answers, unsupported intent, and rejected numeric claims. Logs include model, stage, exception type, safe error message, tool names, and response lengths. They do not include the question, business values, or credentials.
- Expanded deterministic intent recognition for general business-performance wording. These questions return the existing database-backed summary and expose the existing `get_business_performance` tool to Gemini.
- Kept the deterministic fallback and response fields unchanged; the `mode` field continues to distinguish Gemini from fallback responses.
- Isolated the automated tests from `.env` credentials so they do not make accidental live calls.

## Live verification

All live checks used the configured backend key and PostgreSQL; no mocked response was used for these checks. The key was checked for presence but never printed.

- `GEMINI_API_KEY` loaded: yes.
- PostgreSQL `SELECT 1`: succeeded.
- `gemini-3.6-flash` model metadata lookup: succeeded (`models/gemini-3.6-flash`). Generation on that model returned `504 DEADLINE_EXCEEDED` with “Deadline expired before operation could complete.”
- `gemini-3.5-flash-lite` real text generation: succeeded with `Gemini live check succeeded.`
- Real `POST /assistant/query` with “How is my business performing overall?”: HTTP 200, `intent=business_summary`, `data_source=postgresql`, `mode=gemini`.
- Live logs confirmed eight fixed tool definitions were offered, Gemini called `get_business_performance`, the tool returned its database result, and Gemini completed the follow-up response. The API answer included the verified database summary.
- Real assistant requests for revenue and best sellers each returned `mode=gemini` after their respective tools (`get_revenue` and `get_best_selling_products`) ran.
- The first live expenses request received a temporary `503 UNAVAILABLE` stating that the model was experiencing high demand. Retrying the same question succeeded with `mode=gemini` after `get_expenses` ran.

## Automated test results

Backend unittest suite: **15 tests passed**. Coverage includes the original backend tests, database-tool values, general performance phrasing, unsupported questions, missing-key fallback, provider failure fallback, secret redaction, and verified-figure protection.

## Remaining issue

Gemini can still return transient provider errors such as `504 DEADLINE_EXCEEDED` or `503 UNAVAILABLE`. The service now logs the exact stage and sanitized provider error and returns the deterministic database answer. The old `gemini-3.6-flash` ID exists, but its generation request timed out in this environment; the tested default is the responsive `gemini-3.5-flash-lite`. If `GEMINI_MODEL` is explicitly set to another model, that override takes precedence. No model override was configured during these live checks.
