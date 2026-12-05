# Adera prototype (Spring Boot + React + Flutter)

Synthetic data only. Never enter real survivor information. Not safe for real use: see the SRS "Before any real use".

| Part | Folder | Stack |
|---|---|---|
| Backend and USSD | `backend/` | Spring Boot 3.3, Java 21, JPA, H2 (PostgreSQL driver included) |
| Survivor mobile app | `mobile/` | Flutter 3.27 (Android, iOS, web) |
| Staff and admin console | `admin-console/` | React 18 + Vite |

## Run

Backend (needs Java 21 and Maven):

    cd backend
    mvn spring-boot:run          # http://localhost:8080
    mvn test                     # 43 tests: the SRS acceptance list, evidence, button, concerns, admin, languages, voice stories, audio evidence

The first start creates synthetic services and staff
(users: nurse.a, nurse.b, lawyer, shelter, counsellor, coordinator, childworker, admin; password `demo-password-change-me`).
Staff sign in with username and password only. The 6-digit authenticator code is off by default for this prototype;
set `ADERA_REQUIRE_TOTP=true` to turn it back on (the demo users' secrets are then printed on the first start).

Staff and admin console:

    cd admin-console && npm install && npm run dev      # http://localhost:5173, proxies /api to :8080

Mobile app:

    cd mobile && flutter pub get
    flutter run --dart-define=ADERA_API=http://10.0.2.2:8080     # Android emulator; use your server address on a phone
    flutter test                                                # 29 tests

USSD: `POST /ussd` with `sessionId` and `text` (Africa's Talking style), for example
`curl -X POST localhost:8080/ussd -d "sessionId=a&text="`.

## What each part does

- **USSD:** first screen "This is not fully private. Use a phone you trust.", numbered choices only, 0 exits anywhere,
  every answer saved at once, resume with code and PIN, no phone number stored.
- **Mobile app** (styled after the purple design): splash, three onboarding screens, language, then "How would you like to continue?" (private access with no account, sign in, or create a private account). Five tabs: Home, Get help, Services, Requests, Profile. Asking a service for help is Your request, Check before sending, then Request recorded with the one-time pass. It has large buttons, one question per screen, a quick exit pill on every screen (shows a plain notes page),
  a one-tap "Stop all sharing now", history of every view and refusal, evidence sealing (AES-GCM on the phone, key from her
  recovery phrase, only ciphertext uploaded), the simulated emergency button with a 10 s cancel window and practice mode,
  and witness concerns without an account.
- **Console:** provider desk (redeem a pass, view the one granted part, send a fixed reply), coordinator (late referrals, no content),
  child protection (review concerns), admin (verify services by hand, one login per person, access log with chain check).
- **Safeguards:** single-use passes with expiry (24 h), bound to the chosen service; 5 wrong PINs or passes lock for 15 min
  (unknown codes lock the same way); per-person staff logins (optional TOTP code, off by default); every staff view is in a hash-chained log that she can read;
  Argon2id PINs; keyed hashes for codes and passes; parts encrypted with their own keys.

## Not built yet (be honest in the pitch)

Real calls and SMS for the emergency button (simulated), location capture in the app, wrapping a file key for a service on her phone
(the app sends no real wrapped key yet), push or SMS to the coordinator desk on a late alert
(it is logged and shown in the console), PostgreSQL migrations, key management beyond one master key, hosting in Ethiopia, a legal review.
See "Languages, voice and audio" below for exactly what was run and what was not.
The earlier Python prototype in `../code` is superseded by `backend/`.

Defaults (24 h pass, 8 h response deadline, 5 tries, 15 min lock) live in `backend/src/main/resources/application.properties`
and are proposals to test with providers. Production refuses to start without `ADERA_PEPPER` and `ADERA_MASTER_KEY`.

## Languages, voice and audio (added in this version)

**Languages.** English (default and fallback), Amharic, Afaan Oromo, Tigrinya, Somali, Swahili. Text lives in
`mobile/assets/lang/{en,am,om,ti,so,sw}.json` with the same keys in every file; `context.t('key', {args})` looks it up and falls back to English,
never to a blank or a raw key. A language screen opens on first launch and under Profile; the choice is saved on the phone and on her case
(`GET/PUT /cases/me/language`). Amharic and Tigrinya draw with the bundled Noto Sans Ethiopic font. No language here is right to left.
**Every non-English file is a draft written by an AI assistant and has not been checked by a native speaker.** The language screen says so, each file
has `"reviewed": false`, and `docs/Translation_Review_Guide.md` is the checklist for reviewers. About half of the keys (all new voice, vault and
navigation text, the safety lines and the sign-in flow) are translated; the rest fall back to English.

**Tell your story** (Home and Get help). A large microphone, timer, live waveform, pause, resume, stop, play back, delete or record again, then
save. The microphone is asked for with an explanation, and refusal leaves her with a calm way back. If the phone interrupts the recording, what was
recorded is kept. Upload shows progress; a failed or refused upload is never shown as saved and the recording stays on screen to retry. Nothing is
kept on the phone after saving or deleting. Words on paper are optional, editable, labelled, and never replace the audio. Automatic speech-to-text is
**not connected** (the server says so honestly). Nothing is shared unless she picks one service for one recording; that makes a one-time pass.

**Audio in the Evidence Vault.** Record or upload an audio file, add a title and notes, save. Saving seals it: SHA-256 taken, original kept unchanged,
only title and notes can be edited afterwards. Vault list shows title, audio mark, date and time, length, size, saved, integrity and privacy status, with
filters All, Images, Documents, Audio. "Unchanged" means not altered since saving; it does not mean true, and the app says so.

**Security of audio.** TLS in transit (use HTTPS in any real deployment), AES-256-GCM at rest with a key per file wrapped by the master key, random file
names, overwritten on delete, never public, no previews, playback needs her sign-in (or a provider's login after a redeemed pass), `Cache-Control: no-store`,
every save, play, share, verify and delete is in the hash-chained log (without titles, notes or content), type checked by label and by file header, size limit.
**The server holds the key for audio.** That differs from sealed files, which are locked on her phone. Treat server-side keys as a risk to decide on before real use.

**Structure (MVC).** Backend: `model/` (entities), `repository/`, `service/` (LocalizationService, AudioRecordingService, AudioStorageService,
EncryptionService, TranscriptionService, EvidenceIntegrityService, VoiceStoryService, AudioEvidenceService, plus the earlier AderaService), `controller/`
(ApiErrors, LanguageController, VoiceStoryController, AudioEvidenceController, Api). Mobile: `models/`, `views/`, `controllers/`, `services/`.

New tables are created additively by Hibernate (`ddl-auto=update`): `language_preferences`, `recordings`, `voice_stories`, `audio_evidence`; new nullable columns
`grants.recording_id`, `evidence_items.kind`, `evidence_items.title`. Nothing is dropped or renamed. There is no Flyway yet; write SQL migrations before PostgreSQL.

New endpoints: `GET /languages`, `GET|PUT /cases/me/language`, `POST|GET /cases/me/voice-stories`, `GET|PATCH|DELETE /cases/me/voice-stories/{id}`,
`GET .../{id}/audio`, `PUT .../{id}/transcript`, `POST .../{id}/transcribe`, `POST .../{id}/share`, `GET /cases/me/vault?kind=`,
`POST|GET /cases/me/audio-evidence`, `GET|PATCH|DELETE .../{id}`, `GET .../{id}/audio`, `POST .../{id}/verify`, `POST .../{id}/share`,
`GET /provider/referrals/{id}/audio`. Uploads are multipart (`audio`, `duration_ms`, `language`, `title`, `notes`) with optional `X-Content-SHA256`.

**What was run.** Backend: 43 tests. Mobile: 29 tests (language files, controller, widgets), analyzer clean. A web build in Chrome with a fake microphone against the
real backend: language screens (Amharic, Afaan Oromo), account creation, record, pause, resume, stop, play, save, list, open, play, vault, record audio evidence,
filters, integrity check. It also found and fixed three real bugs (upload header, date locale data, language screen swapping under her).
**Not run:** Android or iOS devices (microphone permission prompts and phone-call interruptions are only simulated in tests), the console in a browser,
USSD and the staff console in other languages, low-bandwidth conditions, any native-speaker review, accessibility testing with real users.

## Enhancement status

See [docs/Status.md](docs/Status.md) for what has been built, how it was tested, and what is still open.
