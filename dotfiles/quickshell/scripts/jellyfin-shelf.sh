#!/usr/bin/env bash
# Jellyfin shelf (quickshell/JellyfinShelf.qml): Continue watching and Recently
# added for one user. Needs ~/.config/quickshell/jellyfin.json, kept out of
# the repo:  {"url": "http://mnemosyne:8096", "apiKey": "…", "user": "…"}
# (API key: Jellyfin dashboard > API Keys).
set -uo pipefail

CONF="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/jellyfin.json"
[ -r "$CONF" ] || { printf '{"error":"setup"}\n'; exit 0; }
url="$(jq -r '.url // "http://mnemosyne:8096"' "$CONF")"
key="$(jq -r '.apiKey // empty' "$CONF")"
name="$(jq -r '.user // empty' "$CONF")"
[ -n "$key" ] && [ -n "$name" ] || { printf '{"error":"setup"}\n'; exit 0; }

get() { curl -fsS -m 10 -H "Authorization: MediaBrowser Token=\"$key\"" "$url$1"; }

if ! users="$(get /Users)"; then
  printf '{"error":"unreachable"}\n'
  exit 0
fi
uid="$(jq -r --arg n "$name" '.[] | select(.Name == $n) | .Id' <<<"$users")"
[ -n "$uid" ] || { printf '{"error":"user"}\n'; exit 0; }
server="$(get /System/Info/Public | jq -r .Id)"

resume="$(get "/Users/$uid/Items/Resume?Limit=10&MediaTypes=Video&Fields=SeriesInfo")" || resume='{"Items":[]}'
latest="$(get "/Users/$uid/Items/Latest?Limit=16&IncludeItemTypes=Movie,Episode,Series&GroupItems=true&Fields=ImageTags")" || latest='[]'

# Episodes show their series' poster, else a thumbnail; items with neither get
# image "" (the shelf draws a placeholder). progress is 0-1.
jq -nc --arg url "$url" --arg key "$key" --arg server "$server" --argjson resume "$resume" --argjson latest "$latest" '
  def img($id; $type): "\($url)/Items/\($id)/Images/\($type)?fillHeight=360&quality=90&api_key=\($key)";
  def card: {
    id: .Id,
    title: (.SeriesName // .Name),
    sub: (if .Type == "Episode" then "S\(.ParentIndexNumber // 0)·E\(.IndexNumber // 0)  \(.Name)" else (.ProductionYear // "" | tostring) end),
    progress: ((.UserData.PlayedPercentage // 0) / 100),
    image: (if .SeriesId and .SeriesPrimaryImageTag then img(.SeriesId; "Primary")
      elif .ImageTags.Primary then img(.Id; "Primary")
      elif .ParentThumbItemId then img(.ParentThumbItemId; "Thumb")
      elif .ImageTags.Thumb then img(.Id; "Thumb")
      else "" end),
    link: "\($url)/web/#/details?id=\(.Id)&serverId=\($server)"
  };
  {resume: ($resume.Items | map(card)), latest: ($latest | map(card)), web: "\($url)/web/"}'
