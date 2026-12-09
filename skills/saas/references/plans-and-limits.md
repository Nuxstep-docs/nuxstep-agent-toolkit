# Planos, limites e parâmetros

Tudo o que o negócio vai querer mudar sem deploy — o que cada plano inclui, quantos itens cabem, quantos dias dura o teste — é **dado lido por porta**, não constante espalhada.

## 1. Quatro coisas diferentes

| Conceito | Exemplo | Pergunta no código |
|---|---|---|
| **Direito** (liga/desliga) | Exportação, SSO, relatórios | `entitlements.allows('export')` |
| **Limite** (quantidade total) | 5 usuários, 10 projetos | `entitlements.limit('projects')` |
| **Cota** (uso por período) | 1.000 envios por mês | `usage.consume('emails', 1)` |
| **Parâmetro do sistema** | Dias de teste, carência, validade de convite | `parameters.get('trial_days')` |

Nenhum deles é permissão: permissão é do usuário, direito é do tenant ([authorization.md](authorization.md)). O catálogo que guarda os três primeiros, a marcação de cada rota e a matriz rota × plano estão em [plan-access.md](plan-access.md); teste gratuito, conta expirada, vigência e versões, em [plan-strategy.md](plan-strategy.md). Erros distintos, com código próprio: `PLAN_FEATURE_UNAVAILABLE`, `PLAN_LIMIT_REACHED`, `QUOTA_EXCEEDED`.

## 2. Regras

1. **Pergunte pela capacidade, não pelo plano.** `if (plan === 'pro')` obriga a caçar todos os `if` quando nasce o plano "business". O nome do plano só aparece no catálogo e na cobrança.
2. **A regra é aplicada no servidor**, no use case ou no domínio. A interface lê os mesmos direitos para esconder ou explicar — não para decidir.
3. **Limite conferido junto com a gravação.** Contar e depois inserir, em passos separados, deixa dois pedidos simultâneos passarem do limite: use transação com trava no agregado do tenant ou contador atômico.
4. **Plano vendido não muda.** Alterar preço ou limite cria nova versão do plano; quem assinou a anterior continua nela até migrar. Editar o plano no lugar muda o contrato de quem já paga — estados da versão e políticas de migração em [plan-strategy.md](plan-strategy.md), §6.
5. **Exceção por cliente é dado**, não `if (tenantId === ...)`: uma tabela de ajustes por tenant, com motivo e validade, consultada pela mesma porta ([plan-access.md](plan-access.md), §2 e §3).
6. **Rebaixar não apaga.** Tenant acima do limite depois de trocar de plano fica impedido de **criar**; o que existe continua legível. O que acontece com o excedente é decisão de produto — pergunte antes de implementar.
7. **Mudança de plano, de ajuste e de parâmetro vai para a auditoria** ([audit-and-privacy.md](audit-and-privacy.md)).

## 3. Onde guardar (dose)

| Porte | Forma |
|---|---|
| Pequeno | Um arquivo no código com o mapa plano → direitos e limites, lido por porta. Mudar exige deploy, e tudo bem |
| Médio | Catálogo no banco: planos versionados, direitos, limites ([plan-access.md](plan-access.md)) e parâmetros com faixa (§4) |
| Escala | + ajustes por tenant, medição de uso e, se fizer sentido, serviço de direitos (categoria) atrás da mesma porta |

A porta é a mesma nos três: subir de degrau troca o adaptador, não os use cases.

## 4. Catálogo de parâmetros com faixa

Parâmetro editável sem limite é um incidente esperando: alguém põe a carência em 0 ou a sessão em 10 anos. Cada parâmetro tem uma **faixa** que só uma migration altera; nenhuma rota, nem a de administração, sai dela.

```sql
create table system_parameter (
  key         text primary key,
  value       integer not null,
  min_value   integer not null,
  max_value   integer not null,
  unit        text not null,          -- 'days', 'minutes', 'count'
  description text not null,
  updated_at  timestamptz not null,
  updated_by  uuid,
  check (min_value <= max_value),
  check (value between min_value and max_value)
);
```

- **A faixa nasce na migration** que cria o parâmetro, revisada como código. A rota de administração altera só `value`; o domínio recusa fora da faixa (`PARAMETER_OUT_OF_RANGE`) e o `check` do banco é a rede de segurança.
- **Leitura por porta**, com cache curto. O use case lê o parâmetro **uma vez** por operação e passa o valor ao domínio (skill `domain-driven-design`, regra "prazo e limite são dado").
- **Chave inexistente é erro de programação**: falha no início da aplicação, não no meio de um pedido.
- **Toda alteração registra valor anterior, novo valor e autor** na trilha de auditoria, na mesma transação.
- **Valor de prazo não é retroativo sem decisão**: o que já foi calculado e gravado (data de fim do teste) continua valendo; registre na spec se uma mudança deve recalcular.

Segredo e configuração de infraestrutura (URL, chave de API) **não** entram aqui: ficam em variável de ambiente ou cofre. O catálogo guarda regra de negócio ajustável.

### Template (seção do plano ou do modelo de domínio)

```markdown
### Parâmetros do sistema
| Chave | Padrão | Faixa | Unidade | Quem altera | Efeito de alterar |
|---|---|---|---|---|---|
| trial_days | 14 | 7–30 | dias | Administração interna | Vale para novos testes; os em curso mantêm a data gravada |
| grace_days | 7 | 3–15 | dias | Administração interna | <...> |

### Direitos e limites por plano
| Chave | Tipo | Free | Pro | Observação |
|---|---|---|---|---|
| export | direito | não | sim | |
| projects | limite | 3 | 50 | Ao rebaixar: bloqueia criar, mantém leitura |
| emails_month | cota | 100 | 5.000 | Zera no início do ciclo de cobrança |
```

## 5. Limite de taxa e vizinho barulhento

Um tenant não pode degradar o serviço dos outros.

- **Limite de taxa por tenant** nas rotas de API (além do limite por IP ou conta nas rotas de login). Recusa com 429, código próprio e `Retry-After`.
- **Trabalho pesado vai para job com teto por tenant**: importação, exportação e relatório não ocupam todos os workers; a fila atende os tenants em rodízio.
- **Listagem sempre paginada com teto** ([api-contract.md](api-contract.md)).
- Os tetos são limites de plano ou parâmetros — mesma porta, mesmo catálogo.

## 6. Medição de uso

Cota e cobrança por uso dependem de contar certo — inclusive quando o evento chega duas vezes, atrasado ou depois da suspensão.

- **Evento de uso tem forma fixa**: tenant, medidor, quantidade, momento em que **ocorreu** e id de deduplicação. O id nasce da operação medida, não é sorteado no envio.
- **Gravado na mesma transação do que foi consumido** (ou por outbox): uso sem registro é receita perdida; registro sem uso é cobrança indevida.
- **Repetido não conta duas vezes**: unicidade pelo id de deduplicação.
- **Atrasado entra no período em que ocorreu**, até o fechamento do ciclo; depois disso, a regra (cobrar no próximo ou absorver) é decisão de produto registrada.
- **Uma fonte decide o limite**: o contador local barra o uso na hora; o provedor de cobrança recebe os totais para faturar. Quando divergem, o registro local de eventos é a verdade, e a conciliação corrige o provedor ([billing.md](billing.md)).
- **O uso é contado em qualquer plano, inclusive no ilimitado e no teste.** Pular a contagem quando não há limite deixa o contador em zero no dia em que a conta cai para um plano com cota — e a regra de rebaixamento passa a decidir sobre um número falso.
- **Uso de IA é cota como outra qualquer**: orçamento de tokens ou de custo por tenant e por período, conferido antes da chamada — um cliente não consome o orçamento de todos.

## 7. Configuração por tenant e sinalizadores

Três coisas se parecem e têm donos diferentes:

| Conceito | Quem decide | Exemplo |
|---|---|---|
| **Direito de plano** | O que o cliente paga | Exportação disponível |
| **Configuração do tenant** | O administrador do cliente | Fuso, idioma, marca, campos personalizados |
| **Sinalizador de liberação** | A equipe do SaaS | Funcionalidade nova ligada para 5% dos tenants |

- **Pedido de um cliente vira configuração para todos, nunca ramificação**: `if (tenantId === ...)` e deploy exclusivo criam um segundo produto para manter.
- **Configuração tem esquema**: chaves conhecidas, tipadas e com faixa, como os parâmetros do §4 — não um JSON livre.
- **Sinalizador não libera o que o plano não inclui**: as duas perguntas são feitas, nessa ordem — plano, depois sinalizador.
- **Sinalizador de liberação tem data de remoção**; sinalizador eterno é configuração disfarçada.
- **Marca e campo personalizado são dado do tenant**: entram no filtro, na exportação e na exclusão.

## 8. Testes

- **Limite em N−1, N e N+1** (skill `tdd`, pack `case-design.md`): em N−1 cria; em N cria ou recusa conforme a regra (`<` ou `<=` é onde o erro mora); em N+1 recusa com `PLAN_LIMIT_REACHED` **e a contagem não muda**.
- **Vizinho**: o uso de outro tenant não entra na conta deste.
- **Simultâneo**: dois pedidos no último espaço; um passa, o outro é recusado.
- **Direito**: os dois sentidos (plano com e plano sem).
- **Parâmetro**: valor no mínimo, no máximo e fora da faixa (recusado, valor anterior preservado, nada na auditoria).
- **Rebaixamento**: acima do limite não cria; o existente continua legível.
- **Uso**: evento repetido conta uma vez; evento atrasado cai no período em que ocorreu; o uso de um tenant não entra na cota do vizinho.
- **Sinalizador**: ligado para um tenant sem o direito de plano, a funcionalidade continua recusada.

## 9. Revisão (achados graves)

- Nome de plano comparado fora do catálogo e da cobrança.
- Prazo ou limite como literal em use case, domínio ou componente de interface.
- Limite conferido só na interface, ou contado fora da transação da gravação.
- Rota que altera faixa de parâmetro, ou parâmetro sem faixa.
- Exceção de cliente escrita como condição no código.
- Plano vendido editado no lugar.
- Evento de uso sem id de deduplicação, ou gravado fora da transação do consumo.
- Configuração de tenant em JSON livre, sem esquema; sinalizador de liberação sem data de remoção.
