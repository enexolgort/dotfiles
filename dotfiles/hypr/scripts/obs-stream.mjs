#!/usr/bin/env node
// Streaming helper for OBS (obs-websocket v5) + Hyprland + Twitch.
//   obs-stream.mjs daemon          background service, started by hyprland.lua
//   obs-stream.mjs mic             toggle the mic mute (Super+M, waybar click)
//   obs-stream.mjs live            start/stop the stream, after a rofi confirmation
//   obs-stream.mjs lock | unlock   called by lock.sh: pause scene + muted mic while locked
//
// The daemon: hides the screen capture while a private window has focus, writes the
// waybar status, sends Twitch notifications, feeds real audio levels to the overlay,
// keeps the end-of-stream recap, and silences other notifications while live.
// OBS password: $OBS_PASSWORD, else obs-websocket's own config.
import fs from 'node:fs';
import os from 'node:os';
import net from 'node:net';
import http from 'node:http';
import path from 'node:path';
import crypto from 'node:crypto';
import { execFile, execFileSync, spawnSync } from 'node:child_process';

const HOME = os.homedir();
const RUN = path.join(process.env.XDG_RUNTIME_DIR || '/tmp', 'obs-stream');
// Overlay project: holds the Twitch token (config.js) and receives recap.json.
const OBS_DIR = process.env.OBS_OVERLAY_DIR || path.join(HOME, 'Projects/OBS');
const MIC = process.env.OBS_MIC || 'Mic/Aux';
const MUSIC = process.env.OBS_MUSIC || 'Desktop Audio';
const PAUSE_SCENE = 'Néon · Pause';
const COVER = 'Néon · Confidentiel';
const WAYBAR_SIGNAL = 11;
const MAKO_MODE = 'stream';
// The overlay dashboard for the phone: only these files, on localhost; `tailscale serve`
// (tailnet only) proxies /control here and /obs-ws to OBS. Serving a folder would need root.
const PHONE_PORT = 4456;
const PHONE_FILES = { 'dashboard.html': 'text/html; charset=utf-8', 'config.js': 'text/javascript; charset=utf-8' };

// While one of these has focus, the cover hides the screen capture.
const PRIVATE = [
  { class: /^discord$/i },                              // DMs, server list
  { class: /^(obsidian|md\.obsidian\.obsidian)$/i },    // personal notes
  { class: /^filezilla$/i },                            // server addresses, saved logins
  { class: /^nm-connection-editor$/i },                 // Wi-Fi passwords
  { class: /^com\.obsproject\.studio$/i },              // stream key in settings, mirror effect
  { class: /^claude$/i },                               // Claude Code (Super+C): tokens, paths
  { class: /^kitty$/i, title: /^ssh /i },               // ssh-menu sessions
  { class: /^firefox$/i, title: /navigation privée|private browsing|gmail|outlook|proton ?mail|messenger|whatsapp|banque|bank|paypal|twitch developers|dev\.twitch|clé de stream|stream key/i },
];
// Layer surfaces (not windows): rofi shows clipboard history, Wi-Fi and SSH lists.
const PRIVATE_LAYERS = ['rofi'];

const log = (...a) => console.log(new Date().toTimeString().slice(0, 8), ...a);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const notify = (title, body = '', app = 'OBS') => execFile('notify-send', ['-a', app, title, body], () => {});
const osd = (msg, icon) => execFile('swayosd-client', ['--custom-message', msg, '--custom-icon', icon], (e) => { if (e) notify(msg); });
const sha = (s) => crypto.createHash('sha256').update(s).digest('base64');

// ------------------------------------------------------------------ OBS client
function obsPassword() {
  if (process.env.OBS_PASSWORD) return process.env.OBS_PASSWORD;
  try {
    return JSON.parse(fs.readFileSync(path.join(HOME, '.config/obs-studio/plugin_config/obs-websocket/config.json'), 'utf8')).server_password || '';
  } catch { return ''; }
}
function obsConnect({ events = 0, onEvent = () => {} } = {}) {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(`ws://${process.env.OBS_HOST || '127.0.0.1'}:${process.env.OBS_PORT || 4455}`);
    const pending = new Map();
    let n = 0, ready = false;
    const req = (requestType, requestData = {}) => new Promise((res, rej) => {
      const requestId = String(++n);
      pending.set(requestId, { res, rej });
      ws.send(JSON.stringify({ op: 6, d: { requestType, requestId, requestData } }));
    });
    const closed = new Promise((res) => ws.addEventListener('close', res));
    ws.onerror = () => { if (!ready) reject(new Error('OBS unreachable')); };
    ws.onclose = (e) => {
      for (const p of pending.values()) p.rej(new Error('OBS closed'));
      pending.clear();
      if (!ready) reject(new Error(e.code === 4009 ? 'wrong obs-websocket password' : 'OBS unreachable'));
    };
    ws.onmessage = (ev) => {
      const { op, d } = JSON.parse(ev.data);
      if (op === 0) {
        const ident = { rpcVersion: 1, eventSubscriptions: events };
        if (d.authentication) ident.authentication = sha(sha(obsPassword() + d.authentication.salt) + d.authentication.challenge);
        ws.send(JSON.stringify({ op: 1, d: ident }));
      } else if (op === 2) { ready = true; resolve({ req, closed, close: () => ws.close() }); }
      else if (op === 5) onEvent(d.eventType, d.eventData || {});
      else if (op === 7) {
        const p = pending.get(d.requestId);
        if (!p) return;
        pending.delete(d.requestId);
        d.requestStatus.result ? p.res(d.responseData || {}) : p.rej(new Error(`${d.requestType}: ${d.requestStatus.comment || d.requestStatus.code}`));
      }
    };
    setTimeout(() => { if (!ready) { try { ws.close(); } catch {} reject(new Error('OBS did not answer')); } }, 4000).unref();
  });
}
async function withObs(fn, quiet = false) {
  let o;
  try { o = await obsConnect(); } catch (e) { if (!quiet) notify('OBS', e.message); return 1; }
  try { await fn(o); return 0; } catch (e) { if (!quiet) notify('OBS', e.message); return 1; } finally { o.close(); }
}

// ------------------------------------------------------------------ one-shot commands
const cmdMic = () => withObs(async (o) => {
  const { inputMuted } = await o.req('ToggleInputMute', { inputName: MIC });
  osd(inputMuted ? 'Micro coupé' : 'Micro actif', inputMuted ? 'microphone-sensitivity-muted-symbolic' : 'audio-input-microphone-symbolic');
});

const cmdLive = () => withObs(async (o) => {
  const { outputActive } = await o.req('GetStreamStatus');
  const yes = outputActive ? 'Oui, arrêter le live' : 'Oui, démarrer le live';
  const r = spawnSync('rofi', ['-dmenu', '-i', '-p', outputActive ? 'Arrêter le live ?' : 'Démarrer le live ?'], { input: `${yes}\nAnnuler\n`, encoding: 'utf8' });
  if ((r.stdout || '').trim() === yes) await o.req(outputActive ? 'StopStream' : 'StartStream');
});

const LOCK_STATE = path.join(RUN, 'lock.json');
const cmdLock = () => withObs(async (o) => {
  const [s, r] = await Promise.all([o.req('GetStreamStatus'), o.req('GetRecordStatus')]);
  if (!s.outputActive && !r.outputActive) return;
  if (!fs.existsSync(LOCK_STATE)) {
    const { currentProgramSceneName: scene } = await o.req('GetCurrentProgramScene');
    const { inputMuted } = await o.req('GetInputMute', { inputName: MIC });
    fs.mkdirSync(RUN, { recursive: true });
    fs.writeFileSync(LOCK_STATE, JSON.stringify({ scene, inputMuted }));
  }
  await o.req('SetCurrentProgramScene', { sceneName: PAUSE_SCENE });
  await o.req('SetInputMute', { inputName: MIC, inputMuted: true });
}, true);

const cmdUnlock = async () => {
  let st;
  try { st = JSON.parse(fs.readFileSync(LOCK_STATE, 'utf8')); fs.rmSync(LOCK_STATE); } catch { return 0; }
  return withObs(async (o) => {
    // Leave the scene alone if it was changed while locked.
    const { currentProgramSceneName } = await o.req('GetCurrentProgramScene');
    if (currentProgramSceneName === PAUSE_SCENE && st.scene !== PAUSE_SCENE) await o.req('SetCurrentProgramScene', { sceneName: st.scene });
    await o.req('SetInputMute', { inputName: MIC, inputMuted: !!st.inputMuted });
  }, true);
};

// ------------------------------------------------------------------ daemon
const S = { obs: null, live: false, rec: false, duration: 0, kbps: 0, dropPct: 0, micMuted: false, scene: '', viewers: null, covered: false, coverItems: [] };

// --- waybar: one JSON file per module, waybar re-reads them on the signal
const fmtTime = (ms) => { const s = Math.floor(ms / 1000); return `${Math.floor(s / 3600)}:${String(Math.floor(s / 60) % 60).padStart(2, '0')}:${String(s % 60).padStart(2, '0')}`; };
const lastOut = {};
// A real-time signal kills a process with no handler, and waybar (started alongside
// this daemon) installs its handler late, so the first write doesn't signal it.
let signalWaybar = false;
function writeWaybar() {
  const out = {};
  if (!S.obs) out.live = out.mic = { text: '' };
  else {
    const cov = S.covered ? '  󰒃' : '';
    const lines = [`Scène : ${S.scene}`];
    if (S.covered) lines.push('Capture d\'écran masquée (fenêtre privée)');
    if (S.live) {
      lines.push(`Débit : ${S.kbps} kbps`, `Images perdues : ${S.dropPct.toFixed(1)} %`);
      if (S.rec) lines.push('Enregistrement en cours');
      lines.push('Clic : arrêter le live');
      out.live = { text: `● LIVE ${fmtTime(S.duration)}${S.viewers != null ? `  󰈈 ${S.viewers}` : ''}${cov}`, class: S.dropPct > 1 ? ['live', 'warn'] : ['live'], tooltip: lines.join('\n') };
    } else {
      lines.push('Clic : démarrer le live');
      out.live = { text: `${S.rec ? '● REC' : '󰐌 OFF'}${cov}`, class: [S.rec ? 'rec' : 'off'], tooltip: lines.join('\n') };
    }
    out.mic = { text: S.micMuted ? '󰍭 MUET' : '󰍬', class: [S.micMuted ? 'muted' : 'on'], tooltip: `${MIC} : ${S.micMuted ? 'coupé' : 'actif'}\nClic ou Super+M : basculer` };
  }
  let changed = false;
  for (const [k, v] of Object.entries(out)) {
    const s = JSON.stringify(v);
    if (lastOut[k] === s) continue;
    fs.writeFileSync(path.join(RUN, `${k}.json`), s + '\n');
    lastOut[k] = s;
    changed = true;
  }
  if (changed && signalWaybar) execFile('pkill', [`-RTMIN+${WAYBAR_SIGNAL}`, 'waybar'], () => {});
}

// --- recap for the "Fin du stream" scene (OBS_DIR/recap.json)
const RECAP = path.join(OBS_DIR, 'recap.json');
let recap = null;
try { recap = JSON.parse(fs.readFileSync(RECAP, 'utf8')); } catch {}
function saveRecap() { try { fs.writeFileSync(RECAP, JSON.stringify(recap, null, 1)); } catch (e) { log('recap:', e.message); } }
function startRecap(start = Date.now()) { recap = { start, end: null, peakViewers: 0, follows: [], subs: [], gifts: [], raids: [], bits: [] }; saveRecap(); }
function addRecap(list, item) { if (!S.live || !recap || recap.end) return; (recap[list] ||= []).push(item); saveRecap(); }

// --- privacy cover
const P = { cls: '', title: '', addr: '', layers: new Set(), timer: null };
const isPrivate = () => PRIVATE_LAYERS.some((l) => P.layers.has(l)) || PRIVATE.some((r) => r.class.test(P.cls) && (!r.title || r.title.test(P.title)));
function evalPrivacy() {
  clearTimeout(P.timer);
  if (isPrivate()) applyCover(true);
  else P.timer = setTimeout(() => applyCover(false), 400); // no flicker while alt-tabbing through
}
async function findCoverItems() {
  const items = [];
  const { scenes } = await S.obs.req('GetSceneList');
  for (const sc of scenes) {
    const { sceneItems } = await S.obs.req('GetSceneItemList', { sceneName: sc.sceneName });
    for (const it of sceneItems) if (it.sourceName === COVER) items.push({ sceneName: sc.sceneName, sceneItemId: it.sceneItemId });
  }
  S.coverItems = items;
}
async function applyCover(on, force = false) {
  if (S.covered === on && !force) return;
  S.covered = on;
  writeWaybar();
  if (!S.obs) return;
  await Promise.all(S.coverItems.map((i) => S.obs.req('SetSceneItemEnabled', { ...i, sceneItemEnabled: on }).catch(() => {})));
}

function hyprLoop() {
  const sig = process.env.HYPRLAND_INSTANCE_SIGNATURE;
  if (!sig) { log('not inside Hyprland: privacy cover off'); return; }
  try {
    const w = JSON.parse(execFileSync('hyprctl', ['activewindow', '-j'], { encoding: 'utf8' }) || '{}');
    P.cls = w.class || ''; P.title = w.title || ''; P.addr = (w.address || '').replace(/^0x/, '');
  } catch {}
  const c = net.createConnection(path.join(process.env.XDG_RUNTIME_DIR, 'hypr', sig, '.socket2.sock'));
  let buf = '';
  c.on('data', (d) => {
    buf += d;
    let i;
    while ((i = buf.indexOf('\n')) >= 0) {
      const line = buf.slice(0, i);
      buf = buf.slice(i + 1);
      const k = line.indexOf('>>');
      const ev = line.slice(0, k), data = line.slice(k + 2);
      if (ev === 'activewindow') { const j = data.indexOf(','); P.cls = data.slice(0, j); P.title = data.slice(j + 1); evalPrivacy(); }
      else if (ev === 'activewindowv2') P.addr = data;
      else if (ev === 'windowtitlev2') { const j = data.indexOf(','); if (data.slice(0, j) === P.addr) { P.title = data.slice(j + 1); evalPrivacy(); } }
      else if (ev === 'openlayer') { P.layers.add(data); evalPrivacy(); }
      else if (ev === 'closelayer') { P.layers.delete(data); evalPrivacy(); }
    }
  });
  c.on('error', () => {});
  c.on('close', () => setTimeout(hyprLoop, 3000));
  evalPrivacy();
}

// --- audio levels → overlay equalizer (obs-browser relays the event to every browser source)
const audio = { music: 0, mic: 0 };
let lastEmit = 0;
const level = (channels = []) => {
  let peak = 0;
  for (const c of channels) peak = Math.max(peak, c[1] || 0);
  return peak > 0 ? Math.max(0, Math.min(1, (20 * Math.log10(peak) + 50) / 50)) : 0;
};
function onMeters(inputs) {
  for (const i of inputs) {
    if (i.inputName === MUSIC) audio.music = level(i.inputLevelsMul);
    else if (i.inputName === MIC) audio.mic = level(i.inputLevelsMul);
  }
  const now = Date.now();
  if (!S.obs || now - lastEmit < 66) return;
  lastEmit = now;
  S.obs.req('CallVendorRequest', { vendorName: 'obs-browser', requestType: 'emit_event', requestData: { event_name: 'neon-audio', event_data: audio } }).catch(() => {});
}

const mako = (on) => execFile('makoctl', ['mode', on ? '-a' : '-r', MAKO_MODE], () => {});

// --- OBS connection, kept alive
function onObsEvent(type, d) {
  if (type === 'InputVolumeMeters') return onMeters(d.inputs || []);
  if (type === 'StreamStateChanged') {
    if (d.outputState === 'OBS_WEBSOCKET_OUTPUT_STARTED') { S.live = true; S.viewers = null; startRecap(); mako(true); }
    else if (d.outputState === 'OBS_WEBSOCKET_OUTPUT_STOPPED') {
      S.live = false; S.viewers = null; mako(false);
      if (recap && !recap.end) { recap.end = Date.now(); saveRecap(); }
    }
  } else if (type === 'RecordStateChanged') S.rec = !!d.outputActive;
  else if (type === 'InputMuteStateChanged' && d.inputName === MIC) S.micMuted = d.inputMuted;
  else if (type === 'CurrentProgramSceneChanged') S.scene = d.sceneName;
  else if (type === 'SceneItemCreated' || type === 'SceneItemRemoved' || type === 'SceneRemoved') {
    if (!d.sourceName || d.sourceName === COVER) findCoverItems().then(() => applyCover(S.covered, true)).catch(() => {});
    return;
  } else return;
  writeWaybar();
}
async function obsLoop() {
  for (;;) {
    try {
      // Scenes | Inputs | Outputs | SceneItems | InputVolumeMeters
      const o = await obsConnect({ events: 4 | 8 | 64 | 128 | (1 << 16), onEvent: onObsEvent });
      S.obs = o;
      const [st, rec, mic, scene] = await Promise.all([
        o.req('GetStreamStatus'), o.req('GetRecordStatus'),
        o.req('GetInputMute', { inputName: MIC }).catch(() => ({ inputMuted: false })), o.req('GetCurrentProgramScene'),
      ]);
      S.live = st.outputActive; S.rec = rec.outputActive; S.micMuted = mic.inputMuted; S.scene = scene.currentProgramSceneName;
      if (S.live && (!recap || recap.end)) startRecap(Date.now() - st.outputDuration);
      mako(S.live);
      await findCoverItems();
      await applyCover(S.covered, true);
      log('OBS connected');
      writeWaybar();
      await o.closed;
    } catch {}
    if (S.obs) { log('OBS disconnected'); mako(false); }
    S.obs = null; S.live = S.rec = false;
    writeWaybar();
    await sleep(5000);
  }
}
let lastBytes = null;
async function statsTick() {
  if (!S.obs || !S.live) { lastBytes = null; return; }
  try {
    const st = await S.obs.req('GetStreamStatus');
    S.duration = st.outputDuration;
    S.dropPct = st.outputTotalFrames ? (100 * st.outputSkippedFrames) / st.outputTotalFrames : 0;
    if (lastBytes != null) S.kbps = Math.max(0, Math.round(((st.outputBytes - lastBytes) * 8) / 2000));
    lastBytes = st.outputBytes;
    writeWaybar();
  } catch {}
}

// --- Twitch: notifications, viewers, recap
function twitchConfig() {
  try {
    const t = fs.readFileSync(path.join(OBS_DIR, 'config.js'), 'utf8');
    const v = (k) => { const m = t.match(new RegExp(`${k}:\\s*(?:'([^']*)'|"([^"]*)")`)); return m ? (m[1] ?? m[2]) : ''; };
    return {
      clientId: v('twitchClientId'), token: v('twitchToken').replace(/^oauth:/, ''), channel: v('twitchChannel').toLowerCase(),
      thanks: { follow: v('thanksFollow'), sub: v('thanksSub'), resub: v('thanksResub'), gift: v('thanksGift'), bits: v('thanksBits'), raid: v('thanksRaid') },
    };
  } catch { return {}; }
}
let tw = null;
const TIERS = { 1000: '1', 2000: '2', 3000: '3' };
// Thank-you messages in chat (templates from config.js, re-read each time so edits apply live).
// Follows arriving within 8 s are grouped into one message, so a wave of follows doesn't flood the chat.
let followQueue = [], followTimer = null;
async function sayThanks(kind, vars) {
  if (!tw) return;
  const tpl = twitchConfig().thanks?.[kind];
  if (!tpl) return;
  const message = tpl.replace(/\{(\w+)\}/g, (m, k) => (vars[k] ?? m)).slice(0, 500);
  try {
    const r = await tw.api('chat/messages', { method: 'POST', body: JSON.stringify({ broadcaster_id: tw.bc.id, sender_id: tw.me.id, message }) });
    if (r.error || r.data?.[0]?.is_sent === false) log('Twitch chat: not sent:', r.message || r.data?.[0]?.drop_reason?.message || '?');
  } catch (err) { log('Twitch chat:', err.message); }
}
function thankFollow(name) {
  if (!followQueue.includes(name)) followQueue.push(name);
  clearTimeout(followTimer);
  followTimer = setTimeout(() => {
    const names = followQueue; followQueue = [];
    const user = names.length <= 3 ? names.join(', ') : `${names.slice(0, 3).join(', ')} et ${names.length - 3} autres`;
    sayThanks('follow', { user });
  }, 8000);
}
function onTwitch(type, e) {
  if (type === 'channel.follow') {
    notify('Nouveau follow', e.user_name, 'Twitch');
    thankFollow(e.user_name);
    if (recap && !recap.follows.includes(e.user_name)) addRecap('follows', e.user_name);
  } else if (type === 'channel.subscribe') {
    notify(e.is_gift ? 'Sub offert' : 'Nouvel abonné', `${e.user_name} · tier ${TIERS[e.tier] || 1}`, 'Twitch');
    addRecap('subs', { name: e.user_name, gift: !!e.is_gift });
    if (!e.is_gift) sayThanks('sub', { user: e.user_name }); // gifted subs: the gifter is thanked instead
  } else if (type === 'channel.subscription.message') {
    notify('Réabonnement', `${e.user_name} · ${e.cumulative_months} mois${e.message?.text ? '\n' + e.message.text : ''}`, 'Twitch');
    addRecap('subs', { name: e.user_name, months: e.cumulative_months });
    sayThanks('resub', { user: e.user_name, months: e.cumulative_months });
  } else if (type === 'channel.subscription.gift') {
    const who = e.is_anonymous ? 'Anonyme' : e.user_name;
    notify('Subs offerts', `${who} offre ${e.total} sub${e.total > 1 ? 's' : ''}`, 'Twitch');
    addRecap('gifts', { name: who, total: e.total });
    sayThanks('gift', { user: who, total: e.total });
  } else if (type === 'channel.cheer') {
    const who = e.is_anonymous ? 'Anonyme' : e.user_name;
    notify('Bits !', `${who} · ${e.bits} bits${e.message ? '\n' + e.message : ''}`, 'Twitch');
    addRecap('bits', { name: who, bits: e.bits });
    sayThanks('bits', { user: who, bits: e.bits });
  } else if (type === 'channel.raid') {
    notify('Raid !', `${e.from_broadcaster_user_name} arrive avec ${e.viewers} viewers`, 'Twitch');
    addRecap('raids', { name: e.from_broadcaster_user_name, viewers: e.viewers });
    sayThanks('raid', { user: e.from_broadcaster_user_name, viewers: e.viewers });
  }
}
async function twitchStart() {
  const cfg = twitchConfig();
  if (!cfg.clientId || !cfg.token || !cfg.channel) { log('Twitch: no token in config.js, notifications off'); return; }
  const api = (p, opt = {}) => fetch('https://api.twitch.tv/helix/' + p, {
    // token re-read each call: after `node twitch-auth.mjs`, the new token is used without restarting
    ...opt, headers: { 'Client-Id': cfg.clientId, Authorization: 'Bearer ' + (twitchConfig().token || cfg.token), 'Content-Type': 'application/json' },
  }).then((r) => r.json());
  let bc, me;
  try { [{ data: [bc] = [] }, { data: [me] = [] }] = await Promise.all([api('users?login=' + cfg.channel), api('users')]); } catch {}
  if (!bc || !me) { log('Twitch: token invalid or expired (node twitch-auth.mjs --check)'); setTimeout(twitchStart, 10 * 60 * 1000); return; }
  tw = { api, cfg, bc, me };
  const events = [
    ['channel.follow', '2', { broadcaster_user_id: bc.id, moderator_user_id: me.id }],
    ['channel.subscribe', '1', { broadcaster_user_id: bc.id }],
    ['channel.subscription.message', '1', { broadcaster_user_id: bc.id }],
    ['channel.subscription.gift', '1', { broadcaster_user_id: bc.id }],
    ['channel.raid', '1', { to_broadcaster_user_id: bc.id }],
    ['channel.cheer', '1', { broadcaster_user_id: bc.id }],
  ];
  const open = (url, fresh) => {
    const ws = new WebSocket(url);
    ws.onmessage = async (ev) => {
      const msg = JSON.parse(ev.data);
      const t = msg.metadata?.message_type;
      if (t === 'session_welcome' && fresh) {
        for (const [type, version, condition] of events) {
          const r = await api('eventsub/subscriptions', { method: 'POST', body: JSON.stringify({ type, version, condition, transport: { method: 'websocket', session_id: msg.payload.session.id } }) });
          if (r.error) log(`Twitch: ${type} refused: ${r.message}`);
        }
        log('Twitch: connected');
      } else if (t === 'session_reconnect') {
        open(msg.payload.session.reconnect_url, false); // subscriptions follow the session
        setTimeout(() => ws.close(1000), 2000);
      } else if (t === 'notification') onTwitch(msg.payload.subscription.type, msg.payload.event);
    };
    ws.onclose = (e) => { if (e.code !== 1000) setTimeout(() => open('wss://eventsub.wss.twitch.tv/ws', true), 5000); };
  };
  open('wss://eventsub.wss.twitch.tv/ws', true);
}
async function viewersTick() {
  if (!tw || !S.live) return;
  try {
    const { data: [s] = [] } = await tw.api('streams?user_login=' + tw.cfg.channel);
    S.viewers = s ? s.viewer_count : null;
    if (s && recap && !recap.end && s.viewer_count > recap.peakViewers) { recap.peakViewers = s.viewer_count; saveRecap(); }
    writeWaybar();
  } catch {}
}

function phoneServer() {
  const srv = http.createServer((req, res) => {
    let name = path.basename(new URL(req.url, 'http://x').pathname);
    if (!name || name === 'control') name = 'dashboard.html';
    if (!PHONE_FILES[name]) { res.writeHead(404); res.end(); return; }
    fs.readFile(path.join(OBS_DIR, name), (err, body) => {
      if (err) { res.writeHead(404); res.end(); return; }
      res.writeHead(200, { 'Content-Type': PHONE_FILES[name], 'Cache-Control': 'no-store' });
      res.end(body);
    });
  });
  srv.on('error', (e) => log('phone server:', e.message));
  srv.listen(PHONE_PORT, '127.0.0.1');
}

function daemon() {
  fs.mkdirSync(RUN, { recursive: true });
  const pidFile = path.join(RUN, 'daemon.pid');
  try {
    const old = Number(fs.readFileSync(pidFile, 'utf8'));
    if (old && old !== process.pid) { process.kill(old, 0); log('already running, pid', old); process.exit(0); }
  } catch {}
  fs.writeFileSync(pidFile, String(process.pid));
  const stop = () => { S.obs = null; writeWaybar(); mako(false); try { fs.rmSync(pidFile); } catch {} process.exit(0); };
  process.on('SIGTERM', stop);
  process.on('SIGINT', stop);
  writeWaybar();
  signalWaybar = true;
  hyprLoop();
  phoneServer();
  obsLoop();
  twitchStart();
  setInterval(statsTick, 2000);
  setInterval(viewersTick, 60000);
  setInterval(() => { if (S.live && !S.viewers) viewersTick(); }, 15000); // first count soon after going live
}

// ------------------------------------------------------------------
const cmd = process.argv[2];
const run = { daemon, mic: cmdMic, live: cmdLive, lock: cmdLock, unlock: cmdUnlock }[cmd];
if (!run) { console.error('usage: obs-stream.mjs daemon | mic | live | lock | unlock'); process.exit(2); }
const r = run();
if (cmd !== 'daemon') Promise.resolve(r).then((code) => process.exit(code || 0));
