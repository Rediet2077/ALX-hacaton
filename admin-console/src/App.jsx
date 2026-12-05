import React, { useCallback, useEffect, useRef, useState } from 'react';
import { api, setToken } from './api.js';
import Provider from './panels/Provider.jsx';
import Coordinator from './panels/Coordinator.jsx';
import ChildCare from './panels/ChildCare.jsx';
import Admin from './panels/Admin.jsx';

const IDLE_MS = 10 * 60 * 1000; // sign staff out after 10 idle minutes
const TITLES = { provider: 'Provider desk', coordinator: 'Coordinator', child_protection: 'Child protection', admin: 'Administration' };

function Login({ onLogin }) {
  const [f, setF] = useState({ username: '', password: '', totp: '' });
  const [err, setErr] = useState('');
  const [busy, setBusy] = useState(false);
  const set = k => e => setF({ ...f, [k]: e.target.value });
  async function submit(e) {
    e.preventDefault(); setBusy(true); setErr('');
    try {
      const r = await api('/staff/login', { method: 'POST', body: { username: f.username, password: f.password, totp: f.totp } });
      setToken(r.token); onLogin(r);
    } catch (x) { setErr(x.message); } finally { setBusy(false); }
  }
  return (
    <form className="card login" onSubmit={submit}>
      <h1>Adera support console</h1>
      <p className="muted">Each person signs in with their own account and a code from their authenticator app. Everything you open is logged and shown to the survivor.</p>
      <label>Username<input value={f.username} onChange={set('username')} autoComplete="username" required /></label>
      <label>Password<input type="password" value={f.password} onChange={set('password')} autoComplete="current-password" required /></label>
      <label>6-digit code<input value={f.totp} onChange={set('totp')} inputMode="numeric" maxLength={6} autoComplete="one-time-code" /></label>
      {err && <p className="error" role="alert">{err}</p>}
      <button disabled={busy}>{busy ? 'Signing in…' : 'Sign in'}</button>
    </form>
  );
}

export default function App() {
  const [user, setUser] = useState(null);
  const timer = useRef();

  const logout = useCallback(async () => {
    try { await api('/staff/logout', { method: 'POST' }); } catch { /* already expired */ }
    setToken(null); setUser(null);
  }, []);

  useEffect(() => {
    if (!user) return undefined;
    const reset = () => { clearTimeout(timer.current); timer.current = setTimeout(logout, IDLE_MS); };
    const evs = ['click', 'keydown', 'mousemove'];
    evs.forEach(e => window.addEventListener(e, reset)); reset();
    return () => { evs.forEach(e => window.removeEventListener(e, reset)); clearTimeout(timer.current); };
  }, [user, logout]);

  return (
    <>
      <div className="banner">Prototype with synthetic data only. Never enter real survivor information.</div>
      {!user ? <Login onLogin={setUser} /> : (
        <main>
          <header className="bar">
            <div><strong>{TITLES[user.role] || user.role}</strong> <span className="muted">· {user.username}</span></div>
            <button className="ghost" onClick={logout}>Sign out</button>
          </header>
          {user.role === 'provider' && <Provider />}
          {user.role === 'coordinator' && <Coordinator />}
          {user.role === 'child_protection' && <ChildCare />}
          {user.role === 'admin' && <Admin />}
        </main>
      )}
    </>
  );
}
