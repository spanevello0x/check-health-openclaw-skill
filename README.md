# Check Health — OpenClaw Skill

Public OpenClaw skill for read-only health checks of an agent workspace.

It audits GitHub sync posture, workspace base files, skills, possible secret leaks, OpenClaw update readiness, `claude-mem`, MAP coverage, cron/heartbeat posture, and operational risks.

It diagnoses and recommends. It does **not** update, delete, push, install, restart, expose secrets, or change configuration without explicit approval.

## Install

Copy this repository as a skill folder into your OpenClaw workspace skills directory, or install through your preferred skill distribution flow when published to a registry.

```bash
mkdir -p ~/.openclaw/workspace/skills/check-health
cp -R SKILL.md scripts references ~/.openclaw/workspace/skills/check-health/
```

Start a new OpenClaw session so the skill metadata is loaded.

## Run the bundled audit

From an OpenClaw workspace:

```bash
./skills/check-health/scripts/check-health.sh
```

Or pass the workspace path explicitly:

```bash
./skills/check-health/scripts/check-health.sh /path/to/workspace
```

Reports are written to:

```text
reports/check-health/
```

## Safety

- Read-only by default.
- Redacts likely secrets.
- Recommends updates but never applies them automatically.
- Treats GitHub as versioning/backup, not a secrets vault.
