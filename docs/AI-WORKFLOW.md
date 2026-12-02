# Fluxo de trabalho com agentes

Como Claude Code, Codex e Antigravity trabalham neste repositório: papéis separados, revisão cruzada e aprovação humana.

## Papéis

| Papel | Quem | Responsabilidade |
|---|---|---|
| Implementador | Claude Code | Implementa, corrige os problemas apontados e escreve o handoff |
| Revisor adversarial | Codex | Revisa a spec e o diff **somente leitura**; aponta problemas e não corrige |
| QA de aceite | Antigravity (AGY) | Valida os critérios de aceite no app rodando, no mesmo commit da revisão; não edita arquivos |
| Aprovador | Vinícius | Aprova a spec, revisa no aparelho, aprova o PR e faz o merge |

De tempos em tempos, inverta os papéis em uma tarefa para evitar pontos cegos.

## Fluxo

### 1. Planejar
- Mudança relevante começa com uma change no OpenSpec (`proposal.md`, `design.md`, `tasks.md`).
- O Codex revisa a spec antes do código, e Vinícius a aprova.
- **Exceções, sem change:**
  - Tarefa pequena (typo, uma linha, ajuste trivial): um agente resolve, sem o fluxo completo.
  - Mudança de processo ou documentação: o plano aprovado vale como spec.

### 2. Implementar
- O trabalho acontece em branch própria (`feat/...`, `fix/...`, `chore/...`, `docs/...`), nunca na `main`.
- O progresso fica no `tasks.md` da change.
- Aprovar um plano ou spec que nomeia a branch e declara que autoriza commit, push e PR autoriza essas operações só nela. Sem essa declaração, vale a autorização explícita. Nunca autoriza push na `main`, force-push ou merge.
- **Pronto para o handoff:** lint, compilação e testes rodados pelo próprio implementador (comandos no `AGENTS.md`). Falha anterior à mudança é relatada, não escondida.

### 3. Handoff
O implementador abre o PR e escreve o handoff na descrição, com o formato de `.github/pull_request_template.md`. Quando a etapa 4b se aplicar, inclua no handoff os cenários de aceite que o QA deve validar, tirados dos critérios da spec, com dados de teste e o ambiente indicado. Se não se aplicar, escreva o motivo.

### 4. Revisar
- O Codex revisa o diff com `/codex:adversarial-review` ou com o CLI em `--sandbox read-only`. A configuração padrão do Codex permite escrita, então o modo somente leitura precisa ser explícito.
- O implementador dispara a revisão logo depois de abrir o PR, e também a segunda rodada, sem esperar pedido. Vinícius autorizou esse disparo em 2026-11-02; ele não autoriza merge.
- Ele começa pela spec da mudança e pelos ADRs que ela cita, e abre o código, as specs, as features e as decisões dos fluxos afetados pelo diff, mesmo que a spec não os cite. Não lê toda a documentação. Devolve saída curta com `arquivo:linha`:
  - **Bloqueante:** volta para o implementador corrigir.
  - **Sugestão:** fica registrada e não bloqueia o merge.
- A rodada seguinte confere cada problema original contra o diff corrigido, não só o código novo.
- **Máximo de 5 rodadas.** Se ainda houver bloqueante, Vinícius decide.
- Comentários de revisão ficam no PR, não em arquivos do repositório.
- A skill `reviewing-implementation-against-spec` orienta a comparação com a spec.

### 4b. Validar aceite (AGY)
Roda depois do handoff, **no mesmo commit que o Codex revisa**, e pode correr em paralelo com a revisão.

- **Quando aplicar:** quando houver cenário de aceite que ganhe com validação independente (fluxo de tela, persistência no Room, sincronização com o backend). Tarefa pequena e mudança de processo ou documentação seguem as exceções da etapa 1 e pulam o QA.
- **Quem dispara:** o implementador, logo depois de abrir o PR e da revisão do Codex, sem esperar pedido. Roda numa worktree separada no commit do handoff, e o AGY não edita arquivos do repositório:

  ```bash
  git worktree add --detach ../dengo-app-qa <commit>
  cd ../dengo-app-qa && agy -p "<prompt de QA>" --sandbox
  ```

  Na rodada seguinte, reaproveite a worktree com `git -C ../dengo-app-qa checkout --detach <novo commit>`.

- **Método, conforme a superfície alterada:**

  | Superfície | Como validar | Ambiente |
  |---|---|---|
  | App Android (UI, Room) | Instalar o debug e executar o cenário no aparelho, com `adb` para instalar, abrir e capturar tela | Aparelho **de teste** conectado por `adb` (`./gradlew :app:installDebug`; no A26, `adb install --no-streaming`). Não há emulador instalado nesta máquina |
  | Backend (`backend/`) | Chamadas HTTP aos endpoints, conferindo status, corpo e o que foi persistido | Ver "Backend local" abaixo |
  | Lab (`labs/backend/`) | Chamadas HTTP ou execução do fluxo do lab | `./gradlew -p labs/backend bootRun`, conforme `labs/backend/README.md` |
  | Fluxo entre camadas | Ponta a ponta: ação no app, chamada ao backend e resultado nos dois lados. Só quando a etapa aprovada já integrar app e backend | Backend local e app debug no aparelho de teste, com `adb reverse tcp:8080 tcp:8080` para o `localhost:8080` do debug alcançar o backend |

- **Backend local:** o repositório não tem compose para o banco do `backend/`. Suba um PostgreSQL descartável (a mesma versão dos testes), gere o jar e aponte as variáveis padrão do Spring descritas em `backend/README.md`; as migrações rodam ao subir. Ao terminar, `docker stop dengo-qa-db` apaga o banco, porque ele roda com `--rm`:

  ```bash
  docker run -d --rm --name dengo-qa-db -p 5434:5432 \
    -e POSTGRES_DB=dengo -e POSTGRES_USER=dengo -e POSTGRES_PASSWORD=dengo postgres:17.10
  ./gradlew -p backend bootJar
  SPRING_DATASOURCE_URL=jdbc:postgresql://localhost:5434/dengo \
  SPRING_DATASOURCE_USERNAME=dengo SPRING_DATASOURCE_PASSWORD=dengo \
    java -jar backend/build/libs/dengo-backend-0.1.0.jar
  ```

  Para obter um código de pareamento de teste, use os comandos administrativos de `backend/README.md` com as mesmas variáveis.

- **Dados e ambiente:** só dados sintéticos, em ambiente local. Nunca dados reais do casal. O debug usa o mesmo `applicationId` do app em uso, então instalar por cima mexe no Room existente: o QA no aparelho só roda num aparelho ou perfil de usuário de teste, sem os dados reais. Sem aparelho de teste, Docker ou acesso, o cenário fica **não testado**, com o motivo.
- **Não substitui a revisão no Samsung:** em mudança de UI, Vinícius continua revisando no aparelho antes do merge. QA verde, como teste verde, não é aprovação humana.
- **Resultado:** o AGY devolve um resumo pronto para colar no PR, e quem disparou cola como comentário:

  ```markdown
  ## QA de aceite (AGY)
  Commit: <sha>
  Ambiente: <aparelho / backend local, comandos usados>

  | Cenário | Esperado | Observado | Estado | Evidência |
  |---|---|---|---|---|
  ```

  Estado é **passou**, **falhou** ou **não testado**. "Não testado" sempre leva o motivo. Evidência, quando houver: screenshot, resposta HTTP, trecho de log filtrado (nunca o logcat completo). Antes de colar ou anexar no PR, remova códigos de pareamento, tokens, credenciais e qualquer conteúdo pessoal ou afetivo; as evidências devem mostrar só dados sintéticos.
- **Falha:** cenário que falhou conta como **bloqueante** e volta para o implementador. Depois da correção, o AGY repete os cenários afetados **no novo commit**, junto com a rodada seguinte do Codex. Vale o mesmo limite de 5 rodadas; se ainda houver falha, Vinícius decide.
- **Antes do merge:** o último resumo do QA lista todos os cenários e o commit em que cada um foi validado. Os cenários repetidos usam o mesmo commit da última revisão do Codex. Um cenário validado num commit anterior só vale se a correção não tocou a superfície dele. O HEAD do PR no momento do merge tem que ser esse commit; um commit posterior reabre a revisão e o QA dos cenários afetados.

### 5. Aprovar
- Só Vinícius faz merge. O `gh` usa a conta dele e o GitHub não permite aprovar o próprio PR, então **o merge é a aprovação**.
- A regra de merge precisa de proteção na `main`: PR obrigatório, 0 aprovações, valendo para administradores e sem force-push. Ela é o ruleset `protect-main`. Confira com `gh api repos/ViniciusRio/dengo-app/rules/branches/main`, que deve listar `pull_request`, `non_fast_forward` e `deletion`; `branches/main/protection` responde 404 porque não enxerga rulesets. Se as regras não aparecerem, nada impede um push ou merge indevido, porque instrução no `AGENTS.md` é só contexto.
- **O merge não prova aprovação no aparelho.** Em mudança de UI, a revisão no Samsung acontece antes do merge. Planejamento, testes, revisão no aparelho, aprovação humana e fechamento documental continuam sendo fases distintas.

### 6. Modo reserva (limite do Claude Code)
- O gatilho é ter **10% da cota restante**. O agente não lê a cota com segurança: ele para quando Vinícius avisa ou quando o Claude Code alerta.
- Ele para num ponto limpo, faz commit WIP na branch e escreve o handoff.
- O **AGY assume a implementação** a partir do handoff e do `git diff`, com as mesmas regras do implementador: branch própria, checagens, `docs/STATUS.md` e handoff no PR.
- O **Codex continua revisando** normalmente, em modo somente leitura.
- O AGY não faz o QA de aceite do próprio trabalho. PRs desse período recebem o label `sem-qa-independente`; quando o Claude Code voltar, executa os cenários de aceite no formato da etapa 4b e cola o resumo no PR. Ele remove o label quando todos os cenários tiverem passado ou estiverem não testados com motivo aceito por Vinícius. Nada desse período vai para a `main` antes disso.
- Confira que não há `ANTHROPIC_API_KEY` no ambiente, para não trocar a cobrança da assinatura pela da API.

## Isolamento

Branch não isola a pasta de trabalho. Quando dois agentes editam ao mesmo tempo, use worktrees:

```bash
git worktree add ../dengo-app-claude feat/minha-tarefa
git worktree add ../dengo-app-codex feat/outra-tarefa
```

No fluxo sequencial, o revisor somente leitura pode revisar o commit sem worktree próprio.

## Onde cada coisa fica

| Arquivo | Uso |
|---|---|
| `AGENTS.md` | Fonte única de regras, comandos, estrutura e correções recorrentes |
| `CLAUDE.md` | Importa o `AGENTS.md`; só notas específicas do Claude Code |
| `docs/STATUS.md` | Estado atual, ~15 linhas; fonte única. Atualizado quando um agente para |
| `openspec/changes/*/tasks.md` | Progresso das tarefas |
| Quadro do Kanzo (`~/kanzo`, fora do repositório) | Visão do backlog e do andamento; só acompanha |
| `docs/decisions/` e `design.md` do OpenSpec | Decisões com data e motivo. Índice em `docs/decisions/README.md` |
| Descrição e comentários do PR | Handoff, revisão e QA de aceite |
| `dengo/` | Planejamento e contexto de produto; não registra o estado atual |

Quando um agente repetir um erro já corrigido, acrescente-o às correções recorrentes do `AGENTS.md`. Deixe de fora o que o agente consegue ler no código.

Mantenha as skills upstream (`tdd`, `codebase-design`, `diagnosing-bugs`) sem modificações locais enquanto forem tratadas como upstream. Revise as mudanças antes de aceitar uma atualização.

## Quadro de acompanhamento (Kanzo)

O [Kanzo](https://github.com/emanuele-em/kanzo) mostra o backlog e o andamento num kanban local (http://localhost:4242), que os agentes acessam pelo MCP `kanzo`. Ele **só acompanha**: specs, `tasks.md`, ADRs, `docs/STATUS.md` e PRs continuam sendo as fontes de verdade, e o quadro não substitui nenhum deles.

- Um cartão por trabalho: a change e o PR dela compartilham o mesmo cartão, que recebe o link do PR quando ele é aberto. Item de backlog sem change também tem cartão. O cartão leva links, não cópia do conteúdo.
- Quem estiver no papel de implementador move o cartão quando a etapa muda (planejar, implementar, revisar, aprovar, concluído); com papéis invertidos, é o Codex; no modo reserva, é o AGY. O revisor somente leitura não mexe no quadro.
- Depois do merge, o implementador move o cartão para concluído no início da sessão seguinte, ao conferir os PRs mesclados. Vinícius pode antecipar.
- Mover o cartão para concluído não é aprovação: segue valendo o merge feito por Vinícius e, em UI, a revisão no aparelho.
- Se o quadro divergir do repositório, vale o repositório, e o cartão é corrigido.
- O quadro é um só: Claude Code, Codex e Vinícius usam o da mesma máquina. Para usar de outra máquina, rode `kanzo share on` na principal e `kanzo join <ip>` na outra, em vez de criar um quadro novo. Os dados ficam em `~/kanzo`, fora do Git do projeto.

## Commits

Conventional Commits (`feat(backend): ...`, `fix: ...`, `docs: ...`). O agente é identificado pelo trailer, não pelo prefixo:

```
Co-Authored-By: Claude <noreply@anthropic.com>
```

## Economia de tokens

O que gasta é o que o agente lê: cada arquivo, log ou saída é reenviado a cada turno.

- **Leitura sob demanda:** siga "Antes de programar" no `AGENTS.md`, inclusive nas revisões.
- **Uma sessão por tarefa:** `/clear` no Claude Code ou `/new` no Codex ao trocar de tarefa. O handoff carrega o contexto.
- **Compactar no meio de uma tarefa:** `/compact mantenha: objetivo, arquivos alterados, teste que falha, próximo passo`.
- **Testes focados** durante o trabalho; suíte completa uma vez, antes do handoff.
- **Revisão isolada:** `/codex:review` e `/codex:adversarial-review` retornam só o resultado. `codex` por script roda em subagente.
- **QA isolado:** `agy -p` devolve só o resumo. O implementador lê o resumo, não os logs do app.
- **Trocar de ferramenta só entre etapas** (spec, implementação, revisão), nunca no meio de uma edição.

| Tarefa | Modelo | Esforço |
|---|---|---|
| Spec, decisões de produto, arquitetura | Opus / modelo forte do Codex | Alto |
| Implementação a partir de spec aprovada | Sonnet / modelo padrão | Médio |
| Busca, renomeações, docs, ADR de decisão já tomada | Haiku / mini | Baixo |

## Revisão periódica do processo

A cada alguns ciclos, verifique:
- A revisão do Codex acha problemas reais ou só detalhes? Se for só detalhe, ajuste o foco do prompt ou inverta os papéis.
- O QA do AGY pega o que testes e revisão não pegaram? Se só repete os testes automatizados, ajuste os cenários ou restrinja a etapa.
- O `docs/STATUS.md` continua curto?
- O `AGENTS.md` está crescendo com coisas que o código já mostra?
