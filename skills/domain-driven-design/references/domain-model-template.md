# Template — Modelo de Domínio

Seção obrigatória **antes do código** em módulo ou feature com regra de negócio. Vai no `plan.md` da feature ou no doc do módulo (`docs/modules/<módulo>.md`, conforme a convenção do projeto). O humano aprova; mudança posterior de modelo atualiza esta seção no mesmo PR.

Preencha só o que existe — seção sem conteúdo recebe "N/A", não invenção.

```markdown
## Modelo de domínio — <módulo>

### Linguagem do módulo
| Termo | Significado no negócio |
|---|---|
| <termo> | <definição em uma linha; cite sinônimos proibidos> |

### Agregados e invariantes
| Agregado | É dono de | Invariantes (o que nunca pode ser verdade) |
|---|---|---|
| <Agregado> | <dados/entidades internas> | <ex.: "não existe conta ativa sem titular"> |

### Value objects
| Value object | Regra que concentra | Usado em |
|---|---|---|
| <Email> | <formato, normalização, limite> | <agregados> |

### Estados e transições
| De | Para | Método | Condição | Proibido |
|---|---|---|---|---|
| <trial> | <active> | `activate(now)` | <pagamento confirmado> | <a partir de cancelled> |

### Operações (use cases)
| Operação | Agregado | Erros de domínio (`code`) |
|---|---|---|
| <Cancelar assinatura> | <Subscription> | `SUBSCRIPTION_ALREADY_CANCELLED` |

### Portas para outros módulos
| Direção | Porta | Tipo | Dono da regra |
|---|---|---|---|
| saída | <`BillingGateway.openCharge`> | síncrona (mesma transação) / evento pós-commit | <módulo> |
| entrada | <`AccountDirectory.findOwner`> | consulta | <este módulo> |

### Parâmetros (prazos e limites)
| Parâmetro | Valor inicial | Onde é lido |
|---|---|---|
| <`auth.email_token_ttl_minutes`> | <60> | <porta de parâmetros> |

### Decisões e dúvidas abertas
- <decisão tomada + motivo, ou pergunta ao humano>
```

## Critério de pronto

- Toda transição proibida da tabela vira teste que espera erro de domínio.
- Toda invariante tem um dono único (um agregado ou value object).
- Nenhuma porta de saída aponta para tabela de outro módulo.
- Nenhum prazo ou limite da tabela de parâmetros aparece como constante em use case.
