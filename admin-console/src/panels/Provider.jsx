import React, { useCallback, useEffect, useState } from 'react';
import { api, fetchAudio } from '../api.js';

/** Plays one shared recording. Each play is logged on the server and visible to her. */
function SharedAudio({ referralId, durationMs }) {
  const [url, setUrl] = useState(null);
  const [err, setErr] = useState('');
  useEffect(() => () => { if (url) URL.revokeObjectURL(url); }, [url]);
  async function load() {
    setErr('');
    try { setUrl(await fetchAudio(`/provider/referrals/${referralId}/audio`)); } catch (e) { setErr(e.message); }
  }
  return (
    <div>
      <p className="muted">Recording{durationMs ? `, ${Math.round(durationMs / 1000)} s` : ''}. Playing it is logged and she can see it.</p>
      {url ? <audio controls src={url} aria-label="Shared recording" /> : <button onClick={load}>Load recording</button>}
      {err && <p className="error" role="status">{err}</p>}
    </div>
  );
}

export default function Provider() {
  const [pass, setPass] = useState('');
  const [open, setOpen] = useState(null);      // the referral on screen
  const [list, setList] = useState([]);
  const [replies, setReplies] = useState({});
  const [msg, setMsg] = useState({ text: '', bad: false });
  const say = (text, bad = false) => setMsg({ text, bad });

  const load = useCallback(async () => {
    try { setList(await api('/provider/referrals')); } catch (e) { say(e.message, true); }
  }, []);
  useEffect(() => { load(); api('/provider/replies').then(setReplies).catch(() => {}); }, [load]);

  async function redeem(e) {
    e.preventDefault(); say('');
    try { setOpen(await api('/provider/redeem', { method: 'POST', body: { pass_code: pass.trim() } })); setPass(''); load(); }
    catch (x) { say(x.message, true); }
  }
  async function view(id) {
    try { setOpen(await api('/provider/referrals/' + id)); say(''); } catch (x) { say(x.message, true); }
  }
  async function reply(key) {
    try { await api('/provider/referrals/' + open.referral_id, { method: 'PATCH', body: { reply: key } }); say('Reply sent. She will see it.'); setOpen(null); load(); }
    catch (x) { say(x.message, true); }
  }

  return (
    <>
      <section className="card">
        <h2>Open a one-time pass</h2>
        <p className="muted">A pass works once, only for your service, and opens only the one part she chose. Wrong tries lock your login for a while.</p>
        <form className="row" onSubmit={redeem}>
          <input value={pass} onChange={e => setPass(e.target.value)} inputMode="numeric" placeholder="8-digit pass" aria-label="Pass" required />
          <button>Open</button>
        </form>
        {msg.text && <p className={msg.bad ? 'error' : 'ok'} role="status">{msg.text}</p>}
      </section>

      {open && (
        <section className="card highlight">
          <h2>{open.part === 'evidence' ? 'Sealed file' : open.part === 'audio_evidence' ? 'Shared audio evidence' : open.part === 'voice_story' ? 'Shared voice story' : `Shared: ${open.part}`}</h2>
          <p className="muted">This view was logged and she can see it. Answer by the deadline: {new Date(open.respond_by).toLocaleString()}.</p>
          {open.answers && <ul>{open.answers.map(a => <li key={a}>{a}</li>)}</ul>}
          {open.part === 'evidence' && (
            <p>Encrypted file, {Math.round((open.ciphertext_b64 || '').length * 0.75)} bytes. Fingerprint <code>{open.file_hash}</code>, sealed {new Date(open.sealed_at).toLocaleString()}. The key was wrapped on her device for your service.</p>
          )}
          {open.audio && (
            <>
              <SharedAudio referralId={open.referral_id} durationMs={open.duration_ms} />
              <p className="muted">Fingerprint <code>{open.file_hash_sha256}</code>. {open.integrity_note}</p>
            </>
          )}
          <p className="warn">Do not copy, photograph or forward what you see here.</p>
          <div className="row wrap">
            {Object.entries(replies).map(([k, label]) => <button key={k} onClick={() => reply(k)}>{label}</button>)}
            <button className="ghost" onClick={() => setOpen(null)}>Close</button>
          </div>
        </section>
      )}

      <section className="card">
        <h2>Your open referrals</h2>
        {list.length === 0 ? <p className="muted">None yet.</p> : (
          <table><thead><tr><th>Part</th><th>Status</th><th>Reply by</th><th /></tr></thead>
            <tbody>{list.map(r => (
              <tr key={r.referral_id}><td>{r.part}</td><td>{r.status}</td><td>{new Date(r.respond_by).toLocaleString()}</td>
                <td><button className="ghost" onClick={() => view(r.referral_id)}>View</button></td></tr>
            ))}</tbody></table>
        )}
      </section>
    </>
  );
}
