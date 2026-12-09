# Autorização

## 1. As camadas da decisão

Cada pedido passa por quatro perguntas, nesta ordem. Cada uma tem dono e código de erro próprios.

| # | Pergunta | Quem responde | Recusa |
|---|---|---|---|
| 1 | Está autenticado? | Guard global (pack [identity.md](identity.md)) | 401 |
| 2 | É membro deste tenant? | Guard, pelo vínculo | 404 |
| 3 | O papel dele permite esta ação? | Política de permissões | 403 |
| 4 | A regra do recurso permite (é o autor, o estado aceita)? | Use case e domínio | Código do domínio (409, 422) |

Três perguntas parecidas são do tenant, não de quem pede, e têm erro próprio: **a conta está em dia?**, **o plano inclui?** e **o limite foi atingido?**. As duas primeiras entram no guard entre a 2 e a 3; a terceira, no use case — ordem completa em [plan-access.md](plan-access.md), §5.

## 2. Nega por padrão

- **Guard global**: toda rota exige uma declaração de acesso. Sem declaração, o pedido é recusado — esquecer bloqueia, não libera.
- **Quatro declarações possíveis**: `public`, `authenticated`, `permission('...')` e `signature` (webhook conferido por assinatura, [billing.md](billing.md)).
- **A mesma declaração leva o acesso por plano**: `effect` (leitura, escrita ou conta) e `feature` (a funcionalidade do catálogo, ou `core`) — [plan-access.md](plan-access.md), §4.
- **Rota pública é lista fechada**, repetida no teste: tornar uma rota pública obriga a alterar o teste, e a mudança aparece na revisão.

```ts
const PUBLIC_ROUTES = ['GET /health', 'POST /auth/login', 'POST /auth/password-reset'];
const SIGNATURE_ROUTES = ['POST /webhooks/payments'];
const key = (r: RouteInfo) => `${r.method} ${r.path}`;

describe('inventário de rotas', () => {
  const routes = listRoutes(app); // adaptador por framework: [{ method, path, access }]

  it('toda rota declara acesso', () => {
    expect(routes.length).toBeGreaterThan(0);
    expect(routes.filter((r) => r.access === undefined).map(key)).toEqual([]);
  });

  it('as rotas sem usuário são exatamente as esperadas', () => {
    const byKind = (kind: string) => routes.filter((r) => r.access?.kind === kind).map(key).sort();
    expect(byKind('public')).toEqual([...PUBLIC_ROUTES].sort());
    expect(byKind('signature')).toEqual([...SIGNATURE_ROUTES].sort());
  });

  it('rota sem declaração é recusada pelo guard', async () => {
    const res = await request(appWithUndeclaredRoute).get('/undeclared').set(authHeaderOf(memberOf(TENANT_A)));
    expect(res.status).toBe(403);
    expect(res.body.code).toBe('ACCESS_NOT_DECLARED');
  });
});
```

No porte pequeno, o guard global basta; o inventário entra no médio.

## 3. Evolução do modelo

O código de negócio pergunta sempre a mesma coisa — `can(actor, 'invoice.cancel')` — e a resposta muda de lugar conforme o produto cresce. Use case que testa nome de papel trava essa evolução.

| Degrau | Como responde | Quando subir |
|---|---|---|
| **Papéis fixos** | Mapa em código: papel → lista de permissões (`owner`, `admin`, `member`) | Ponto de partida |
| **Permissões por capacidade** | O mesmo mapa, com permissões finas e nomeadas por ação (`recurso.ação`) | Quando "admin pode tudo" não descreve mais o produto |
| **Papéis por tenant** | Tabela: cada cliente monta papéis a partir do catálogo de permissões | Cliente pede papel próprio; o catálogo continua seu |
| **Motor de política** | Regras por atributo ou relação (categoria: motor de autorização) | Compartilhamento por recurso, hierarquia de equipes, regra que depende do dado |

Regras que valem em todos os degraus:

- **O papel é do vínculo** (usuário×tenant). A mesma pessoa pode ser dona em um tenant e leitora em outro.
- **Catálogo de permissões fechado em código**: toda permissão usada numa rota existe no catálogo, e um teste confere.
- **Todo tenant tem ao menos um dono**: remover ou rebaixar o último é transição proibida no domínio.
- **A interface reflete, não decide**: esconder botão é cortesia; a recusa é do servidor.

## 4. 404 ou 403

- Recurso de **outro tenant** → 404, com o mesmo corpo do inexistente. 403 conta ao atacante que o id é válido.
- Recurso do **próprio tenant**, sem permissão → 403 com código (`FORBIDDEN`). O usuário já sabe que existe; 404 só confunde o suporte.
- Recurso do próprio tenant cuja **existência** é sigilosa (ex.: prontuário de outro profissional) → 404, decisão registrada no modelo de domínio.

## 5. Acesso da equipe interna (suporte)

Quem opera o SaaS precisa, às vezes, entrar no tenant do cliente. É o acesso mais perigoso do sistema.

1. **Identidade separada**: equipe interna não é "usuário com flag". Papel interno é outro vínculo, outra rota de entrada.
2. **Acesso por sessão de suporte**: explícita, com motivo, tenant alvo e prazo curto; ao expirar, acaba.
3. **Tudo na trilha de auditoria** do tenant acessado, com o ator real ([audit-and-privacy.md](audit-and-privacy.md)).
4. **Passa pelo mesmo repositório filtrado**, com o tenant alvo como contexto — não por um caminho que ignora o filtro.
5. **Porte médio em diante**: o cliente vê os acessos de suporte na própria tela de auditoria. Escala: aprovação do cliente ou de uma segunda pessoa.

No porte pequeno, acesso direto ao banco para suporte é aceitável **se** registrado (quem, quando, por quê) — e é contorno, logo dívida.

## 6. Chaves de API e contas de serviço

- **Pertencem ao tenant**, não a um usuário (não morrem quando a pessoa sai); têm escopo de permissões próprio, nunca "tudo".
- **Guardadas como hash**; o valor aparece uma vez, na criação. Prefixo legível identifica o tipo e facilita achar vazamento.
- **Revogáveis e com data de último uso**; criação e revogação vão para a auditoria.
- Passam pelas mesmas quatro camadas do §1 — chave não é atalho em torno da política.

## 7. Testes

- Inventário de rotas (§2).
- Por permissão: quem tem executa; quem não tem recebe 403 com o código **e nada é gravado**.
- Vizinho ([tenancy.md](tenancy.md)): membro de outro tenant recebe 404.
- Último dono não pode sair nem ser rebaixado.
- Vínculo removido: o pedido seguinte com o token ainda válido é recusado.

## 8. Revisão (achados graves)

- Rota sem declaração de acesso, ou rota pública fora da lista do teste.
- `role === '...'` em use case ou domínio.
- Autorização feita só na interface.
- Papel guardado no usuário, e não no vínculo.
- Caminho de suporte ou administração que ignora o filtro de tenant ou não registra auditoria.
- Chave de API em texto puro, sem escopo ou ligada a um usuário.
