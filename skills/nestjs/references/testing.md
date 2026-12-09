# NestJS — Testes

Método: skill `tdd` (red-green-refactor; Chicago no domínio, London nas bordas). Runner: Vitest (nativo na v12; Jest em legado).

## As três camadas

1. **Unidade (domínio e use cases) — sem Nest** — instancie o use case diretamente com fakes dos ports; `Test.createTestingModule` em teste de unidade é cerimônia que acopla ao framework e deixa a suíte lenta.

```ts
test('bloqueia e-mail duplicado na mesma conta', async () => {
  const repo = new InMemoryUserRepository();
  const useCase = new RegisterUserUseCase(repo, new FakeClock());
  await useCase.execute({ accountId: 'acc-1', email: 'a@b.com', name: 'Ana' });
  await useCase.execute({ accountId: 'acc-2', email: 'a@b.com', name: 'Caio' }); // vizinho: outra conta pode

  await expect(useCase.execute({ accountId: 'acc-1', email: 'a@b.com', name: 'Bia' }))
    .rejects.toMatchObject({ code: 'EMAIL_ALREADY_IN_USE' });
  expect(repo.all().map(u => u.name)).toEqual(['Ana', 'Caio']); // a recusa não gravou nada
});
```

2. **Wiring (módulo)** — `Test.createTestingModule` só para provar que o módulo monta: providers resolvem, guards registrados. Poucos testes, um por módulo.

3. **e2e (borda)** — app real + `supertest`, banco real via **Testcontainers** (mock de banco não prova SQL nem constraint). `overrideProvider` apenas para terceiros externos (gateway de pagamento, e-mail).

## Regras

- Fake em memória do port > mock de método (skill `tdd`/test-doubles).
- e2e cobre o caminho feliz + os erros de contrato (400 de validação, 401/403, 409) de cada endpoint — é onde o `ValidationPipe` e os filters são provados. Cada erro confere **status + código do erro + que nada foi gravado**; só o status não diz qual regra respondeu.
- Segurança: guard testado uma vez (sem token, vencido, forjado), lista fixa de rotas públicas, matriz perfil × permissão e, por rota, perfil mais próximo e conta alheia por caminho, query, corpo e cabeçalho (skill `tdd`, pack `test-strategy.md`).
- O fake do repositório aplica os mesmos filtros do adapter real, e a bateria de contrato do port roda contra os dois (skill `tdd`, pack `test-doubles.md`).
- Sem `sleep` em teste: controle o tempo com `FakeClock`/timers do runner.
