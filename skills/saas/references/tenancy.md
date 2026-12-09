# Isolamento entre tenants

O objetivo é que esquecer um filtro **não** vire vazamento: a regra fica na assinatura do repositório, um teste a cobra e, a partir do porte médio, o banco a repete.

## 1. Modelo de isolamento

| Modelo | Como é | Quando |
|---|---|---|
| **Tabelas compartilhadas** | Todos os tenants nas mesmas tabelas; `tenant_id` em toda linha | Padrão. Barato de operar; uma migration, um backup |
| **Schema por tenant** | Mesmo banco, um schema por cliente | Raro. Migration multiplicada por tenant; só com exigência concreta de separação lógica |
| **Banco por tenant** | Um banco (ou instância) por cliente | Contrato que exige isolamento físico, região própria ou restauração individual |
| **Híbrido** | Compartilhado para a maioria, banco próprio para alguns | Escala com clientes corporativos |

Comece compartilhado e mantenha a porta de saída aberta: `tenant_id` em **toda** tabela de dado de cliente, nenhuma chave estrangeira entre tenants, tabelas globais (planos, parâmetros) numa lista explícita e curta. Assim, mover um tenant para banco próprio é exportar e importar pelas mesmas chaves. Sair do compartilhado é decisão de ADR.

## 2. Contexto do tenant

1. **Resolvido uma vez, na borda**, a partir da identidade verificada (pack [identity.md](identity.md)): o guard produz `{ userId, tenantId, ... }` depois de conferir o vínculo.
2. **Passado como parâmetro** até o repositório. Contexto implícito (variável da requisição) esconde o esquecimento; parâmetro obrigatório transforma esquecimento em erro de compilação.
3. **Usuário em vários tenants**: o tenant ativo vem do subdomínio, do caminho ou de uma troca explícita — e é sempre conferido contra o vínculo no servidor. O valor escolhido pelo cliente é um *pedido*, não uma prova.
4. **Fora da requisição** (job, consumidor de fila, rotina agendada): o tenant viaja no payload e o contexto é remontado no início do processamento. Rotina que percorre todos os tenants processa **um por vez**, com o contexto de cada um.

### Roteamento e domínio próprio

- **Subdomínio ou caminho resolve o tenant por consulta com cache curto**; o resultado é um *pedido*, conferido contra o vínculo (item 3). Tenant inexistente e tenant suspenso respondem igual a quem não é membro.
- **Cookie de sessão preso ao host do tenant**, não ao domínio-pai — cookie do domínio-pai é enviado a todos os subdomínios, inclusive os de outros clientes.
- **Domínio próprio do cliente só depois de verificada a posse** (registro DNS); certificado emitido de forma automática; ao remover o domínio ou encerrar o tenant, o roteamento é desfeito — apontamento esquecido para um host liberado é sequestro de subdomínio.
- **Conteúdo enviado por cliente é servido de outro domínio**, sem cookies da aplicação.

## 3. Regras de repositório

```ts
export interface ProjectRepository {
  findById(tenantId: TenantId, id: ProjectId): Promise<Project | null>;
  list(tenantId: TenantId, page: PageRequest): Promise<Page<Project>>;
  save(tenantId: TenantId, project: Project): Promise<void>;
  remove(tenantId: TenantId, id: ProjectId): Promise<boolean>;
}
```

- **O filtro está na consulta** — `where tenant_id = $1 and id = $2`, também em `update` e `delete`. Buscar por id e conferir o dono depois depende de ninguém esquecer a conferência.
- **Id estrangeiro vindo do cliente é conferido no mesmo tenant** — criar tarefa com `projectId` busca o projeto com o tenant do ator; se não vier, responde inexistente. É o vazamento mais comum depois do filtro esquecido.
- **Unicidade inclui o tenant** — `unique (tenant_id, slug)`, não `unique (slug)`; senão um cliente descobre nomes usados por outro.
- **Chave estrangeira composta** (porte médio em diante) — o banco recusa referência cruzada:

```sql
alter table projects add constraint projects_tenant_id_id_key unique (tenant_id, id);
alter table tasks add constraint tasks_project_fk
  foreign key (tenant_id, project_id) references projects (tenant_id, id);
```

- **Manifesto de tabelas** — uma lista no código classifica cada tabela como *de tenant* ou *global*, e um teste falha com tabela nova sem classificação ou tabela de tenant sem `tenant_id`. A mesma lista alimenta a exportação e a exclusão ([tenant-lifecycle.md](tenant-lifecycle.md)).
- **Índice começa por `tenant_id`** nas tabelas de tenant: toda consulta filtra por ele (skill `postgresql`).
- **Recurso compartilhado entre tenants é modelado, não exceção ao filtro** — modelo público, item de catálogo, documento compartilhado: o dono continua sendo um tenant, e a leitura por outros passa por uma tabela de concessão (quem, o quê, até quando) consultada por porta própria.
- **Consulta entre tenants não passa pelo repositório comum** — relatório interno ou rotina de suporte usa uma porta separada, nomeada e auditada (pack [authorization.md](authorization.md)). Nada de parâmetro opcional ou flag `isAdmin` que desliga o filtro.

## 4. Segunda barreira no banco (RLS)

No porte médio em diante, em banco que suporta segurança por linha, o banco repete a regra. O filtro do repositório continua: a RLS existe para o dia em que ele falhar.

```sql
alter table projects enable row level security;
alter table projects force row level security;

create policy tenant_isolation on projects
  using (tenant_id = current_setting('app.tenant_id', true)::uuid)
  with check (tenant_id = current_setting('app.tenant_id', true)::uuid);
```

```sql
-- No início de cada transação da aplicação
select set_config('app.tenant_id', $1, true);
```

- **Escopo de transação** (`true` no terceiro argumento): com pool de conexões, valor de sessão vaza para o próximo pedido.
- **Sem o valor, nada aparece** — contexto ausente resulta em zero linhas ou erro, nunca em todas as linhas. Teste esse caso.
- **O papel da aplicação não é dono das tabelas nem ignora a RLS**; migrations rodam com outro papel. Testar com o papel dono prova nada.
- `using` filtra o que se lê; `with check` impede gravar ou mover linha para outro tenant — os dois, sempre.

Detalhes de policy, desempenho e teste em SQL: skills `postgresql` e `supabase` (pack `rls-patterns.md`). Banco sem RLS: filtro + chave composta + teste do vizinho são a defesa inteira — não relaxe nenhum.

## 5. Fora do banco

| Onde | Regra |
|---|---|
| Cache | Chave começa pelo tenant (`t:{tenantId}:...`); resposta em cache nunca é compartilhada entre tenants |
| Arquivos | Caminho começa pelo tenant; bucket privado; acesso por URL assinada de vida curta, emitida depois da checagem de acesso |
| Jobs e filas | Tenant no payload; contexto remontado no consumidor; um tenant não monopoliza a fila (pack [plans-and-limits.md](plans-and-limits.md)) |
| Busca e vetores | Filtro de tenant obrigatório na consulta, aplicado pelo adaptador — nunca opcional para quem chama |
| Tempo real | Canal nomeado pelo tenant, com autorização ao assinar |
| Exportação e relatório | Gerados pelo mesmo repositório filtrado; arquivo tratado como "Arquivos" |
| Logs e traces | `tenantId` como campo (é id, não dado pessoal). Como rótulo de métrica só com poucos tenants — skill `prometheus`, cardinalidade |
| Contexto enviado a modelo de IA | Montado só com dado do tenant do pedido; índice e memória separados por tenant |

## 6. Teste do vizinho

Com um tenant só no arranjo, a falta do filtro passa despercebida. Todo teste de operação com id arranja **dois** tenants (skill `tdd`, pack `case-design.md`).

```ts
describe('ArchiveProject', () => {
  it('arquiva o projeto do tenant e deixa o do vizinho idêntico', async () => {
    const mine = await seedProject({ tenantId: TENANT_A, name: 'Meu', status: 'active' });
    const theirs = await seedProject({ tenantId: TENANT_B, name: 'Vizinho', status: 'active' });

    await archiveProject.execute({ actor: memberOf(TENANT_A), projectId: mine.id });

    expect((await projects.findById(TENANT_A, mine.id))?.status).toBe('archived');
    expect(await projects.findById(TENANT_B, theirs.id)).toEqual(theirs);
  });

  it('recusa projeto de outro tenant como inexistente e não grava nada', async () => {
    const mine = await seedProject({ tenantId: TENANT_A, name: 'Meu', status: 'active' });
    const theirs = await seedProject({ tenantId: TENANT_B, name: 'Vizinho', status: 'active' });

    const outroTenant = archiveProject.execute({ actor: memberOf(TENANT_A), projectId: theirs.id });
    await expect(outroTenant).rejects.toMatchObject({ code: 'PROJECT_NOT_FOUND' });

    const inexistente = archiveProject.execute({ actor: memberOf(TENANT_A), projectId: UNKNOWN_ID });
    await expect(inexistente).rejects.toMatchObject({ code: 'PROJECT_NOT_FOUND' });

    expect(await projects.findById(TENANT_B, theirs.id)).toEqual(theirs);
    expect(await projects.findById(TENANT_A, mine.id)).toEqual(mine);
    expect(await audit.countFor(TENANT_A)).toBe(0);
    expect(await audit.countFor(TENANT_B)).toBe(0);
  });
});
```

Complete com: listagem que devolve só os registros do tenant (com vizinho no arranjo), id estrangeiro de outro tenant no payload (recusado como inexistente) e, na borda HTTP, o mesmo status e corpo para "de outro tenant" e "não existe".

## 7. Revisão (achados graves)

- Método de repositório sem tenant, ou consulta por id sem `tenant_id` no `where`.
- Tenant lido de body, query, header ou parâmetro de rota sem conferência do vínculo.
- Id estrangeiro do payload usado sem busca no tenant do ator.
- Teste de operação com id que arranja um tenant só.
- Chave de cache, caminho de arquivo ou payload de job sem tenant.
- Resposta diferente (status, corpo ou código) para recurso de outro tenant e recurso inexistente.
- Flag ou parâmetro opcional que desliga o filtro de tenant.
- Tabela nova fora do manifesto; recurso compartilhado lido por atalho que ignora o filtro.
- Cookie de sessão no domínio-pai; domínio próprio ativado sem verificação de posse.
