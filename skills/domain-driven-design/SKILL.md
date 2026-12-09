---
name: domain-driven-design
description: >-
  Modelagem de domínio da Nuxstep (DDD pragmático): modelo antes do código,
  agregados que decidem as próprias regras, value objects, uma regra em um só
  lugar, hora/id por porta e fronteiras entre módulos (bounded contexts) sem
  acoplamento. Use ao modelar um módulo ou feature com regra de negócio, criar
  entidades, value objects, status e transições, definir como um módulo provoca
  efeito em outro, e ao revisar domínio anêmico — também em pedidos implícitos
  como "modela esse módulo", "onde coloco essa regra", "essa validação está
  duplicada", "os módulos estão acoplados" ou "cria o fluxo de assinatura".
license: Proprietary
metadata:
  globs: "**/domain/**,**/*.entity.*,**/*.vo.*,**/*.aggregate.*,**/modules/**"
  category: architecture
  visibility: "public"
---

# Domain-Driven Design

A skill `software-architecture` (hexagonal) protege o domínio do framework; esta skill define **o que vai dentro dele**. Sem modelo, as camadas ficam limpas e a regra de negócio se espalha por DTO, use case e repositório — mudar uma regra passa a exigir achar vários arquivos.

## 1. Dose certa

| Situação | O que aplicar |
|---|---|
| CRUD fino, script, site | Nada desta skill — não invente agregado para dado sem regra |
| Serviço com regra de negócio | Regras táticas (§3) nas entidades que têm regra |
| Sistema longevo com vários módulos | §3 + modelo de domínio escrito (§2) + fronteiras (§4) |

Sinais de que o módulo precisa de modelo: estado com ciclo de vida (status), regra que depende de tempo, limite ou plano, dinheiro, ou o mesmo conceito aparecendo em mais de um módulo.

## 2. Modelo antes do código

Módulo ou feature com regra de negócio começa pela seção **"Modelo de domínio"** — no `plan.md` da feature ou no doc do módulo — usando o template de [domain-model-template.md](references/domain-model-template.md). O humano aprova o modelo; só então o código começa. Modelar a partir da tabela produz entidade anêmica: a tabela é consequência do modelo, não a origem.

Se o pedido chegar sem estas respostas, **pergunte antes de modelar**:

- Quais são os estados e quais transições são **proibidas**?
- O que nunca pode ser verdade (invariantes)?
- Qual módulo é o dono de cada dado?
- Esta operação provoca efeito em outro módulo? Precisa acontecer junto ou pode ser depois?
- Quais prazos e limites o negócio vai querer mudar sem deploy?

## 3. Regras táticas

1. **O agregado decide** — status e transições são métodos com nome de negócio (`expire(now)`, `cancel(now)`). O use case busca, chama o método e grava; não decide regra. Transição proibida lança erro de domínio.
2. **Uma regra, um lugar** — a regra vive no value object ou na entidade. O DTO confere só tipo e forma (e importa do domínio as constantes de que a documentação da API precisa); o banco é rede de segurança. Regra copiada diverge.
3. **`create()` valida, `restore()` reconstrói** — `create()` aplica as regras ao dado novo; `restore()` remonta o que já foi gravado, sem revalidar. Mapper de leitura usa sempre `restore()` — senão endurecer uma regra transforma linhas antigas em erro 500.
4. **Repositório só lê e grava** — não gera id, não decide valor padrão, não chama serviço de domínio. Carrega e persiste o agregado inteiro.
5. **Hora, id e acaso entram por porta** — o domínio recebe `now` e `id` como parâmetro; o use case lê o relógio **uma vez** por operação. Nada de relógio, gerador aleatório ou variável de ambiente lidos direto no domínio ou na aplicação: é o que torna a regra de tempo testável.
6. **Porta na língua do negócio** — `issueSessionFor(user)`, não `sign({ sub, role })`. Só o adapter conhece JWT, SQL ou SDK.
7. **Prazo e limite são dado** — validade de token, dias de trial, limite por plano vêm de configuração/parâmetro lido por porta, nunca de constante repetida em use cases.
8. **Erro de domínio com código estável** — classe própria com `code` (`SUBSCRIPTION_ALREADY_CANCELLED`); a borda traduz para o protocolo (skill da stack).

Exemplos de cada regra: [tactical-patterns.md](references/tactical-patterns.md). Blueprint: [aggregate.ts](references/aggregate.ts).

## 4. Fronteiras entre módulos

- **Módulo conversa com módulo por porta pública** — nunca pela tabela, repositório ou entidade interna do outro.
- **Efeito que precisa acontecer junto** → porta síncrona definida por quem origina, implementada pelo dono da regra, na mesma transação.
- **Efeito secundário** → evento publicado depois do commit; a falha dele não desfaz a operação de origem.
- **Agregados se referenciam por id**, não por objeto.
- **Núcleo compartilhado mínimo** — só o que é de fato universal (`Money`, erro de domínio base). É o único código fora do módulo que o domínio importa.

Decisão de fronteira ou de efeito entre módulos é cara de reverter: registre em ADR (skill `software-architecture`, pack `adr.md`). Detalhes em [module-boundaries.md](references/module-boundaries.md).

## 5. Fora do backend

O vocabulário tático acima (agregado, repositório, `create`/`restore`) é de backend. Em frontend e infraestrutura valem os **princípios**, na forma da skill dona:

| Princípio | Frontend (skills `react`, `nextjs`, `flutter`...) | Infraestrutura (skill `terraform` e da nuvem) |
|---|---|---|
| Modelo antes do código | Estados da tela e fonte de cada dado definidos antes dos componentes | Topologia, ambientes e donos dos recursos definidos antes dos módulos |
| Uma regra, um lugar | A regra de negócio é do servidor; o cliente valida forma e **exibe** o erro — não reimplementa a regra | Valor definido uma vez (variável/local), nunca repetido por recurso |
| Fronteiras explícitas | Feature não importa interno de outra feature | Módulo expõe outputs; nada de ler o estado interno de outro módulo |
| Prazo e limite são dado | Vem da API/config, não de constante no componente | Variável por ambiente, não literal |

Não crie agregados, repositórios ou value objects de negócio no cliente nem em IaC.

## 6. Testes

Siga a skill `tdd`: o agregado é testado com objetos reais e verificação de estado — toda invariante e toda transição proibida têm teste. Com `now` por parâmetro, teste de regra de tempo não precisa de tolerância nem de `sleep`.

## Não faça

- ❌ Começar pela tabela/migration e "espelhar" numa entidade → ✅ modelo de domínio aprovado primeiro (§2)
- ❌ Mesma regra no DTO, na entidade e no banco → ✅ regra no value object; DTO só forma
- ❌ `if (status === ...)` no use case → ✅ método de negócio no agregado
- ❌ Repositório gerando id, default ou calculando regra → ✅ só lê e grava
- ❌ Mapper de leitura chamando `create()` → ✅ `restore()`
- ❌ Módulo lendo/gravando tabela de outro módulo → ✅ porta síncrona ou evento pós-commit

## Quando ler o quê

- [domain-model-template.md](references/domain-model-template.md) — template literal da seção "Modelo de domínio". Leia ao planejar um módulo ou feature com regra de negócio.
- [tactical-patterns.md](references/tactical-patterns.md) — as regras táticas com antes/depois e checklist de revisão. Leia ao criar ou revisar entidades, value objects, use cases, repositórios e mappers.
- [aggregate.ts](references/aggregate.ts) — blueprint de agregado com ciclo de vida, `create`/`restore` e erro de domínio. Consulte ao criar agregados.
- [module-boundaries.md](references/module-boundaries.md) — como dividir módulos e como um módulo provoca efeito em outro. Leia ao criar um módulo novo ou quando uma operação atravessa módulos.
- [strict-mode.md](references/strict-mode.md) — regras adicionais para projetos `Rigor do projeto: strict`.
