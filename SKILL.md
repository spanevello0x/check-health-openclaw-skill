---
name: check-health
description: Use to run a read-only health check of an OpenClaw agent/workspace: GitHub sync/private repo posture, skills quality, memory files, claude-mem, OpenClaw update readiness, secrets risk, MAP coverage, crons/heartbeat, and operational readiness. Produces a concise score, top risks, and recommendations without applying changes.
---

# Check Health

Read-only audit for OpenClaw agents and student workspaces.

Use this skill when the user asks to check agent health, workspace readiness, GitHub sync, skills, memory, `claude-mem`, OpenClaw updates, cron/heartbeat posture, or whether an agent is ready for real use.

## Core rule

```text
Check Health diagnoses and recommends.
It does not update, delete, push, install, restart, expose secrets, or change configuration without explicit approval.
```

## What to check

Prioritize evidence over guesswork:

1. **GitHub / sync** — Git repo, remote, private repo when detectable, dirty state, `.gitignore`, daily sync recommendation.
2. **Workspace base** — `AGENTS.md`, `USER.md`, `MEMORY.md`, `TOOLS.md`, `HEARTBEAT.md`, `MAP.md` coverage.
3. **Skills** — `skills/**/SKILL.md`, duplicate names, missing metadata, unclear triggers, scripts referenced by skills.
4. **Secrets safety** — `.env` files, likely token patterns, credentials in Markdown/Git risk. Never print secret values.
5. **OpenClaw** — installed version, update status when available, gateway/status/doctor/security best-effort.
6. **claude-mem** — worker health on `127.0.0.1:37777`, local version, latest release when reachable.
7. **Cron / heartbeat** — whether recurring routines exist, especially GitHub sync and health checks.
8. **Operational readiness** — top risks, what the agent can assume, what needs human approval.


## First-run wizard

When the user installs this skill, asks how to configure it, or runs it for the first time, use `references/onboarding-wizard.md`.

The wizard should explain the skill in plain language and ask preferences one at a time:

- target workspace/agent;
- profile: personal, student, internal-test, client-production, or group-public;
- GitHub/private backup preference;
- sync frequency: manual, daily, or recommendation-only;
- memory and optional `claude-mem`;
- whether audio/documents may contain sensitive data;
- autonomy level: audit-only, fix-capable-after-approval, or full-maintenance-with-approval-gates;
- report style: quick, standard, or deep.

Do not ask for tokens, passwords, API keys, login codes, private keys, or OAuth secrets in chat.

After the wizard, summarize preferences and ask before running the first read-only check.

## Standard command

From the workspace root:

```bash
./scripts/check-health.sh
```

Or with an explicit workspace:

```bash
./scripts/check-health.sh /path/to/workspace
```

The script writes a timestamped report under:

```text
reports/check-health/
```

## Output contract

When replying to the user, keep it short:

```md
# Check Health — {agent/workspace}

Score: {N}/100 — {verdict}
Confidence: {high|medium|low}

Top 3 risks:
1. ...
2. ...
3. ...

Recommended next move:
...

Report: {path}
```

Do not paste full logs unless requested. Save details to the report.

## Scoring guide

Start at 100 and subtract only for evidence:

- no Git repo: -20
- Git repo without remote: -15
- remote exists but privacy unknown: -5
- repo appears public for agent workspace: cap at 70
- dirty workspace with important changes: -5 to -10
- missing `.gitignore` or missing secret patterns: -5 to -10
- likely secret exposed in files: cap at 45
- missing important base files: -5 each, max -20
- no skills folder or no `SKILL.md`: -10
- duplicate skill names: -5 to -15
- stale/missing `MEMORY.md` in memory-heavy agent: -5 to -10
- claude-mem unhealthy when expected: -10
- update available for OpenClaw/claude-mem: no score penalty by itself; recommend decision brief
- no cron/sync recommendation for GitHub-backed workspace: -5

Verdicts:

- 90–100: ✅ Healthy
- 75–89: 🟡 Good with minor fixes
- 60–74: ⚠️ Usable with reservations
- 40–59: 🟠 High risk
- 0–39: ❌ Do not operate

## Update policy

If OpenClaw, `claude-mem`, plugins, or skills have updates available:

1. report current vs available version;
2. summarize likely relevance;
3. recommend update / wait / investigate;
4. ask for explicit human approval before any update.

Never update automatically.

## GitHub sync policy

For student/agent workspaces, recommend a private GitHub repository and a conservative daily sync cron once the repo is validated.

The sync routine must:

- validate before commit;
- avoid blind `git add -A`;
- exclude `.env`, tokens, private keys, browser profiles, raw secrets, cookies, and sensitive raw memory;
- report failures without leaking secret values.

## When fixing is requested

If the user says “fix”, “bora”, “corrige”, or similar:

1. create a backup/snapshot or verify Git clean state;
2. propose a small plan;
3. ask approval for external, destructive, update, credential, OAuth, restart, or publish actions;
4. apply only reversible, scoped changes.
