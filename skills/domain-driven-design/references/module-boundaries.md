# DDD — Fronteiras e Efeito entre Módulos

Um módulo é um **bounded context**: um pedaço do negócio com linguagem própria e dono único dos seus dados. Acoplamento indesejado quase sempre nasce de uma decisão que ninguém tomou: *como* um módulo provoca efeito em outro.

## 1. Como dividir

1. **Divida por capacidade de negócio**, não por tabela nem por tela (`billing`, `scheduling`, `identity` — não `users-table`, `reports-screen`).
2. **Mesmo nome, significados diferentes = módulos diferentes** — "Conta" no financeiro e "Conta" na identidade são modelos distintos; cada módulo tem o seu, ligado por id.
3. **Um dono por dado** — só o módulo dono escreve; os outros perguntam por porta ou guardam uma cópia que aceitam estar desatualizada.
4. **Não divida cedo demais** — duas partes que mudam sempre juntas e compartilham invariantes são um módulo só. Fronteira errada custa mais que módulo grande.

## 2. Mapa de módulos (documento do projeto)

Mantenha no documento de arquitetura do projeto:

```markdown
## Mapa de módulos

| Módulo | Responsabilidade | Dono de (dados) | Depende de (via porta) | Publica (eventos) |
|---|---|---|---|---|
| identity | Autenticação e usuários | users, sessions | accounts (consulta) | UserRegistered |
| accounts | Conta e ciclo de vida | accounts, subscriptions | — | AccountExpired |

Dependências proibidas: <ex.: nenhum módulo depende de `reports`; ciclos são proibidos>
```

Ciclo entre módulos (A depende de B que depende de A) é sinal de fronteira errada ou de porta faltando: inverta com uma porta definida pelo lado que origina, ou extraia o conceito comum.

## 3. Efeito entre módulos — a decisão

| O efeito… | Use | Transação | Se falhar |
|---|---|---|---|
| precisa acontecer **junto** (sem ele a operação é inválida) | **Porta síncrona**: interface definida pelo módulo de origem, implementada pelo módulo dono da regra | A mesma da operação de origem | Tudo é desfeito |
| é **secundário** (notificar, projetar, registrar) | **Evento de domínio** publicado depois do commit | Própria do consumidor | A origem não é desfeita; o consumidor tenta de novo |

```ts
// origem (scheduling) define o que precisa — na língua dela
export interface SessionBilling {
  openChargeFor(session: { id: string; accountId: string; price: Money }): Promise<void>;
}

// dono da regra (billing) implementa e é registrado no módulo de origem pela composição
export class BillingSessionAdapter implements SessionBilling { /* cria o lançamento */ }
```

- **Proibido**: ler ou gravar a tabela de outro módulo, importar entidade/repositório interno dele, ou estender a transação por dentro do adapter alheio sem porta.
- Evento carrega fato no passado e ids (`SessionCompleted { sessionId, accountId, occurredAt }`), não a entidade inteira. Consumidor é **idempotente** — o mesmo evento pode chegar duas vezes.
- Publicar "depois do commit" de forma confiável exige outbox quando a perda do evento é inaceitável (skill de mensageria da stack); em monólito com efeito tolerante a perda, o despachante em memória pós-commit basta.

## 4. Núcleo compartilhado

- Contém só o universal e estável: `Money` (unidade mínima inteira + moeda), erro de domínio base, tipos de id.
- Não é depósito de "coisas usadas em dois lugares": regra de negócio compartilhada significa que ela tem um dono — coloque nele e exponha por porta.
- Mudança no núcleo afeta todos os módulos: trate como contrato.

## 5. Integração com sistema externo

Chamada a sistema externo somada a gravação de estado é operação em etapas: pode parar no meio (cobrou e não ativou). As regras estão no pack `multi-step-operations.md` da skill `software-architecture`.

Modelo de terceiro não entra no domínio: o adapter traduz o contrato externo para tipos do módulo (camada anticorrupção). Trocar de fornecedor muda o adapter, não o agregado.

## Sinais de acoplamento (para revisão)

- Query com JOIN entre tabelas de módulos diferentes fora de uma porta de leitura declarada.
- Use case de um módulo injetando repositório de outro.
- Mudança num módulo quebrando teste de outro.
- Enum/status de um módulo sendo interpretado (`if`) em outro.
