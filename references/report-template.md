# Check Health report template

```md
# Check Health — {workspace}

- Timestamp UTC:
- Host:
- Workspace:
- Mode: read-only

## Executive Summary

Score: {N}/100 — {verdict}
Confidence: {high|medium|low}

Top 3 risks:
1. ...
2. ...
3. ...

Recommended next move:
...

## Evidence

### GitHub / sync

### Workspace base

### Skills

### Secrets safety

### OpenClaw

### claude-mem

### Cron / heartbeat

## Actions requiring human approval

- Updates
- OAuth/login/token setup
- GitHub repo privacy changes
- Push/publish
- Deletions or destructive cleanup
- Service restarts
```
