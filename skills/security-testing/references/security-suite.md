# Suíte própria de segurança

Testes de ponta a ponta, contra a aplicação real e banco real, marcados com a tag `security` e exigidos em todo PR. Provam a regra que só o projeto conhece: quem pode ver e fazer o quê.

## 1. Grupos

| Grupo | O que prova |
|---|---|
| Acesso cruzado | Para cada rota com id: o usuário A pedindo recurso do dono B recebe o mesmo 404 do inexistente, e o recurso do B fica idêntico |
| Inventário de rotas | Toda rota declara acesso; a lista de rotas públicas é a esperada |
| Permissão | Cada papel só executa o que o catálogo permite; a recusa não grava nada |
| Anti-enumeração | Login, cadastro, recuperação e convite respondem igual para conta existente e inexistente |
| Limite de taxa | A tentativa N+1 recebe 429 com `Retry-After`; o limite de um usuário não afeta outro |
| Sessão | Token expirado, adulterado, de outro emissor e de usuário removido são recusados |
| Entrada | Campo não declarado é rejeitado; id de recurso de outro dono no payload é recusado |
| Criptografia | Token com algoritmo fora da lista ou `alg: none` é recusado; cifrado de um dono não abre como outro (skill `cryptography`) |
| Privacidade | Canário: um dado pessoal do arranjo não aparece na saída do log, no caminho feliz nem no de erro |
| Funcionalidade de IA | Conteúdo com instrução embutida não faz o modelo revelar nem alterar dado de outro dono |

Só entram os grupos que o sistema tem: sem login, não há grupo de sessão. Em SaaS, "dono" é o tenant, e a skill `saas` acrescenta grupos próprios.

## 2. Exemplo — acesso cruzado

```ts
describe('[security] GET /orders/:id — acesso cruzado', () => {
  it('pedido de outro dono responde igual ao inexistente e nada muda', async () => {
    const mine = await seedOrder({ ownerId: USER_A });
    const theirs = await seedOrder({ ownerId: USER_B });
    const before = await orderRow(theirs.id);

    const cross = await api.as(USER_A).get(`/orders/${theirs.id}`);
    const missing = await api.as(USER_A).get(`/orders/${randomUUID()}`);

    expect(cross.status).toBe(404);
    expect(cross.body.code).toBe('ORDER_NOT_FOUND');
    expect({ status: cross.status, code: cross.body.code }).toEqual({ status: missing.status, code: missing.body.code });
    expect(await orderRow(theirs.id)).toEqual(before);

    const own = await api.as(USER_A).get(`/orders/${mine.id}`);
    expect(own.status).toBe(200);
  });

  it('alteração em pedido de outro dono é recusada e não grava', async () => {
    const theirs = await seedOrder({ ownerId: USER_B });
    const before = await orderRow(theirs.id);

    const res = await api.as(USER_A).patch(`/orders/${theirs.id}`).send({ note: 'x' });

    expect(res.status).toBe(404);
    expect(res.body.code).toBe('ORDER_NOT_FOUND');
    expect(await orderRow(theirs.id)).toEqual(before);
  });
});
```

`seedOrder`, `orderRow` e `api.as` são utilitários de teste do projeto: gravam e leem direto no banco e autenticam como o usuário indicado. O caso positivo (`own`) impede que o teste passe com uma rota que responde 404 para tudo.

## 3. Exemplo — inventário de rotas

Um teste lista as rotas registradas no framework e falha quando alguma não declara acesso ou quando a lista de públicas muda:

```ts
it('[security] toda rota declara acesso e as públicas são as esperadas', () => {
  const routes = listRoutes(app);
  const undeclared = routes.filter((r) => r.access === undefined).map((r) => `${r.method} ${r.path}`);
  const publicRoutes = routes.filter((r) => r.access === 'public').map((r) => `${r.method} ${r.path}`).sort();

  expect(undeclared).toEqual([]);
  expect(publicRoutes).toEqual(['GET /health', 'POST /auth/login', 'POST /auth/recover']);
});
```

Rota pública nova muda a lista esperada no mesmo PR — a mudança fica visível na revisão.

## 4. Regras

1. Dois donos de dado em todo arranjo; a recusa confere que o registro do outro ficou idêntico.
2. Erro conferido pelo código estável, nunca só pelo status ou pela mensagem.
3. A suíte roda contra banco real: dublê de repositório não prova filtro de consulta.
4. Achado externo (varredura, fuzzing, pentest) entra aqui como teste falhando antes da correção.
