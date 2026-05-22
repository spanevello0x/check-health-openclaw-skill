#!/usr/bin/env bash
set -uo pipefail

WORKSPACE="${1:-${OPENCLAW_WORKSPACE:-$(pwd)}}"
WORKSPACE="$(cd "$WORKSPACE" 2>/dev/null && pwd || printf '%s' "$WORKSPACE")"
TS="$(date -u +'%Y-%m-%dT%H-%M-%SZ')"
HOST="$(hostname 2>/dev/null || echo unknown)"
OUTDIR="$WORKSPACE/reports/check-health"
REPORT="$OUTDIR/check-health-$TS.md"
mkdir -p "$OUTDIR"

score=100
confidence="high"
declare -a risks recommendations approvals evidence

add_risk() { risks+=("$1"); }
add_rec() { recommendations+=("$1"); }
add_approval() { approvals+=("$1"); }
deduct() { local n="$1"; score=$(( score - n )); [ "$score" -lt 0 ] && score=0; }
cap_score() { local cap="$1"; [ "$score" -gt "$cap" ] && score="$cap"; }

section() { printf '\n## %s\n\n' "$1" >> "$REPORT"; }
block() {
  local title="$1"; shift
  section "$title"
  printf '```text\n' >> "$REPORT"
  if timeout 60 "$@" >> "$REPORT" 2>&1; then :; else printf '\n[command failed or timed out]\n' >> "$REPORT"; fi
  printf '\n```\n' >> "$REPORT"
}
redact_line() {
  sed -E 's/(sk-[A-Za-z0-9_-]{8})[A-Za-z0-9_-]+/\1…REDACTED/g; s/(gh[pousr]_[A-Za-z0-9_]{8})[A-Za-z0-9_]+/\1…REDACTED/g; s/(xox[baprs]-[A-Za-z0-9-]{8})[A-Za-z0-9-]+/\1…REDACTED/g; s/(AKIA[0-9A-Z]{8})[0-9A-Z]+/\1…REDACTED/g; s/(AIza[0-9A-Za-z_-]{8})[0-9A-Za-z_-]+/\1…REDACTED/g'
}

cat > "$REPORT" <<EOF2
# Check Health — $(basename "$WORKSPACE")

- Timestamp UTC: $TS
- Host: $HOST
- Workspace: $WORKSPACE
- Mode: read-only

EOF2

cd "$WORKSPACE" 2>/dev/null || {
  echo "Workspace not readable: $WORKSPACE" >> "$REPORT"
  echo "$REPORT"
  exit 1
}

# Git / GitHub
section "GitHub / sync"
{
  echo "git root: $(git rev-parse --show-toplevel 2>/dev/null || echo 'not a git repo')"
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo
    echo "status:"
    git status --short --untracked-files=all | sed -n '1,120p'
    echo
    echo "branch: $(git branch --show-current 2>/dev/null || echo unknown)"
    echo "head: $(git rev-parse --short HEAD 2>/dev/null || echo unknown)"
    echo
    echo "remote:"
    git remote -v || true
    if ! git remote get-url origin >/dev/null 2>&1; then
      deduct 15; add_risk "Git repository has no origin remote; backup/sync is not verified."; add_rec "Connect a private GitHub repository and test push/pull."
    else
      origin="$(git remote get-url origin 2>/dev/null || true)"
      echo
      echo "origin privacy:"
      if command -v gh >/dev/null 2>&1; then
        repo="$(printf '%s' "$origin" | sed -E 's#git@github.com:##; s#https://github.com/##; s#\.git$##')"
        if printf '%s' "$repo" | grep -q '/'; then
          gh repo view "$repo" --json visibility,nameWithOwner,url 2>/dev/null || echo "privacy check failed"
          vis="$(gh repo view "$repo" --json visibility --jq .visibility 2>/dev/null || true)"
          if [ "$vis" = "PUBLIC" ]; then
            cap_score 70; add_risk "GitHub repository appears public; agent workspaces should be private by default."; add_rec "Make the repository private unless the workspace is intentionally public."
          elif [ -z "$vis" ]; then
            deduct 5; confidence="medium"; add_risk "GitHub repository privacy could not be verified."; add_rec "Verify the agent workspace repository is private."
          fi
        fi
      else
        deduct 5; confidence="medium"; add_risk "GitHub CLI not available; repository privacy could not be verified."; add_rec "Install/authenticate GitHub CLI or verify privacy manually."
      fi
    fi
    dirty_count="$(git status --short --untracked-files=all | wc -l | tr -d ' ')"
    if [ "${dirty_count:-0}" -gt 0 ]; then
      deduct 5; add_risk "Workspace has uncommitted/untracked changes; sync state needs review."; add_rec "Review changes before sync; avoid blind git add -A."
    fi
  else
    deduct 20; add_risk "Workspace is not a Git repository; no versioned backup detected."; add_rec "Initialize Git and connect a private GitHub repo."
  fi
  echo
  echo "daily sync hint: look for cron/job docs manually if not shown below"
} >> "$REPORT" 2>&1

# .gitignore and sensitive files
section "Secrets safety"
{
  if [ -f .gitignore ]; then
    echo ".gitignore present"
    for pat in '.env' '.env.*' '*.pem' '*.key' '*token*' 'browser-profiles' '.claude-mem'; do
      if grep -qF "$pat" .gitignore; then echo "ok pattern: $pat"; else echo "missing/common pattern: $pat"; fi
    done
  else
    echo ".gitignore missing"
    deduct 10; add_risk ".gitignore missing; secrets and local state may be committed accidentally."; add_rec "Create .gitignore before GitHub sync."
  fi
  echo
  echo "env-like files:"
  find . -name '.env' -o -name '.env.*' 2>/dev/null | grep -v '/.git/' | sed -n '1,80p' || true
  env_count="$(find . \( -name '.env' -o -name '.env.*' \) -not -path './.git/*' 2>/dev/null | wc -l | tr -d ' ')"
  if [ "${env_count:-0}" -gt 0 ]; then
    deduct 5; add_risk "Env files exist in workspace; verify they are ignored and never pushed."; add_rec "Keep env files local or move secrets to a vault/secret manager."
  fi
  echo
  echo "likely secret references (redacted):"
  matches="$(grep -RInE 'sk-[A-Za-z0-9_-]{12,}|gh[pousr]_[A-Za-z0-9_]{12,}|xox[baprs]-[A-Za-z0-9-]{12,}|AKIA[0-9A-Z]{12,}|AIza[0-9A-Za-z_-]{12,}|OPENAI_API_KEY|ANTHROPIC_API_KEY|GITHUB_TOKEN|GOOGLE_API_KEY' \
    --exclude-dir=.git --exclude-dir=node_modules --exclude-dir=.venv --exclude-dir=venv . 2>/dev/null | head -50 | redact_line || true)"
  if [ -n "$matches" ]; then
    echo "$matches"
    cap_score 45; add_risk "Potential secret or secret variable reference found; values must be reviewed without exposing them."; add_rec "Move secrets to a vault or ignored env file and rotate any exposed credential."
  else
    echo "no obvious token patterns found"
  fi
} >> "$REPORT" 2>&1

# Workspace base
section "Workspace base"
{
  for f in AGENTS.md USER.md MEMORY.md TOOLS.md HEARTBEAT.md; do
    if [ -f "$f" ]; then echo "ok: $f"; else echo "missing: $f"; deduct 3; fi
  done
  echo
  echo "MAP.md coverage candidates:"
  find . -type d \
    -not -path './.git*' -not -path './node_modules*' -not -path './*/node_modules*' -not -path './reports/check-health*' \
    | while read -r d; do
      [ -f "$d/MAP.md" ] && continue
      if find "$d" -maxdepth 1 -type f \( -name '*.md' -o -name 'SKILL.md' -o -name '*.html' \) | grep -q .; then
        echo "missing MAP.md? $d"
      fi
    done | sed -n '1,120p'
} >> "$REPORT" 2>&1

# Skills
section "Skills"
{
  if [ -d skills ]; then
    count="$(find skills -name SKILL.md 2>/dev/null | wc -l | tr -d ' ')"
    echo "SKILL.md count: $count"
    if [ "${count:-0}" -eq 0 ]; then deduct 10; add_risk "skills/ exists but no SKILL.md files found."; fi
    echo
    echo "skill names:"
    find skills -name SKILL.md -print0 2>/dev/null | while IFS= read -r -d '' f; do
      name="$(grep -m1 '^name:' "$f" | sed 's/^name:[[:space:]]*//' || true)"
      desc="$(grep -m1 '^description:' "$f" | sed 's/^description:[[:space:]]*//' || true)"
      printf '%s -> %s\n' "${name:-MISSING_NAME}" "$f"
      [ -n "$desc" ] || printf '  missing description\n'
    done | sed -n '1,200p'
    echo
    echo "duplicate skill names:"
    find skills -name SKILL.md -print0 2>/dev/null | xargs -0 grep -h '^name:' 2>/dev/null | sed 's/^name:[[:space:]]*//' | sort | uniq -d | sed -n '1,80p'
    dups="$(find skills -name SKILL.md -print0 2>/dev/null | xargs -0 grep -h '^name:' 2>/dev/null | sed 's/^name:[[:space:]]*//' | sort | uniq -d | wc -l | tr -d ' ')"
    if [ "${dups:-0}" -gt 0 ]; then deduct 10; add_risk "Duplicate skill names detected; trigger behavior may be ambiguous."; add_rec "Rename or consolidate duplicate skills."; fi
  else
    deduct 10; add_risk "No skills/ directory found; package capabilities may not be installed."; add_rec "Install or migrate the starter skill package into workspace/skills."
  fi
} >> "$REPORT" 2>&1

# OpenClaw
section "OpenClaw"
{
  if command -v openclaw >/dev/null 2>&1; then
    echo "version:"
    openclaw --version 2>&1 || true
    echo
    echo "status:"
    openclaw status 2>&1 | sed -n '1,120p' || true
    echo
    echo "update status:"
    openclaw update status 2>&1 | sed -n '1,160p' || true
    add_approval "Any OpenClaw update requires explicit approval."
  else
    confidence="medium"; deduct 10; add_risk "openclaw CLI not found in PATH; runtime health cannot be verified."; add_rec "Verify OpenClaw installation and PATH."
  fi
} >> "$REPORT" 2>&1

# claude-mem
section "claude-mem"
{
  echo "worker health:"
  python3 - <<'PY' 2>&1
import json, urllib.request
try:
    with urllib.request.urlopen('http://127.0.0.1:37777/api/health', timeout=5) as r:
        data=json.load(r)
    print(json.dumps(data, indent=2)[:2500])
except Exception as e:
    print(f'health unavailable: {e}')
print('\nlatest release:')
try:
    req=urllib.request.Request('https://api.github.com/repos/thedotmack/claude-mem/releases/latest', headers={'User-Agent':'check-health-skill'})
    with urllib.request.urlopen(req, timeout=8) as r:
        rel=json.load(r)
    print(f"tag: {rel.get('tag_name')}")
    print(f"published_at: {rel.get('published_at')}")
    print(f"url: {rel.get('html_url')}")
except Exception as e:
    print(f'latest release unavailable: {e}')
PY
  add_approval "Any claude-mem install/update/restart requires explicit approval."
} >> "$REPORT" 2>&1

# Cron / heartbeat
section "Cron / heartbeat"
{
  if [ -f HEARTBEAT.md ]; then
    echo "HEARTBEAT.md present"
    sed -n '1,80p' HEARTBEAT.md
  else
    echo "HEARTBEAT.md missing"
  fi
  echo
  echo "OpenClaw cron list (best effort):"
  openclaw cron list 2>&1 | sed -n '1,160p' || echo "cron list unavailable"
  add_rec "For GitHub-backed workspaces, configure a conservative daily sync cron after repo privacy and ignore rules are verified."
} >> "$REPORT" 2>&1

# Summary
if [ "$score" -ge 90 ]; then verdict="✅ Healthy"; elif [ "$score" -ge 75 ]; then verdict="🟡 Good with minor fixes"; elif [ "$score" -ge 60 ]; then verdict="⚠️ Usable with reservations"; elif [ "$score" -ge 40 ]; then verdict="🟠 High risk"; else verdict="❌ Do not operate"; fi

# Ensure minimum arrays
[ "${#risks[@]}" -gt 0 ] || risks+=("No critical risk detected by automated checks; review report for unknowns.")
[ "${#recommendations[@]}" -gt 0 ] || recommendations+=("Keep current guardrails and rerun Check Health after changes.")
[ "${#approvals[@]}" -gt 0 ] || approvals+=("Updates, credentials, external writes, pushes, deletes, restarts, or public publishing require approval.")

TMP="$(mktemp)"
{
  echo "# Check Health — $(basename "$WORKSPACE")"
  echo
  echo "- Timestamp UTC: $TS"
  echo "- Host: $HOST"
  echo "- Workspace: $WORKSPACE"
  echo "- Mode: read-only"
  echo
  echo "## Executive Summary"
  echo
  echo "Score: $score/100 — $verdict"
  echo "Confidence: $confidence"
  echo
  echo "Top risks:"
  for i in 0 1 2; do [ -n "${risks[$i]:-}" ] && echo "$((i+1)). ${risks[$i]}"; done
  echo
  echo "Recommended next move:"
  echo "${recommendations[0]}"
  echo
  echo "Actions requiring human approval:"
  for a in "${approvals[@]}"; do echo "- $a"; done
  echo
  echo "---"
  tail -n +6 "$REPORT"
} > "$TMP"
mv "$TMP" "$REPORT"

echo "$REPORT"
