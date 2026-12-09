---
name: saas
description: >-
  Padrões da Nuxstep para construir SaaS multi-tenant (vários clientes no mesmo
  sistema): isolamento de dados por tenant, identidade e autorização (própria,
  serviço gerenciado ou IdP auto-hospedado), planos e limites como dado,
  estratégia de planos (teste gratuito, conta expirada, vigência, versões),
  acesso por plano marcado em cada rota, cobrança, auditoria, logs sem dado
  pessoal, padrão de criptografia e de testes de segurança e ciclo de vida do
  cliente — na dose do porte do projeto. Use ao iniciar ou desenhar um SaaS e
  ao criar ou revisar código que toque tenant, login, permissão, plano,
  assinatura ou webhook de pagamento — também em pedidos implícitos como
  "quero criar um SaaS", "sistema para várias empresas", "cada cliente só vê
  os próprios dados", "Cognito, Keycloak ou login na mão?", "bloqueia quem não
  pagou", "o que acontece quando o trial acaba?", "vamos aumentar o preço do
  plano", "essa função é só do plano pro" ou "cria os planos free e pro".
license: Proprietary
metadata:
  globs: "**/tenant*/**,**/auth/**,**/billing/**,**/subscription*/**,**/plans/**,**/audit/**"
  category: architecture
  visibility: "public"
---

# SaaS Multi-tenant

Num SaaS, vários clientes (**tenants**) dividem o mesmo sistema. O defeito que mata o produto é específico desse modelo: um cliente ver, alterar ou pagar pelo dado de outro. Esta skill reúne o que é próprio de SaaS e **aponta** para a skill dona do que é geral (arquitetura, domínio, testes) — não repete.

Duas coisas se separam aqui: os **princípios** (§3) valem em qualquer porte e em qualquer escolha de fornecedor; a **forma de cumprir** cada um (§2) muda com o porte e com as decisões do projeto. Leia só o que a tarefa pede (§4) e responda na medida do pedido (§5): esta skill é grande, e despejá-la inteira num projeto pequeno é o erro mais comum ao usá-la.

## 1. Antes de desenhar, pergunte

Pedido de SaaS costuma chegar sem estas respostas, e cada uma muda o desenho:

- **Quem é o tenant?** Empresa com vários usuários (B2B) ou a própria pessoa (B2C)? Um usuário pode pertencer a mais de um tenant?
- **Há dinheiro?** Cobrança recorrente, por assento, por uso, ou manual por enquanto?
- **Como o cliente entra e o que acontece quando o prazo acaba?** Teste, plano gratuito ou só pago; conta vencida vai para o gratuito, é bloqueada ou excluída — e em quanto tempo?
- **Que dado os clientes guardam?** Dado pessoal de terceiros, sensível (saúde, financeiro) ou regulado?
- **Algum cliente exige isolamento por contrato** (banco próprio, região, SSO corporativo) ou alguma certificação?
- **Quem opera?** Existe time para manter um serviço de identidade ou banco por cliente, ou é uma pessoa só?
- **Quantos tenants em 12 meses** e de que tamanho? Dez empresas grandes e dez mil contas pequenas pedem desenhos diferentes.

## 2. Dose por porte

Classifique o porte pela skill `software-architecture` (pack `project-sizing.md`): vale o sinal de **risco** mais alto, não a média. Em SaaS os perfis costumam ser:

- **Pequeno (validação)** — poucos tenants, sem dado sensível, cobrança manual ou ainda inexistente; descartável se a ideia não vingar.
- **Médio (produto)** — clientes pagando de forma recorrente, dado de negócio de terceiros.
- **Escala (contrato)** — SLA ou contrato, dado sensível ou regulado, cliente corporativo, muitos tenants.

| Tema | Pequeno | Médio | Escala |
|---|---|---|---|
| Isolamento | `tenant_id` em toda tabela + filtro no repositório + teste do vizinho | + segunda barreira no banco (RLS) e chave estrangeira composta | + RLS obrigatória; banco ou schema próprio para quem tem contrato |
| Identidade | Terceirizada — não escreva login | Terceirizada ou IdP auto-hospedado; própria só com ADR | + SSO por tenant, MFA obrigatório para administradores |
| Autorização | Nega por padrão; papéis fixos por vínculo (dono, membro) | + permissões por capacidade e teste de inventário de rotas | + papéis por tenant ou motor de política; matriz testada |
| Planos e limites | Mapa de direitos em um arquivo, lido por porta | Catálogo no banco com faixa; limite conferido no servidor | + exceção por contrato, medição de uso, limite de taxa por tenant |
| Estratégia de planos | Três decisões escritas (entrada, fim do teste, quem não paga); sem catálogo | Versões no banco; escada de expiração automática; mudança agendada | + plano sob medida como versão privada; migração ensaiada |
| Acesso por plano | Só se houver plano pago: funcionalidade declarada na rota e guard único | + inventário e matriz rota × plano gerada no CI | + teste gerado da matriz; versão imutável no banco |
| Cobrança | Manual ou link do provedor; estado da assinatura no banco | Checkout hospedado + webhook idempotente + carência | + cobrança por uso, nota fiscal automática, conciliação diária |
| Auditoria | Tabela só de inclusão para ações sensíveis, na mesma transação | + tela para o administrador do tenant; acesso de suporte registrado | + cadeia de hashes, retenção e exportação da trilha |
| Ciclo de vida | Cancelar bloqueia o acesso; exclusão manual documentada | Encerramento em etapas + exportação pelo próprio cliente | + retenção por contrato e exclusão com comprovante |
| Criptografia (§6) | Lista permitida; TLS 1.3 (híbrido onde a plataforma já oferece) | + campo sensível cifrado na aplicação; inventário criptográfico | + chave por tenant; rotação ensaiada |
| Operação | Backup com restauração testada, ambiente separado de produção e captura de erros; `tenantId` nos logs; ações da equipe por roteiro escrito | + console interno auditado; painel por plano; alerta de tenant quente | + custo por tenant, objetivos por plano, restauração individual ensaiada |
| Testes de segurança (§6) | Suíte própria + segredo no diff + auditoria de dependências, em todo PR | + análise estática, imagem e infraestrutura; varredura dinâmica e fuzzing semanais | + varredura ativa, agente de IA e pentest externo, em ambiente descartável |

Logs sem dado pessoal e erro com código (§3) não têm coluna: custam o mesmo em qualquer porte. A coluna **Escala** corresponde a `Rigor do projeto: strict` — [strict-mode.md](references/strict-mode.md).

### Porte pequeno: o primeiro dia cabe em uma página

Num projeto em validação, a lista do primeiro dia é esta — e só esta:

1. `tenant_id` em toda tabela, filtro no repositório e teste com um segundo tenant.
2. Login terceirizado; o tenant vem do vínculo conferido no servidor.
3. Guard global que nega por padrão; papéis fixos (dono, membro).
4. Situação de pagamento como estado no banco, com a alteração auditada — mesmo com cobrança manual.
5. Log só com ids e códigos; erro com código próprio.
6. Backup com restauração testada, ambiente separado de produção e captura de erros (skills da nuvem, do banco e de observabilidade).
7. No PR: testes de isolamento, segredo no diff e auditoria de dependências.
8. As decisões em uma página, pelo **template curto** de [decisions-template.md](references/decisions-template.md).

Todo o resto vai para uma lista **"depois"**, uma linha por item, com o gatilho que faz entrar (primeiro pagamento automático, primeiro dado sensível, primeiro contrato). No porte pequeno **não abra nem proponha**: catálogo e versão de plano, matriz de acesso por plano, cadeia de idempotência de pagamento (sem pagamento online), console interno, inventário criptográfico, exceções pós-quânticas, catálogo de parâmetros no banco, as camadas de teste além das três do item 7. Se o risco pedir um desses (dado sensível, dinheiro automático), o projeto não é pequeno — reclassifique em vez de acrescentar.

## 3. Princípios (qualquer porte, qualquer fornecedor)

**Isolamento**

1. **O tenant vem da identidade verificada, nunca do pedido.** Id de tenant em body, query ou header é ignorado; subdomínio ou seletor apenas *escolhe* entre os tenants de que o usuário é membro, e o servidor confere o vínculo.
2. **Todo acesso a dado leva o tenant.** O repositório recebe o tenant em todo método — inclusive busca por id, alteração e exclusão. Id de outro recurso vindo no payload (`projectId` ao criar tarefa) é conferido no mesmo tenant. O mesmo vale fora do banco: cache, arquivos, jobs, busca, exportação.
3. **Recurso de outro tenant responde 404, idêntico ao inexistente.** 403 confirma que o recurso existe. 403 fica para quem é do tenant e não tem permissão.

**Acesso**

4. **Nega por padrão.** Rota sem declaração de acesso é bloqueada por um guard global; rota pública é exceção nomeada.
5. **Pergunte pela capacidade, nunca pelo rótulo.** `can('invoice.cancel')` e `entitlements.allows('export')`, nunca `role === 'admin'` nem `plan === 'pro'` — o rótulo muda, a pergunta fica. O papel pertence ao vínculo usuário×tenant, não ao usuário.
6. **Toda rota diz o que exige do plano.** Além do acesso, declara o efeito (leitura, escrita ou conta) e a funcionalidade do catálogo; a relação rota × plano é derivada disso e do catálogo, nunca mantida à mão.
7. **A identidade diz quem é; o sistema decide o que pode.** Mesmo com login terceirizado, o vínculo com o tenant, as permissões e a auditoria são do seu domínio.

**Confiabilidade**

8. **Operação em etapas sobrevive à queda.** Cadastro que cria usuário e tenant, checkout, webhook, cancelamento, exportação e exclusão respondem "e se cair aqui?" — regras na skill `software-architecture`, pack `multi-step-operations.md`. Pagamento é sempre assíncrono e leva um id de operação criado pela interface: o backend descarta o repetido, e a chamada ao gateway leva chave derivada desse id.
9. **Um 500 é sempre bug.** Todo erro esperado tem código estável próprio, e toda resposta de erro traz um código de suporte que localiza o pedido no log.
10. **Uma regra, um lugar.** O domínio aplica, o DTO confere só a forma, o banco é rede de segurança (skill `domain-driven-design`).
11. **Prazo, limite e direito de plano são dado.** Lidos por porta; em produto, de um catálogo cuja faixa permitida nenhuma rota altera.
12. **Plano vendido não muda; conta vencida não some.** Mudar preço ou conteúdo cria versão nova, e a assinatura aponta para a versão. Teste vencido e inadimplência descem uma escada com prazos — leitura, bloqueio, encerramento — em que pagar e exportar sempre funcionam.
13. **Fornecedor só atrás de porta.** Pagamento, nota fiscal, e-mail, arquivos, criptografia, log — e também o provedor de identidade: o domínio conhece `userId` e `tenantId`, não o formato das claims.

**Prova e privacidade**

14. **Dado pessoal fora do log por construção.** O logger aceita só ids, códigos, contagens e durações; não depende de alguém lembrar de mascarar.
15. **Ação sensível deixa prova.** Trilha de auditoria só de inclusão, gravada na mesma transação da mudança — sem registro, sem mudança.

**Defesa**

16. **Criptografia só da lista permitida, resistente a quântico por padrão.** Algoritmo, modo e parâmetro vêm da skill `cryptography`; clássico assimétrico sozinho é exceção registrada, e todo cifrado carrega algoritmo e versão da chave para poder ser trocado.
17. **Ataque o próprio sistema antes dos outros.** Suíte própria de segurança em todo PR — isolamento, permissão, enumeração — porque varredura genérica não conhece a regra do negócio; achado externo vira teste antes da correção (skill `security-testing`).
18. **Contorno é dívida registrada**, e padrão novo entra na documentação do projeto na mesma entrega.

## 4. O que ler para cada tarefa

Abra **só os packs da linha** da tarefa; os demais ficam fechados. Skill citada por nome só é aberta quando a tarefa é da área dela. `strict-mode.md` só em projeto `strict`; packs `*-tests.md` só ao escrever aqueles testes.

| Tarefa | Leia |
|---|---|
| Iniciar SaaS de porte pequeno | [decisions-template.md](references/decisions-template.md) (template curto) — e mais nada |
| Iniciar ou redesenhar SaaS de porte médio ou escala | [decisions-template.md](references/decisions-template.md) + o pack de cada decisão ainda em aberto |
| Tabela, repositório, job, cache, upload, domínio do cliente | [tenancy.md](references/tenancy.md) |
| Login, sessão, SSO, escolha de provedor | [identity.md](references/identity.md) |
| Rota, papel, permissão, acesso de suporte, chave de API | [authorization.md](references/authorization.md) |
| Regra que depende de plano, limite, cota, prazo ou configuração do cliente | [plans-and-limits.md](references/plans-and-limits.md) |
| Teste gratuito, plano gratuito, quem não paga, mudança de preço ou de conteúdo de plano | [plan-strategy.md](references/plan-strategy.md) |
| Funcionalidade paga numa rota, catálogo de planos, matriz rota × plano | [plan-access.md](references/plan-access.md) |
| Assinatura, webhook, inadimplência, nota fiscal | [billing.md](references/billing.md) |
| Rota ou worker que cobra, assina, reembolsa ou cancela | [payment-idempotency.md](references/payment-idempotency.md) |
| Cadastro, convite, cancelamento, exportação, exclusão | [tenant-lifecycle.md](references/tenant-lifecycle.md) |
| Ação sensível, qualquer log | [audit-and-privacy.md](references/audit-and-privacy.md) |
| Formato de erro, idempotência na borda, paginação | [api-contract.md](references/api-contract.md) |
| Ferramenta interna, painel por tenant, promessa em contrato | [operations.md](references/operations.md) |
| CI de segurança, cifra de dado de cliente, pentest | [security-baseline.md](references/security-baseline.md) |
| Revisar código | Nenhum pack de início: use o §3 como checklist e abra um pack só para conferir um achado |

Decisão cara de reverter (modelo de isolamento, identidade, provedor de pagamento) vira ADR. O produto concreto de cada categoria vem da tool MCP `get_approved_stack`, quando disponível; sem ela, registre a escolha em ADR.

## 5. Ao responder

- **Na medida do pedido.** Entregue o que foi perguntado, no tamanho que o porte pede: o desenho de um projeto em validação cabe em uma ou duas páginas. Preencha só as linhas do template que o projeto usa e não empilhe templates.
- **Separe "agora" de "depois".** O que não entra agora vira uma linha com gatilho, não uma seção detalhada.
- **O leitor não tem esta skill.** Documento para o time não cita pack, número de seção nem nome de skill; diz a regra em uma frase, com o motivo.
- **Recomendação sobre um tema lembra o vizinho que o risco liga**, em uma linha: dado sensível → segunda barreira no banco; dinheiro automático → webhook conferido.
- **Ao revisar código**: leia primeiro o que o código faz de fato (função vazia, rota que nunca casa, dado desatualizado no token) e só depois aplique os princípios. A correção proposta **cabe no PR** — mantém a estrutura existente e muda o mínimo que fecha o achado. Reestruturação (camadas, portas, novos módulos) é sugestão separada, em uma linha. Caber no PR limita o **tamanho da correção, não a gravidade do achado**: rota sem acesso declarado e limite conferido fora da gravação continuam achados, com a correção mínima no código proposto (guard na rota, contagem e gravação na mesma transação) — nunca rebaixados a "depois" nem a suposição. Convenção desta skill que o projeto ainda não adota (código de suporte, matriz, catálogo) entra como sugerido, não como achado grave.

## 6. Segurança: padrão e sugerido

O como é das skills `cryptography` e `security-testing`; aqui fica o que entra em um SaaS de cada uma. **P** = padrão (o agente aplica; sair dele é decisão do projeto, registrada) · **S** = sugerido (entra se o projeto quiser) · **—** = não se aplica. Tabela completa, com as 18 camadas de teste e os grupos da suíte própria, em [security-baseline.md](references/security-baseline.md).

| Item | Pequeno | Médio | Escala |
|---|---|---|---|
| Só algoritmo da lista permitida; token aleatório guardado como hash; Argon2id se guardar senha | P | P | P |
| TLS 1.3 com troca de chaves híbrida pós-quântica na borda | P onde a plataforma oferece | P | P |
| Clássico assimétrico (RSA, curva elíptica) só como exceção registrada | P | P | P |
| Inventário criptográfico; campo sensível cifrado e amarrado ao tenant | S | P | P |
| Chave por tenant; rotação ensaiada; assinatura pós-quântica em token próprio | — | S | P |
| Suíte própria de segurança (isolamento, permissão, enumeração) em todo PR | P | P | P |
| Segredo no diff; auditoria de dependências; alertas de dependência | P | P | P |
| Análise estática; procedência de pacotes; varredura de infraestrutura; segredo no histórico | S | P | P |
| Varredura de imagem; varredura dinâmica passiva e fuzzing de API semanais | — | P | P |
| Inventário de componentes (SBOM) | — | S | P |
| Varredura ativa, fuzzing profundo, agente de IA e pentest externo, em ambiente descartável | — | S | P |

## 7. O que mora em outra skill

| Assunto | Onde |
|---|---|
| Camadas, portas, ADR, porte, operações em etapas | `software-architecture` |
| Agregados, estados, uma regra em um lugar, fronteira entre módulos | `domain-driven-design` |
| Desenho de casos de teste, dublês, estratégia | `tdd` |
| Algoritmos permitidos, senhas, postura pós-quântica, cifra de campo, inventário criptográfico | `cryptography` |
| Camadas de teste de segurança, suíte própria, varredura ativa e pentest | `security-testing` |
| RLS, migrations e índices | `postgresql`, `supabase` |
| Guard, módulo de auth e validação na stack | skill do framework (ex.: `nestjs`, pack `auth.md`) |
| Workflows de CI, snippets de varredura, deploy por ambiente | `github-actions` |
| Segredos e chaves | `hashicorp-vault` e a skill da nuvem |
| Métricas, alertas e painéis | `prometheus`, `grafana` |
| Hospedagem, custo, backup e ambientes | skill da nuvem (`azure`, `aws`, ...) e do banco |

## 8. Testes

Siga a skill `tdd`. O que SaaS acrescenta:

- **Vizinho em toda operação com id** — segundo registro de outro tenant no arranjo; a recusa responde o mesmo código do inexistente e o vizinho fica idêntico (exemplo em [tenancy.md](references/tenancy.md)).
- **Inventário de rotas** — um teste lista as rotas e falha se alguma não declara acesso ou se a lista de públicas mudou ([authorization.md](references/authorization.md)).
- **Limite de plano em N−1, N e N+1**, e a recusa confere que nada foi gravado.
- **Acesso por plano nos dois sentidos** — plano sem a funcionalidade recusa sem gravar, plano com ela aceita; conta em somente leitura não escreve, mas paga e exporta ([plan-access.md](references/plan-access.md)).
- **Prazos na borda, com relógio por porta** — um instante antes, no instante e depois do fim do teste e de cada degrau da conta expirada ([plan-strategy.md](references/plan-strategy.md)).
- **Webhook repetido e fora de ordem** não duplica nem regride o estado ([billing.md](references/billing.md)).
- **Pagamento com o mesmo id de operação duas vezes** gera uma operação e uma cobrança; tempo esgotado no gateway é retomado com a mesma chave ([payment-idempotency.md](references/payment-idempotency.md)).
- **Canário de dado pessoal** — um teste procura o e-mail do arranjo na saída do log ([audit-and-privacy.md](references/audit-and-privacy.md)).

Esses grupos formam a **suíte própria de segurança**, check exigido em todo PR; os demais grupos e camadas, com o que é padrão em cada porte, estão em [security-baseline.md](references/security-baseline.md).

## Não faça

- ❌ Tenant lido do body, da query ou de header do cliente → ✅ da identidade verificada; o servidor confere o vínculo
- ❌ `findById(id)` e conferir o dono depois; `if (plan === 'pro')` espalhado → ✅ filtro na consulta; pergunta por capacidade em um lugar
- ❌ Liberar o acesso na página de "pagamento concluído"; cobrar sem id de operação ou com chave sorteada a cada tentativa → ✅ acesso segue o estado da assinatura, atualizado por webhook conferido; um id por intenção, da interface ao gateway
- ❌ Editar preço ou limite do plano que já tem assinante; apagar a conta quando o teste acaba → ✅ versão nova do plano; escada de expiração em que pagar e exportar sempre funcionam
- ❌ Escrever login, recuperação de senha e MFA para "não depender de ninguém" → ✅ terceirize; identidade própria só com ADR
- ❌ Despejar a skill inteira num projeto em validação ou reescrever o módulo numa revisão → ✅ a página do porte pequeno com a lista "depois"; correção que cabe no PR

## Quando ler o quê

A tabela do §4 é o índice: uma linha por tarefa, com o pack a abrir. Packs que ela não lista: [plan-access-tests.md](references/plan-access-tests.md) e [payment-idempotency-tests.md](references/payment-idempotency-tests.md) (código de teste, só ao escrevê-los) e [strict-mode.md](references/strict-mode.md) (regras adicionais para projetos `Rigor do projeto: strict`).
