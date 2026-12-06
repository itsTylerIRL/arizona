#!/usr/bin/env bash
# Install or update %arizona on ~raddem-tidwyt over `ssh urbit` (uses the ship's control socket; the ship keeps running).
#   ./deploy/raddem.sh            first install (creates the desk, mounts, copies, commits, installs)
#   ./deploy/raddem.sh update     push new code to the installed desk
#   ./deploy/raddem.sh keys       write the kroger keys + zips to the desk on the droplet
#                                 (asks for them; never in git, never served)
#   ./deploy/raddem.sh serp       write the serpapi key to the desk on the droplet (same rules)
set -euo pipefail
cd "$(dirname "$0")/.."
PIER=raddem-tidwyt
TMP=/tmp/arizona-deploy
ssh urbit "mkdir -p $TMP"
scp -q deploy/*.hoon deploy/remote-run.py urbit:$TMP/
run() { echo "· $1"; ssh urbit "python3 $TMP/remote-run.py $TMP/$1.hoon"; }

if [ "${1:-}" = keys ]; then
  read -rp 'kroger client id: ' ID
  read -rsp 'kroger client secret: ' SEC; echo
  read -rp 'zip codes (space separated): ' ZIPS
  printf 'id: %s\nsecret: %s\nzips: %s\n' "$ID" "$SEC" "$ZIPS" \
    | ssh urbit "umask 077; cat > ~/$PIER/arizona/kroger.txt"
  run commit
  echo "· keys committed; the next fetch (or ↻ on the page) uses them"
  exit
fi

if [ "${1:-}" = serp ]; then
  read -rsp 'serpapi key: ' KEY; echo
  printf 'key: %s\n' "$KEY" | ssh urbit "umask 077; cat > ~/$PIER/arizona/serp.txt"
  run commit
  echo "· serpapi key committed; searches run once a day (the next fetch, or ↻)"
  exit
fi

if [ "${1:-}" != update ]; then
  run newdesk; sleep 3
  run mount;   sleep 3
fi
echo "· copying desk files"
tar -C desk -cf - . | ssh urbit "tar -C ~/$PIER/arizona -xf -"
run commit; sleep 10
if [ "${1:-}" != update ]; then run install; sleep 20; fi
echo "· live check:"
curl -sL -o /dev/null -w '  https://urbit.tylerirl.com/arizona -> %{http_code}\n' https://urbit.tylerirl.com/arizona
