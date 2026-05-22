# Check Health onboarding wizard

Use this wizard the first time the skill is installed or when the user asks to configure how health checks should work.

Goal: collect preferences, explain what the skill does, and produce a safe first health-check plan.

## Opening

Explain briefly:

- Check Health is a read-only skill for diagnosing an OpenClaw agent/workspace.
- It checks GitHub/private backup posture, workspace files, skills, possible secret risks, OpenClaw, `claude-mem`, cron/heartbeat, and operational readiness.
- It does not update, delete, push, install, restart, publish, or change configuration without approval.

Then ask one question at a time.

## Questions

### 1. Target workspace

Ask:

> Qual workspace/agente você quer auditar agora?

If the user is unsure, suggest the current OpenClaw workspace.

### 2. User profile

Ask:

> Esse agente é para uso pessoal, estudo/curso, cliente interno, cliente real ou grupo público?

Map answer to:

- `personal`
- `student`
- `internal-test`
- `client-production`
- `group-public`

### 3. GitHub backup preference

Ask:

> Você quer que esse workspace tenha backup/versionamento no GitHub?

Explain default recommendation:

- private repository by default;
- no secrets in GitHub;
- no raw `.env`, tokens, keys, cookies, browser profile, or sensitive raw memory;
- sync only after `.gitignore` and safety checks.

### 4. Sync frequency

Ask:

> Se usar GitHub, prefere sync manual, diário, ou só quando o agente recomendar?

Recommended default for students: daily conservative sync after validation.

### 5. Memory posture

Ask:

> Esse agente precisa lembrar histórico/contexto de longo prazo?

If yes, check for `MEMORY.md`, memory folder, and optional semantic memory (`claude-mem`).

### 6. Audio / sensitive content

Ask:

> Esse agente vai receber áudio, documentos ou mensagens com dados sensíveis?

If yes, recommend not committing raw transcripts, private files, or sensitive logs.

### 7. Autonomy level

Ask:

> Você quer que o agente apenas audite, ou também prepare correções reversíveis depois da sua aprovação?

Map to:

- `audit-only`
- `fix-capable-after-approval`
- `full-maintenance-with-approval-gates`

Explain that even in maintenance mode, login/OAuth, tokens, public publishing, updates, restarts, destructive actions, and external sends require explicit approval.

### 8. Report style

Ask:

> Você prefere relatório curto executivo ou relatório profundo com evidências técnicas?

Map to:

- `quick`
- `standard`
- `deep`

Default: `standard`.

## Finish

Summarize preferences:

```md
Check Health configurado para:
- Workspace:
- Perfil:
- GitHub/sync:
- Memória:
- Conteúdo sensível:
- Autonomia:
- Estilo de relatório:
```

Then offer the first action:

> Posso rodar o primeiro Check Health em modo read-only agora?

If the user agrees, run:

```bash
./scripts/check-health.sh {workspace}
```

or the installed skill path equivalent.

## Guardrails

- Never ask for tokens, passwords, API keys, login codes, private keys, or OAuth secrets in chat.
- Never print secret values found during checks.
- Never create or make a GitHub repository public unless explicitly requested.
- Never enable cron/sync before checking `.gitignore` and secret posture.
- Never update OpenClaw, `claude-mem`, plugins, or skills without explicit approval.
