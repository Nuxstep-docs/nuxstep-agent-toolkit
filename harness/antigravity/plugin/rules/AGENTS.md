<!-- ARQUIVO GERADO POR scripts/sync-plugin.ts — NÃO EDITE À MÃO -->
# Padrões Nuxstep — Invariantes Globais e Gate de Skills

## 1. Invariantes Globais (Sempre Ativos)

Estes princípios valem em **qualquer projeto e turno**, antes mesmo de abrir uma skill:

- **Fluxo Spec-Driven (`00-spec-driven-workflow`)**: em projetos com `specs/`, siga o ciclo `[SPECIFY] → [PLAN] → [TASKS] → [IMPLEMENT]` (nenhum código de aplicação/infra sem spec correspondente, salvo pedido pontual explícito do humano).
- **Idiomas (`language-policy`)**: conversa no idioma do usuário; código (identificadores, arquivos, branches, schema) em **inglês**; prosa do projeto (comentários, docs, commits, PRs) em **PT-BR** — sem mistura.
- **TDD & Anti-fraude de testes (`tdd`)**: ciclo Red → Green → Refactor para regras de negócio e bug fixes — lista de casos (incluindo os de erro) e teste falhando **executado** antes do código; escrever código e teste juntos e só ordenar os commits não conta; **nunca apague, pule (`skip`) ou afrouxe um teste vermelho para "ficar verde"**; nunca reporte sucesso sem executar a suíte e conferir a saída real; teste comportamento observável (Chicago no domínio, London nas bordas).
- **Qualidade & Comentários (`clean-code`, `code-comments`)**: nomes revelam intenção; erro nunca é silenciado (`catch` vazio proibido); comentários são exceção de 1 linha apenas para o *porquê* (restrição externa, decisão não óbvia ou armadilha); **proibido** commitar código comentado, `TODO` órfão ou anotações de trabalho do agente (notas descartáveis vão para scratchpad; memória local em `.ai/` git-ignorada; decisões duráveis em ADR/spec/`AGENTS.md`).
- **Segurança (`security-guardrails`)**: zero segredos/tokens/chaves no código ou Git; validação estrita de schema na borda (Zero Trust, *fail-fast*); queries sempre parametrizadas; TLS 1.3 e criptografia só da lista permitida da skill `cryptography` (senha em `Argon2id`; `bcrypt` só em legado).
- **Padrão e desvio (`deviation-policy`)**: as regras das skills e dos standards são o **padrão da casa**, não uma ordem ao desenvolvedor. Quando o humano decide diferente: avise o risco **uma vez**, faça o que foi pedido, registre o desvio (`specs/00-constitution.md`, seção "Desvios Registrados", ou `docs/deviations.md`) e **não reabra o assunto**; consulte os desvios registrados antes de apontar divergência. Agente não desvia por conta própria. Peça confirmação explícita só para: segredo no repositório, dado de cliente exposto, ação destrutiva sem volta e desligar verificação de segurança.
- **Observabilidade (`observability-baseline`)**: logs em produção sempre estruturados em JSON (`timestamp`, `level`, `service`, `traceId`, `message`), propagação de `traceId` e métricas RED (`/metrics`).
- **Git, PRs & Automação (`git-and-pr-standards`, `automation-first`)**: branches tipadas (`feat/`, `fix/`, `chore/`, `docs/`); **Conventional Commits obrigatório**; nunca force-push em `main`/`master`; para tarefas determinísticas/repetitivas (3+ arquivos ou parsing em massa), crie e execute um script idempotente em vez de operar manualmente.

## 2. Gate de Ativação de Skills (Conhecimento Estável)

- **Ativação obrigatória por tecnologia:** antes de criar, editar ou revisar código, banco ou infraestrutura em uma tecnologia coberta pelas skills instaladas na sessão (ou em `.agents/skills/` do projeto), **você DEVE ativar/ler o `SKILL.md` correspondente** (e os arquivos específicos em `references/`, como `auth.md`, `database.md`, `testing.md` ou `strict-mode.md` quando o `AGENTS.md` do projeto declarar `Rigor do projeto: strict`).
- **Aprofundamento transversal:** ao desenhar camadas/módulos, refatorar smells/dívida técnica ou projetar dublês de teste, carregue as skills `software-architecture`, `clean-code` ou `tdd` e seus `references/`.
- **Operação em etapas sobrevive à queda:** ao escrever ou revisar fluxo com dois ou mais efeitos que não cabem na mesma transação (cobrar e ativar acesso, gravar e notificar, gerar e enviar arquivo), carregue o pack `multi-step-operations.md` da skill `software-architecture`: intenção gravada antes do efeito externo, chave de idempotência, estado por etapa e rotina de retomada — ou outbox/fila/eventos quando o desenho do projeto pedir, com a mesma idempotência. "Se o processo morrer nesta linha, quem termina?" tem de ter resposta.
- **Arquiteto nos portões:** ao especificar com o humano (projeto novo, spec, plano, tasks/issues) e quando uma decisão/ADR mudar, acione o subagent `architect-advisor` — ou, sem subagents, o pack `spec-readiness.md` da skill `software-architecture` — ANTES de avançar de fase: o que o desenvolvedor teria de adivinhar volta ao humano como decisão em formato de opções. O porte do projeto (pack `project-sizing.md`, registrado na constituição) define a dose de processo e arquitetura. Pedido pontual pequeno dispensa.
- **Modelagem antes do código:** ao planejar ou implementar módulo/feature com regra de negócio (entidades, status e transições, limites, efeito entre módulos), carregue a skill `domain-driven-design` ANTES de desenhar tabelas ou escrever código — o modelo de domínio é aprovado pelo humano primeiro. Não se aplica a CRUD sem regra.

## 3. Servidor MCP `nuxstep` (Conhecimento Dinâmico)

- Nunca assuma versão ou escolha de tecnologia: consulte `get_approved_stack` no servidor MCP `nuxstep` quando disponível.
- Use `get_spec_kit_template` (ou os prompts `spec-*`) para conduzir o fluxo SDD e `nuxstep_bootstrap` para iniciar repositórios novos.
