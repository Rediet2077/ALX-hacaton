import React, { useCallback, useEffect, useState } from 'react';
import { api } from '../api.js';

export default function Coordinator() {
  const [rows, setRows] = useState(null);
  const [err, setErr] = useState('');
  const load = useCallback(async () => {
    try { setRows(await api('/coordinator/overdue')); setErr(''); } catch (e) { setErr(e.message); }
  }, []);
  useEffect(() => { load(); const t = setInterval(load, 60000); return () => clearInterval(t); }, [load]);

  return (
    <section className="card">
      <h2>Late referrals</h2>
      <p className="muted">You see which service is late and for what kind of help. You never see what she shared. Call the service and ask them to answer.</p>
      {err && <p className="error">{err}</p>}
      {rows && rows.length === 0 && <p className="ok">Nothing is late.</p>}
      {rows && rows.length > 0 && (
        <table><thead><tr><th>Service</th><th>Kind of help</th><th>Status</th><th>Hours late</th></tr></thead>
          <tbody>{rows.map(r => (
            <tr key={r.referral_id}><td>{r.provider}</td><td>{r.part_type}</td><td>{r.status}</td><td><strong>{r.hours_overdue}</strong></td></tr>
          ))}</tbody></table>
      )}
      <button className="ghost" onClick={load}>Refresh</button>
    </section>
  );
}
