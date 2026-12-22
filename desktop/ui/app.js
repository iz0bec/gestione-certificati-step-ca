'use strict';
/* MyCert — interfaccia desktop (vanilla JS, nessuna dipendenza). */

const invoke = (cmd, args) => window.__TAURI__.core.invoke(cmd, args);
const $ = (sel, root = document) => root.querySelector(sel);
const $$ = (sel, root = document) => [...root.querySelectorAll(sel)];

// ------------------------------------------------------------------ icone (stile Lucide)
const SHIELD = '<path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/>';
const ICONS = {
  shield: SHIELD,
  'shield-check': SHIELD + '<path d="m9 12 2 2 4-4"/>',
  'shield-alert': SHIELD + '<path d="M12 8v4M12 16h.01"/>',
  'shield-x': SHIELD + '<path d="m14.5 9.5-5 5M9.5 9.5l5 5"/>',
  clock: '<circle cx="12" cy="12" r="10"/><path d="M12 6v6l4 2"/>',
  list: '<path d="M8 6h13M8 12h13M8 18h13M3 6h.01M3 12h.01M3 18h.01"/>',
  settings: '<path d="M4 21v-7M4 10V3M12 21v-9M12 8V3M20 21v-5M20 12V3M1 14h6M9 8h6M17 16h6"/>',
  refresh: '<path d="M21 12a9 9 0 1 1-2.64-6.36L21 8"/><path d="M21 3v5h-5"/>',
  sun: '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.93 4.93l1.41 1.41M17.66 17.66l1.41 1.41M2 12h2M20 12h2M6.34 17.66l-1.41 1.41M19.07 4.93l-1.41 1.41"/>',
  moon: '<path d="M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9z"/>',
  monitor: '<rect x="2" y="3" width="20" height="14" rx="2"/><path d="M8 21h8M12 17v4"/>',
  search: '<circle cx="11" cy="11" r="8"/><path d="m21 21-4.3-4.3"/>',
  download: '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4M7 10l5 5 5-5M12 15V3"/>',
  archive: '<rect x="2" y="3" width="20" height="5" rx="1"/><path d="M4 8v11a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8M10 12h4"/>',
  plus: '<path d="M12 5v14M5 12h14"/>',
  check: '<path d="M20 6 9 17l-5-5"/>',
  key: '<circle cx="7.5" cy="15.5" r="5.5"/><path d="m21 2-9.6 9.6M15.5 7.5l3 3L22 7l-3-3"/>',
  x: '<path d="M18 6 6 18M6 6l12 12"/>',
  chevron: '<path d="m9 18 6-6-6-6"/>',
  folder: '<path d="M20 20a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2z"/>',
  copy: '<rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/>',
  trash: '<path d="M3 6h18M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"/>',
  calendar: '<rect x="3" y="4" width="18" height="18" rx="2"/><path d="M16 2v4M8 2v4M3 10h18M12 14v3l2 1"/>',
  repeat: '<path d="m17 2 4 4-4 4"/><path d="M3 11v-1a4 4 0 0 1 4-4h14"/><path d="m7 22-4-4 4-4"/><path d="M21 13v1a4 4 0 0 1-4 4H3"/>',
  alert: '<path d="m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3"/><path d="M12 9v4M12 17h.01"/>',
  info: '<circle cx="12" cy="12" r="10"/><path d="M12 16v-4M12 8h.01"/>',
  lock: '<rect x="3" y="11" width="18" height="11" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/>',
  file: '<path d="M15 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V7z"/><path d="M14 2v5h6M16 13H8M16 17H8"/>',
};
const icon = (n) => `<svg viewBox="0 0 24 24" aria-hidden="true">${ICONS[n] || ''}</svg>`;
const applyIcons = (root = document) => $$('[data-icon]', root).forEach((el) => { el.innerHTML = icon(el.dataset.icon); });

const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

// ------------------------------------------------------------------ stato
const S = {
  app: null,          // risposta di `stato`
  filtro: 'tutti',    // tutti | scaduto | inscadenza | valido
  q: '',
  sel: null,          // nome del certificato aperto nel pannello
  caOk: null,
};

const STATO = {
  scaduto: { label: 'Scaduto', icon: 'shield-x', order: 0 },
  critico: { label: 'Critico', icon: 'shield-alert', order: 1 },
  warning: { label: 'In scadenza', icon: 'clock', order: 2 },
  sconosciuto: { label: 'Illeggibile', icon: 'shield', order: 3 },
  valido: { label: 'Valido', icon: 'shield-check', order: 4 },
};

const NOME_RE = /^(\*\.)?[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?$/;
const SAN_RE = /^[A-Za-z0-9*.:@_-]+$/;
const IP_RE = /^(\d{1,3}\.){3}\d{1,3}$|:/;

const fmtData = (ts) => (ts == null ? '—' : new Date(ts * 1000).toLocaleDateString('it-IT', { day: 'numeric', month: 'short', year: 'numeric' }));
const fmtDataOra = (ts) => (ts == null ? '—' : new Date(ts * 1000).toLocaleString('it-IT', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' }));

function giorniTesto(g) {
  if (g == null) return 'Scadenza sconosciuta';
  if (g < -1) return `Scaduto da ${-g} giorni`;
  if (g === -1) return 'Scaduto ieri';
  if (g === 0) return 'Scade oggi';
  if (g === 1) return 'Scade domani';
  return `Scade tra ${g} giorni`;
}

function frazione(c) {
  if (c.inizio == null || c.scadenza == null || c.scadenza <= c.inizio) return 0;
  const f = (c.scadenza - Date.now() / 1000) / (c.scadenza - c.inizio);
  return Math.max(0, Math.min(1, f));
}

function normalizza(nome) {
  const n = nome.trim();
  if (!n) return '';
  const d = S.app.dominio_effettivo;
  return n.includes('.') || n === 'localhost' || !d ? n : `${n}.${d}`;
}

// ------------------------------------------------------------------ caricamento
async function carica() {
  try {
    S.app = await invoke('stato');
  } catch (e) {
    toast('err', 'Impossibile leggere i certificati', String(e));
    return;
  }
  $('#versione').textContent = `v${S.app.versione} · Smallstep CA`;
  $('#certs-path').textContent = S.app.config.certs_dir;
  renderCerts();
  if (S.sel) {
    if (S.app.certs.some((c) => c.nome === S.sel)) renderDrawer();
    else chiudiDrawer();
  }
  if (!$('#view-settings').classList.contains('hidden')) renderSettings();
}

async function controllaCA() {
  const dot = $('#ca-dot');
  dot.className = 'dot wait';
  $('#ca-title').textContent = 'Verifica CA…';
  $('#ca-sub').textContent = 'step ca health';
  try {
    const r = await invoke('ca_health');
    S.caOk = true;
    dot.className = 'dot ok';
    $('#ca-title').textContent = 'CA raggiungibile';
    $('#ca-sub').textContent = `step ca health: ${r || 'ok'}`;
    $('#ca-card').title = S.app?.step || '';
  } catch (e) {
    S.caOk = false;
    dot.className = 'dot ko';
    if (String(e) === 'CA_NON_CONFIGURATA') {
      $('#ca-title').textContent = 'CA non configurata';
      $('#ca-sub').textContent = 'Clicca per indicare URL e fingerprint';
      $('#ca-card').title = `Manca ${S.app?.step_defaults || 'la configurazione di step'}`;
      // primo avvio: apre subito la procedura guidata, una sola volta
      if (!S.caChiesta && !pilaModali.length) { S.caChiesta = true; procedura(); }
      return;
    }
    $('#ca-title').textContent = S.app && !S.app.step ? 'step non trovato' : 'CA non raggiungibile';
    const riga = String(e).split('\n').filter(Boolean).pop() || '';
    // macOS blocca l'accesso alla LAN alle app senza permesso "Rete locale": step riceve EHOSTUNREACH
    const reteLocale = /no route to host/i.test(String(e)) && /Mac OS X/i.test(navigator.userAgent);
    $('#ca-sub').textContent = reteLocale
      ? 'Consenti MyCert in Impostazioni di Sistema › Privacy e sicurezza › Rete locale'
      : riga;
    $('#ca-card').title = String(e);
  }
}

// ------------------------------------------------------------------ elenco certificati
function conteggi() {
  const c = { tutti: 0, scaduto: 0, inscadenza: 0, valido: 0 };
  for (const x of S.app.certs) {
    c.tutti++;
    if (x.stato === 'scaduto') c.scaduto++;
    else if (x.stato === 'critico' || x.stato === 'warning') c.inscadenza++;
    else if (x.stato === 'valido') c.valido++;
  }
  return c;
}

function renderCerts() {
  const n = conteggi();
  const cfg = S.app.config;
  const stats = [
    { k: 'tutti', t: 'Tutti', ico: 'shield', sub: 'certificati gestiti', cls: 't-tutti' },
    { k: 'scaduto', t: 'Scaduti', ico: 'shield-x', sub: 'da rigenerare', cls: 't-scaduto' },
    { k: 'inscadenza', t: 'In scadenza', ico: 'clock', sub: `entro ${cfg.soglia_warning} giorni`, cls: 't-critico' },
    { k: 'valido', t: 'Validi', ico: 'shield-check', sub: `oltre ${cfg.soglia_warning} giorni`, cls: 't-valido' },
  ];
  $('#stats').innerHTML = stats.map((s) => `
    <button class="stat ${s.cls} ${S.filtro === s.k ? 'active' : ''}" data-filtro="${s.k}">
      <div class="stat-top"><span>${s.t}</span><span class="stat-ico">${icon(s.ico)}</span></div>
      <div class="stat-num">${n[s.k]}</div>
      <div class="stat-sub">${s.sub}</div>
    </button>`).join('');
  $$('#stats .stat').forEach((b) => b.addEventListener('click', () => {
    S.filtro = S.filtro === b.dataset.filtro ? 'tutti' : b.dataset.filtro;
    renderCerts();
  }));

  $('#badge-certs').textContent = n.scaduto ? n.scaduto : '';

  // avviso
  let alert = '';
  if (!S.app.step) {
    alert = `<div class="alert">${icon('alert')}<div class="alert-text"><b>step non trovato.</b> MyCert usa la CLI Smallstep per parlare con la CA.</div>
      <button class="btn sm" id="btn-wizard-step">${icon('download')}<span>Installa step…</span></button></div>`;
  } else if (n.scaduto) {
    alert = `<div class="alert">${icon('shield-x')}<div class="alert-text"><b>${n.scaduto} ${n.scaduto === 1 ? 'certificato scaduto' : 'certificati scaduti'}.</b> I servizi che li usano mostreranno errori TLS.</div>
      <button class="btn sm" id="btn-rigenera-scaduti">${icon('repeat')}<span>Rigenera ${n.scaduto === 1 ? '' : 'tutti'}</span></button></div>`;
  } else if (n.inscadenza) {
    alert = `<div class="alert warn">${icon('clock')}<div class="alert-text"><b>${n.inscadenza} in scadenza</b> entro ${cfg.soglia_warning} giorni: puoi rinnovarli senza password.</div></div>`;
  }
  $('#alert').innerHTML = alert;
  $('#btn-rigenera-scaduti')?.addEventListener('click', rigeneraScaduti);
  $('#alert [data-go]')?.addEventListener('click', (e) => vai(e.currentTarget.dataset.go));
  $('#btn-wizard-step')?.addEventListener('click', procedura);

  // righe
  const q = S.q.trim().toLowerCase();
  const righe = S.app.certs
    .filter((c) => {
      if (S.filtro === 'scaduto' && c.stato !== 'scaduto') return false;
      if (S.filtro === 'inscadenza' && c.stato !== 'critico' && c.stato !== 'warning') return false;
      if (S.filtro === 'valido' && c.stato !== 'valido') return false;
      return !q || c.nome.toLowerCase().includes(q) || c.cn.toLowerCase().includes(q) || c.sans.some((s) => s.toLowerCase().includes(q));
    })
    .sort((a, b) => (a.giorni ?? 1e9) - (b.giorni ?? 1e9) || a.nome.localeCompare(b.nome));

  const list = $('#list');
  if (!S.app.certs.length) {
    list.innerHTML = `<div class="empty"><div class="big">${icon('shield')}</div><h3>Nessun certificato</h3>
      <p>La cartella <code>${esc(cfg.certs_dir)}</code> è vuota.</p>
      <button class="btn primary" id="empty-new">${icon('plus')}<span>Crea il primo certificato</span></button></div>`;
    $('#empty-new').addEventListener('click', () => nuovoCertificato());
    return;
  }
  if (!righe.length) {
    list.innerHTML = `<div class="empty"><div class="big">${icon('search')}</div><h3>Nessun risultato</h3><p>Nessun certificato corrisponde ai filtri.</p></div>`;
    return;
  }
  list.innerHTML = righe.map((c) => {
    const st = STATO[c.stato] || STATO.sconosciuto;
    const altri = c.sans.filter((s) => s !== c.nome);
    const visibili = altri.slice(0, 4);
    const chips = visibili.map((s) => `<span class="chip ${IP_RE.test(s) ? 'ip' : ''}">${esc(s)}</span>`).join('')
      + (altri.length > visibili.length ? `<span class="chip more">+${altri.length - visibili.length}</span>` : '')
      || '<span class="muted">—</span>';
    return `<div class="row t-${c.stato} ${S.sel === c.nome ? 'selected' : ''}" data-nome="${esc(c.nome)}" tabindex="0">
      <div class="row-name"><div class="row-ico">${icon(st.icon)}</div>
        <div style="min-width:0"><div class="row-title">${esc(c.nome)}</div><div class="row-sub">${esc(c.issuer || c.errore || '')}</div></div></div>
      <div class="chips">${chips}</div>
      <div class="validity"><div class="validity-top"><span class="validity-label">${giorniTesto(c.giorni)}</span><span class="validity-date">${fmtData(c.scadenza)}</span></div>
        <div class="bar"><i style="width:${(frazione(c) * 100).toFixed(1)}%"></i></div></div>
      <span class="chev">${icon('chevron')}</span>
    </div>`;
  }).join('');
  $$('#list .row').forEach((r) => {
    r.addEventListener('click', () => apriDrawer(r.dataset.nome));
    r.addEventListener('keydown', (e) => { if (e.key === 'Enter') apriDrawer(r.dataset.nome); });
  });
}

// ------------------------------------------------------------------ pannello di dettaglio
const certSel = () => S.app.certs.find((c) => c.nome === S.sel);

function apriDrawer(nome) {
  S.sel = nome;
  renderDrawer();
  $('#drawer').classList.add('open');
  $('#drawer').setAttribute('aria-hidden', 'false');
  $$('#list .row').forEach((r) => r.classList.toggle('selected', r.dataset.nome === nome));
}

function chiudiDrawer() {
  S.sel = null;
  $('#drawer').classList.remove('open');
  $('#drawer').setAttribute('aria-hidden', 'true');
  $$('#list .row.selected').forEach((r) => r.classList.remove('selected'));
}

function renderDrawer() {
  const c = certSel();
  if (!c) return;
  const st = STATO[c.stato] || STATO.sconosciuto;
  const f = frazione(c);
  const R = 37, L = 2 * Math.PI * R;
  const durata = c.inizio != null && c.scadenza != null ? Math.round((c.scadenza - c.inizio) / 86400) : null;
  const scaduto = c.stato === 'scaduto';
  const d = $('#drawer');
  d.className = `drawer open t-${c.stato}`;
  d.innerHTML = `
    <div class="drawer-head">
      <div class="top"><span class="pill">${st.label}</span><button class="icon-btn" id="d-close" title="Chiudi (Esc)">${icon('x')}</button></div>
      <h2 class="selectable">${esc(c.nome)}</h2>
      ${c.cn && c.cn !== c.nome ? `<div class="muted">CN: ${esc(c.cn)}</div>` : ''}
    </div>
    <div class="drawer-body">
      <div class="ring-wrap">
        <svg class="ring" viewBox="0 0 86 86"><circle class="track" cx="43" cy="43" r="${R}"/>
          <circle class="val" cx="43" cy="43" r="${R}" stroke-dasharray="${L}" stroke-dashoffset="${L * (1 - f)}"/>
          <text x="43" y="39">${c.giorni == null ? '?' : Math.abs(c.giorni)}</text><text class="small" x="43" y="57">${c.giorni != null && c.giorni < 0 ? 'giorni fa' : 'giorni'}</text></svg>
        <div><div style="font-weight:650;font-size:15px;color:var(--c)">${giorniTesto(c.giorni)}</div>
          <div class="muted">dal ${fmtData(c.inizio)} al ${fmtDataOra(c.scadenza)}</div>
          ${durata != null ? `<div class="muted">durata ${durata} giorni</div>` : ''}</div>
      </div>
      ${c.errore ? `<div class="alert">${icon('alert')}<div class="alert-text">${esc(c.errore)}</div></div>` : ''}
      <div><div class="sec-title">Nomi alternativi (SAN)</div>
        <div class="chips" style="max-height:none">${c.sans.map((s) => `<button class="chip ${IP_RE.test(s) ? 'ip' : ''}" data-copy="${esc(s)}" title="Copia">${esc(s)}</button>`).join('') || '<span class="muted">nessuno</span>'}</div></div>
      <div><div class="sec-title">Informazioni</div>
        <dl class="kv"><dt>Common name</dt><dd class="selectable">${esc(c.cn)}</dd><dt>Emittente</dt><dd>${esc(c.issuer || '—')}</dd>
        <dt>Emesso</dt><dd>${fmtDataOra(c.inizio)}</dd><dt>Scadenza</dt><dd>${fmtDataOra(c.scadenza)}</dd></dl></div>
      <div><div class="sec-title">Cartella</div>
        <div class="path-box"><code>${esc(c.dir)}</code>
          <button class="icon-btn" data-copy="${esc(c.dir)}" title="Copia percorso">${icon('copy')}</button>
          <button class="icon-btn" id="d-folder" title="Apri nel file manager">${icon('folder')}</button></div>
        <div class="muted" style="margin-top:6px">Da copiare sul servizio: <code>cert.pem</code> e <code>key.pem</code>; altri formati con <b>Esporta</b></div></div>
      <details id="d-tech"><summary>${icon('chevron')}Dettagli tecnici (step certificate inspect)</summary><pre class="inspect selectable">Caricamento…</pre></details>
    </div>
    <div class="drawer-foot">
      <button class="btn ${scaduto ? '' : 'primary'}" id="d-renew" ${scaduto ? 'title="Un certificato scaduto non si può rinnovare: rigeneralo"' : 'title="step ca renew — non serve la password"'}>${icon('calendar')}<span>Rinnova</span></button>
      <button class="btn ${scaduto ? 'primary' : ''}" id="d-regen" title="Nuova emissione con gli stessi nomi">${icon('repeat')}<span>Rigenera</span></button>
      <button class="btn" id="d-export" title="PEM, DER, PKCS#7, PKCS#12 in esportati/">${icon('download')}<span>Esporta</span></button>
      <span style="flex:1"></span>
      <button class="btn danger" id="d-del" title="Elimina (sposta in _eliminati)" aria-label="Elimina">${icon('trash')}</button>
    </div>`;
  $('#d-close').onclick = chiudiDrawer;
  $('#d-folder').onclick = () => invoke('apri_cartella', { nome: c.nome }).catch((e) => toast('err', 'Impossibile aprire la cartella', String(e)));
  $$('[data-copy]', d).forEach((b) => (b.onclick = () => copia(b.dataset.copy)));
  $('#d-tech').addEventListener('toggle', async (e) => {
    if (!e.target.open) return;
    const pre = $('#d-tech pre');
    try { pre.textContent = await invoke('dettagli', { nome: c.nome }); } catch (err) { pre.textContent = String(err); }
  }, { once: true });
  $('#d-renew').onclick = (e) => rinnova(c, e.currentTarget);
  $('#d-regen').onclick = (e) => rigenera(c, e.currentTarget);
  $('#d-del').onclick = () => elimina(c);
  $('#d-export').onclick = (e) => esporta(c, e.currentTarget);
}

// ------------------------------------------------------------------ azioni
async function occupato(btn, fn) {
  if (!btn) return fn();
  const html = btn.innerHTML;
  btn.disabled = true;
  btn.innerHTML = `<span class="spin"></span><span>${btn.textContent.trim() || ''}</span>`;
  try { return await fn(); } finally { btn.disabled = false; btn.innerHTML = html; }
}

/** Esegue `fn(password, ricorda)`; se serve la password la chiede e riprova. */
async function conPassword(fn) {
  try {
    return await fn(null, false);
  } catch (e) {
    if (String(e) !== 'PASSWORD_RICHIESTA') throw e;
    const r = await chiediPassword();
    if (!r) return undefined;
    if (r.salva) {
      await invoke('salva_password', { password: r.pw });
      toast('ok', 'Password salvata', S.app.config.password_file);
      return fn(null, false);
    }
    try {
      return await fn(r.pw, r.ricorda);
    } catch (err) {
      if (r.ricorda && /password|decrypt/i.test(String(err))) await invoke('dimentica_password');
      throw err;
    }
  }
}

async function rinnova(c, btn) {
  try {
    const out = await occupato(btn, () => invoke('rinnova', { nome: c.nome }));
    toast('ok', `${c.nome} rinnovato`, ultimaRiga(out, 'Certificato rinnovato'), out);
    await carica();
  } catch (e) {
    const ok = await conferma({
      titolo: 'Rinnovo non riuscito',
      testo: `<p>${c.stato === 'scaduto' ? 'Il certificato è scaduto e la CA non permette di rinnovarlo.' : 'La CA ha rifiutato il rinnovo.'}
        Puoi <b>rigenerarlo</b> con gli stessi nomi (serve la password della CA).</p><pre class="inspect">${esc(e)}</pre>`,
      ok: 'Rigenera ora', icona: 'repeat',
    });
    if (ok) rigenera(c, null, true);
  }
}

async function rigenera(c, btn, giaConfermato = false) {
  if (!giaConfermato) {
    const ok = await conferma({
      titolo: `Rigenerare ${c.nome}?`,
      testo: `<p>Viene emesso un nuovo certificato con gli stessi nomi. Il precedente viene salvato in <code>backup_…</code>.</p>
        <div class="chips" style="max-height:none">${c.sans.map((s) => `<span class="chip">${esc(s)}</span>`).join('')}</div>`,
      ok: 'Rigenera', icona: 'repeat',
    });
    if (!ok) return;
  }
  try {
    const out = await occupato(btn, () => conPassword((pw, ric) => invoke('rigenera', { nome: c.nome, passwordInserita: pw, ricorda: ric })));
    if (out === undefined) return;
    toast('ok', `${c.nome} rigenerato`, 'Ricorda di aggiornare il certificato sul servizio.', out);
    await carica();
  } catch (e) {
    toast('err', `Rigenerazione di ${c.nome} non riuscita`, ultimaRiga(e), String(e));
  }
}

async function rigeneraScaduti() {
  const scaduti = S.app.certs.filter((c) => c.stato === 'scaduto');
  const ok = await conferma({
    titolo: `Rigenerare ${scaduti.length} ${scaduti.length === 1 ? 'certificato scaduto' : 'certificati scaduti'}?`,
    testo: `<p>Ognuno viene riemesso con gli stessi nomi; i precedenti finiscono in backup.</p>
      <ul class="result-list">${scaduti.map((c) => `<li>${icon('shield-x')}<span>${esc(c.nome)} <span class="muted">— ${giorniTesto(c.giorni).toLowerCase()}</span></span></li>`).join('')}</ul>`,
    ok: 'Rigenera', icona: 'repeat',
  });
  if (!ok) return;
  const btn = $('#btn-rigenera-scaduti');
  try {
    const r = await occupato(btn, () => conPassword((pw, ric) => invoke('rigenera_scaduti', { passwordInserita: pw, ricorda: ric })));
    if (r === undefined) return;
    await carica();
    await mostra({
      titolo: r.errori.length ? 'Rigenerazione completata con errori' : 'Certificati rigenerati',
      icona: r.errori.length ? 'alert' : 'check',
      html: `<ul class="result-list">
        ${r.ok.map((n) => `<li class="ok-text">${icon('check')}<span>${esc(n)}</span></li>`).join('')}
        ${r.errori.map(([n, e]) => `<li class="ko-text">${icon('x')}<span>${esc(n)}<br><small class="muted">${esc(ultimaRiga(e))}</small></span></li>`).join('')}
      </ul><p class="muted">Riavvia i servizi che usano questi certificati.</p>`,
    });
  } catch (e) {
    toast('err', 'Rigenerazione non riuscita', ultimaRiga(e), String(e));
  }
}

async function elimina(c) {
  const ok = await conferma({
    titolo: `Eliminare ${c.nome}?`,
    testo: `<p>La cartella viene spostata in <code>_eliminati/</code> dentro la cartella dei certificati: puoi recuperarla in seguito.</p>`,
    ok: 'Elimina', icona: 'trash', pericolo: true,
  });
  if (!ok) return;
  try {
    const out = await invoke('elimina', { nome: c.nome });
    chiudiDrawer();
    toast('ok', `${c.nome} eliminato`, out);
    await carica();
  } catch (e) {
    toast('err', 'Eliminazione non riuscita', String(e));
  }
}

/** Riepilogo di un'esportazione con il pulsante per aprire la cartella. */
async function mostraEsportati(titolo, out, nome) {
  const m = modale(`
    <div class="modal-head"><div class="m-ico">${icon('download')}</div><div><h3>${esc(titolo)}</h3></div></div>
    <div class="modal-body"><pre class="inspect selectable">${esc(out)}</pre></div>
    <div class="modal-foot"><button class="btn ghost" id="e-open">${icon('folder')}<span>Apri cartella</span></button>
      <button class="btn primary" data-close>Chiudi</button></div>`, { wide: true });
  $('#e-open', m.el).onclick = () => invoke('apri_esportati', { nome }).catch((e) => toast('err', 'Impossibile aprire la cartella', String(e)));
}

function chiediPasswordP12(nome) {
  return new Promise((resolve) => {
    const m = modale(`
      <div class="modal-head"><div class="m-ico">${icon('download')}</div><div><h3>Esporta ${esc(nome)}</h3>
        <p>PEM, DER (.cer), PKCS#7 (.p7b) e PKCS#12 (.p12 / .pfx) nella cartella <code>esportati</code>.</p></div></div>
      <form class="modal-body" id="x-form">
        <label class="field"><span>Password per .p12 / .pfx</span><input type="password" id="x-pw" autocomplete="new-password"></label>
        <label class="field"><span>Ripeti la password</span><input type="password" id="x-pw2" autocomplete="new-password">
          <small>Proteggono la chiave privata. Vuota = file senza password.</small></label>
        <div class="err" id="x-err"></div>
      </form>
      <div class="modal-foot"><button class="btn ghost" data-close>Annulla</button>
        <button class="btn primary" form="x-form">Esporta</button></div>`);
    let r = null;
    m.onClose = () => resolve(r);
    $('#x-pw', m.el).focus();
    $('#x-form', m.el).onsubmit = (e) => {
      e.preventDefault();
      const pw = $('#x-pw', m.el).value;
      if (pw !== $('#x-pw2', m.el).value) { $('#x-err', m.el).textContent = 'Le password non coincidono.'; return; }
      r = { pw };
      m.close();
    };
  });
}

async function esporta(c, btn) {
  const r = await chiediPasswordP12(c.nome);
  if (!r) return;
  if (!r.pw && !(await conferma({ titolo: 'PKCS#12 senza password', icona: 'alert', ok: 'Esporta senza password',
    testo: 'I file <code>.p12</code> e <code>.pfx</code> conterranno la chiave privata <b>in chiaro</b>.' }))) return;
  try {
    const out = await occupato(btn, () => invoke('esporta', { nome: c.nome, passwordP12: r.pw }));
    await mostraEsportati(`${c.nome} esportato`, out, c.nome);
  } catch (e) {
    toast('err', 'Esportazione non riuscita', ultimaRiga(String(e)), String(e));
  }
}

async function esportaCA(btn) {
  try {
    const out = await occupato(btn, () => invoke('esporta_ca'));
    await mostraEsportati('Certificati della CA esportati', out, null);
  } catch (e) {
    toast('err', 'Esportazione non riuscita', ultimaRiga(String(e)), String(e));
  }
}

async function backup() {
  const ok = await conferma({
    titolo: 'Backup completo',
    testo: `<p>Copia certificati, chiavi e script di <b>${S.app.certs.length}</b> certificati in una cartella <code>backup_completo_…</code>.</p>`,
    ok: 'Crea backup', icona: 'archive',
  });
  if (!ok) return;
  try {
    const out = await occupato($('#btn-backup'), () => invoke('backup'));
    toast('ok', 'Backup completato', out);
  } catch (e) {
    toast('err', 'Backup non riuscito', String(e));
  }
}

function ultimaRiga(t, def = '') {
  return String(t ?? '').split('\n').map((s) => s.trim()).filter(Boolean).pop() || def;
}

async function copia(testo) {
  try {
    await navigator.clipboard.writeText(testo);
    toast('ok', 'Copiato', testo);
  } catch {
    toast('err', 'Impossibile copiare negli appunti');
  }
}

// ------------------------------------------------------------------ nuovo certificato
function nuovoCertificato() {
  const sans = [];
  let durata = '';
  const m = modale(`
    <div class="modal-head"><div class="m-ico">${icon('plus')}</div><div><h3>Nuovo certificato</h3><p>Emesso dalla CA tramite il provisioner JWK.</p></div></div>
    <form class="modal-body" id="f-nuovo" autocomplete="off">
      <label class="field"><span>Nome del certificato</span>
        <input id="n-nome" placeholder="app.${esc(S.app.dominio_effettivo || 'esempio.lan')}  oppure solo  app" spellcheck="false" autofocus></label>
      <div class="preview hidden" id="n-prev"></div>
      <div class="field"><span>Nomi alternativi (SAN) <span class="muted" style="font-weight:400">— nomi o indirizzi IP, invio per aggiungere</span></span>
        <div class="chips-input" id="n-chips"><input id="n-san" placeholder="www.app.${esc(S.app.dominio_effettivo || 'esempio.lan')}, 192.168.0.10" spellcheck="false"></div>
        <div class="suggest" id="n-sugg"></div></div>
      <div class="field"><span>Durata</span>
        <div class="seg" id="n-dur">
          <button type="button" data-d="" class="active">Predefinita della CA</button>
          <button type="button" data-d="24h">24 ore</button>
          <button type="button" data-d="168h">7 giorni</button>
          <button type="button" data-d="720h">30 giorni</button>
          <button type="button" data-d="custom">Personalizzata</button>
        </div>
        <input id="n-dur-custom" class="hidden" placeholder="es. 1000h, 45h30m" style="margin-top:8px" spellcheck="false"></div>
      <div class="err" id="n-err"></div>
    </form>
    <div class="modal-foot"><button class="btn ghost" data-close>Annulla</button>
      <button class="btn primary" id="n-ok" form="f-nuovo">${icon('lock')}<span>Emetti certificato</span></button></div>`);

  const nome = $('#n-nome', m.el), san = $('#n-san', m.el), err = $('#n-err', m.el);

  const aggiorna = () => {
    const cn = normalizza(nome.value);
    const prev = $('#n-prev', m.el);
    if (!cn) { prev.classList.add('hidden'); }
    else {
      const esiste = S.app.certs.some((c) => c.nome === cn);
      prev.className = `preview ${esiste ? 'warn' : ''}`;
      prev.innerHTML = esiste
        ? `${icon('alert')}<span>Esiste già <b>${esc(cn)}</b>: verrà sostituito (con backup).</span>`
        : `${icon('info')}<span>Verrà creato <b>${esc(cn)}</b></span>`;
    }
    nome.setAttribute('aria-invalid', cn && !NOME_RE.test(cn) ? 'true' : 'false');
    // chip e suggerimenti
    $$('.chip', m.el).forEach((x) => x.remove());
    sans.forEach((s, i) => {
      const ch = document.createElement('span');
      ch.className = `chip ${IP_RE.test(s) ? 'ip' : ''}`;
      ch.innerHTML = `${esc(s)}<button type="button" title="Rimuovi">×</button>`;
      ch.querySelector('button').onclick = () => { sans.splice(i, 1); aggiorna(); };
      $('#n-chips', m.el).insertBefore(ch, san);
    });
    const sugg = [];
    if (cn && NOME_RE.test(cn) && cn !== 'localhost') {
      sugg.push(`www.${cn.replace(/^\*\./, '')}`);
      const corto = cn.split('.')[0];
      if (corto && corto !== cn && corto !== '*') sugg.push(corto);
    }
    $('#n-sugg', m.el).innerHTML = sugg.filter((s) => !sans.includes(s)).map((s) => `<button type="button" data-s="${esc(s)}">+ ${esc(s)}</button>`).join('');
    $$('#n-sugg button', m.el).forEach((b) => (b.onclick = () => { sans.push(b.dataset.s); aggiorna(); san.focus(); }));
  };

  const aggiungiSan = () => {
    const parti = san.value.split(/[\s,;]+/).map((s) => s.trim()).filter(Boolean);
    for (const p of parti) {
      if (!SAN_RE.test(p)) { err.textContent = `Nome alternativo non valido: ${p}`; return false; }
      if (!sans.includes(p)) sans.push(p);
    }
    san.value = '';
    err.textContent = '';
    aggiorna();
    return true;
  };

  nome.addEventListener('input', () => { err.textContent = ''; aggiorna(); });
  san.addEventListener('keydown', (e) => {
    if (['Enter', ',', ' ', 'Tab'].includes(e.key) && san.value.trim()) { e.preventDefault(); aggiungiSan(); }
    else if (e.key === 'Enter') e.preventDefault();
    else if (e.key === 'Backspace' && !san.value && sans.length) { sans.pop(); aggiorna(); }
  });
  san.addEventListener('blur', () => san.value.trim() && aggiungiSan());
  $('#n-chips', m.el).addEventListener('click', () => san.focus());
  $$('#n-dur button', m.el).forEach((b) => (b.onclick = () => {
    $$('#n-dur button', m.el).forEach((x) => x.classList.toggle('active', x === b));
    const custom = b.dataset.d === 'custom';
    $('#n-dur-custom', m.el).classList.toggle('hidden', !custom);
    durata = custom ? '' : b.dataset.d;
    if (custom) $('#n-dur-custom', m.el).focus();
  }));

  $('#f-nuovo', m.el).addEventListener('submit', async (e) => {
    e.preventDefault();
    if (san.value.trim() && !aggiungiSan()) return;
    const cn = normalizza(nome.value);
    if (!cn) { err.textContent = 'Inserisci il nome del certificato.'; nome.focus(); return; }
    if (!NOME_RE.test(cn) || cn.includes('..')) { err.textContent = `Nome non valido: ${cn}`; nome.focus(); return; }
    const custom = $('#n-dur-custom', m.el);
    const d = custom.classList.contains('hidden') ? durata : custom.value.trim();
    if (d && !/^(\d+(\.\d+)?(ns|us|µs|ms|s|m|h))+$/.test(d)) { err.textContent = 'Durata non valida: usa ad esempio 720h o 45h30m.'; return; }
    try {
      const out = await occupato($('#n-ok', m.el), () => conPassword((pw, ric) =>
        invoke('emetti', { nome: cn, sans: [...sans], durata: d, passwordInserita: pw, ricorda: ric })));
      if (out === undefined) return;
      m.close();
      toast('ok', `${cn} emesso`, 'Certificato e chiave salvati.', out);
      await carica();
      apriDrawer(cn);
    } catch (ex) {
      err.textContent = ultimaRiga(ex, 'Emissione non riuscita');
    }
  });
  aggiorna();
  nome.focus();
}

// ------------------------------------------------------------------ dialoghi generici
const pilaModali = [];

function modale(html, { wide = false } = {}) {
  const ov = $('#overlay');
  const el = document.createElement('div');
  el.className = `modal ${wide ? 'wide' : ''}`;
  el.innerHTML = html;
  el.addEventListener('click', (e) => e.stopPropagation());
  ov.innerHTML = '';
  ov.appendChild(el);
  ov.classList.remove('hidden');
  let chiuso = false;
  const m = {
    el,
    onClose: null,
    close() {
      if (chiuso) return;
      chiuso = true;
      pilaModali.splice(pilaModali.indexOf(m), 1);
      ov.classList.add('hidden');
      ov.innerHTML = '';
      m.onClose?.();
    },
  };
  pilaModali.push(m);
  ov.onclick = () => m.close();
  $$('[data-close]', el).forEach((b) => (b.onclick = (e) => { e.preventDefault(); m.close(); }));
  return m;
}

function conferma({ titolo, testo, ok = 'Conferma', icona = 'info', pericolo = false }) {
  return new Promise((resolve) => {
    const m = modale(`
      <div class="modal-head"><div class="m-ico ${pericolo ? 'danger' : ''}">${icon(icona)}</div><div><h3>${esc(titolo)}</h3></div></div>
      <div class="modal-body">${testo}</div>
      <div class="modal-foot"><button class="btn ghost" data-close>Annulla</button>
        <button class="btn ${pericolo ? 'danger solid' : 'primary'}" id="c-ok">${esc(ok)}</button></div>`);
    let esito = false;
    m.onClose = () => resolve(esito);
    $('#c-ok', m.el).onclick = () => { esito = true; m.close(); };
    $('#c-ok', m.el).focus();
  });
}

function mostra({ titolo, html, icona = 'info', wide = false }) {
  return new Promise((resolve) => {
    const m = modale(`
      <div class="modal-head"><div class="m-ico">${icon(icona)}</div><div><h3>${esc(titolo)}</h3></div></div>
      <div class="modal-body">${html}</div>
      <div class="modal-foot"><button class="btn primary" data-close>Chiudi</button></div>`, { wide });
    m.onClose = resolve;
  });
}

function chiediPassword({ soloSalva = false } = {}) {
  return new Promise((resolve) => {
    const m = modale(`
      <div class="modal-head"><div class="m-ico">${icon('key')}</div><div><h3>Password della CA</h3>
        <p>${soloSalva ? 'Verrà salvata per la rigenerazione automatica.' : 'Serve per firmare il certificato con il provisioner JWK.'}</p></div></div>
      <form class="modal-body" id="p-form">
        <label class="field"><span>Password del provisioner</span><input type="password" id="p-pw" autocomplete="current-password"></label>
        ${soloSalva ? '' : `<label class="check"><input type="checkbox" id="p-ric" checked> Ricorda fino alla chiusura dell'app</label>
        <label class="check"><input type="checkbox" id="p-salva"> Salva in <code>${esc(S.app.config.password_file)}</code> (permessi 600)</label>`}
        <div class="err" id="p-err"></div>
      </form>
      <div class="modal-foot"><button class="btn ghost" data-close>Annulla</button>
        <button class="btn primary" form="p-form">${soloSalva ? 'Salva' : 'Continua'}</button></div>`);
    let r = null;
    m.onClose = () => resolve(r);
    $('#p-pw', m.el).focus();
    $('#p-form', m.el).onsubmit = (e) => {
      e.preventDefault();
      const pw = $('#p-pw', m.el).value;
      if (!pw) { $('#p-err', m.el).textContent = 'Inserisci la password.'; return; }
      r = { pw, ricorda: soloSalva || $('#p-ric', m.el).checked, salva: soloSalva || $('#p-salva', m.el).checked };
      m.close();
    };
  });
}

// ------------------------------------------------------------------ notifiche
function toast(tipo, titolo, msg = '', dettagli = '') {
  const t = document.createElement('div');
  const cls = tipo === 'ok' ? 't-valido' : tipo === 'err' ? 't-scaduto' : 't-tutti';
  t.className = `toast ${cls}`;
  t.innerHTML = `<div class="t-ico">${icon(tipo === 'ok' ? 'check' : tipo === 'err' ? 'x' : 'info')}</div>
    <div class="t-body"><div class="t-title">${esc(titolo)}</div>${msg ? `<div class="t-msg">${esc(msg)}</div>` : ''}
    ${dettagli && dettagli !== msg ? '<button class="t-link">Mostra dettagli</button>' : ''}</div>
    <button class="icon-btn">${icon('x')}</button>`;
  const via = () => { t.classList.add('leave'); setTimeout(() => t.remove(), 200); };
  t.querySelector('.icon-btn').onclick = via;
  t.querySelector('.t-link')?.addEventListener('click', () => {
    via();
    mostra({ titolo, icona: tipo === 'err' ? 'alert' : 'file', wide: true, html: `<pre class="inspect selectable">${esc(dettagli)}</pre>` });
  });
  $('#toasts').appendChild(t);
  setTimeout(via, tipo === 'err' ? 10000 : 5000);
}

// ------------------------------------------------------------------ registro
async function renderLog() {
  $('#log-path').textContent = await invoke('percorso_log');
  const righe = await invoke('registro');
  $('#log').innerHTML = righe.length
    ? righe.map((r) => {
      const m = r.match(/^(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}|[^:]+ \d{2}:\d{2}:\d{2} [^:]*):\s?(.*)$/);
      const [quando, cosa] = m ? [m[1], m[2]] : ['', r];
      return `<div class="log-row ${/errore/i.test(cosa) ? 'error' : ''}"><time>${esc(quando)}</time><span class="selectable">${esc(cosa)}</span></div>`;
    }).join('')
    : '<div class="empty" style="border:0">Nessuna operazione registrata.</div>';
}

// ------------------------------------------------------------------ impostazioni
function renderSettings() {
  const f = $('#settings-form');
  const c = S.app.config;
  for (const k of ['certs_dir', 'password_file', 'provisioner', 'dominio', 'step_bin', 'soglia_critica', 'soglia_warning']) {
    f.elements[k].value = c[k] ?? '';
  }
  $('#cfg-path').textContent = S.app.config_path;
  $('#pw-state').innerHTML = S.app.password_salvata
    ? '<span class="ok-text">● Password salvata: emissione e rigenerazione non la chiedono</span>'
    : 'Nessuna password salvata: verrà chiesta quando serve.';
  $('#btn-forget-pw').classList.toggle('hidden', !S.app.password_sessione);
  renderCA();
  statoStep();
  anteprimaDominio();
}

function renderCA() {
  const ca = S.app.ca;
  $('#ca-info').innerHTML = ca
    ? `<dl class="kv"><dt>URL</dt><dd class="mono">${esc(ca.url)}</dd>
        <dt>Fingerprint</dt><dd class="mono">${esc(ca.fingerprint || '—')}</dd>
        <dt>Root</dt><dd class="mono">${esc(ca.root || '—')}</dd></dl>
       <small class="muted">Letti da <code>${esc(ca.file)}</code> (configurazione di step, condivisa con il Terminale)</small>`
    : `<p class="ko-text">● Nessuna CA configurata</p>
       <small class="muted">Manca <code>${esc(S.app.step_defaults)}</code>: indica URL e fingerprint della tua CA.</small>`;
  $('#btn-ca').lastElementChild.textContent = ca ? 'Cambia CA…' : 'Configura CA…';
  $('#btn-ca-export').disabled = !ca;
}

function configuraCA() {
  const ca = S.app?.ca;
  const m = modale(`
    <div class="modal-head"><div class="m-ico">${icon('shield')}</div><div><h3>Configura la CA</h3>
      <p>Esegue <code>step ca bootstrap</code>: scarica la root della CA e ne verifica il fingerprint.</p></div></div>
    <form class="modal-body" id="ca-form">
      <label class="field"><span>URL della CA</span>
        <input id="ca-url" placeholder="https://ca.esempio.lan" value="${esc(ca?.url || '')}" spellcheck="false" autocomplete="off"></label>
      <label class="field"><span>Fingerprint della root (SHA-256)</span>
        <input id="ca-fp" class="mono" placeholder="64 caratteri esadecimali" value="${esc(ca?.fingerprint || '')}" spellcheck="false" autocomplete="off">
        <small>Sul server: <code>step certificate fingerprint $(step path)/certs/root_ca.crt</code></small></label>
      ${ca ? '<p class="muted">La configurazione attuale di step verrà sostituita: vale anche per <code>certificati.sh</code> e per il Terminale.</p>' : ''}
      <div class="err" id="ca-err"></div>
    </form>
    <div class="modal-foot"><button class="btn ghost" data-close>Annulla</button>
      <button class="btn primary" form="ca-form" id="ca-ok">Configura</button></div>`);
  $('#ca-url', m.el).focus();
  $('#ca-form', m.el).onsubmit = async (e) => {
    e.preventDefault();
    const url = $('#ca-url', m.el).value.trim();
    const fingerprint = $('#ca-fp', m.el).value.trim().replace(/[\s:]/g, '');
    $('#ca-err', m.el).textContent = '';
    try {
      await occupato($('#ca-ok', m.el), () => invoke('configura_ca', { url, fingerprint }));
      m.close();
      toast('ok', 'CA configurata', url);
      await carica();
      controllaCA();
    } catch (err) {
      $('#ca-err', m.el).textContent = ultimaRiga(String(err), 'Configurazione non riuscita');
    }
  };
}

// ------------------------------------------------------------------ procedura guidata
const PASSI = [
  { id: 'step', titolo: 'step' },
  { id: 'ca', titolo: 'CA' },
  { id: 'password', titolo: 'Password' },
  { id: 'root', titolo: 'Root' },
  { id: 'preferenze', titolo: 'Preferenze' },
  { id: 'fine', titolo: 'Fine' },
];

/** Wizard: installa step, configura la CA, il provisioner, la password, la root e le preferenze. */
async function procedura() {
  const W = { i: 0, st: null, provs: null, prov: '', pwOk: false, caOk: null, caErr: '', fatti: {}, saltati: new Set() };
  const m = modale(`
    <div class="modal-head"><div class="m-ico">${icon('shield')}</div><div><h3>Configurazione guidata</h3>
      <p>step, Certificate Authority, password e preferenze di MyCert</p></div></div>
    <ol class="wiz-steps" id="w-steps"></ol>
    <div class="modal-body wiz-body" id="w-body"></div>
    <div class="modal-foot"><button class="btn ghost" id="w-back">Indietro</button><span style="flex:1"></span>
      <button class="btn ghost" id="w-skip">Salta</button><button class="btn primary" id="w-next">Avanti</button></div>`, { wide: true });
  m.onClose = async () => { await carica(); controllaCA(); };
  const corpo = $('#w-body', m.el);
  const avanti = $('#w-next', m.el);

  const aggiornaStato = async () => {
    W.st = await invoke('setup_stato');
    S.app = await invoke('stato');
  };
  const riga = (ok, testo) => `<p class="${ok ? 'ok-text' : 'ko-text'}">● ${testo}</p>`;
  const errore = (id, e) => { $(id, m.el).textContent = ultimaRiga(String(e), 'Operazione non riuscita'); };
  const dettagli = (t) => (t ? `<details><summary>${icon('chevron')}Dettagli</summary><pre class="inspect selectable">${esc(t)}</pre></details>` : '');

  const passi = {
    async step() {
      const st = W.st;
      if (st.step) {
        corpo.innerHTML = `${riga(true, esc(st.step_versione || 'step installato'))}
          <p class="muted mono">${esc(st.step)}</p>${dettagli(W.fatti.step)}
          <p class="muted">MyCert usa la CLI <b>step</b> di Smallstep per parlare con la CA.</p>`;
        return true;
      }
      corpo.innerHTML = `${riga(false, 'step non è installato')}
        <p>MyCert usa la CLI <b>step</b> di Smallstep per parlare con la CA. Scegli come installarla:</p>
        <div class="wiz-choice">
          ${st.gestore ? `<div><button class="btn primary" id="w-gestore">${icon('download')}<span>Installa con ${esc(st.gestore)}</span></button>
            <small class="muted">Consigliato: step si aggiorna con ${esc(st.gestore)} e lo trova anche il Terminale (<code>certificati.sh</code>).</small></div>` : ''}
          <div><button class="btn ${st.gestore ? '' : 'primary'}" id="w-download">${icon('download')}<span>Scarica da GitHub</span></button>
            <small class="muted">Versione ufficiale più recente, SHA-256 verificato, installata in <code>${esc(st.destinazione)}</code> senza permessi di amministratore.</small></div>
        </div>
        <p class="muted">L'installazione può richiedere qualche minuto.</p>
        <label class="field" style="margin-top:18px"><span>Oppure indica dove si trova step</span>
          <div class="wiz-inline"><input id="w-path" spellcheck="false" placeholder="/percorso/di/step"><button class="btn" id="w-usa">Usa</button></div></label>
        <div class="err" id="w-err"></div>`;
      const installa = async (btn, metodo) => {
        $('#w-err', m.el).textContent = '';
        try {
          W.fatti.step = await occupato(btn, () => invoke('installa_step', { metodo }));
          toast('ok', 'step installato', ultimaRiga(W.fatti.step));
          await aggiornaStato();
          mostraPasso();
        } catch (e) { errore('#w-err', e); }
      };
      $('#w-gestore', m.el)?.addEventListener('click', (e) => installa(e.currentTarget, 'gestore'));
      $('#w-download', m.el).onclick = (e) => installa(e.currentTarget, 'download');
      $('#w-usa', m.el).onclick = async () => {
        const percorso = $('#w-path', m.el).value.trim();
        const p = percorso && await invoke('verifica_step', { percorso });
        if (!p) { $('#w-err', m.el).textContent = 'step non trovato in quel percorso.'; return; }
        try { await invoke('salva_config', { config: { ...S.app.config, step_bin: p } }); await aggiornaStato(); mostraPasso(); }
        catch (e) { errore('#w-err', e); }
      };
      return false;
    },

    async ca() {
      const ca = W.st.ca;
      const form = (v = {}) => `
        <form id="w-ca">
          <label class="field"><span>URL della CA</span><input id="w-url" placeholder="https://ca.esempio.lan" value="${esc(v.url || '')}" spellcheck="false" autocomplete="off"></label>
          <label class="field"><span>Fingerprint della root (SHA-256)</span><input id="w-fp" class="mono" placeholder="64 caratteri esadecimali" value="${esc(v.fingerprint || '')}" spellcheck="false" autocomplete="off">
            <small>Sul server: <code>step certificate fingerprint $(step path)/certs/root_ca.crt</code></small></label>
          <button class="btn primary" id="w-boot">${icon('shield')}<span>Configura (step ca bootstrap)</span></button>
        </form><div class="err" id="w-err"></div>`;
      if (!ca || W.cambiaCA) {
        corpo.innerHTML = `<p>Indica la tua CA Smallstep: step ne scarica la root e ne verifica il fingerprint.
          La configurazione vale anche per <code>certificati.sh</code> e per il Terminale.</p>${form(ca || {})}`;
        $('#w-url', m.el).focus();
        $('#w-ca', m.el).onsubmit = async (e) => {
          e.preventDefault();
          const url = $('#w-url', m.el).value.trim();
          const fingerprint = $('#w-fp', m.el).value.trim().replace(/[\s:]/g, '');
          try {
            await occupato($('#w-boot', m.el), () => invoke('configura_ca', { url, fingerprint }));
            W.cambiaCA = false; W.caOk = null; W.provs = null;
            await aggiornaStato();
            mostraPasso();
          } catch (err) { errore('#w-err', err); }
        };
        return false;
      }
      corpo.innerHTML = `<dl class="kv"><dt>URL</dt><dd class="mono">${esc(ca.url)}</dd>
          <dt>Fingerprint</dt><dd class="mono">${esc(ca.fingerprint || '—')}</dd><dt>Root</dt><dd class="mono">${esc(ca.root || '—')}</dd></dl>
        <div id="w-health"><p class="muted"><span class="spin"></span> Verifica della CA (step ca health)…</p></div>
        <div class="wiz-inline"><button class="btn" id="w-retry">${icon('refresh')}<span>Verifica di nuovo</span></button>
          <button class="btn ghost" id="w-cambia">Cambia CA…</button></div>`;
      $('#w-cambia', m.el).onclick = () => { W.cambiaCA = true; mostraPasso(); };
      const verifica = async () => {
        $('#w-health', m.el).innerHTML = '<p class="muted"><span class="spin"></span> Verifica della CA (step ca health)…</p>';
        try { await invoke('ca_health'); W.caOk = true; W.caErr = ''; } catch (e) { W.caOk = false; W.caErr = String(e); }
        if (!m.el.isConnected || PASSI[W.i].id !== 'ca') return;
        const reteLocale = /no route to host/i.test(W.caErr) && W.st.os === 'macos';
        $('#w-health', m.el).innerHTML = W.caOk ? riga(true, 'CA raggiungibile')
          : riga(false, 'CA non raggiungibile') + (reteLocale
            ? '<p>macOS blocca l\'accesso alla rete locale: consenti MyCert in <b>Impostazioni di Sistema › Privacy e sicurezza › Rete locale</b>, poi riprova.</p>'
            : `<pre class="inspect selectable">${esc(W.caErr)}</pre>`);
        avanti.disabled = !W.caOk;
      };
      $('#w-retry', m.el).onclick = verifica;
      verifica();
      return false;
    },

    async password() {
      if (!W.provs) {
        corpo.innerHTML = '<p class="muted"><span class="spin"></span> Lettura dei provisioner della CA…</p>';
        try { W.provs = await invoke('provisioner_jwk'); } catch (e) {
          corpo.innerHTML = `${riga(false, 'Impossibile leggere i provisioner')}<pre class="inspect selectable">${esc(String(e))}</pre>`;
          return false;
        }
        W.prov = W.provs.includes(S.app.config.provisioner) ? S.app.config.provisioner : W.provs[0];
      }
      const salvata = S.app.password_salvata;
      corpo.innerHTML = `
        <div class="field"><span>Provisioner JWK</span>
          ${W.provs.length > 1
            ? W.provs.map((p) => `<label class="check"><input type="radio" name="w-prov" value="${esc(p)}" ${p === W.prov ? 'checked' : ''}> ${esc(p)}</label>`).join('')
            : `<div class="mono">${esc(W.prov)}</div>`}
          <small>MyCert lo usa per firmare i certificati con la password della CA.</small></div>
        <form id="w-pw">
          <label class="field"><span>Password del provisioner</span><input type="password" id="w-pass" autocomplete="current-password"
            placeholder="${salvata ? 'già salvata: lascia vuoto per verificarla' : ''}">
            <small>Viene verificata decifrando in locale la chiave del provisioner: nessun certificato viene emesso.</small></label>
          <label class="check"><input type="checkbox" id="w-salva" ${salvata ? '' : 'checked'}> Salva in <code>${esc(S.app.config.password_file)}</code> (permessi 600)</label>
          <button class="btn" id="w-verifica">${icon('key')}<span>Verifica${salvata ? '' : ' e salva'}</span></button>
        </form>
        <div id="w-esito">${W.pwOk ? riga(true, 'Password verificata') : ''}</div><div class="err" id="w-err"></div>
        <p class="muted">Facoltativa: se non la salvi, MyCert la chiede quando serve.</p>`;
      $$('[name="w-prov"]', m.el).forEach((r) => (r.onchange = () => { W.prov = r.value; W.pwOk = false; $('#w-esito', m.el).innerHTML = ''; }));
      const salva = $('#w-salva', m.el);
      salva.onchange = () => { $('#w-verifica span', m.el).textContent = salva.checked ? 'Verifica e salva' : 'Verifica'; };
      $('#w-pw', m.el).onsubmit = async (e) => {
        e.preventDefault();
        $('#w-err', m.el).textContent = '';
        const password = $('#w-pass', m.el).value;
        try {
          const r = await occupato($('#w-verifica', m.el), () => invoke('verifica_password',
            { provisioner: W.prov, password, salva: !!password && salva.checked }));
          W.pwOk = true;
          $('#w-esito', m.el).innerHTML = riga(true, esc(r.replace(/^✅\s*/, '')));
          $('#w-pass', m.el).value = '';
          S.app = await invoke('stato');
        } catch (err) { W.pwOk = false; $('#w-esito', m.el).innerHTML = ''; errore('#w-err', err); }
      };
      return true;
    },

    async root() {
      const st = W.st;
      const come = { macos: 'macOS chiederà la password del Mac; la root diventa attendibile per il tuo utente (Portachiavi).',
        windows: 'Windows chiederà conferma; la root viene aggiunta ai certificati attendibili del tuo utente.',
        linux: 'Verrà chiesta la password di amministratore (pkexec); la root viene aggiunta ai certificati del sistema.' }[st.os];
      if (!st.ca) { corpo.innerHTML = riga(false, 'Configura prima la CA'); return true; }
      corpo.innerHTML = `
        <p>Installando la root della CA tra i certificati attendibili, browser e programmi di questo computer
          si fidano dei certificati emessi dalla tua CA (niente avvisi di sicurezza).</p>
        ${st.root_attendibile === true ? riga(true, 'La root della CA è già attendibile su questo computer') : ''}
        ${st.root_attendibile === false ? riga(false, 'La root della CA non è ancora attendibile') : ''}
        ${st.root_attendibile !== true ? `<button class="btn primary" id="w-root">${icon('shield')}<span>Installa la root</span></button>
          <p class="muted">${come}</p>` : ''}
        <p class="muted mono">${esc(st.ca.root)}</p>
        <div id="w-esito"></div><div class="err" id="w-err"></div>
        <p class="muted">Firefox usa un archivio proprio se non è impostato per fidarsi del sistema; gli altri computer
          possono usare i file di <b>Esporta certificati CA</b> nelle Impostazioni.</p>`;
      $('#w-root', m.el)?.addEventListener('click', async (e) => {
        $('#w-err', m.el).textContent = '';
        try {
          const r = await occupato(e.currentTarget, () => invoke('installa_root'));
          W.fatti.root = true;
          await aggiornaStato();
          await mostraPasso();
          $('#w-esito', m.el).innerHTML = `<pre class="inspect selectable">${esc(r)}</pre>`;
        } catch (err) { errore('#w-err', err); }
      });
      return true;
    },

    async preferenze() {
      const c = S.app.config;
      const auto = S.app.dominio_effettivo && !c.dominio ? S.app.dominio_effettivo : '';
      corpo.innerHTML = `
        <form id="w-pref">
          <label class="field"><span>Cartella dei certificati</span><input name="certs_dir" value="${esc(c.certs_dir)}" required spellcheck="false">
            <small>Condivisa con <code>certificati.sh</code>.</small></label>
          <label class="field"><span>Dominio di default</span><input name="dominio" value="${esc(c.dominio)}" placeholder="${esc(auto ? `automatico: ${auto}` : 'automatico (dall\'URL della CA)')}" spellcheck="false">
            <small>Aggiunto ai nomi senza punto: <b>app</b> → <b id="w-dom">app.${esc(c.dominio || auto || '…')}</b></small></label>
          <div class="row2">
            <label class="field"><span>Avviso critico entro (giorni)</span><input name="soglia_critica" type="number" min="0" value="${c.soglia_critica}" required></label>
            <label class="field"><span>Avviso entro (giorni)</span><input name="soglia_warning" type="number" min="0" value="${c.soglia_warning}" required></label>
          </div>
        </form><div class="err" id="w-err"></div>`;
      const f = $('#w-pref', m.el);
      f.elements.dominio.oninput = () => { $('#w-dom', m.el).textContent = `app.${f.elements.dominio.value.trim() || auto || '…'}`; };
      return true;
    },

    async fine() {
      const st = W.st;
      const voce = (ok, testo) => `<li class="${ok ? 'ok-text' : 'muted'}">${ok ? '✓' : '–'} ${testo}</li>`;
      corpo.innerHTML = `<ul class="wiz-summary">
          ${voce(!!st.step, st.step ? `step: ${esc(st.step_versione || st.step)}` : 'step non installato')}
          ${voce(!!st.ca, st.ca ? `CA: ${esc(st.ca.url)}` : 'CA non configurata')}
          ${voce(W.pwOk || S.app.password_salvata, W.pwOk ? `Password verificata (${esc(W.prov)})` : S.app.password_salvata ? 'Password salvata' : 'Password: verrà chiesta quando serve')}
          ${voce(st.root_attendibile === true || W.fatti.root, st.root_attendibile === true || W.fatti.root ? 'Root della CA attendibile' : 'Root della CA non installata nel sistema')}
          ${voce(true, `Certificati in ${esc(S.app.config.certs_dir)}`)}
        </ul>
        <p class="muted">Puoi ripetere la procedura dalle Impostazioni.</p>`;
      return true;
    },
  };

  async function mostraPasso() {
    const p = PASSI[W.i];
    $('#w-steps', m.el).innerHTML = PASSI.map((x, j) =>
      W.saltati.has(x.id) && j !== W.i
        ? `<li class="skipped" title="Saltato"><span>${j + 1}</span>${esc(x.titolo)}</li>`
        : `<li class="${j < W.i ? 'done' : j === W.i ? 'current' : ''}"><span>${j < W.i ? icon('check') : j + 1}</span>${esc(x.titolo)}</li>`).join('');
    $('#w-back', m.el).style.visibility = W.i ? 'visible' : 'hidden';
    $('#w-skip', m.el).classList.toggle('hidden', p.id === 'fine');
    avanti.textContent = p.id === 'fine' ? (S.app.certs.length ? 'Chiudi' : 'Crea il primo certificato') : 'Avanti';
    avanti.disabled = false;
    const pronto = await passi[p.id]();
    if (PASSI[W.i] === p) avanti.disabled = !pronto;
  }

  async function salvaPreferenze() {
    const f = $('#w-pref', m.el);
    if (!f.reportValidity()) return false;
    const config = {
      ...S.app.config,
      certs_dir: f.elements.certs_dir.value.trim(),
      dominio: f.elements.dominio.value.trim(),
      soglia_critica: Number(f.elements.soglia_critica.value),
      soglia_warning: Number(f.elements.soglia_warning.value),
      // provisioner esplicito solo se la CA ne ha più di uno (o era già impostato)
      provisioner: W.prov && (W.provs?.length > 1 || S.app.config.provisioner) ? W.prov : S.app.config.provisioner,
    };
    try {
      await invoke('salva_config', { config });
      S.app = await invoke('stato');
      return true;
    } catch (e) { errore('#w-err', e); return false; }
  }

  $('#w-back', m.el).onclick = () => { if (W.i) { W.i--; mostraPasso(); } };
  // un passo saltato resta "da fare" solo se non era già a posto
  const completo = (id) => ({
    step: !!W.st.step,
    ca: !!W.st.ca && W.caOk === true,
    password: W.pwOk || S.app.password_salvata,
    root: W.st.root_attendibile === true || !!W.fatti.root,
  })[id] || false;
  $('#w-skip', m.el).onclick = () => {
    const id = PASSI[W.i].id;
    if (completo(id)) W.saltati.delete(id); else W.saltati.add(id);
    W.i++;
    mostraPasso();
  };
  avanti.onclick = async () => {
    const id = PASSI[W.i].id;
    if (id === 'preferenze' && !(await occupato(avanti, salvaPreferenze))) return;
    if (id === 'fine') {
      const nuovo = !S.app.certs.length;
      m.close();
      if (nuovo) setTimeout(() => nuovoCertificato(), 50);
      return;
    }
    W.saltati.delete(id);
    W.i++;
    mostraPasso();
  };

  corpo.innerHTML = '<p class="muted"><span class="spin"></span> Controllo della configurazione…</p>';
  try { await aggiornaStato(); } catch (e) { corpo.innerHTML = `<pre class="inspect selectable">${esc(String(e))}</pre>`; return; }
  // si parte dal primo passo da completare
  W.i = !W.st.step ? 0 : !W.st.ca ? 1 : 0;
  mostraPasso();
}

function anteprimaDominio() {
  const v = $('#settings-form').elements.dominio.value.trim();
  const auto = S.app.ca ? S.app.dominio_effettivo : '';
  $('#dom-preview').textContent = v || auto ? `app.${v || auto}` : 'app (nessun dominio)';
  $('#settings-form').elements.dominio.placeholder = auto ? `automatico: ${auto}` : 'automatico (dall\'URL della CA)';
}

async function statoStep() {
  const v = $('#settings-form').elements.step_bin.value.trim();
  const p = await invoke('verifica_step', { percorso: v });
  $('#step-state').innerHTML = p ? `<span class="ok-text">● ${esc(p)}</span>` : '<span class="ko-text">● step non trovato</span>';
}

async function salvaSettings(e) {
  e.preventDefault();
  const f = e.currentTarget.elements;
  const config = {
    certs_dir: f.certs_dir.value.trim(),
    password_file: f.password_file.value.trim(),
    provisioner: f.provisioner.value.trim(),
    dominio: f.dominio.value.trim(),
    step_bin: f.step_bin.value.trim(),
    soglia_critica: parseInt(f.soglia_critica.value, 10),
    soglia_warning: parseInt(f.soglia_warning.value, 10),
  };
  try {
    const p = await invoke('salva_config', { config });
    toast('ok', 'Impostazioni salvate', p);
    await carica();
    controllaCA();
  } catch (err) {
    toast('err', 'Impostazioni non salvate', String(err));
  }
}

// ------------------------------------------------------------------ navigazione, tema, scorciatoie
function vai(view) {
  $$('.nav-item').forEach((b) => b.classList.toggle('active', b.dataset.view === view));
  $$('.view').forEach((v) => v.classList.toggle('hidden', v.id !== `view-${view}`));
  if (view !== 'certs') chiudiDrawer();
  if (view === 'log') renderLog().catch((e) => toast('err', 'Registro non disponibile', String(e)));
  if (view === 'settings') renderSettings();
}

function tema(t) {
  if (t === 'auto') delete document.documentElement.dataset.theme;
  else document.documentElement.dataset.theme = t;
  $$('[data-theme-set]').forEach((b) => b.classList.toggle('active', b.dataset.themeSet === t));
  try { localStorage.setItem('mycert-tema', t); } catch { /* storage non disponibile */ }
}

function init() {
  applyIcons();
  let t = 'auto';
  try { t = localStorage.getItem('mycert-tema') || 'auto'; } catch { /* ignora */ }
  tema(t);
  $$('[data-theme-set]').forEach((b) => (b.onclick = () => tema(b.dataset.themeSet)));
  $$('.nav-item').forEach((b) => (b.onclick = () => vai(b.dataset.view)));
  $('#search').addEventListener('input', (e) => { S.q = e.target.value; renderCerts(); });
  $('#btn-new').onclick = () => nuovoCertificato();
  $('#btn-refresh').onclick = () => { carica(); controllaCA(); };
  $('#btn-backup').onclick = backup;
  $('#btn-log-refresh').onclick = () => renderLog();
  $('#ca-retry').onclick = (e) => { e.stopPropagation(); controllaCA(); };
  $('#ca-card').onclick = () => { if (!S.caOk) (S.app?.ca && S.app?.step ? vai('settings') : procedura()); };
  $('#btn-ca').onclick = configuraCA;
  $('#btn-wizard').onclick = procedura;
  $('#settings-form').addEventListener('submit', salvaSettings);
  $('#btn-ca-export').onclick = (e) => esportaCA(e.currentTarget);
  $('#settings-form').elements.dominio.addEventListener('input', anteprimaDominio);
  $('#settings-form').elements.step_bin.addEventListener('change', statoStep);
  $('#btn-save-pw').onclick = async () => {
    const r = await chiediPassword({ soloSalva: true });
    if (!r) return;
    try { toast('ok', 'Password salvata', await invoke('salva_password', { password: r.pw })); await carica(); }
    catch (e) { toast('err', 'Password non salvata', String(e)); }
  };
  $('#btn-forget-pw').onclick = async () => { await invoke('dimentica_password'); toast('ok', 'Password di sessione dimenticata'); carica(); };

  document.addEventListener('keydown', (e) => {
    const inCampo = /INPUT|TEXTAREA|SELECT/.test(document.activeElement?.tagName);
    if (e.key === 'Escape') {
      if (pilaModali.length) pilaModali[pilaModali.length - 1].close();
      else if (S.sel) chiudiDrawer();
      return;
    }
    if (inCampo || pilaModali.length || e.metaKey || e.ctrlKey || e.altKey) return;
    if (e.key === '/') { e.preventDefault(); vai('certs'); $('#search').focus(); }
    if (e.key === 'n') { e.preventDefault(); vai('certs'); nuovoCertificato(); }
  });

  $('#list').innerHTML = '<div class="skeleton"></div><div class="skeleton"></div><div class="skeleton"></div>';
  carica().then(() => {
    // primo avvio senza step o senza CA: procedura guidata
    if (S.app && (!S.app.step || !S.app.ca)) { S.caChiesta = true; procedura(); }
    controllaCA();
  });
  // aggiorna i giorni rimanenti ogni 10 minuti
  setInterval(carica, 10 * 60 * 1000);
}

document.addEventListener('DOMContentLoaded', init);
