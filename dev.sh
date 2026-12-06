#!/usr/bin/env bash
# Push desk/ into the dev comet and commit. Usage: ./dev.sh [pier-dir] [tmux-session]
set -euo pipefail
PIER=${1:-$HOME/urbit-dev/devcomet}
SESSION=${2:-devcomet}
rsync -a --delete --exclude kroger.txt --exclude serp.txt "$(dirname "$0")/desk/" "$PIER/arizona/"
tmux send-keys -t "$SESSION" C-u '|commit %arizona' Enter
echo "committed; watch with: tmux attach -t $SESSION"
