# ADERA enhancement: status (5 December 2026)

This file records what was built against the master enhancement prompt, what was tested, and what is still open.
The plan behind it is in `docs/Enhancement_Plan.md`. All data used in testing is synthetic.

## How to run

| Part | Command (from the repository root) | Address |
|---|---|---|
| Backend | `cd backend` then `mvn spring-boot:run` | http://localhost:8080 |
| Mobile app (web build) | `cd mobile` then `flutter build web --dart-define=ADERA_API=http://localhost:8080`, then serve `mobile/build/web` with any static server | e.g. http://localhost:5000 |
| Mobile app (dev) | `cd mobile` then `flutter run -d chrome --dart-define=ADERA_API=http://localhost:8080` | |
| Admin console | `cd admin-console` then `npm run dev` | http://localhost:5173 |

Tests: `mvn test` in `backend` (59 pass) and `flutter test` in `mobile` (71 pass).

## Done

### Safe Mode and Quick Exit
- The old notes page is replaced by a working shopping screen: products, categories, search, favourites and a basket.
- Quick Exit (on every screen) signs out and opens the shop with no animation.
- Optional PIN to leave the shop. Five wrong tries lock it for 5 minutes.
- Auto-lock after 1, 5, 15 or 30 minutes away. Coming back opens the shop, signed out.
- On Android the app is hidden in the recent-apps screen (FLAG_SECURE).
- Settings live under Profile > Safe Mode and are saved on the phone and on the server (`GET/PUT /cases/me/safe-mode`).
- **Limit, shown in the app:** Quick Exit does not erase browser or phone history.

### Offline save and sync
- Recordings can be saved on the phone with no connection and without signing in. They are stored encrypted (AES-256-GCM).
- Six statuses: Saved on this phone, Waiting for connection, Sending, Sent, Not sent, Needs you.
- Nothing is sent until she taps Send or Send all. If she taps Send while offline, the item goes when the connection returns.
- No duplicates: an `Idempotency-Key` header plus the `sync_receipts` table (unique per case and item). Interrupted uploads are checked with the server before they are sent again.
- The original recording time is kept (`recorded_at`). The phone copy is deleted once the server confirms it.
- A damaged or changed phone copy is not sent.
- Found under Home > Saved on this phone.

### Discreet recorder
- Home > Quiet recorder, and a button in My evidence. It opens a plain "Voice memo" screen.
- It records only after she taps Start, and shows a red "Recording" mark the whole time (paused included).
- Clips are kept on the phone, encrypted, in Saved on this phone. Nothing is uploaded from this screen.
- Leaving while recording (back, Quick Exit, auto-lock) stops and keeps what was recorded.
- The screen states its limits: the phone may show its own microphone sign, and rules about recording others differ by country. No specific law is claimed.

### Read-aloud
- A speaker on every app screen reads its heading and subtitle with the phone's own voices. Nothing is sent anywhere.
- Speed setting (slower, normal, faster) under Profile > Read aloud.
- If the phone has no voice for her language, the app says so and does not read the text in another language's voice.
- Quick Exit and leaving the app stop it. The shop screen has no speaker.

### Offline support requests
- Services and questions seen once are kept on the phone (encrypted) for offline reading.
- Answers given offline are kept on the phone, encrypted, and sent first when the connection returns.
- With no connection, Submit asks "Send when connected" or "Not now". Only her yes queues it. It is sent once, and the one-time pass appears in Saved on this phone. Refused requests are marked and not retried.
- Deleting her case clears all of this from the phone.

### Map of services (OpenStreetMap)
- Services > Map shows services as pins on a real OpenStreetMap map (no API key). There's a List and Map toggle, and the category filters and search apply to both.
- Tapping a pin shows the service and a button to open it. Services without a position stay in the list, and the map says how many.
- The map never asks for or uses her location.
- The synthetic services get made-up pins marked `location_is_demo`. The app labels them "demo location, not a real place".
- Admins can give a new service a latitude and longitude (`POST /admin/providers`). Invalid or half-given positions are refused.
- **Limit:** map pictures need a connection, while the list works offline. The public OpenStreetMap tile server is fine for a prototype; a real deployment needs its own tile provider under OSM's usage policy.

## How it was tested
- Backend: 59 automated tests (including Safe Mode and offline sync).
- Mobile: 71 automated tests (controllers and screens).
- Against the running backend:
  - Repeated uploads returned the first result marked as a duplicate, with one stored copy.
  - An offline-answered, queued request produced a real one-time pass after reconnecting.
  - The test cases were deleted afterwards.
- In the browser: the shop, Saved on this phone, Quiet recorder and read-aloud screens open and behave as designed.
- **Not yet tested:**
  - on a real phone;
  - with a real microphone or real speech voices (the test browser has neither).

## Not done yet (from the master prompt)
- Setting a service's position from the admin console screen (the API accepts it; the console form does not ask yet).
- Photo evidence with camera and gallery.
- Medical photo sharing and the nurse dashboard.
- Expanded health questionnaire sections A–J.
- Appointments, safety plan and wellbeing.
- AI support assistant: planned through the backend with the key in an environment variable. It must show "assistant unavailable" when no key is set; there is no fake chatbot.
- Chat with a human professional.
- Stories of Hope with moderation.
- Translations: all new text is in English only. Amharic, Afaan Oromo, Tigrinya, Somali and Swahili fall back to English for these keys until translated and reviewed by native speakers.
- Flyway database migrations. The schema currently grows through JPA `ddl-auto=update`, which only adds tables and columns.

## Placeholders and outside services
- Service directory entries are demo data ("Demo Health Centre A" and similar). They are not real organisations, phone numbers or addresses.
- Speech-to-text ("try automatic words") reports "unavailable" unless a provider is configured.
- Read-aloud depends on voices installed on the phone. Many phones have no Afaan Oromo, Tigrinya or Somali voice.
- No API keys are stored in the code.

## Known limits
- Staff log in with username and password only (the 6-digit code was removed at the team's request). This is weaker than two-step login; turn it back on with `ADERA_REQUIRE_TOTP=true` before any real use.
- The encryption key for phone storage is kept in the app's private storage. Someone who can open the phone and the app may still reach saved items. The app says so.
- The sign-in session lives in memory only, so she cannot sign in while offline. Waiting items are sent after she signs in again.
- On the web, how much can be stored on the device depends on the browser.
