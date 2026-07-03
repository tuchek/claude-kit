---
name: translate
description: Detect untranslated strings in Localizable.xcstrings and generate translations for all supported languages
user_invocable: true
---

# Translate Strings

[kit: iOS String Catalog projects only — delete otherwise. The language list, tone rules, and product context below are the Pulse originals: rewrite them for this product at setup, and adjust the language list in `scripts/translate.py` to match.]

Translate missing strings in `Localizable.xcstrings` for all supported languages: Serbian Latin (sr-Latn), Hungarian (hu), Croatian (hr), and Ruthenian (rue).

## Step 1: Extract

Run the extract command to get the list of strings needing translation:

```bash
python3 scripts/translate.py extract 2>/dev/null
```

This outputs a JSON array of objects with `key` (the English string) and `missing` (list of language codes needing translation).

Also run stats to show current coverage:

```bash
python3 scripts/translate.py stats
```

Report the count to the user: "Found X strings needing translation across Y languages."

If there are 0 strings, report "All strings are translated!" and stop.

## Step 2: Translate

### Batching Strategy

- **≤80 strings**: Translate all in one pass (no sub-agents).
- **>80 strings**: Split into batches of ~50 strings. Launch parallel sub-agents (general-purpose type), each translating one batch. Each agent writes its output to a temp file at `/tmp/translate_batch_N.json`.

### Translation Instructions

For each string, generate translations for ALL languages listed in its `missing` array. Output as a JSON object:

```json
{
  "English key here": {
    "sr-Latn": "Serbian Latin translation",
    "hu": "Hungarian translation",
    "hr": "Croatian translation",
    "rue": "Ruthenian translation"
  }
}
```

**Translation rules — follow these exactly:**

1. **Context**: [kit: one sentence about the product and audience — drives tone] Translations should feel natural for a local audience — casual, friendly, not overly formal.
2. **Format specifiers**: Preserve `%@`, `%lld`, `%1$@`, `%2$lld` etc. EXACTLY as they appear in the English key. These are placeholders that get filled at runtime. Never translate them.
3. **Consistency**: Use the same term for the same concept across all strings.
4. **Brevity**: UI strings should be concise. Don't over-translate — if the English is short, keep translations short.
5. **Tone**: Match the tone of existing translations in the app. Preserve humor where the English is playful.
6. **Only translate missing languages**: If a string's `missing` array only lists `["hu", "rue"]`, only provide `hu` and `rue` translations — not all 4.

[kit: add language-specific rules here — script choices, register, near-language distinctions. Pulse examples: sr-Latn uses Latin script, not Cyrillic; rue is Pannonian Rusyn in Cyrillic; Croatian and Serbian must stay distinct ("tjedan" vs "nedelja").]

### Sub-Agent Prompt Template (for batches >80)

When launching sub-agents, use this prompt:

> You are translating UI strings for [kit: product one-liner] into multiple languages.
>
> Target languages: [kit: list them, with script notes].
>
> Rules:
> - Preserve format specifiers (%@, %lld, %1$@, etc.) exactly
> - Keep translations concise (UI strings)
> - Casual, friendly tone
> - Only translate the languages listed in each string's "missing" array
>
> Here are the strings to translate (JSON):
> ```json
> [paste batch here]
> ```
>
> Output ONLY a valid JSON object mapping each English key to an object of {language_code: translation}. No markdown, no explanation — just the JSON. Write the result to: /tmp/translate_batch_N.json

## Step 3: Merge

After all translations are generated, merge them into xcstrings:

```bash
python3 scripts/translate.py merge /tmp/translate_batch_0.json
python3 scripts/translate.py merge /tmp/translate_batch_1.json
# ... for each batch file
```

If translating inline (≤80 strings), write the single translations JSON to `/tmp/translations.json` and merge:

```bash
python3 scripts/translate.py merge /tmp/translations.json
```

Never edit xcstrings with manual JSON dumps — always go through `scripts/translate.py merge`.

## Step 4: Verify & Report

Run stats again:

```bash
python3 scripts/translate.py stats
```

Report the before/after coverage to the user.

Then show a sample of 5 translated strings (pick varied ones — short UI labels, longer sentences, format strings) so the user can spot-check quality.

## Step 5: Push (only with --push)

Default: do NOT commit — let the user review the xcstrings diff first.

If invoked as `/translate --push` (or the user asks to push the localization changes afterward):

1. Commit the xcstrings file as `chore: add missing translations`
2. Push to the current branch (`git push`, or `git push -u origin HEAD` if no upstream)
3. Report the commit and branch — still show the 5 sample strings so quality can be spot-checked post-push
