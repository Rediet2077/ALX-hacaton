# ADERA master enhancement: development plan (Phase 1)

Status: **draft for approval, no code changed yet.** Written 2026-12-05 after reading the current source.
Principle kept throughout: *Your story. Your choice. Your control.* Synthetic data only until the items in
"Before any real use" (README) are done.

---

## 1. What exists today (inspected)

| Area | What is there | Notes |
|---|---|---|
| Backend | Spring Boot 3.3, Java 21, JPA, H2 file DB (`ddl-auto=update`), PostgreSQL driver | ~45 endpoints in `Api.java` plus `VoiceStoryController`, `AudioEvidenceController`, `LanguageController`. 43 tests. |
| Security | Argon2id PINs, keyed hashes for codes/passes, AES-256-GCM per file, master key wrap, hash-chained access log, lockout (5 tries / 15 min), staff TOTP | Good base to reuse for every new feature. |
| Survivor app | Flutter, MVC folders (`models/ views/ controllers/ services/`), 5 tabs (Home, Get help, Services, Requests, Profile), 6 language JSON files (AI drafts, ~half translated, not native-reviewed) | 29 tests. |
| Story / evidence | Voice story recording (pause/resume/playback, upload), audio evidence, image/document evidence sealed on phone (AES-GCM, key from recovery phrase) | Recording is **online only**: nothing kept on the phone after save. No camera capture. |
| Quick exit | `widgets.dart` `quickExit()` shows a plain **Notes** page | Must change to a shopping-style page. |
| Services | `providers` table: name, type, area, verifiedAt. Admin verifies by hand. | **No map, no coordinates, no phone/hours/address fields.** |
| Health questions | `Questions.java`: 2 short multiple-choice questions per service | Needs the full stepped intake (Feature 15). |
| Console (React) | Roles: provider, coordinator, child_protection, admin | No nurse/medical dashboard, no chat, no appointments. |
| Not present | Offline storage/sync, TTS, map, AI chat, human chat, appointments, safety plan, wellbeing, stories of hope, camera, medical photo sharing, Flyway migrations | |

Housekeeping found: the `adera-java` folder is **not under version control** (the Desktop git repo does not track it).
Step 0 of the work is to put it in git and commit the current state, so every change can be reviewed and undone.

---

## 2. Key technical decisions (need your OK, see section 6)

1. **Map:** default proposal is **OpenStreetMap via `flutter_map`** (free, no API key, works on web/Android/iOS, tiles can be cached
   for offline). Nearby hospitals/clinics/police come from OpenStreetMap data (Overpass API), shown as *"unverified public listing"*.
   ADERA's own admin-verified providers are a separate, highlighted layer. Directions open the phone's maps app with the destination
   (no tracking). **Google Maps + Places** is possible instead, but needs a Google Cloud billing account and API keys
   (Places is paid per request); the code would keep keys on the server and proxy Places calls.
2. **AI assistant:** backend-only integration with the **Claude API** (Anthropic). Key stays in an environment variable on the server.
   Grounded in a reviewed GBV knowledge file we keep in the repo; ADERA's verified provider list is the only source of service
   names/numbers it may quote. Safety layer before and after the model (danger keywords → short safety reply + human handover).
   Explicit consent screen before first use; no evidence or photos sent; conversations stored encrypted and deletable;
   no training use. Without a key the feature shows "assistant unavailable", never fake answers.
3. **Read-aloud (TTS):** `flutter_tts` uses the phone's own speech engines. English and Swahili are widely available; Amharic and
   Somali on some devices; **Afaan Oromo and Tigrinya are rarely available on any engine.** Plan: use the device engine when the
   language exists, otherwise tell her plainly and offer English/Amharic or **pre-recorded audio by native speakers** for the key
   instructions (consent, emergency, navigation). Cloud TTS (e.g. Azure covers Amharic, Somali, Swahili) is an optional later step.
4. **Offline storage:** encrypted local store on the phone (AES-GCM, key in platform secure storage / derived from her PIN), an outbox
   table with the six sync statuses, client-generated IDs + SHA-256 so the server rejects duplicates, original timestamps preserved,
   resumable uploads. Sensitive items wait for her tap ("Send now") unless she turns on auto-send per item type.
5. **Database:** add **Flyway** with a baseline of today's schema, then one versioned migration per phase. Nothing dropped or renamed;
   existing accounts, evidence and consent records stay as they are.
6. **New roles:** `nurse` (medical dashboard), `counsellor`, `social_worker`, `legal`, `moderator` (stories). Medical photos visible
   only to the assigned healthcare professional, never to admin.

---

## 3. Feature-by-feature gap and approach

| # | Feature | Approach (reuse first) | New backend | New mobile |
|---|---|---|---|---|
| 1 | Offline-first | Reuse recording controller + sealing | `SyncController` (idempotent uploads by client id, status) | Local encrypted store, outbox, sync screen, manual sync |
| 2 | Read-aloud | Reuse language system | `AudioGuidanceController` (serves recorded clips) | Speaker icon widget on questions, consent, instructions; speed control; "not available in this language" notice |
| 3/11 | Safe Mode + Quick Exit | Replace `quickExit()` notes page | `SafeModeController` (preferences) | Shopping-style UI (Home, Categories, Favorites, Products, Profile, generic demo products), PIN/biometric to return, auto-lock, app-switcher privacy (Android `FLAG_SECURE`), notification privacy |
| 4 | Map | Extend `providers` table | `MapController`, `ServiceProviderController`: lat/lng, address, phone, hours, verification, last-updated; Overpass proxy + cache | `flutter_map` screen, 10 category markers, filters, search by city, detail sheet, directions, optional GPS with explanation, manual city pick, offline cache with dates |
| 5 | AI assistant | Reuse session auth, audit (no content) | `AIChatController`, `AIChatService`, `AIPrivacyService`, rate limit, safety checks | Chat screen, language picker, suggested questions, clear-history, handover button, optional voice in/out |
| 6 | Human chat | Reuse grants/consent model | `ChatController`, `MessagingService`, availability | Survivor chat + console "Support chat" panel for professionals |
| 7 | Appointments | Reuse providers + staff | `AppointmentController`, availability slots, statuses (7) | Booking flow, history; console calendar for providers |
| 8 | Safety plan | Reuse encryption | `SafetyPlanController` (encrypted blob) | Contacts, places, documents, steps; PIN to open; never shared |
| 9 | Wellbeing | Language files | `WellbeingController` (reviewed resources) | Breathing animation with timer + voice, resource library, disclaimer |
| 10 | Discreet recording | Reuse `recording_controller` | (vault upload exists) | Neutral recorder UI, clear recording indicator, crash-safe local chunks, no auto upload |
| 12 | Stories of Hope | New | `RecoveryStoryController`, consent, moderation, withdrawal | Browse, audio/video player with captions/transcripts, submit (text/voice, pseudonym), console moderation panel. **No fictional stories presented as real:** demo stories labelled "Example (not a real person)" |
| 13 | Photo evidence | Reuse evidence sealing + vault | `PhotoEvidenceController` (metadata, categories, incidents) | Camera capture (`image_picker`/`camera`), gallery multi-select, preview/retake, optional fields, categories, incident grouping, history |
| 14 | Medical sharing | Reuse grants + audit | `MedicalEvidenceController`, `MedicalReviewController` | Pick photos → pick provider → review → consent → send; console **Nurse dashboard** with notes, follow-up, status, access log |
| 15 | Health questionnaire | Replace 2-question health flow, keep old answers | `HealthQuestionnaireController` (draft + submit, sections A–J, conditional logic) | Stepped screens, progress bar, skip, save draft, read-aloud, urgent-symptom message shown immediately, final review + consent |
| 16 | Multilingual | Existing JSON system | Server strings keyed | Every new key in all 6 files, marked `reviewed:false` |
| 17–18 | MVC + DB + APIs | Existing structure | Flyway, validation, role checks, tests per endpoint | |
| 19 | Security | Existing crypto/audit | Per-feature access rules, no content in logs | Secure local storage |
| 20 | UI integration | Existing theme/branding | | New Home grid (11 entries), bottom nav Home/Get Help/Evidence/Requests/Profile |
| 21 | Testing | Existing test suites | JUnit per controller | Widget tests + browser run against real backend |

---

## 4. Phases (each ends with tests passing and a demo in Chrome before the next starts)

| Phase | Content | Rough size |
|---|---|---|
| 0 | Git baseline, Flyway baseline migration | small |
| 2 | Safe Mode shopping UI + Quick Exit rework, offline store + sync, discreet recorder, read-aloud | large |
| 3 | Real map (OSM or Google), provider data model, verification admin, directions, location privacy | large |
| 5 | Camera + gallery photo evidence, medical sharing, nurse dashboard | large |
| 6 | Health questionnaire A–J, appointments, safety plan, wellbeing | large |
| 4 | AI assistant (needs key), human support chat | large |
| 7 | Stories of Hope + moderation | medium |
| 8 | Translations for all new text, security pass, docs, full test run, list of what is still placeholder | medium |

Order proposal: privacy features first (they protect her), then map and evidence, then the AI (it waits on a key decision).
Realistically this is **several weeks of work**, done and shown phase by phase, not in one pass.

---

## 5. What will honestly remain placeholder / outside code

- Verified provider data for Addis Ababa, Adama, Hawassa, Bahir Dar, Mekelle, Dire Dawa: **someone must call and verify** each entry;
  the app will not invent phone numbers, addresses or hours. Demo entries stay labelled "Demo".
- Native-speaker review of all six languages, especially medical/legal/consent text.
- Recorded audio for Afaan Oromo and Tigrinya guidance (no reliable TTS engine).
- Real human professionals (counsellors, nurses, legal advisors, moderators) and their working hours.
- Real stories of hope (only with consent and moderation).
- Emergency numbers (907/991 in code are marked "confirm before real use").
- Push notifications (needs Firebase or similar), SMS/calls, hosting in Ethiopia, legal review.

## 6. External services and costs

| Service | Needed for | Cost / account |
|---|---|---|
| Anthropic Claude API key | AI assistant | Paid per use; key set as `ADERA_AI_API_KEY` on the server |
| OpenStreetMap tiles + Overpass | Map (default) | Free, fair-use limits; a hosted tile provider for production |
| *or* Google Maps SDK + Places + Directions | Map (alternative) | Google Cloud billing account, keys per platform |
| Cloud TTS (optional) | Better Amharic/Somali voice | Azure/Google, paid |
| Push notifications (later) | Private notifications | Firebase (free tier) |
| PostgreSQL hosting | Production DB | Provider of choice |
