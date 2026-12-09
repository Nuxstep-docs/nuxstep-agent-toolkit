# Contrato da API

O cliente da API (a interface, a integração do cliente, o suporte) precisa distinguir "fiz algo errado" de "o sistema quebrou" sem ler mensagem.

## 1. Um 500 é sempre bug

- **Erro esperado nunca responde 500.** Regra de negócio recusada, recurso inexistente, limite atingido, fornecedor fora do ar: cada um tem status e código próprios.
- **O que sobra é defeito**: o tratador global responde 500 com corpo genérico, registra a pilha com o código de suporte e dispara alerta. Todo 500 em produção vira item de trabalho — por isso a taxa de 5xx serve de métrica de qualidade (skill `prometheus`).
- **Falha de fornecedor é esperada**: responde 502 ou 503 com código (`PAYMENT_PROVIDER_UNAVAILABLE`), ou "em processamento" quando a operação é em etapas.
- **Nada interno na resposta**: sem pilha, SQL, nome de tabela ou mensagem de fornecedor.

## 2. Formato de erro

Um formato só, em toda a API (base: *Problem Details*, RFC 9457):

```json
{
  "type": "https://docs.exemplo.com/errors/plan-limit-reached",
  "title": "Limite do plano atingido",
  "status": 403,
  "code": "PLAN_LIMIT_REACHED",
  "supportCode": "K7Q2-9F3M",
  "errors": [{ "field": "name", "code": "REQUIRED" }]
}
```

- **`code`** — estável, em maiúsculas, definido no domínio (skill `domain-driven-design`); é o que a interface e os testes conferem. Texto pode mudar e ser traduzido; código não.
- **`supportCode`** — identifica **este** pedido; o usuário informa ao suporte e a engenharia acha o log. Deriva do id de rastreio, presente em toda resposta de erro (inclusive 500) e em todo log do pedido.
- **`errors`** — só para validação de forma (400): campo e código, sem devolver o valor enviado.

| Situação | Status | Exemplo de código |
|---|---|---|
| Forma inválida | 400 | `VALIDATION_FAILED` |
| Não autenticado | 401 | `UNAUTHENTICATED` |
| Sem permissão (mesmo tenant) | 403 | `FORBIDDEN` |
| Plano não inclui / limite atingido | 403 | `PLAN_FEATURE_UNAVAILABLE`, `PLAN_LIMIT_REACHED` |
| Conta sem acesso de escrita ou bloqueada | 403 | `SUBSCRIPTION_READ_ONLY`, `SUBSCRIPTION_LOCKED` |
| Inexistente **ou de outro tenant** | 404 | `PROJECT_NOT_FOUND` |
| Estado não permite | 409 | `SUBSCRIPTION_ALREADY_CANCELLED` |
| Regra de negócio recusou | 422 | `INVITE_EXPIRED` |
| Taxa ou cota | 429 | `RATE_LIMITED`, `QUOTA_EXCEEDED` |
| Fornecedor indisponível | 502/503 | `PAYMENT_PROVIDER_UNAVAILABLE` |
| Defeito | 500 | `INTERNAL_ERROR` |

**A tradução de erro de domínio para HTTP fica em um lugar** (um mapa na borda), e um teste percorre todos os códigos do domínio e falha se algum não estiver no mapa — erro novo sem tradução cairia em 500.

## 3. Idempotência na borda

`POST` que cobra, cria assinatura, envia convite ou dispara efeito externo aceita o cabeçalho `Idempotency-Key`: a chave é gravada com o resultado, e a repetição devolve o **mesmo** resultado sem refazer. Mesma chave com corpo diferente é recusada (422). A chave vale dentro do tenant — duas contas podem usar o mesmo valor. É a ponta HTTP das operações em etapas (skill `software-architecture`, pack `multi-step-operations.md`). Em pagamento a chave é obrigatória e é o id da operação, criado pela interface e levado até o gateway — [payment-idempotency.md](payment-idempotency.md).

## 4. Listas e limites

- **Toda listagem é paginada**, com tamanho máximo fixado no servidor; pedido acima do teto é reduzido ou recusado, nunca atendido. Lista sem teto é o primeiro vizinho barulhento.
- **Paginação por cursor** em coleção grande ou que muda durante a leitura.
- **Filtro e ordenação só por campos declarados** — nome de coluna vindo do cliente não chega à consulta.
- **Limite de taxa informado**: 429 traz `Retry-After` ([plans-and-limits.md](plans-and-limits.md)).

## 5. Evolução

- **Mudança que quebra cliente pede versão nova**; acrescentar campo opcional não quebra. Remover campo, mudar tipo ou **mudar um `code`** quebra.
- **O contrato é escrito** (OpenAPI gerado do código ou mantido junto) e inclui os códigos de erro de cada rota.
- **Id exposto é opaco** (UUID ou equivalente): sequencial revela volume e convida a enumerar.
- **Webhooks de saída** (quando o SaaS avisa o sistema do cliente): assinados, com id do evento para deduplicação, repetidos com espera crescente e com tela de reenvio — o espelho das regras de [billing.md](billing.md).

## 6. Testes

- Erro conferido **pelo código**, não pela mensagem (skill `tdd`).
- Todo código do domínio tem tradução HTTP (teste do mapa).
- Erro inesperado (dublê que lança) responde 500 com `supportCode`, sem detalhe interno, e o mesmo código aparece no log.
- Mesma `Idempotency-Key` duas vezes: um efeito, respostas iguais; em outro tenant, é uma operação independente.
- Listagem acima do teto não devolve mais que o máximo.

## 7. Revisão (achados graves)

- `throw new Error('...')` genérico para situação esperada, ou status decidido dentro do domínio.
- Resposta de erro sem `code` ou sem `supportCode`.
- Interface ou teste que decide pelo texto da mensagem.
- Pilha, SQL ou mensagem de fornecedor na resposta.
- Listagem sem paginação ou sem teto.
- `POST` com efeito externo sem idempotência.
