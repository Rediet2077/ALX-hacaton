# Deploying the ADERA demo (Render + Vercel)

Synthetic demo data only. The backend database is a file inside the container and resets whenever Render restarts the service.

## 1. Backend on Render
1. Sign in at https://dashboard.render.com and connect GitHub.
2. Choose **New > Blueprint** and pick the repository `Rediet2077/ALX-hacaton`. Render reads `render.yaml` and creates the web service `adera-alx-backend` from `backend/Dockerfile`.
3. Wait for the deploy to finish (the first build takes several minutes). Then check `https://<your-service>.onrender.com/info`; it should return JSON.
4. Note the service address. If it is not exactly `https://adera-alx-backend.onrender.com` (for example, Render added a suffix), update `deploy/web/vercel.json` (step 2.4).

The free plan sleeps after inactivity, so the first request after a pause can take about a minute.

## 2. Mobile app (web build) on Vercel
1. Sign in at https://vercel.com and choose **Add New > Project**, then import `Rediet2077/ALX-hacaton`.
2. Set **Root Directory** to `deploy/web`, **Framework Preset** to *Other*, and leave the build command empty. The folder already holds the built app.
3. Deploy. Vercel gives an address such as `https://alx-hacaton.vercel.app`.
4. The app calls `/api/...`, and `deploy/web/vercel.json` forwards those calls to the Render backend. If your Render address differs, edit the `destination` there, commit, and Vercel redeploys.

Rebuild the web app after code changes:

```
cd mobile
flutter build web --release --dart-define=ADERA_API=/api
```

Then copy `mobile/build/web` to `deploy/web`, keeping `deploy/web/vercel.json`.

## 3. Show it in phone size in Chrome
1. Open the Vercel address in Chrome.
2. Press F12, then Ctrl+Shift+M (device toolbar), and pick a phone such as *Pixel 7* or *iPhone 14 Pro*.
3. Reload the page so the app lays out for the phone size.

## Admin console
The admin console (`admin-console`) is not part of this deployment. It runs locally with `npm run dev`.
