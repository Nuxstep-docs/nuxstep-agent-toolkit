# Acesso por plano: exemplos de teste

Código de exemplo dos testes de [plan-access.md](plan-access.md). Leia só ao **escrever** esses testes.

Inventário (estende o de [authorization.md](authorization.md)):

```ts
const ACCOUNT_ROUTES = ['GET /billing/invoices', 'POST /billing/checkout', 'POST /exports/account', 'DELETE /subscription'];

describe('inventário de acesso por plano', () => {
  const routes = listRoutes(app); // [{ method, path, access }]
  const catalog = loadFeatureCatalog(); // [{ key, kind, retiredAt }]
  const key = (r: RouteInfo) => `${r.method} ${r.path}`;
  const active = (kind: string) => catalog.filter((f) => f.kind === kind && !f.retiredAt).map((f) => f.key);

  it('toda rota declara efeito e funcionalidade', () => {
    expect(routes.length).toBeGreaterThan(0);
    expect(routes.filter((r) => !r.access?.effect || !r.access?.feature).map(key)).toEqual([]);
  });

  it('toda chave declarada existe no catálogo, ativa e do tipo certo', () => {
    const badFeature = routes.filter((r) => r.access.feature !== 'core' && !active('boolean').includes(r.access.feature));
    const metered = [...active('limit'), ...active('quota')];
    const badMeter = routes.filter((r) => (r.access.meters ?? []).some((m) => !metered.includes(m)));
    expect(badFeature.map(key)).toEqual([]);
    expect(badMeter.map(key)).toEqual([]);
  });

  it('as rotas de conta são exatamente as esperadas', () => {
    expect(routes.filter((r) => r.access.effect === 'account').map(key).sort()).toEqual([...ACCOUNT_ROUTES].sort());
  });

  it('a matriz commitada é a gerada', () => {
    expect(readFileSync('docs/plan-access-matrix.md', 'utf8')).toBe(renderMatrix(routes, catalog, loadPlansOnSale()));
  });
});
```

Comportamento, por funcionalidade — os dois sentidos, dois tenants, e a recusa sem gravar:

```ts
describe('acesso por plano — POST /reports/:id/export', () => {
  it('plano sem a funcionalidade recusa sem gravar; plano com ela aceita', async () => {
    const free = await seedTenant({ planVersion: 'free@1' });
    const pro = await seedTenant({ planVersion: 'pro@2' });
    const freeReport = await seedReport({ tenantId: free.id });
    const proReport = await seedReport({ tenantId: pro.id });

    const refused = await api.as(ownerOf(free)).post(`/reports/${freeReport.id}/export`);

    expect(refused.status).toBe(403);
    expect(refused.body.code).toBe('PLAN_FEATURE_UNAVAILABLE');
    expect(refused.body.feature).toBe('reports.export');
    expect(await countExports(free.id)).toBe(0);

    const accepted = await api.as(ownerOf(pro)).post(`/reports/${proReport.id}/export`);

    expect(accepted.status).toBe(202);
    expect(await countExports(pro.id)).toBe(1);
    expect(await countExports(free.id)).toBe(0);
  });

  it('conta em read_only recusa escrita, mantém leitura e pagamento', async () => {
    const tenant = await seedTenant({ planVersion: 'pro@2', accessLevel: 'read_only' });
    const before = await countProjects(tenant.id);

    const write = await api.as(ownerOf(tenant)).post('/projects').send({ name: 'Novo' });

    expect(write.status).toBe(403);
    expect(write.body.code).toBe('SUBSCRIPTION_READ_ONLY');
    expect(await countProjects(tenant.id)).toBe(before);
    expect((await api.as(ownerOf(tenant)).get('/projects')).status).toBe(200);
    expect((await api.as(ownerOf(tenant)).post('/billing/checkout')).status).toBe(201);
  });
});
```
