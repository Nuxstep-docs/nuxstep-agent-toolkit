# Pagamento assíncrono: o id da operação de ponta a ponta

Em pagamento, todo trecho repete: o usuário clica duas vezes, o navegador reenvia depois de um tempo esgotado, o worker tenta de novo, o gateway reentrega o webhook. A defesa é uma só — **cada intenção de pagamento tem um id, criado uma vez, que atravessa todos os trechos**, e cada trecho descarta o repetido.

Vale para cobrar, assinar, trocar de plano, mudar quantidade de assentos, reembolsar e cancelar. Regras gerais de operação em etapas: skill `software-architecture`, pack `multi-step-operations.md`; estados da assinatura e webhooks: [billing.md](billing.md).

## 1. A cadeia

| Trecho | Id que viaja | Quem cria | Como o repetido é descartado |
|---|---|---|---|
| Interface → backend | `operationId` (UUID), no cabeçalho `Idempotency-Key` | A interface, **quando a intenção nasce** | Unicidade `(tenant_id, operation_id)`; devolve a operação já existente |
| Backend → worker ou fila | O mesmo `operationId` na mensagem | — | O worker lê o estado da operação antes de agir |
| Backend → gateway | Chave de idempotência derivada: `tenantId:operationId:etapa`; e o `operationId` como **referência externa** do objeto no gateway | O backend, de forma determinística | O gateway devolve o resultado da primeira chamada |
| Gateway → backend (webhook) | Id do evento do gateway + a referência externa | O gateway | Unicidade do id do evento, na transação do efeito |
| Conciliação | A referência externa | — | Consulta o gateway pela referência e aplica o estado pela mesma lógica do webhook |

O `operationId` aparece nos cinco trechos: é o que permite seguir um pagamento do clique ao extrato, no log e no suporte.

## 2. Interface → backend

1. **O id nasce com a intenção, não com o envio.** A interface gera o UUID quando o usuário abre a tela de confirmação (ou no primeiro clique) e o guarda; toda nova tentativa de envio reusa o mesmo id. Id gerado dentro da função de envio muda a cada tentativa e não protege nada.
2. **Nova intenção, novo id.** Trocar o valor, o plano ou o meio de pagamento, ou tentar de novo depois de uma falha definitiva, é outra operação.
3. **A resposta é assíncrona**: `202` com a operação e o endereço para acompanhar (`GET /payments/operations/:id`). A interface acompanha o estado; página de retorno do gateway não prova pagamento.
4. **Repetido não é erro.** Mesmo id, mesmo corpo → a mesma operação, no estado em que estiver (`202` em andamento, ou o resultado final). Nunca uma segunda execução em paralelo.
5. **Mesmo id com corpo diferente é recusado**: `422 IDEMPOTENCY_KEY_REUSED`. O backend guarda uma impressão digital do pedido (hash do corpo canônico) para comparar.
6. **O id do cliente é entrada não confiável**: formato conferido, sempre combinado com o tenant da identidade verificada — o mesmo valor em outro tenant é outra operação, e nunca dá acesso à do vizinho (404).
7. **Valor não vem do corpo.** A interface manda o que quer comprar (versão do plano, quantidade); o preço sai do catálogo no servidor.

## 3. Backend: registrar antes de agir

```sql
create table payment_operation (
  tenant_id       uuid not null references tenant (id),
  operation_id    uuid not null,                 -- veio da interface
  kind            text not null,                 -- 'subscribe', 'change_plan', 'refund'
  fingerprint     text not null,                 -- hash do pedido
  status          text not null check (status in ('received', 'processing', 'succeeded', 'failed')),
  amount_cents    integer not null,
  currency        char(3) not null,
  provider_ref    text,                          -- id do objeto no gateway
  failure_code    text,
  created_at      timestamptz not null,
  updated_at      timestamptz not null,
  primary key (tenant_id, operation_id)
);
```

```ts
async start(cmd: StartPayment): Promise<PaymentOperation> {
  const price = await this.catalog.priceOf(cmd.planVersionId, cmd.quantity);
  const fingerprint = fingerprintOf({ kind: cmd.kind, planVersionId: cmd.planVersionId, quantity: cmd.quantity });

  const { operation, created } = await this.tx.run(async (tx) => {
    const result = await this.operations.insertIfAbsent(tx, {
      tenantId: cmd.tenantId, operationId: cmd.operationId, kind: cmd.kind,
      fingerprint, status: 'received', amount: price, now: this.clock.now(),
    });
    if (result.created) await this.outbox.add(tx, { type: 'payment.requested', tenantId: cmd.tenantId, operationId: cmd.operationId });
    return result;
  });

  if (!created && operation.fingerprint !== fingerprint) throw new DomainError('IDEMPOTENCY_KEY_REUSED');
  return operation;
}
```

- **A restrição de unicidade decide a corrida**: dois pedidos simultâneos com o mesmo id tentam inserir; um insere, o outro lê o registro do primeiro. Conferir com `select` antes de inserir deixa os dois passarem.
- **Operação e mensagem na mesma transação** (outbox): não existe operação registrada sem trabalho agendado, nem o contrário.
- **Nenhuma chamada ao gateway dentro da transação.**
- **O registro é guardado por mais tempo do que qualquer repetição pode levar** — o prazo é parâmetro, nunca menor que a janela de reentrega do gateway.

## 4. Backend → gateway

```ts
async process(op: PaymentOperation): Promise<void> {
  if (op.status === 'succeeded' || op.status === 'failed') return;
  await this.operations.markProcessing(op);

  const outcome = await this.gateway.charge({
    idempotencyKey: `${op.tenantId}:${op.operationId}:charge`,
    reference: op.operationId,
    amount: op.amount,
    customerRef: await this.customers.providerRefOf(op.tenantId),
  });

  if (outcome.kind === 'unknown') return; // tempo esgotado: fica em 'processing'; a retomada tenta com a MESMA chave
  await this.operations.settle(op, outcome);
}
```

1. **A chave é derivada, nunca sorteada**: tenant + operação + etapa. Nova tentativa do worker manda a mesma chave; etapas diferentes da mesma operação (cobrar, depois emitir nota) têm chaves diferentes. O tenant entra porque a chave no gateway é global da conta do SaaS.
2. **A referência externa leva o `operationId`** para dentro do gateway: é o que liga o webhook e a conciliação à operação local, mesmo quando o processo caiu antes de gravar o id do gateway.
3. **Tempo esgotado é "resultado desconhecido"**, não falha: a operação fica em `processing`. Repetir com a mesma chave ou consultar pela referência; chave nova aqui é cobrança em dobro.
4. **A chave de idempotência do gateway tem validade** definida pelo provedor — confira na documentação. Passada a janela, a retomada **consulta pela referência antes** de qualquer nova chamada.
5. **Falha definitiva encerra a operação.** Repetir o mesmo `operationId` devolve a mesma falha; tentar de novo é intenção nova, com id novo.
6. **Todo o SDK e os nomes do provedor ficam no adaptador**; a porta fala `charge`, `refund`, `outcome`.

## 5. Gateway → backend e conciliação

- **Webhook**: assinatura conferida, id do evento único na transação do efeito, evento fora de ordem não regride o estado ([billing.md](billing.md), §3). A operação é localizada pela referência externa ou pelo `provider_ref` gravado — o tenant sai desse registro local.
- **Webhook e worker podem concluir a mesma operação**: a transição `processing → succeeded` é condicional ao estado atual (`update ... where status = 'processing'`); quem chega depois não faz nada.
- **Conciliação**: rotina agendada pega operações em `received` ou `processing` além do prazo esperado, consulta o gateway pela referência e conclui. Operação presa é métrica e alerta.
- **Efeitos seguintes** (ativar acesso, e-mail, nota fiscal) saem por outbox, cada um com a própria chave derivada do `operationId`.

## 6. Dose

| Porte | Mínimo |
|---|---|
| Pequeno (cobrança manual) | A ação "marcar como pago" leva `operationId` e é única por tenant; repetir não registra dois pagamentos |
| Pequeno (link ou checkout do provedor) | Sessão de checkout criada com chave derivada e referência externa; webhook deduplicado |
| Médio | A cadeia inteira: operação registrada, outbox, worker, chave derivada, webhook, conciliação |
| Escala | + alerta de operação presa, prazo de guarda por contrato, ensaio de queda em cada trecho |

## 7. Testes

O dublê do gateway é **fiel**: guarda as chamadas por chave de idempotência e devolve o primeiro resultado para chave repetida (skill `tdd`).

- **Mesmo id duas vezes**: uma operação, uma cobrança, mesma resposta; a chave enviada ao gateway é a derivada.
- **Mesmo id com corpo diferente**: `422 IDEMPOTENCY_KEY_REUSED`, operação idêntica à de antes.
- **Mesmo id em outro tenant**: operação independente; cada tenant só vê a sua.
- **Tempo esgotado no gateway**: fica em `processing`; a retomada usa a mesma chave e cobra uma vez.
- **Simultâneo**: dois envios paralelos com o mesmo id resultam em uma operação e uma cobrança.
- **Sem cabeçalho**: `400` com código próprio, nada gravado.
- **Webhook e worker concluindo juntos**: uma transição, um registro de auditoria, um acesso ativado.
- **Queda depois do gateway e antes de gravar**: a conciliação encontra pela referência e conclui sem nova cobrança.
- **Falha definitiva repetida**: o mesmo id devolve a mesma falha, sem nova chamada ao gateway.
- **Valor no corpo é ignorado**: pedido com preço adulterado cobra o preço do catálogo.

Código completo dos quatro primeiros em [payment-idempotency-tests.md](payment-idempotency-tests.md) — abra ao escrever os testes.

## 8. Revisão (achados graves)

- Rota de pagamento que aceita pedido sem id de operação, ou interface que gera o id a cada envio.
- Duplicidade conferida com `select` antes do `insert`, sem restrição de unicidade.
- Chave de idempotência do gateway aleatória, ou igual para etapas diferentes, ou sem o tenant.
- Chamada ao gateway sem referência externa, ou dentro de transação aberta.
- Tempo esgotado tratado como falha, ou seguido de chamada com chave nova.
- Repetição respondida com erro, ou executada de novo em paralelo.
- Valor cobrado lido do corpo do pedido.
- Operação parada em `processing` sem rotina que a conclua.
