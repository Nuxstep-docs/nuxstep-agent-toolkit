# Acesso por plano: catálogo, marcação de rotas e matriz

Liga três coisas que costumam viver separadas e divergir: o que o plano **vende** (catálogo), o que o servidor **libera** (rotas) e o que a equipe **acredita** que está liberado (a matriz). Conceitos em [plans-and-limits.md](plans-and-limits.md); trial, expiração e versões em [plan-strategy.md](plan-strategy.md).

## 1. Duas relações, dois donos

| Relação | Onde mora | Quem muda | Por quê |
|---|---|---|---|
| **Versão do plano × funcionalidade** | Dado, no catálogo | Negócio, publicando versão nova | Preço e pacote mudam sem deploy |
| **Funcionalidade × rota** | Código, na declaração da rota | Desenvolvedor, no PR | Rota nasce e morre com o deploy |

A relação rota × plano não é gravada em lugar nenhum: é **derivada** das duas (§6). Guardar caminho de rota em tabela do banco parece flexível e é armadilha — a tabela envelhece a cada deploy, e uma edição de dado passa a abrir acesso sem revisão de código.

**Funcionalidade é o que o cliente compra, não a rota.** Uma chave (`reports.export`) cobre todas as rotas daquela capacidade; uma chave por rota recria a lista de rotas dentro do catálogo. Formato `área.capacidade`, estável: nunca renomeada nem reutilizada.

## 2. Catálogo

```sql
create table feature (
  key         text primary key,                 -- 'reports.export', 'projects', 'emails_month'
  kind        text not null check (kind in ('boolean', 'limit', 'quota')),
  unit        text,                             -- 'count', 'gb'; nulo para boolean
  description text not null,
  retired_at  timestamptz
);

create table plan (
  id   uuid primary key,
  key  text not null unique,                    -- 'free', 'pro': identidade estável
  name text not null
);

create table plan_version (
  id                uuid primary key,
  plan_id           uuid not null references plan (id),
  version           integer not null,
  status            text not null check (status in ('draft', 'published', 'retired')),
  price_cents       integer not null check (price_cents >= 0),
  currency          char(3) not null,
  billing_interval  text not null check (billing_interval in ('none', 'month', 'year')),
  provider_price_id text,
  private_tenant_id uuid references tenant (id),  -- plano sob medida; nulo = público
  available_from    timestamptz,
  available_until   timestamptz,
  published_at      timestamptz,
  unique (plan_id, version)
);

create table plan_version_feature (
  plan_version_id uuid not null references plan_version (id),
  feature_key     text not null references feature (key),
  limit_value     integer check (limit_value >= 0),  -- só para limit e quota
  unlimited       boolean not null default false,
  primary key (plan_version_id, feature_key)
);

create table tenant_entitlement_adjustment (
  id          uuid primary key,
  tenant_id   uuid not null references tenant (id),
  feature_key text not null references feature (key),
  limit_value integer check (limit_value >= 0),
  unlimited   boolean not null default false,
  reason      text not null,
  valid_from  timestamptz not null,
  valid_until timestamptz not null,
  created_by  uuid not null,
  check (valid_from < valid_until)
);
```

- **Linha ausente em `plan_version_feature` = o plano não inclui.** Não há coluna "desligado": o que não está escrito não está liberado (nega por padrão).
- **Versão publicada é imutável**: o papel da aplicação não tem `update` nem `delete` nas linhas de versão `published`; publicar e aposentar são transições do agregado. No modo estrito, um gatilho no banco recusa a alteração.
- **A assinatura guarda `plan_version_id`**, mais período, fim do teste e mudança agendada ([plan-strategy.md](plan-strategy.md), §5).
- **Complemento vendido à parte (add-on)** é outro item de catálogo, com as próprias linhas de funcionalidade, somado à assinatura.
- No porte pequeno, as mesmas quatro primeiras tabelas são um arquivo tipado no código — mesma forma, mesma porta.

## 3. Direitos efetivos: um lugar só

```
direitos do tenant = versão do plano da assinatura
                   + complementos ativos
                   + ajustes do tenant com vigência agora
```

- **Resolvido por uma porta** (`Entitlements.of(tenantId, now)`), usada pelo guard, pelos use cases, pela interface e pelos jobs. Segunda implementação da conta é divergência garantida.
- **Conflito entre fontes: vale o mais generoso.** Restringir um tenant por abuso não é ajuste de direito — é estado do tenant ([tenant-lifecycle.md](tenant-lifecycle.md)).
- **Cache curto por tenant**, invalidado quando a assinatura ou um ajuste muda. **Contagem de uso nunca vem de cache** para decidir limite.
- **A interface recebe os direitos efetivos por uma rota** (`GET /entitlements`) para esconder, desabilitar ou oferecer upgrade — reflete, não decide.
- **Serviço de direitos do provedor de cobrança** pode ser o adaptador atrás da porta: guarde cópia local atualizada por webhook e conciliação, e confira na documentação quando uma mudança de pacote alcança assinaturas já existentes.

## 4. Marcação das rotas

Toda rota declara, ao lado do acesso ([authorization.md](authorization.md)), três coisas sobre plano:

| Campo | Valores | Responde |
|---|---|---|
| `effect` | `read` · `write` · `account` | Funciona com a conta em qual nível? (escada de [plan-strategy.md](plan-strategy.md), §4) |
| `feature` | chave `boolean` do catálogo, ou `core` | Qual plano inclui? `core` = todo plano, dito de propósito |
| `meters` | chaves `limit` ou `quota` (opcional) | Que quantidade esta rota consome? |

```ts
type RouteAccess = {
  auth: 'public' | 'authenticated' | 'signature' | { permission: PermissionKey };
  effect: 'read' | 'write' | 'account';
  feature: BooleanFeatureKey | 'core';
  meters?: MeteredFeatureKey[];
};

route('GET /projects', { auth: { permission: 'project.read' }, effect: 'read', feature: 'core' }, listProjects);
route('POST /projects', { auth: { permission: 'project.create' }, effect: 'write', feature: 'core', meters: ['projects'] }, createProject);
route('POST /reports/:id/export', { auth: { permission: 'report.export' }, effect: 'read', feature: 'reports.export', meters: ['exports_month'] }, exportReport);
route('POST /billing/checkout', { auth: { permission: 'billing.manage' }, effect: 'account', feature: 'core' }, startCheckout);
```

A forma muda com o framework (decorator, metadado, opção de rota — skill do framework); os campos não.

- **Sem declaração, a rota é recusada** — o mesmo guard global do nega por padrão. Esquecer `feature` não vira "todo plano": `core` precisa ser escrito.
- **`effect` é explícito**, não deduzido do verbo HTTP: há `POST` que só consulta e `GET` que dispara trabalho.
- **`account` é lista fechada**: pagamento, faturas, exportação dos dados, cancelamento, membros e a própria sessão — o que precisa funcionar com a conta bloqueada. Repetida no teste, como as rotas públicas.
- **`meters` documenta e alimenta a matriz; quem conta é o use case**, na mesma transação da gravação ([plans-and-limits.md](plans-and-limits.md), regra 3). Guard não confere limite: entre o guard e a gravação outro pedido passa.
- **Fora de rota vale a mesma pergunta**: job, consumidor de fila e comando chamam `Entitlements` e o nível de acesso antes de agir em nome do tenant.

## 5. Ordem da decisão

| # | Pergunta | Quem responde | Recusa |
|---|---|---|---|
| 1 | Está autenticado? | Guard | 401 |
| 2 | É membro deste tenant? | Guard | 404 |
| 3 | O nível de acesso da conta permite este `effect`? | Guard, pelo domínio da assinatura | 403 `SUBSCRIPTION_READ_ONLY` · `SUBSCRIPTION_LOCKED` |
| 4 | O plano inclui a `feature`? | Guard, por `Entitlements` | 403 `PLAN_FEATURE_UNAVAILABLE` |
| 5 | O papel permite a ação? | Política de permissões | 403 `FORBIDDEN` |
| 6 | Há saldo no limite ou na cota? A regra do recurso permite? | Use case e domínio | 403 `PLAN_LIMIT_REACHED` · 429 `QUOTA_EXCEEDED` · código do domínio |

| Nível da conta | `read` | `write` | `account` |
|---|---|---|---|
| `full`, `grace` | Sim | Sim | Sim |
| `read_only` | Sim | Não | Sim |
| `locked` | Não | Não | Sim |
| `closing` | Não | Não | Não |

A recusa por plano traz o necessário para a interface oferecer o caminho: a chave da funcionalidade ou do limite, o valor atual e o limite — nunca o nome de um plano escrito no código.

## 6. A matriz

Gerada, nunca escrita à mão: um script lê as declarações das rotas e o catálogo e grava o arquivo no repositório; o CI falha se o arquivo commitado difere do gerado. Mudança de acesso por plano passa a aparecer no diff do PR.

```markdown
### Matriz de acesso por plano (gerada — não edite)

#### Funcionalidade × plano (versões à venda)
| Funcionalidade | Tipo | free@1 | pro@2 | business@1 |
|---|---|---|---|---|
| core | — | sim | sim | sim |
| reports.export | boolean | — | sim | sim |
| sso | boolean | — | — | sim |
| projects | limit | 3 | 50 | ilimitado |
| exports_month | quota | — | 100 | 1.000 |

#### Rota × funcionalidade
| Rota | Acesso | Efeito | Funcionalidade | Consome |
|---|---|---|---|---|
| GET /projects | project.read | read | core | — |
| POST /projects | project.create | write | core | projects |
| POST /reports/:id/export | report.export | read | reports.export | exports_month |
| POST /billing/checkout | billing.manage | account | core | — |

#### Funcionalidades sem rota
<lista; deve estar vazia ou justificada (uso só em job ou na interface)>
```

## 7. Testes

- **Inventário** (estende o de [authorization.md](authorization.md)): toda rota declara efeito e funcionalidade; toda chave declarada existe no catálogo, ativa e do tipo certo; as rotas de conta são exatamente a lista esperada; a matriz commitada é a gerada.
- **Comportamento, por funcionalidade**: os dois sentidos com dois tenants — plano sem a funcionalidade recusa com `PLAN_FEATURE_UNAVAILABLE` **sem gravar**; plano com ela aceita.
- **Nível da conta**: em `read_only`, escrita recusada com `SUBSCRIPTION_READ_ONLY` sem gravar; leitura e pagamento respondem.
- **Ajuste por tenant**: dentro da vigência libera; um instante depois do fim, não libera mais.
- **Complemento**: somado ao plano libera a funcionalidade; removido, volta a recusar.
- **Versões**: dois tenants no mesmo plano, em versões diferentes, recebem direitos diferentes.
- **Job**: em nome de tenant sem a funcionalidade ou em `read_only`, não executa e registra o motivo.

Código completo dos dois primeiros grupos em [plan-access-tests.md](plan-access-tests.md) — abra ao escrever os testes.

## 8. Dose

| Porte | Mínimo |
|---|---|
| Pequeno | Sem plano pago: nada deste pack. Com plano pago: catálogo em arquivo tipado, rotas declaram `effect` e `feature`, guard único, teste de comportamento nas funcionalidades pagas |
| Médio | Catálogo no banco com versões; inventário e matriz gerada no CI; rota de direitos para a interface; ajustes por tenant |
| Escala | + complementos, versão privada, gatilho de imutabilidade, teste de comportamento gerado da matriz para toda rota |

## 9. Revisão (achados graves)

- Rota sem `effect` ou `feature`; `core` assumido por omissão.
- Relação rota × plano gravada em tabela, ou caminho de rota guardado no banco.
- Chave de funcionalidade por rota, renomeada ou reutilizada.
- Direito efetivo calculado em mais de um lugar, ou nome de plano comparado no código.
- Limite conferido no guard, fora da transação da gravação.
- Bloqueio por plano ou por nível de conta só na interface; job que não consulta os direitos.
- Rota de pagamento ou de exportação fora da lista `account`.
- Matriz editada à mão, ou CI sem a conferência da matriz.
- Linha de versão publicada alterada no lugar.
