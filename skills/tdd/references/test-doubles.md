# Dublês de teste — qual usar e quando

| Dublê | O que é | Use quando |
|---|---|---|
| **Dummy** | Preenche parâmetro, nunca é usado | A assinatura exige algo irrelevante ao teste |
| **Stub** | Resposta fixa programada | O teste precisa de um dado de entrada vindo da dependência |
| **Fake** | Implementação funcional simplificada (ex.: repositório em memória) | Vários testes usam a dependência com comportamento real — o fake do port é o dublê padrão no hexagonal |
| **Spy** | Grava as chamadas recebidas | Você precisa verificar que um efeito aconteceu (ex.: e-mail enviado) sem acoplar à implementação |
| **Mock** | Expectativas de interação pré-programadas que o próprio dublê verifica | O CONTRATO da interação é a regra de negócio (ordem, argumentos) — use com parcimônia |

## Regras práticas

1. **Dublê no port, não na lib** — crie a interface sua (`UserRepository`) e duble ela; nunca mocke `prisma`/`axios` diretamente: acopla o teste ao detalhe e quebra em upgrade.
2. **Fake em memória > mock de retorno** para repositórios: testes mais legíveis e resistentes a refactor.
3. **Um mock verificado por teste** — vários mocks com expectativas = teste frágil que testa a implementação.
4. **Integração real onde o dublê mente** — SQL, serialização e config não se provam com mock: use Testcontainers (ou equivalente) numa camada fina de testes de integração.

## O fake tem de se comportar como o real

Fake mais permissivo que o banco esconde exatamente os defeitos que importam: o use case passa no teste e vaza dado em produção.

1. **Mesmos filtros** — se o repositório real ignora registro excluído ou desativado e filtra pela conta, o fake faz o mesmo. `findById(id)` que devolve registro de qualquer conta é fake errado.
2. **Mesmas restrições** — unicidade, obrigatoriedade e o que mais o banco recusa, o fake recusa com o **mesmo erro de domínio** do port.
3. **Uma bateria, duas implementações** — os casos do contrato do port (salvar e reler, filtros, unicidade, conta alheia) são escritos uma vez e rodam contra o fake e contra o adapter real. É isso que impede o fake de divergir sem ninguém ver.
4. **Erro de banco não se fabrica** — o fake lança o erro de domínio, nunca um erro de driver inventado. A tradução "erro do banco → erro de domínio" é testada no adapter, contra o banco real; se um teste de adapter precisar de um erro de driver como dado, capture o erro verdadeiro, não escreva um de memória.

## Exemplo (Vitest): fake fiel, recusa completa, contrato compartilhado

```ts
class InMemoryUserRepository implements UserRepository {
  private users: User[] = [];
  async save(u: User) {
    if (this.users.some(x => x.accountId === u.accountId && x.email === u.email && !x.deletedAt)) {
      throw new EmailAlreadyInUseError(u.email); // a mesma restrição do banco, com o erro do port
    }
    this.users.push(u);
  }
  async findByEmail(accountId: string, email: string) {
    return this.users.find(u => u.accountId === accountId && u.email === email && !u.deletedAt) ?? null;
  }
  all() { return [...this.users]; } // só para asserção
}

test('não cadastra dois usuários com o mesmo e-mail na mesma conta', async () => {
  const repo = new InMemoryUserRepository();
  const mailer = new SpyMailer();
  const useCase = new RegisterUserUseCase(repo, mailer, new FakeClock());
  await useCase.execute({ accountId: 'acc-1', email: 'a@b.com', name: 'Ana' });
  await useCase.execute({ accountId: 'acc-2', email: 'a@b.com', name: 'Caio' }); // vizinho: outra conta pode

  await expect(useCase.execute({ accountId: 'acc-1', email: 'a@b.com', name: 'Bia' }))
    .rejects.toMatchObject({ code: 'EMAIL_ALREADY_IN_USE' });

  expect(repo.all().map(u => [u.accountId, u.name])).toEqual([['acc-1', 'Ana'], ['acc-2', 'Caio']]); // nada gravado
  expect(mailer.sent.map(m => m.name)).toEqual(['Ana', 'Caio']); // nenhum e-mail para a tentativa recusada
});
```

```ts
// Contrato do port: os mesmos casos contra o fake e contra o adapter real
describe.each([
  ['memória', async () => new InMemoryUserRepository()],
  ['postgres', async () => new PgUserRepository(await testDatabase())],
])('UserRepository (%s)', (_name, make) => {
  test('não devolve usuário de outra conta', async () => {
    const repo = await make();
    await repo.save(aUser({ accountId: 'acc-1', email: 'a@b.com' }));
    expect(await repo.findByEmail('acc-2', 'a@b.com')).toBeNull();
  });
  test('não devolve usuário excluído', async () => { /* ... */ });
  test('recusa e-mail repetido na mesma conta com EmailAlreadyInUseError', async () => { /* ... */ });
});
```

Estado verificado pelo comportamento do use case (Chicago), dependência resolvida por fake do port, erro conferido pelo código, e a recusa provada pelo que **não** aconteceu.
