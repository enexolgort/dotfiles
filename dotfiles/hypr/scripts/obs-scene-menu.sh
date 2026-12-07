#!/usr/bin/env bash
# Pick an OBS scene in the bar's menu (quickshell/Menu.qml) and switch the live (program) scene to it.
# Talks to obs-websocket v5 (OBS >= 28, Tools > WebSocket Server Settings > Enable).
# Password: $OBS_PASSWORD, else read from obs-websocket's own config.

OBS_HOST="${OBS_HOST:-127.0.0.1}"
OBS_PORT="${OBS_PORT:-4455}"
OBS_WS_CONFIG="$HOME/.config/obs-studio/plugin_config/obs-websocket/config.json"
CURRENT_MARK="● "

notify() { notify-send -a "OBS" "$1" "${2:-}"; }

if [ -z "${OBS_PASSWORD:-}" ] && [ -r "$OBS_WS_CONFIG" ]; then
    OBS_PASSWORD="$(jq -r '.server_password // empty' "$OBS_WS_CONFIG")"
fi
export OBS_HOST OBS_PORT OBS_PASSWORD

# bash can't speak WebSocket; Node 22+ has a global WebSocket.
read -r -d '' OBS_JS <<'EOF'
const crypto = require('node:crypto');
const [cmd, scene] = process.argv.slice(1);
const sha = (s) => crypto.createHash('sha256').update(s).digest('base64');
const fail = (m) => { console.error(m); process.exit(1); };
const ws = new WebSocket(`ws://${process.env.OBS_HOST}:${process.env.OBS_PORT}`);
let pending;
const req = (requestType, requestData = {}) => new Promise((res, rej) => {
  pending = { res, rej };
  ws.send(JSON.stringify({ op: 6, d: { requestType, requestId: '1', requestData } }));
});
setTimeout(() => fail('OBS did not answer'), 4000).unref();
ws.onerror = () => fail('OBS is not reachable (is it running, with the WebSocket server on?)');
ws.onclose = (e) => { if (e.code === 4009) fail('Wrong obs-websocket password'); };
ws.onmessage = async (ev) => {
  const { op, d } = JSON.parse(ev.data);
  if (op === 0) {
    const ident = { rpcVersion: 1, eventSubscriptions: 0 };
    if (d.authentication) ident.authentication = sha(sha((process.env.OBS_PASSWORD || '') + d.authentication.salt) + d.authentication.challenge);
    ws.send(JSON.stringify({ op: 1, d: ident }));
  } else if (op === 7) {
    d.requestStatus.result ? pending.res(d.responseData || {}) : pending.rej(new Error(d.requestStatus.comment || String(d.requestStatus.code)));
  } else if (op === 2) {
    try {
      if (cmd === 'list') {
        const { scenes, currentProgramSceneName } = await req('GetSceneList');
        // GetSceneList is bottom-to-top; reverse to match OBS's Scenes panel.
        for (const s of scenes.slice().reverse()) console.log((s.sceneName === currentProgramSceneName ? '● ' : '') + s.sceneName);
      } else {
        await req('SetCurrentProgramScene', { sceneName: scene });
      }
    } catch (e) { fail(e.message); }
    process.exit(0);
  }
};
EOF

obs() { node -e "$OBS_JS" "$@" 2>&1; }

if ! scenes="$(obs list)"; then
    notify "OBS unreachable" "$scenes"
    exit 1
fi

current="$(grep -n "^$CURRENT_MARK" <<<"$scenes" | cut -d: -f1)"
choice="$(printf '%s\n' "$scenes" | "$HOME/.config/quickshell/scripts/qmenu.sh" -i -p "OBS scene" ${current:+-selected-row "$((current - 1))"})"
[ -z "$choice" ] && exit 0
choice="${choice#"$CURRENT_MARK"}"

if out="$(obs switch "$choice")"; then
    notify "Scene" "$choice"
else
    notify "Scene switch failed" "$out"
    exit 1
fi
