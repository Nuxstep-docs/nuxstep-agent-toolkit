# DDD — Padrões Táticos

Cada regra do corpo da skill com o antes/depois. Exemplos em TypeScript; a regra vale para qualquer linguagem.

## 1. O agregado decide

```ts
// ❌ use case decide a regra
if (subscription.status === 'cancelled') throw new Error('já cancelada');
subscription.status = 'cancelled';
subscription.cancelledAt = new Date();

// ✅ use case busca, chama e grava
const subscription = await this.subscriptions.findById(id);
subscription.cancel(this.clock.now());
await this.subscriptions.save(subscription);
```

- Campos privados; estado só muda por método com nome de negócio.
- Um agregado = uma fronteira de consistência = uma transação. Se duas coisas precisam estar consistentes **sempre**, ficam no mesmo agregado; se "em instantes" basta, são agregados distintos ligados por id.
- Regra que envolve mais de um agregado e não pertence a nenhum → **serviço de domínio**: função pura, sem I/O, chamada pelo use case (nunca pelo repositório).

## 2. Uma regra, um lugar

```ts
// ❌ três cópias: DTO (@MaxLength(120)), value object (120) e banco (varchar(120))
// ✅ a regra vive no value object; a borda importa a constante
export class AccountName {
  static readonly MAX_LENGTH = 120;
  private constructor(public readonly value: string) {}

  static create(raw: string): AccountName {
    const value = raw.trim();
    if (value.length === 0 || value.length > AccountName.MAX_LENGTH) {
      throw new DomainError('ACCOUNT_NAME_INVALID', 'Nome da conta inválido');
    }
    return new AccountName(value);
  }

  static restore(value: string): AccountName {
    return new AccountName(value);
  }
}
```

| Camada | O que confere |
|---|---|
| DTO / schema de borda | Tipo e forma: é texto? o campo existe? (protege o parser, não o negócio) |
| Value object / entidade | A regra de negócio — fonte única |
| Banco | Rede de segurança (NOT NULL, UNIQUE, FK, CHECK); nunca a única defesa |

O erro de regra continua chegando ao cliente por campo: a borda traduz o `code` do erro de domínio para o item de erro do campo correspondente.

Vire value object quando o dado tem **regra, formato ou unidade**: e-mail, documento (CPF/CNPJ), dinheiro, período, senha em texto puro, percentual. Texto livre sem regra continua primitivo.

## 3. `create()` valida, `restore()` reconstrói

```ts
// ❌ mapper revalida o que já está gravado
toDomain(row) { return User.create({ email: Email.create(row.email), ... }); }

// ✅ leitura reconstrói
toDomain(row) { return User.restore({ id: row.id, email: Email.restore(row.email), ... }); }
```

Regra que endurece vale para dado novo; dado antigo fora da regra é tratado por migração deliberada, não por erro em leitura.

## 4. Repositório só lê e grava

```ts
// ❌ adapter decidindo
async create(data) {
  return this.prisma.account.create({ data: { id: randomUUID(), country: 'Brasil', isDefault: true, ...data } });
}

// ✅ o domínio decide, o adapter persiste
const account = Account.open({ id: this.ids.next(), name, country: Country.default(), now });
await this.accounts.save(account);
```

Consulta de listagem/relatório não precisa passar pelo agregado: use uma porta de leitura que devolve dados prontos para exibição (sem regra).

## 5. Hora, id e acaso por porta

```ts
// ❌ relógio real dentro da regra — teste com tolerância
const expiresAt = new Date(Date.now() + 24 * 60 * 60 * 1000);

// ✅ now e prazo entram por parâmetro
const now = this.clock.now();
const ttl = await this.parameters.emailTokenTtlMinutes();
const token = EmailToken.issue({ id: this.ids.next(), now, ttlMinutes: ttl });
```

- O use case lê o relógio **uma vez** e repassa `now` — duas leituras na mesma operação geram instantes diferentes.
- Fuso é dado do negócio (da conta, do usuário), não do servidor: converta na regra, com o fuso recebido.

## 6. Porta na língua do negócio

```ts
// ❌ vocabulário do JWT vazando para a aplicação
tokenService.sign({ sub: user.id, email: user.email, role: user.role });

// ✅ só o adapter sabe que é JWT
sessionIssuer.issueFor(user);
```

Teste do nome: trocar a tecnologia (JWT → sessão opaca, SQL → API) muda o nome ou a assinatura da porta? Se sim, a porta está presa à tecnologia.

## 7. Prazo e limite são dado

- Prazo, quantidade máxima e direito por plano vêm de uma porta (`parameters`, `entitlements`), com os valores em configuração ou tabela que o negócio altera.
- ❌ `if (plan.name === 'Universitário')` → ✅ `entitlements.for(plan).maxRecords`.
- Limite atingido é erro de domínio com `code` próprio; rebaixar o limite barra a criação nova, não apaga o que existe.

## Checklist de revisão

- [ ] Existe `if` de status/regra de negócio em use case, controller ou repositório?
- [ ] A mesma regra (limite, formato) aparece em mais de um lugar — DTO, entidade, banco?
- [ ] Algum mapper de leitura chama `create()` ou valida?
- [ ] O repositório gera id, define default ou chama serviço de domínio?
- [ ] Há leitura direta de relógio, aleatório, id ou env em domínio/aplicação?
- [ ] Alguma porta recebe/devolve tipo ou nome da tecnologia (claims de JWT, row do ORM, DTO de SDK)?
- [ ] Há prazo ou limite como constante em use case?
- [ ] Entidade com campos públicos mutáveis e sem método de negócio (anêmica) num módulo que tem regra?
- [ ] O módulo toca tabela, repositório ou entidade interna de outro módulo?
