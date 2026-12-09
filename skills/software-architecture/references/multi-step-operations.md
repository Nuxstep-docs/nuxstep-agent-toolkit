# Operações em etapas (falha parcial)

Uma operação que produz **dois ou mais efeitos que não cabem na mesma transação de banco** pode parar no meio: o processo cai, o container é reciclado, a rede some. O caso clássico: cobrou o cliente e morreu antes de ativar o acesso. Nenhum `try/catch` resolve, porque não sobra processo para executar o `catch`.

A pergunta que governa o desenho, feita **linha a linha**:

> Se o processo morrer logo depois desta linha, o que fica inconsistente, quem percebe e quem termina?

## 1. Quando se aplica

- Chamada a sistema externo (cobrança, e-mail/notificação, envio de arquivo, outro serviço) **mais** gravação de estado.
- Duas chamadas externas em sequência.
- Efeito em outro módulo que não participa da mesma transação.

Não se aplica quando todos os efeitos são do mesmo banco: aí a resposta é **uma transação** e nada mais.

## 2. Regras (código síncrono, sem fila)

1. **O que é do mesmo banco vai numa transação; chamada externa nunca fica dentro dela.** Rollback não desfaz cobrança, e transação aberta esperando rede segura lock.
2. **Registre a intenção antes do efeito externo.** Grave o processo com estado `pendente` e faça commit **antes** de chamar fora. Se cair depois, existe um rastro dizendo o que estava sendo feito.
3. **Todo efeito externo leva chave de idempotência.** A chave nasce do registro do processo (não é sorteada a cada tentativa), então repetir a etapa não cobra nem envia duas vezes. Fornecedor sem suporte a chave: consulte antes de repetir ("já existe cobrança com esta referência?").
4. **Cada etapa concluída é gravada.** O estado do processo (`cobrança_pendente → cobrado → acesso_ativado → notificado`) vive no banco, não em variável. As transições são do agregado (skill `domain-driven-design`).
5. **Alguém retoma.** Uma rotina de retomada (job agendado) busca processos parados em estado intermediário há mais que o tempo normal, pergunta ao sistema externo o que de fato aconteceu e **termina** — avançando ou compensando. Sem ela, as regras 2–4 só produzem um bom registro do problema. Onde o fornecedor avisa por webhook, o webhook é a segunda via da mesma retomada.
6. **Tempo esgotado é resultado desconhecido, não falha.** Timeout na cobrança não significa "não cobrou". O processo fica pendente e a retomada confere; nunca responda erro ao usuário e deixe-o tentar de novo sem a mesma chave.
7. **Decida por etapa: tentar de novo ou compensar.** Efeito principal pareado (cobrou → ativar) avança até concluir. Compensação (estorno) só quando avançar é impossível, e também é uma etapa com chave e registro.
8. **Efeito secundário não derruba o principal.** Falha ao notificar não desfaz a cobrança nem o acesso: fica registrada e é repetida.
9. **A resposta reflete o estado real.** "Pagamento em processamento" é resposta válida; sucesso antes de concluir ou erro depois de cobrar, não.
10. **Processo parado aparece.** Métrica/alerta de processos em estado intermediário além do tempo normal (skill de observabilidade da stack).

## 3. Antes e depois

```ts
// ❌ Cai entre as linhas e o cliente pagou sem receber
async execute(cmd: Subscribe) {
  const charge = await this.payments.charge(cmd.customerId, cmd.amount);
  await this.subscriptions.activate(cmd.customerId, charge.id);
  await this.notifier.sendWelcome(cmd.customerId);
}
```

```ts
// ✅ Intenção gravada, etapas idempotentes, estado persistido a cada passo
async execute(cmd: Subscribe) {
  const order = SubscriptionOrder.start({ id: this.ids.next(), ...cmd, now: this.clock.now() });
  await this.orders.save(order); // commit: estado "charge_pending"
  await this.advance(order);
  return order.status; // pode ser "processing"
}

// Usado pelo use case E pela rotina de retomada: mesma lógica, mesmo resultado
async advance(order: SubscriptionOrder) {
  if (order.is('charge_pending')) {
    const charge = await this.payments.charge({ idempotencyKey: order.id, ...order.chargeData() });
    order.markCharged(charge.id, this.clock.now());
    await this.orders.save(order);
  }
  if (order.is('charged')) {
    await this.access.grant(order.customerId, { idempotencyKey: order.id });
    order.markActive(this.clock.now());
    await this.orders.save(order);
  }
  if (order.is('active') && !order.welcomeSent) {
    await this.notifier.sendWelcome(order.customerId, { idempotencyKey: order.id });
    order.markWelcomeSent();
    await this.orders.save(order);
  }
}
```

A rotina de retomada é pequena porque reutiliza `advance`:

```ts
// Agendada (ex.: a cada minuto). Lote limitado e trava por registro para duas instâncias não pegarem o mesmo.
const stuck = await this.orders.findStuck({ olderThan: minutes(5), limit: 50 });
for (const order of stuck) await this.advance(order);
```

## 4. Quando trocar por fila ou eventos (decisão de arquitetura)

A escolha é do desenho do projeto, registrada no plano (e em ADR quando introduz infraestrutura nova). O arquiteto decide pelo porte e pelo fluxo; desenvolvedor e revisor aplicam o que foi decidido.

| Situação | Desenho |
|---|---|
| Poucas operações em etapas, 2–3 etapas, volume baixo, sem mensageria no projeto | **Síncrono com controle** — tabela do processo + rotina de retomada (seção 2) |
| Efeitos secundários numerosos (notificar, projetar, integrar) ou lentos demais para a requisição | **Outbox + worker** — o efeito é gravado na mesma transação do estado e executado depois, com repetição |
| Vários consumidores do mesmo fato, picos de volume, etapas longas ou em outros serviços | **Fila ou eventos** — skill de mensageria da stack (`rabbitmq`, `kafka`) |

Fila não elimina o problema, só o muda de lugar: a entrega é "pelo menos uma vez", então o consumidor continua precisando de **idempotência**, e a publicação continua precisando de **outbox** para não se perder entre o commit e o envio. Os conceitos desta página valem nos três desenhos.

## 5. Dose

| Efeito envolvido | Mínimo |
|---|---|
| Dinheiro, acesso, obrigação legal, dado que não se recria | Regras 1–10 completas |
| Envio de arquivo ou integração que alguém cobra depois | Regras 1–6 e 10 |
| Só notificação de cortesia | Registrar a falha e repetir (regra 8); retomada pode ser a mesma do projeto |

## 6. Testes

- **Queda entre etapas:** dublê do port que lança erro depois da etapa N; chame a retomada e verifique que o processo termina.
- **Repetição não duplica:** execute a mesma etapa duas vezes com a mesma chave; o efeito acontece uma vez.
- **Tempo esgotado:** o port externo estoura o tempo; o processo fica pendente (não falho) e a retomada resolve.
- **Secundário falhando:** a notificação falha; cobrança e acesso permanecem.

## 7. Seção do plano (template)

```markdown
### Processos em etapas
| Etapa | Efeito | Onde acontece | Idempotência | Se o processo morrer depois dela | Quem retoma |
|---|---|---|---|---|---|
| 1 | Registrar pedido (pendente) | Banco | id do pedido | Nada foi cobrado; pedido pendente | Retomada cobra |
| 2 | Cobrar | Gateway | chave = id do pedido | Cobrado sem acesso | Retomada consulta o gateway e ativa |
| 3 | Ativar acesso | Banco | estado do pedido | Ativo sem aviso | Retomada notifica |

**Desenho escolhido:** síncrono com controle | outbox + worker | fila/eventos — motivo: <...>
**Tempo para considerar parado:** <ex.: 5 min> · **Alerta:** <métrica>
```

## 8. Revisão (achados graves)

- Chamada externa dentro de transação de banco aberta.
- Efeito externo sem intenção gravada antes, ou sem chave de idempotência.
- Estado intermediário que nenhuma rotina retoma.
- Timeout tratado como falha definitiva em efeito que cobra ou envia.
- Falha de efeito secundário desfazendo o principal.
- Etapas controladas só por variável em memória ou só por log.
