---
name: software-architecture
description: >-
  Pilares arquiteturais da Nuxstep para qualquer backend: Hexagonal (Ports &
  Adapters — a preferência deste playbook), inversão de dependência, domínio
  independente de frameworks, dose certa de arquitetura por tamanho de projeto
  e organização de pastas por feature. Use sempre que desenhar a estrutura de
  um projeto ou módulo, definir camadas, criar use cases, repositórios ou
  integrações — e ao revisar código que mistura domínio com ORM/HTTP. Cobre
  também operações em etapas com efeito externo (cobrar, notificar, enviar
  arquivo) que precisam sobreviver à queda do processo: "cobrou mas não ativou
  o acesso", "e se cair no meio?". Vale para qualquer linguagem (TypeScript,
  Java, C#, Go, Python, PHP, Dart).
license: Proprietary
metadata:
  globs: "**/*.ts,**/*.java,**/*.cs,**/*.go,**/*.py,**/*.php,**/*.dart"
  category: architecture
  visibility: "public"
---

# Arquitetura de Software

A preferência deste playbook é **Hexagonal (Ports & Adapters)**: negócio no centro, mundo externo atrás de interfaces. O objetivo é testabilidade e independência de banco, UI e APIs externas — não cerimônia.

## 1. As camadas

1. **Domain** — Entities, Value Objects e regras puras. Sem dependências de framework, ORM ou HTTP. **O que modelar aqui** (agregados, invariantes, fronteiras entre módulos) é assunto da skill `domain-driven-design` — carregue-a sempre que o módulo tiver regra de negócio.
2. **Application (Use Cases)** — orquestra o fluxo: lê ports, valida estado, altera o domínio.
3. **Ports** — interfaces definidas PELO negócio: *driving/inbound* (como a aplicação é acionada, ex.: `CreateUserUseCase`) e *driven/outbound* (como ela acessa o mundo, ex.: `UserRepository`).
4. **Adapters** — as pontas: controllers HTTP, ORMs, clientes REST, filas. Implementam os ports.

## 2. Regras de dependência (o que o agente DEVE garantir)

- Dependências apontam **para dentro**: ORM/framework ficam restritos aos adapters; `@InjectRepository` ou `prisma.x.findMany()` dentro de use case → refatore extraindo um port.
- Domínio e use cases não conhecem HTTP nem contratos JSON de terceiros — isole-os atrás de um outbound port.
- O negócio define a interface; a infraestrutura implementa. Trocar o framework web não pode tocar o domínio.
- **Hora, id e acaso entram por port** — domínio e use cases não leem relógio, gerador aleatório nem variável de ambiente direto; o domínio recebe `now` e `id` como parâmetro. Custa um parâmetro e torna toda regra de tempo testável.
- **Operação em etapas sobrevive à queda** — use case com dois ou mais efeitos que não cabem na mesma transação (cobrar e ativar, gravar e notificar, gerar e enviar arquivo) responde, linha a linha: "se o processo morrer aqui, quem percebe e quem termina?". Em código síncrono: intenção gravada antes do efeito externo, chave de idempotência, estado de cada etapa persistido e uma rotina que retoma o que parou. Fila ou eventos são a alternativa, decidida no desenho — e exigem a mesma idempotência. Pack [multi-step-operations.md](references/multi-step-operations.md).
- **Ports coesos, não explosão de ports** — agrupe operações relacionadas numa interface com nome de domínio; um port por método é overdesign.

## 3. Dose certa (anti-overengineering)

Arquitetura se aplica em escada, não em tudo-ou-nada:

| Projeto | Dose mínima |
|---|---|
| Script, site simples, CRUD fino | Separe **função pura** de I/O; nada de 4 camadas |
| Serviço com alguma regra de negócio | Ports para **persistência e APIs externas**; use cases onde há regra |
| Sistema longevo com domínio rico | Hexágono completo + pastas por feature + modelo de domínio escrito (skill `domain-driven-design`) |

Subir de degrau é refactor barato quando as funções já são puras; descer é caro. Em `Rigor do projeto: essential`, não imponha o hexágono completo a um CRUD.

O degrau não é escolhido a olho: classifique o **porte** do projeto no início (sinais e dose de processo no pack [project-sizing.md](references/project-sizing.md)) e registre na constituição.

Decisão estrutural cara de reverter (banco, mensageria, fronteira de serviço, exceção a padrão do playbook) é registrada em **ADR** no repo do projeto — template e regras no pack [adr.md](references/adr.md).

## 4. Testes

A arquitetura existe para isso: domínio testado com objetos reais e verificação de estado; adapters com dublês dos ports (skill `tdd`). Dificuldade de testar = camada vazando.

## Não faça

- ❌ ORM/HTTP no use case "só dessa vez" → ✅ port, sempre — a exceção vira o padrão
- ❌ Hexágono completo num CRUD fino → ✅ escada da dose certa (§3)
- ❌ Um port por método (`SaveUserPort`, `FindUserPort`) → ✅ interface coesa de domínio (`UserRepository`)
- ❌ Cobrar, ativar e notificar em sequência contando que o processo não cai → ✅ intenção gravada, etapas idempotentes e rotina de retomada
- ❌ Entidade anêmica espelhando a tabela, regra espalhada em services → ✅ regra de negócio dentro da entidade/VO (skill `domain-driven-design`)
- ❌ Contrato JSON de terceiro circulando pelo domínio → ✅ traduza no adapter para tipo do domínio

## Quando ler o quê

- [clean-architecture.md](references/clean-architecture.md) — árvore de pastas por feature (bounded contexts), anti-padrão vs. padrão-ouro. Leia antes de criar a estrutura de um serviço ou módulo novo.
- [domain-entity.ts](references/domain-entity.ts) — blueprint de entidade + value object puros (`create`/`restore`, `now` e `id` por parâmetro, erro de domínio com `code`). Consulte ao criar entidades; agregado com ciclo de vida está na skill `domain-driven-design`.
- [project-sizing.md](references/project-sizing.md) — sinais de porte (pequeno, médio, escala), dose de processo e arquitetura por porte, template da seção "Porte e Dose". Leia ao iniciar um projeto ou quando um sinal de risco mudar.
- [spec-readiness.md](references/spec-readiness.md) — revisão de prontidão de spec, plano e issues: checklist e formato de saída com decisões em opções. Leia ao fechar cada fase do SDD e antes de criar issues.
- [multi-step-operations.md](references/multi-step-operations.md) — operações em etapas e falha parcial: regras para código síncrono, quando trocar por outbox/fila/eventos, testes de queda, template da seção do plano e checklist de revisão. Leia ao escrever ou revisar qualquer fluxo que chama sistema externo e grava estado.
- [adr.md](references/adr.md) — quando uma decisão exige ADR, regras e template canônico. Leia ao registrar ou revisar uma decisão arquitetural.
- [strict-mode.md](references/strict-mode.md) — regras adicionais para projetos `Rigor do projeto: strict`.
