# ADR-027 — Workflow kit compartilhado, hooks do Claude Code e CI no PR

## Status

Proposto em 2026-12-02; vigente a partir do merge do PR que o introduz. É uma decisão de processo: não altera produto nem código do app. Complementa o ADR-024 e revoga dele só o ponto "CI ficou de fora".

## Contexto

O fluxo com agentes (ADR-024) existe em quatro repositórios pessoais (dengo-app, tostao, timerjitsu, vemdancarjp), cada um com sua cópia do `docs/AI-WORKFLOW.md`. As cópias divergiram: limite de rodadas (2, 3 ou 5), forma de chamar o Codex (script com versão fixa, agente `codex:codex-rescue`, comando `/codex:adversarial-review`), papel do AGY e skills disponíveis.

As regras sem exceção ("nunca editar na `main`", "pronto = testes verdes", "disparar a revisão do Codex ao abrir o PR") eram só instrução no `AGENTS.md`, que é contexto e não garantia. A orientação da Anthropic para o Claude Code é que regra que não pode ter exceção vá para um hook.

O ADR-024 deixou o CI de fora por exigir Android SDK no runner. Os runners `ubuntu-latest` do GitHub Actions já trazem o Android SDK e o Docker, então o custo era menor do que o previsto.

## Decisão

- **Fonte única:** `ai-docs/workflow-kit` (fora dos repositórios) guarda o modelo do `docs/AI-WORKFLOW.md`, os hooks, os subagentes, o script de revisão e o template de PR. `sync.py` aplica o kit a cada repositório e `sync.py --check` acusa divergência. O que é só deste repositório fica na seção "Específico deste repositório", no fim do `AI-WORKFLOW.md`, que o sync preserva.
- **Hooks do Claude Code** em `.claude/settings.json`: bloqueio de edição na `main`, bloqueio de padrões proibidos (`.claude/forbidden-patterns.tsv`, aqui `fallbackToDestructiveMigration`), checagem rápida ao parar (`.claude/hooks/verify.sh`) e lembrete de revisão e QA depois de `gh pr create` e `git push`.
- **Revisão do Codex** sempre por `.claude/scripts/codex-review.sh`, somente leitura, até 5 rodadas.
- **Subagentes:** `spec-reviewer` (revisor provisório somente leitura quando o Codex não estiver disponível; o PR fica com `sem-revisao-cruzada`) e `finder` (busca com Haiku).
- **Skills:** `.claude/skills/<nome>` vira link simbólico para `.agents/skills/<nome>`, a cópia que Codex e AGY leem.
- **CI:** `.github/workflows/ci.yml` roda no PR os testes unitários, lint e builds do app, e os testes do `backend/` e do `labs/backend/`, inclusive `rabbitIntegrationTest` contra o broker do `compose.yaml`. O check `ci` entra no ruleset `protect-main`.

## Alternativas e limites

Um plugin do Claude Code evitaria as cópias de hooks e subagentes, mas Codex e AGY não leem plugin do Claude, e o `AI-WORKFLOW.md` continuaria copiado. As cópias versionadas no repositório ficam visíveis para os três agentes e para o revisor.

Hooks só valem para o Claude Code e são locais: Codex e AGY seguem as mesmas regras pelo `AGENTS.md`, e o merge continua dependendo de Vinícius. O hook `Stop` acrescenta cerca de 30 s a 2 min quando há código ainda não verificado; se ficar lento, ajuste `verify.sh`. Ele bloqueia uma vez e depois deixa parar, para não prender a sessão num TDD no vermelho.

CI verde não é aprovação humana nem substitui a revisão no Samsung.
