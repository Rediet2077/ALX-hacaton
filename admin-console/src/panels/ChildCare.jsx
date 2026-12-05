import React, { useCallback, useEffect, useState } from 'react';
import { api } from '../api.js';

const List = ({ title, items }) => (items && items.length > 0
  ? <><h3>{title}</h3><ul>{items.map((x, i) => <li key={i}>{x}</li>)}</ul></> : null);

export default function ChildCare() {
  const [rows, setRows] = useState(null);
  const [err, setErr] = useState('');
  const load = useCallback(async () => {
    try { setRows(await api('/childcare/concerns')); setErr(''); } catch (e) { setErr(e.message); }
  }, []);
  useEffect(() => { load(); }, [load]);
  async function review(id) {
    try { await api(`/childcare/concerns/${id}/review`, { method: 'POST' }); load(); } catch (e) { setErr(e.message); }
  }
  return (
    <section className="card">
      <h2>Child concerns to review</h2>
      <p className="muted">All concerns are unverified. Nobody is contacted automatically: not the police, and not parents or carers. Opening this list is logged.</p>
      {err && <p className="error">{err}</p>}
      {rows && rows.length === 0 && <p className="ok">No new concerns.</p>}
      {(rows || []).map(c => (
        <article key={c.id} className="item">
          <div className="muted">Received {new Date(c.received).toLocaleString()}</div>
          <List title="What the witness saw" items={c.saw} />
          <List title="What the witness heard" items={c.heard} />
          <List title="What the witness was told" items={c.told} />
          <List title="Guesses (not facts)" items={c.guesses_unverified} />
          <button onClick={() => review(c.id)}>Mark as reviewed</button>
        </article>
      ))}
    </section>
  );
}
