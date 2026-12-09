# Cobrança e assinatura

O provedor de pagamento é a verdade sobre o **dinheiro**; o seu banco é a verdade sobre o **acesso**. Todo o desenho serve para manter os dois de acordo, inclusive quando algo cai no meio.

## 1. Regras

1. **Dado de cartão nunca passa pelo sistema.** Checkout hospedado ou campos do provedor; o sistema guarda só o id do cliente e da assinatura no provedor. Tocar em número de cartão traz obrigação de certificação que não compensa.
2. **Provedor atrás de porta.** O domínio fala `Subscription` e seus estados; nomes de evento, status e SDK do fornecedor morrem no adaptador.
3. **O acesso segue o estado local da assinatura**, e esse estado só muda por webhook conferido ou por conciliação — nunca pela página de retorno do navegador, que o usuário pode abrir sem pagar ou fechar depois de pagar.
4. **Toda operação de pagamento é assíncrona e leva um id de operação de ponta a ponta**: a interface cria o id com a intenção, o backend descarta o repetido, e a chamada ao provedor leva chave de idempotência derivada desse id e a referência externa. Tempo esgotado é "resultado desconhecido", nunca falha — cadeia completa, tabelas e testes em [payment-idempotency.md](payment-idempotency.md).
5. **Dinheiro em inteiro, na menor unidade, com a moeda ao lado** (`{ amountCents: 4990, currency: 'BRL' }`). Ponto flutuante perde centavo.
6. **Prazos são parâmetro**: dias de teste, carência, retenção ([plans-and-limits.md](plans-and-limits.md)).
7. **Mudança de assinatura vai para a auditoria**, com a origem (usuário, webhook, conciliação, suporte).

## 2. Estados da assinatura

```
trialing ──► active ──► past_due ──► suspended ──► canceled
                │           │            │
                └───────────┴────────────┴──► canceled (pedido do cliente: vale até o fim do período pago)
```

| Estado | Acesso | Entra quando |
|---|---|---|
| `trialing` | Completo, conforme o plano em teste | Cadastro |
| `active` | Completo | Pagamento confirmado |
| `past_due` | Completo, com aviso (carência) | Cobrança falhou |
| `suspended` | Leitura e exportação; sem criar | Carência esgotada |
| `canceled` | Encerramento em etapas ([tenant-lifecycle.md](tenant-lifecycle.md)) | Pedido do cliente (ao fim do período) ou inadimplência prolongada |

A tabela resume o acesso; a escada completa (`grace`, `read_only`, `locked`, `closing`), com prazos e o que cada rota declara, está em [plan-strategy.md](plan-strategy.md) §4 e [plan-access.md](plan-access.md) §5. Fim de teste sem pagamento segue o destino escolhido lá (plano gratuito ou escada).

As transições são métodos do agregado (skill `domain-driven-design`); transição proibida (reativar assinatura cancelada sem novo pagamento) lança erro de domínio. Pagamento confirmado em `past_due` ou `suspended` volta a `active`. Quem decide o que cada estado permite é o domínio; a tabela acima é o ponto de partida a confirmar com o negócio.

## 3. Webhooks

1. **Assinatura conferida sobre o corpo bruto**, antes de qualquer leitura; falhou, 400 e nada é processado. A rota declara acesso `signature` ([authorization.md](authorization.md)).
2. **Idempotente pelo id do evento**: grave o id com restrição de unicidade **na mesma transação** do efeito. Evento repetido responde 2xx sem refazer.
3. **Fora de ordem é normal.** Trate o evento como aviso de que algo mudou: busque o estado atual no provedor, ou compare a data do evento com a última aplicada e ignore o mais antigo. Nunca regrida o estado por um evento atrasado.
4. **Responda rápido.** Grave o evento e confirme; efeito demorado (e-mail, nota fiscal) vai para outbox.
5. **Tipo desconhecido** é registrado e respondido com 2xx — 5xx faz o provedor reenviar para sempre.
6. **O tenant vem do registro local** ligado ao id do cliente no provedor, não de um campo livre do payload.

## 4. Conciliação

Webhook se perde. Uma rotina agendada compara assinaturas locais com as do provedor e corrige o estado local pela mesma lógica do webhook — é a "rotina de retomada" do pack de operações em etapas. Divergência encontrada é métrica e alerta: se cresce, há um defeito no caminho principal.

No porte pequeno, com cobrança manual, a conciliação é a conferência periódica de uma pessoa — documentada, e registrada na auditoria quando altera um estado.

## 5. Inadimplência

- **Carência antes de suspender**: cartão vencido não derruba a operação do cliente. Novas tentativas são do provedor; o sistema acompanha o estado.
- **Avisos por e-mail são efeito secundário**: falha no envio não muda o estado da assinatura.
- **Suspender não apaga nada.** O que acontece depois é o encerramento em etapas.
- **Estorno e contestação** também chegam por evento: decida no modelo de domínio o que fazem (em geral, voltam a `past_due`).

## 6. Mudança de plano e casos de borda

Decisões de produto que o código não pode inventar — pergunte e registre no modelo de domínio:

| Situação | O que decidir |
|---|---|
| Troca de plano | Vale na hora, com valor proporcional, ou na renovação? Rebaixamento costuma valer na renovação ([plans-and-limits.md](plans-and-limits.md), regra do excedente) |
| Cobrança por assento | A quantidade cobrada segue os vínculos ativos: adicionar membro atualiza o provedor na mesma operação em etapas; convite pendente conta ou não? |
| Crédito e cupom | São dado do provedor ou do sistema? Um só dono; validade e uso único conferidos no servidor |
| Pausa | Existe o estado `paused` (sem cobrança, sem acesso, dados mantidos)? Por quanto tempo? |
| Reembolso | Quem pode pedir, até quando, e o que acontece com o acesso |
| Contestação e alerta de fraude | Evento do provedor suspende o acesso na hora ou abre análise? |
| Imposto | Quem calcula (provedor, fornecedor fiscal) e onde ficam os dados fiscais do cliente |

Regras que não dependem da decisão:

- **Autoatendimento primeiro**: trocar cartão, ver faturas e cancelar pelo portal do provedor ou por tela própria — cancelamento difícil gera contestação.
- **Dados do cliente no provedor são cópia**: nome, e-mail de cobrança e documento têm dono local e são sincronizados por operação em etapas; alteração feita direto no painel do provedor volta por webhook.
- **Mudança de quantidade ou de plano usa chave de idempotência** como qualquer outra chamada ao provedor.

## 7. Nota fiscal

Emitir nota é **outro** efeito externo, com fornecedor próprio atrás de porta própria.

- Acontece **depois** do pagamento confirmado, de forma assíncrona; falha na emissão não desfaz a cobrança nem o acesso.
- Tem estado, chave de idempotência (o id do pagamento) e retomada próprios — nota duplicada é problema fiscal.
- Dados fiscais do cliente (razão social, documento, endereço) são dado pessoal ou empresarial: fora do log ([audit-and-privacy.md](audit-and-privacy.md)).
- Notas emitidas têm prazo legal de guarda que **sobrevive** à exclusão do tenant ([tenant-lifecycle.md](tenant-lifecycle.md)).

## 8. Dose

| Porte | Mínimo |
|---|---|
| Pequeno | Assinatura como agregado com estados; mudança manual por ação administrativa auditada, ou link de pagamento do provedor |
| Médio | Checkout hospedado, webhooks idempotentes, carência, conciliação agendada |
| Escala | + cobrança por uso (medição idempotente), nota fiscal automática, alerta de divergência, plano de troca de provedor |

## 9. Testes

- **Webhook repetido**: o mesmo evento duas vezes; o estado muda uma vez, um registro de auditoria.
- **Fora de ordem**: "pagamento falhou" antigo chega depois de "pago"; a assinatura continua `active`.
- **Assinatura inválida**: 400, nenhum evento gravado, estado intacto.
- **Vizinho**: evento do cliente A não altera a assinatura do tenant B.
- **Queda**: o processo morre depois de criar a assinatura no provedor e antes de gravar; a retomada conclui sem cobrar duas vezes.
- **Id de operação repetido**: mesmo id duas vezes gera uma operação e uma cobrança; com corpo diferente é recusado ([payment-idempotency.md](payment-idempotency.md)).
- **Carência**: um dia antes, no dia e um dia depois do prazo (relógio por porta).
- **Página de retorno**: abrir a URL de sucesso sem pagamento não libera acesso.
- **Assentos**: adicionar e remover membro altera a quantidade cobrada uma vez; a queda entre gravar o vínculo e avisar o provedor é concluída pela retomada.

## 10. Revisão (achados graves)

- Acesso liberado por parâmetro de URL ou chamada do navegador.
- Webhook sem conferência de assinatura ou sem deduplicação pelo id do evento.
- Estado sobrescrito pelo conteúdo do evento sem conferir ordem.
- Chamada ao provedor dentro de transação de banco aberta, ou sem chave de idempotência.
- Rota de pagamento sem id de operação vindo da interface, ou chamada ao provedor sem referência externa.
- Valor monetário em ponto flutuante.
- Status ou tipo do fornecedor circulando no domínio.
- Emissão de nota bloqueando a ativação do acesso.
