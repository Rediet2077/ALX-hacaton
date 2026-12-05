# ADERA live demo script (about 7 minutes)

**Setup before you start**
- Phone connected by USB, with `localhost:5000` open in Chrome. Or use a laptop Chrome window in phone size (F12, then Ctrl+Shift+M, Pixel 7).
- Backend running on this computer. Admin console open at http://localhost:5173.
- All data is synthetic. Say so once at the start.

---

## 1. The problem (30 seconds)
"Survivors of gender-based violence often share a phone with the person who harms them. Asking for help can be dangerous: someone may see the app, the history, or a notification. ADERA is built around that risk: private by default, nothing shared without her consent, and a way out in one tap."

## 2. Start page and language (30 seconds)
- Show the ADERA start page. Point at the warning: "This is not fully private. Use a phone you trust." We are honest about limits.
- Tap the language button under Begin. ADERA supports English, Amharic, Afaan Oromo, Tigrinya, Somali and Swahili. Go back.
- Tap **Begin**, then **Skip**, then **Continue with private access**. There's no name and no phone number: she can explore anonymously.

## 3. Quick Exit and Safe Mode (1 minute). This is the key moment.
- Tap **Quick exit** (top right, on every screen). The app instantly becomes an ordinary-looking **shop**: products, categories, search, a basket.
- "If someone walks in, one tap and they see a shopping app. The session is signed out."
- Show that the shop works (search, open a product).
- To get back: Profile in the shop, then Sign in. With Safe Mode you can require a PIN, and the app locks itself after a few minutes away.
- Honest note: "Quick Exit does not erase the phone's history, and the app tells her that."

## 4. Read aloud (20 seconds)
- Tap the **speaker** at the top of any screen. The phone reads it in her language, for people who prefer listening to reading. Speed is set in Profile.
- If the phone has no voice for her language, the app says so instead of reading nonsense.

## 5. Find support on a real map (1 minute)
- Open **Services** at the bottom and tap **Map**. It's a real OpenStreetMap map with service pins, and it never uses her location.
- Tap a pin to see the service, then **See this service**.
- Point out "Verified by hand" and the honest "Availability not confirmed". The demo pins are labelled as made-up places.

## 6. Ask for help, with consent (1 minute)
- On a service, tap **Request support**. It asks her to create a private account (code and PIN only).
- Answer the short questions, then **Review**. She sees exactly what the service will see: one topic only.
- **Submit** gives her a **one-time pass** to hand to the service. Nothing is shared until she does that.
- Offline: if there's no connection, she's asked "Send when connected?" Only her yes queues it.

## 7. Record safely, even offline (1 minute)
- Home, then **Quiet recorder**: a plain "Voice memo" screen. It records only after she taps Start, and shows "Recording" the whole time.
- **Stop and keep** saves it on the phone, encrypted. Nothing is sent from that screen.
- Home, then **Saved on this phone**: each item shows a clear status (saved, waiting, sent). Nothing goes until she taps **Send**, and never twice.
- "Evidence stays under her control: kept with integrity, sent only when she chooses."

## 8. The service side (1 minute)
- Admin console at http://localhost:5173. Sign in as `nurse.a` with password `demo-password-change-me`.
- The nurse enters the one-time pass and sees only that one topic.
- "Every time staff open something, it's logged, and the survivor can see it." (Under Requests, she can **Stop all sharing** in one tap.)

## 9. Close (30 seconds)
"ADERA: support your way, safe by design. Built with a Java Spring Boot backend, a Flutter app in six languages, and 130 automated tests. Next: photo evidence, an AI support assistant, and chat with trained professionals."

---

### If something goes wrong
- The page is blank: wait 10–20 seconds on the first load, then pull down to reload.
- Services don't load: the backend isn't running. Restart it (`cd backend`, then `mvn spring-boot:run`).
- The phone loses the app: check that the USB cable is in, then reopen `localhost:5000`.
