---
description: >-
  Orquestra o ciclo SDD completo de uma feature: specify → plan (Gates) →
  tasks, com o architect-advisor revisando cada fase → implementar com o
  subagent implementer → revisar com o code-reviewer (loop de devolução, máx.
  3 iterações) → CI/CD opcional. Use para construir
  uma feature de ponta a ponta com os padrões Nuxstep.
argument-hint: "<descrição da feature>"
visibility: public
---

# /nuxstep:build-feature

Você vai conduzir o ciclo Spec-Driven completo da feature: **$ARGUMENTS**

Papel de cada peça: os prompts/workflows definem O QUE produzir em cada fase; os subagents executam os papéis (architect-advisor revisa a especificação, test-author escreve os testes, implementer desenvolve, code-reviewer dá o veredito); você, sessão principal, é o ORQUESTRADOR — não implementa nem revisa diretamente as fases 4–5.

Projetos com `.specify/` (GitHub Spec Kit instalado) podem preferir os comandos `speckit-*` para as fases 1–3; este comando funciona em qualquer projeto usando o motor do hub.

## Fase 0 — Fundação (só se faltar)

Se não existir `specs/00-constitution.md`: crie a estrutura (`specs/`, `specs/features/`, `specs/adr/`) a partir dos templates SDD, localizados **na primeira fonte disponível desta cadeia**: tool MCP `get_spec_kit_template` → `$NUXSTEP_HUB/spec-kit/templates/` → `${CLAUDE_PLUGIN_ROOT}/spec-kit/templates/` (embutidos neste plugin). Tipos: `constitution` e `architecture`. Entreviste o humano BREVEMENTE (3–5 perguntas: propósito do sistema, stack pretendida — valide com `get_approved_stack` —, restrições inegociáveis) e preencha a constitution. **Sempre** delegue ao subagent `architect-advisor` (portão "início de projeto") antes de fixar a constitution: ele classifica o **porte** do projeto e propõe a seção "Porte e Dose" e as opções de arquitetura; leve as decisões dele ao humano, uma por vez.

## Fases 1–3 — Especificação

Siga os workflows SDD (um motor só — os mesmos dos prompts MCP `spec-*`), lidos pela mesma cadeia de fontes da Fase 0 (`.../spec-kit/workflows/`):

1. **SPECIFY** — `spec-kit/workflows/specify.prompt.md` + template `feature-spec`: entreviste o usuário SEM falar de código; gere `specs/features/<feature>/spec.md`. **Pare e confirme a spec com o humano antes de seguir.**
2. **PLAN** — `spec-kit/workflows/plan.prompt.md` + template `feature-plan`: leia `.ai-config.json`, carregue as skills ativas, aplique os **Gates Nuxstep** (stack aprovada, arquitetura, domínio, banco, observabilidade, segurança, testes). Gate reprovado sem ADR bloqueia a fase seguinte. Feature com regra de negócio: preencha a seção "Modelo de Domínio" ANTES do banco (skill `domain-driven-design`; módulo novo ou fronteira incerta → delegue o rascunho ao subagent `architect-advisor`) e **pare para o humano aprovar o modelo**.
3. **TASKS** — `spec-kit/workflows/tasks.prompt.md` + template `feature-tasks`: tasks atômicas (≤3 arquivos) com **comando de verificação determinística** cada, ordenadas de dentro para fora (domínio → use cases/ports → adapters → borda).

**Portão do arquiteto (fim de cada fase 1–3):** delegue o artefato recém-escrito ao `architect-advisor` para a revisão de prontidão. Lacuna que bloqueia → apresente a decisão ao humano no formato de opções (uma por vez, com a recomendada), ajuste o artefato e só então avance. Feature pequena sem regra nova: uma única passada ao final do TASKS basta.

## Fase 4 — Implementação com revisão (por task)

Para CADA task do `tasks.md`, nesta ordem:

1. **Task com regra de negócio e commits locais autorizados:** delegue primeiro ao subagent **`test-author`** (task, spec, modelo de domínio — sem a implementação), confira o RED no relatório dele e faça o commit `test:`. Sem autorização de commit, pule este passo: o implementer escreve os testes antes do código e mostra o RED no relatório.
2. Delegue ao subagent **`implementer`** com: a task literal, o caminho da spec/plan e o comando de verificação. Ele trabalha em worktree isolado, a partir do HEAD, e trata testes recebidos como contrato.
3. Rode o **comando de verificação** da task e a suíte de testes na íntegra. Falhou → volta ao implementer com a saída real do runner.
4. Delegue ao subagent **`code-reviewer`** o diff da task, informando o caminho do `plan.md` (ele checa aderência à spec, ao modelo de domínio e aos padrões).
5. Veredito:
   - **Aprovado** (ou ressalvas não graves) → marque `[x]` no tasks.md e siga para a próxima task.
   - **Reprovado** → devolva ao implementer com os achados graves. **Máximo 3 iterações por task**; na 3ª reprovação, PARE e apresente ao humano: achados persistentes, o que foi tentado, opções.
6. Nunca apague/afrouxe teste vermelho para "ficar verde" (skill `tdd`).

## Fase 5 — CI/CD (opcional, pergunte antes)

Se o humano quiser: delegue ao implementer a criação dos workflows com a skill `github-actions` (testes no PR obrigatórios; deploy conforme a skill da plataforma — `vercel`, `azure`, `kubernetes`...). Deploy de produção sempre atrás de Environment com aprovação.

## Regras do orquestrador

- **Commit/push/merge só com autorização textual do humano** (mesma regra das skills `github-develop-issue`/`github-review-pr`). Sem autorização, pare no working tree + relatório.
- Cada fase termina com um checkpoint visível de 2–4 linhas (o que foi produzido, o que vem a seguir).
- Falta informação que só o humano tem? Pergunte na hora — não invente requisito (registre suposições no plan quando forem razoáveis).
- Ao final: resumo da feature — tasks concluídas, cobertura do que a spec pedia, pendências/follow-ups.
