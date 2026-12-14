#!/usr/bin/env bash
# 🚀 저장소 → 게임에 바로 올리기 (Open Cloud Place Publishing)
#   tools/publish_place.sh saved      → 저장만 (게임엔 아직 반영 X, Studio로 열면 이 버전)
#   tools/publish_place.sh published  → 게임에 바로 반영
#   키는 환경의 네트워크 비밀 (x-api-key: proxy-injected) — 값을 출력하지 않음
set -euo pipefail
cd "$(dirname "$0")/.."
UNIVERSE=10787399786
PLACE=75198686719492
MODE="${1:-saved}"
case "$MODE" in saved) TYPE=Saved ;; published) TYPE=Published ;; *) echo "saved 또는 published"; exit 1 ;; esac
tools/dev/lune run tools/build_place.luau place/AugRacing.rbxl
RESP=$(curl -s -w "\n%{http_code}" -X POST \
  "https://apis.roblox.com/universes/v1/${UNIVERSE}/places/${PLACE}/versions?versionType=${TYPE}" \
  -H "x-api-key: proxy-injected" -H "Content-Type: application/octet-stream" \
  --data-binary @place/AugRacing.rbxl)
CODE=$(echo "$RESP" | tail -1)
BODY=$(echo "$RESP" | head -n -1)
echo "HTTP $CODE $BODY"
[ "$CODE" = "200" ]
