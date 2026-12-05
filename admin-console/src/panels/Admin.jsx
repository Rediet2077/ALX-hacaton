import React, { useCallback, useEffect, useState } from 'react';
import { api } from '../api.js';

const TYPES = ['health', 'legal', 'shelter', 'counselling'];
const ROLES = ['provider', 'coordinator', 'child_protection', 'admin'];

export default function Admin() {
  const [stats, setStats] = useState(null);
  const [providers, setProviders] = useState([]);
  const [staff, setStaff] = useState([]);
  const [log, setLog] = useState(null);
  const [note, setNote] = useState({ text: '', bad: false });
  const [secret, setSecret] = useState(null);
  const [np, setNp] = useState({ name: '', type: 'health', area: '' });
  const [ns, setNs] = useState({ username: '', password: '', role: 'provider', provider_id: '' });
  const say = (text, bad = false) => setNote({ text, bad });

  const load = useCallback(async () => {
    try {
      const [s, p, u, l] = await Promise.all([api('/admin/stats'), api('/admin/providers'), api('/admin/staff'), api('/admin/log')]);
      setStats(s); setProviders(p); setStaff(u); setLog(l);
    } catch (e) { say(e.message, true); }
  }, []);
  useEffect(() => { load(); }, [load]);

  const run = async (fn, okText) => { try { await fn(); say(okText); load(); } catch (e) { say(e.message, true); } };

  const addProvider = e => { e.preventDefault(); run(() => api('/admin/providers', { method: 'POST', body: np }), 'Provider added. It is not listed to survivors until you verify it.').then(() => setNp({ ...np, name: '' })); };
  const verify = (p, v) => run(() => api('/admin/providers/' + p.id, { method: 'PATCH', body: { verified: v } }), v ? 'Provider verified.' : 'Provider hidden.');
  const addStaff = e => {
    e.preventDefault();
    run(async () => {
      const body = { ...ns, provider_id: ns.role === 'provider' ? Number(ns.provider_id) : null };
      setSecret(await api('/admin/staff', { method: 'POST', body }));
      setNs({ ...ns, username: '', password: '' });
    }, 'Account created. Give the person their secret once, privately.');
  };
  const toggle = u => run(() => api('/admin/staff/' + u.id, { method: 'PATCH', body: { active: !u.active } }), u.active ? 'Account turned off.' : 'Account turned on.');

  return (
    <>
      {note.text && <p className={note.bad ? 'error' : 'ok'} role="status">{note.text}</p>}
      {stats && (
        <section className="stats">
          <div className="card"><b>{stats.cases}</b><span>cases</span></div>
          <div className="card"><b>{stats.active_shares}</b><span>active shares</span></div>
          <div className="card"><b>{stats.late_referrals}</b><span>late referrals</span></div>
          <div className="card"><b>{stats.providers_verified}</b><span>verified services</span></div>
        </section>
      )}

      <section className="card">
        <h2>Services</h2>
        <p className="muted">Check each service by hand (call them, confirm who they are) before you verify. Only verified services are shown to survivors.</p>
        <table><thead><tr><th>Name</th><th>Type</th><th>Area</th><th>Verified</th><th /></tr></thead>
          <tbody>{providers.map(p => (
            <tr key={p.id}><td>{p.name}</td><td>{p.type}</td><td>{p.area}</td><td>{p.verified ? 'Yes' : 'No'}</td>
              <td><button className="ghost" onClick={() => verify(p, !p.verified)}>{p.verified ? 'Hide' : 'Verify'}</button></td></tr>
          ))}</tbody></table>
        <form className="row wrap" onSubmit={addProvider}>
          <input placeholder="Service name" value={np.name} onChange={e => setNp({ ...np, name: e.target.value })} required />
          <select value={np.type} onChange={e => setNp({ ...np, type: e.target.value })}>{TYPES.map(t => <option key={t}>{t}</option>)}</select>
          <input placeholder="Area" value={np.area} onChange={e => setNp({ ...np, area: e.target.value })} required />
          <button>Add</button>
        </form>
      </section>

      <section className="card">
        <h2>Staff accounts</h2>
        <p className="muted">One account per person. No shared logins.</p>
        <table><thead><tr><th>User</th><th>Role</th><th>Active</th><th /></tr></thead>
          <tbody>{staff.map(u => (
            <tr key={u.id}><td>{u.username}</td><td>{u.role}</td><td>{u.active ? 'Yes' : 'No'}</td>
              <td><button className="ghost" onClick={() => toggle(u)}>{u.active ? 'Turn off' : 'Turn on'}</button></td></tr>
          ))}</tbody></table>
        <form className="row wrap" onSubmit={addStaff}>
          <input placeholder="Username" value={ns.username} onChange={e => setNs({ ...ns, username: e.target.value })} required />
          <input type="password" placeholder="Password (10+ characters)" value={ns.password} onChange={e => setNs({ ...ns, password: e.target.value })} required />
          <select value={ns.role} onChange={e => setNs({ ...ns, role: e.target.value })}>{ROLES.map(r => <option key={r}>{r}</option>)}</select>
          {ns.role === 'provider' && (
            <select value={ns.provider_id} onChange={e => setNs({ ...ns, provider_id: e.target.value })} required>
              <option value="">Service…</option>{providers.filter(p => p.verified).map(p => <option key={p.id} value={p.id}>{p.name}</option>)}
            </select>
          )}
          <button>Create</button>
        </form>
        {secret && (
          <div className="item highlight">
            <strong>{secret.username}</strong>: authenticator secret <code>{secret.totp_secret}</code>
            <p className="warn">Shown once. Add it to their authenticator app, then close this.</p>
            <button className="ghost" onClick={() => setSecret(null)}>Close</button>
          </div>
        )}
      </section>

      <section className="card">
        <h2>Access log</h2>
        {log && <p className={log.chain_ok ? 'ok' : 'error'}>{log.chain_ok ? 'Log chain is intact.' : 'WARNING: the log has been changed. Investigate now.'}</p>}
        <table className="small"><thead><tr><th>#</th><th>Time</th><th>Who</th><th>Action</th><th>Result</th><th>Detail</th></tr></thead>
          <tbody>{(log ? log.rows : []).map(r => (
            <tr key={r.seq}><td>{r.seq}</td><td>{new Date(r.at).toLocaleString()}</td><td>{r.actor}</td><td>{r.action}</td><td>{r.result}</td><td>{r.detail}</td></tr>
          ))}</tbody></table>
        <button className="ghost" onClick={load}>Refresh</button>
      </section>
    </>
  );
}
