// Token lives in memory only: closing or reloading the tab signs staff out.
let token = null;
export const setToken = t => { token = t; };

export async function api(path, { method = 'GET', body } = {}) {
  const res = await fetch('/api' + path, {
    method,
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: 'Bearer ' + token } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  let data = null;
  try { data = await res.json(); } catch { /* empty body */ }
  if (!res.ok) throw new Error((data && data.error) || `Request failed (${res.status})`);
  return data;
}

// Audio is fetched with the staff token (never in a link) and held only as a temporary in-page object URL.
export async function fetchAudio(path) {
  const res = await fetch('/api' + path, { headers: token ? { Authorization: 'Bearer ' + token } : {} });
  if (!res.ok) throw new Error('This recording cannot be played right now');
  return URL.createObjectURL(await res.blob());
}
