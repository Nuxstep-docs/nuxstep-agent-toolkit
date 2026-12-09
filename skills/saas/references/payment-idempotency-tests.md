# Idempotência de pagamento: exemplos de teste

Código de exemplo dos testes de [payment-idempotency.md](payment-idempotency.md). Leia só ao **escrever** esses testes.

O dublê do gateway é **fiel**: guarda as chamadas por chave de idempotência e devolve o primeiro resultado para chave repetida (skill `tdd`).

```ts
describe('POST /payments — idempotência pelo id da operação', () => {
  const body = { kind: 'subscribe', planVersionId: PRO_V2, quantity: 1 };

  it('mesmo id duas vezes: uma operação, uma cobrança, mesma resposta', async () => {
    const tenant = await seedTenant();
    const operationId = randomUUID();

    const first = await api.as(ownerOf(tenant)).post('/payments').set('Idempotency-Key', operationId).send(body);
    const second = await api.as(ownerOf(tenant)).post('/payments').set('Idempotency-Key', operationId).send(body);
    await drainOutbox();

    expect(first.status).toBe(202);
    expect(second.status).toBe(202);
    expect(second.body.operationId).toBe(first.body.operationId);
    expect(await countOperations(tenant.id)).toBe(1);
    expect(gateway.chargesByReference(operationId)).toHaveLength(1);
    expect(gateway.lastCharge().idempotencyKey).toBe(`${tenant.id}:${operationId}:charge`);
  });

  it('mesmo id com corpo diferente é recusado e nada muda', async () => {
    const tenant = await seedTenant();
    const operationId = randomUUID();
    await api.as(ownerOf(tenant)).post('/payments').set('Idempotency-Key', operationId).send(body);
    const before = await operationRow(tenant.id, operationId);

    const res = await api.as(ownerOf(tenant)).post('/payments').set('Idempotency-Key', operationId).send({ ...body, quantity: 5 });

    expect(res.status).toBe(422);
    expect(res.body.code).toBe('IDEMPOTENCY_KEY_REUSED');
    expect(await operationRow(tenant.id, operationId)).toEqual(before);
    expect(await countOperations(tenant.id)).toBe(1);
  });

  it('o mesmo id em outro tenant é outra operação', async () => {
    const [a, b] = [await seedTenant(), await seedTenant()];
    const operationId = randomUUID();

    await api.as(ownerOf(a)).post('/payments').set('Idempotency-Key', operationId).send(body);
    const res = await api.as(ownerOf(b)).post('/payments').set('Idempotency-Key', operationId).send(body);

    expect(res.status).toBe(202);
    expect(await countOperations(a.id)).toBe(1);
    expect(await countOperations(b.id)).toBe(1);
    expect((await api.as(ownerOf(b)).get(`/payments/operations/${operationId}`)).body.tenantId).toBe(b.id);
  });

  it('tempo esgotado no gateway: a retomada usa a mesma chave e cobra uma vez', async () => {
    const tenant = await seedTenant();
    const operationId = randomUUID();
    gateway.timeoutOnceAfterCharging();

    await api.as(ownerOf(tenant)).post('/payments').set('Idempotency-Key', operationId).send(body);
    await drainOutbox();
    expect((await operationRow(tenant.id, operationId)).status).toBe('processing');

    await runReconciliation();

    expect((await operationRow(tenant.id, operationId)).status).toBe('succeeded');
    expect(gateway.chargesByReference(operationId)).toHaveLength(1);
    expect(new Set(gateway.keysUsed())).toEqual(new Set([`${tenant.id}:${operationId}:charge`]));
  });
});
```
