# Estratégia de planos: entrada, vigência, expiração e versões

Como o cliente entra (teste, gratuito), o que acontece quando o prazo acaba, por quanto tempo cada coisa vale e como mudar preço e conteúdo de um plano sem quebrar quem já paga. São decisões de **produto** — o código não inventa: pergunte (§1), registre pelo template (§7) e implemente como dado.

O que cada plano libera e como isso chega às rotas está em [plan-access.md](plan-access.md); conceitos de direito, limite e cota, em [plans-and-limits.md](plans-and-limits.md); estados da assinatura e cobrança, em [billing.md](billing.md).

## 1. Antes de implementar, pergunte

- **Como o cliente entra?** Teste gratuito (com ou sem cartão), plano gratuito permanente, os dois, ou só pago?
- **Quando o teste acaba sem pagamento, para onde a conta vai?** Plano gratuito, bloqueio ou exclusão — e em quanto tempo?
- **Quando o pagamento falha ou o cliente cancela**, o que continua funcionando e por quanto tempo?
- **Quanto custa manter uma conta que não paga?** (armazenamento, envio, IA.) É o que decide se existe plano gratuito.
- **Ao mudar preço ou conteúdo de um plano**, quem já assina mantém o antigo? Até quando?
- **Existe plano sob medida** para cliente com contrato?

## 2. Modelo de entrada

| Modelo | Como funciona | Quando faz sentido | O que exige do sistema |
|---|---|---|---|
| **Teste sem cartão** | Acesso ao plano pago por N dias; sem pagamento, segue o §3 | Produto que se prova no uso; venda sem atrito | Defesa contra abuso de cadastro; destino claro no fim |
| **Teste com cartão** | Cartão no cadastro; cobra ao fim do prazo se não cancelar | Recurso caro por conta; público que já decidiu comprar | Aviso antes da primeira cobrança; cancelamento fácil |
| **Gratuito permanente** | Plano de preço zero, com limites baixos | Custo por conta gratuita próximo de zero e caminho natural para o pago | Limites e cotas firmes; plano gratuito é um plano como outro |
| **Teste reverso** | Começa no plano pago por N dias e **cai no gratuito** | Quer a base do gratuito e a conversão do teste | Rebaixamento automático com regra de excedente (§4) |
| **Só pago** | Sem teste; demonstração ou garantia de reembolso | Venda consultiva, contrato | Regra de reembolso no domínio |

Regras em qualquer modelo:

1. **O tenant sempre tem exatamente uma assinatura**, apontando para uma versão de plano. Gratuito é um plano de preço zero, não a ausência de plano — assim o código nunca trata "sem plano" como caso especial.
2. **O teste é um estado da assinatura** (`trialing`) sobre um plano de verdade, não um plano chamado "trial": o cliente testa exatamente o que vai comprar.
3. **A data de fim do teste é gravada no cadastro**, calculada do parâmetro `trial_days` naquele momento; mudar o parâmetro não altera testes em curso.
4. **Um teste por cliente**, com a regra do que identifica "o mesmo cliente" definida no domínio ([tenant-lifecycle.md](tenant-lifecycle.md)).
5. **Prorrogar o teste é ação auditada**, com motivo e nova data — nunca edição direta no banco.
6. **Avisos antes do fim** (ex.: 7, 3 e 1 dia) são parâmetros e efeito secundário: falha no envio não muda a data.
7. **Assinar durante o teste**: decida se o período pago começa na hora ou ao fim do teste, e registre.

## 3. Fim do teste sem pagamento: três destinos

| Destino | O cliente percebe | Escolha quando | Cuidado |
|---|---|---|---|
| **Plano gratuito** | Continua usando, com menos | Existe gratuito sustentável | O excedente: o que ele criou acima do limite gratuito (§4) |
| **Bloqueio** | Vê os dados, não cria; depois só paga ou exporta | B2B sem gratuito; custo relevante por conta | Precisa conseguir pagar e exportar em qualquer nível |
| **Exclusão** | Conta removida depois de aviso e retenção | Dado sensível que não deve ficar parado; custo alto de guarda | Nunca direto: sempre passa pelo bloqueio, com prazo e aviso |

**Não existe exclusão imediata.** Mesmo quando o destino é excluir, a conta desce a escada do §4 e termina no encerramento em etapas de [tenant-lifecycle.md](tenant-lifecycle.md). Ponto de partida quando o negócio não tem preferência: sem gratuito → bloqueio; com gratuito → rebaixamento.

## 4. Conta expirada: a escada de acesso

Inadimplência, teste vencido e cancelamento descem a mesma escada. O **nível de acesso** é derivado do estado da assinatura e das datas gravadas, em um só lugar do domínio, com relógio por porta — rota nenhuma decide sozinha.

| Nível | O que funciona | Estado da assinatura | Entra quando |
|---|---|---|---|
| `full` | Tudo o que o plano inclui | `trialing`, `active` | — |
| `grace` | Tudo, com aviso na interface | `past_due` | Cobrança falhou |
| `read_only` | Ler, exportar, pagar, gerenciar a conta; nada de criar ou alterar | `suspended` | Carência esgotada, ou teste vencido com destino bloqueio |
| `locked` | Só pagar, exportar e gerenciar a conta | `suspended` há mais de `read_only_days` | Prazo de leitura esgotado |
| `closing` | Nada; encerramento em etapas | `canceled` | Prazo de bloqueio esgotado |

Cada prazo (`grace_days`, `read_only_days`, `locked_days`, retenção) é parâmetro com faixa. Como cada rota sabe se é leitura, escrita ou conta: declaração `effect` de [plan-access.md](plan-access.md).

Regras:

1. **Pagar e exportar funcionam em todos os níveis antes da exclusão.** Bloquear a tela de pagamento junto com o resto é o erro mais caro desta lista.
2. **Pagamento confirmado restaura o nível `full` na hora**, com tudo como estava: bloqueio não apaga, não desfaz configuração, não remove membros.
3. **O nível vale para tudo o que age em nome do tenant**: jobs agendados, automações, chaves de API, webhooks de saída e integrações param de escrever junto com a interface. Job que continua enviando e-mail de uma conta bloqueada é custo e incidente.
4. **Cancelamento a pedido vale até o fim do período pago**; depois segue o destino escolhido (gratuito ou escada).
5. **Rebaixamento com excedente**: acima do limite do novo plano, o tenant fica impedido de **criar**; o que existe continua legível. Se o excedente deve ser arquivado, ou se o cliente escolhe o que mantém ativo, é decisão de produto — registre.
6. **Cada descida é transição auditada** e avisada ao dono do tenant com antecedência; a rotina agendada que executa as descidas é idempotente (skill `software-architecture`, pack `multi-step-operations.md`).

## 5. Vigência

Tudo o que tem prazo guarda **início e fim como instantes** (UTC), e o domínio pergunta "vale agora?" recebendo o relógio por porta.

| O que tem vigência | Campos | Regra |
|---|---|---|
| Período da assinatura | `current_period_start`, `current_period_end` | Renovação vem do webhook do provedor, não do relógio local; o relógio local só decide carência e escada |
| Teste | `trial_ends_at` | Gravado no cadastro (§2) |
| Mudança agendada | `pending_plan_version_id`, `pending_effective_at` | Subida de plano vale na hora, com valor proporcional; descida vale na renovação — ponto de partida a confirmar |
| Janela de venda da versão | `available_from`, `available_until` | Fora da janela a versão não é vendida, mas continua **honrada** para quem a assinou |
| Ajuste por tenant | `valid_from`, `valid_until` | Validade obrigatória; ajuste eterno é plano sob medida (§6) |
| Cota | Ciclo de cobrança do tenant | Zera na virada do ciclo, não do mês do calendário — em plano anual, defina se a cota é mensal ou anual |

- **Preço travado durante o período pago**: plano anual não muda de preço nem de conteúdo no meio do ano.
- **Borda testada**: um instante antes, no instante e um depois de cada fim de vigência.
- **Fuso só na apresentação** (aviso "seu teste acaba amanhã"); a regra usa o instante.

## 6. Versionamento de planos

Preço e conteúdo vão mudar. A pergunta é se a mudança é um registro novo ou uma edição que altera, em silêncio, o contrato de quem já paga.

**Plano** é a identidade estável (`pro`); **versão do plano** é o que foi vendido: preço, intervalo, direitos, limites e cotas. A assinatura aponta para a **versão**.

| Estado da versão | Significa |
|---|---|
| `draft` | Em edição; ninguém assina |
| `published` | À venda, dentro da janela; **imutável** |
| `retired` | Fora de venda; segue valendo para quem assinou, até migrar |

Cria versão nova: qualquer mudança de preço, intervalo, direito, limite ou cota. Não cria: nome de exibição, descrição, ordem na página de preços.

O que fazer com quem já assina — escolha por mudança, e registre:

| Política | Como funciona | Use quando |
|---|---|---|
| **Manter** | Fica na versão antiga enquanto a assinatura durar | Mudança para pior; promessa comercial de preço |
| **Manter até renovar** | Passa para a versão nova na próxima renovação, com aviso prévio | Reajuste de preço |
| **Migrar com aviso** | Data marcada; todos passam juntos | Encerrar uma versão cara de manter |
| **Migrar na hora** | Todos passam imediatamente | Só mudança **para melhor** (mais direito, mesmo preço) |

Regras:

1. **Mudança para pior nunca vale dentro do período já pago**, e sempre com aviso prévio. O prazo do aviso é parâmetro; o mínimo vem do contrato e da lei de consumo — confirme com o negócio.
2. **Migração é operação em etapas** sobre um conjunto de tenants: registrada, retomável, auditada por tenant, com a versão de origem guardada para desfazer.
3. **Versão antiga tem custo.** Meça tenants por versão; versão `retired` sem assinante é arquivada. Limite quantas versões vivas o produto aceita manter.
4. **Chave de funcionalidade é estável**: nunca renomeada nem reutilizada para outra coisa. Funcionalidade retirada do produto é aposentada no catálogo depois de migrados os planos que a incluíam.
5. **Preço no provedor de cobrança é objeto novo**, ligado à versão local; preço existente não é editado.
6. **Desconto e cupom não são versão**: mudam o valor cobrado, não o conteúdo.
7. **Plano sob medida é uma versão privada**, visível só para aquele tenant — não uma pilha de ajustes sem validade.
8. **A página de preços lê o mesmo catálogo** que o servidor usa para liberar: o que se anuncia e o que se entrega não divergem.
9. **Histórico de versões por assinatura** (qual versão valeu em qual período) fica guardado: é o que responde uma contestação de cobrança.

## 7. Template — Estratégia de planos

Cole no plano do projeto ou no modelo de domínio; cada linha "a decidir" leva a data ou o evento que força a decisão.

```markdown
### Estratégia de planos

**Modelo de entrada:** <teste sem cartão | teste com cartão | gratuito permanente | teste reverso | só pago>
**Teste:** <N> dias (`trial_days`, faixa <a–b>) · avisos em D-<...> · um teste por <e-mail verificado | domínio | meio de pagamento>
**Fim do teste sem pagamento:** <plano gratuito | bloqueio | exclusão após bloqueio>
**Assinar durante o teste:** <período pago começa na hora | ao fim do teste>

| Nível de acesso | Entra quando | Dura (parâmetro) | Aviso ao dono |
|---|---|---|---|
| grace | Cobrança falhou | <N> dias (`grace_days`) | <quando> |
| read_only | Carência esgotada / teste vencido | <N> dias (`read_only_days`) | <quando> |
| locked | Leitura esgotada | <N> dias (`locked_days`) | <quando> |
| closing | Bloqueio esgotado | Retenção <N> dias | <quando> |

**Cancelamento a pedido:** vale até o fim do período pago; depois → <gratuito | escada>
**Excedente ao rebaixar:** <bloqueia criar, mantém leitura | arquiva o excedente | cliente escolhe o que fica ativo>
**Troca de plano:** subida <na hora, proporcional | na renovação> · descida <na renovação | na hora>
**Cota:** zera <no ciclo de cobrança | no mês do calendário>; em plano anual: <mensal | anual>

| Mudança de plano | Política para quem já assina | Aviso prévio |
|---|---|---|
| Aumento de preço | <manter | manter até renovar | migrar com aviso> | <N> dias |
| Redução de direito ou limite | <...> | <N> dias |
| Mais direito, mesmo preço | <migrar na hora | versão nova só para novos> | — |

**Versões vivas aceitas por plano:** <N> · **Plano sob medida:** <não há | versão privada por contrato>
```

## 8. Dose

| Porte | Mínimo |
|---|---|
| Pequeno | Três decisões escritas em uma linha cada: como o cliente entra, o que acontece no fim do teste e o que acontece com quem não paga. Dois níveis (`full`, `read_only`) trocados por ação administrativa auditada. Versão de plano só quando existir plano pago vendido — até lá, sem catálogo |
| Médio | Catálogo de versões no banco; escada completa executada por rotina agendada; avisos; mudança agendada; migração por rotina |
| Escala | + versão privada por contrato; métrica de tenants por versão; migração com ensaio e reversão; histórico de versões exportável |

## 9. Testes

- **Fim do teste** (relógio por porta): um instante antes, no instante e depois — o nível muda só depois, uma vez, com um registro de auditoria.
- **Escada**: cada descida no prazo certo; rodar a rotina duas vezes não desce dois degraus.
- **Pagar e exportar** respondem em `read_only` e `locked`; criar é recusado com `SUBSCRIPTION_READ_ONLY` ou `SUBSCRIPTION_LOCKED` e nada é gravado.
- **Reativação**: pagamento em `locked` devolve `full`, com dados, membros e configuração idênticos.
- **Job e chave de API** de tenant em `read_only` não escrevem.
- **Versão publicada**: tentativa de alterar preço ou direito é recusada (`PLAN_VERSION_IMMUTABLE`) e a versão fica idêntica.
- **Versão nova não afeta assinante da antiga**: dois tenants no mesmo plano, em versões diferentes, recebem direitos diferentes.
- **Descida agendada**: antes da data vale o plano atual; na renovação vale o novo; o excedente não cria e continua legível.
- **Migração**: interrompida no meio, a retomada conclui sem migrar ninguém duas vezes; cada tenant tem o registro de origem e destino.
- **Segundo teste do mesmo cliente** é recusado com código próprio e nenhum tenant é criado.

## 10. Revisão (achados graves)

- Versão de plano publicada editada no lugar, ou assinatura apontando para o plano e não para a versão.
- "Trial" modelado como plano, ou tenant sem assinatura tratado como caso especial.
- Fim de teste ou de carência calculado na leitura a partir do parâmetro atual, em vez da data gravada.
- Exclusão de dados disparada direto pelo fim do teste ou pela falha de cobrança.
- Tela de pagamento ou exportação inacessível para conta bloqueada.
- Bloqueio aplicado só na interface, ou job, automação e chave de API ignorando o nível de acesso.
- Mudança para pior aplicada dentro do período pago ou sem aviso.
- Ajuste por tenant sem validade; página de preços com valores escritos à mão.
