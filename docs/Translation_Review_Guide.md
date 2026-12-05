# Translation review guide

Status: **every non-English file in `mobile/assets/lang/` is an unreviewed draft.** Do not call any of them reviewed until a
native speaker, ideally someone who works with survivors, has gone through this list and `"reviewed"` has been changed by hand.

Languages: Amharic (am), Afaan Oromo (om), Tigrinya (ti), Somali (so), Swahili (sw).

## Check first (safety text)
- `safety.urgent` (emergency numbers), `safety.privacy_first`, `safety.legal_note`, `onb.3_note`, `common.nothing_to_stop`, `common.all_stopped`
- `rec.*` (microphone, interrupted, failed, saved), `share.*`, `vault.integrity_note`, `aev.verify_*`, `aev.delete_saved_body`
- Does any line sound like blame, pressure or a promise the app cannot keep ("safe", "secret", "anonymous")? Rewrite it.
- "Unchanged since saving" must never read as "true" or "proven".

## Then
- Natural, respectful register for someone who may be frightened or distressed; no legal or medical jargon that a low-literacy reader will not know.
- Words for body, violence and abuse are avoided on purpose so a screen glimpsed by someone else does not give her away. Keep that.
- Placeholders such as `{n}` and `{percent}` stay exactly as written.
- Ethiopic text: check it draws correctly (font: Noto Sans Ethiopic) and that numerals and punctuation are what readers expect.
- Dates and numbers follow the platform locale data; the Ethiopian calendar is **not** used. Decide whether it should be.

## How to change a file
Edit the JSON value, keep the key. A missing key shows English. Run `flutter test` (it checks keys, placeholders and script).
