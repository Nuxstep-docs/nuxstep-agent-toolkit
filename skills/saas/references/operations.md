# Operação ciente de tenant

Média global esconde o cliente: o sistema pode estar "99,9% saudável" com um tenant inteiro fora do ar, e o plano gratuito pode custar mais do que o pago rende sem que ninguém veja. Operar um SaaS é enxergar **por tenant e por plano** — e ter um lugar de onde a equipe age sem abrir o banco.

Mecânica de métricas, painéis e alertas: skills `prometheus` e `grafana`. Incidente: skill `incident-response`.

## 1. Registro de tenants (o plano de controle)

Uma tabela é a autoridade sobre **o estado desejado** de cada tenant: plano e versão, estado da assinatura, estado do ciclo de vida, onde os dados moram (compartilhado, banco próprio, região), ajustes vigentes e estado do provisionamento. Rotinas e adaptadores leem dali; nada decide o estado de um tenant olhando outro lugar.

O que serve os clientes (aplicação) e o que administra os tenants (controle) são responsabilidades separadas, mesmo quando moram no mesmo deploy: rotas, permissões e auditoria distintas.

## 2. Console interno

A partir do porte médio, as ações da equipe sobre um tenant são **funcionalidade**, não comando no banco:

| Ação | Regra |
|---|---|
| Suspender, reativar | Transição do agregado, com motivo |
| Trocar plano, estender teste | Mesmo use case que o cliente usaria, com ator interno |
| Ajuste temporário (limite, direito) | Tem aprovador, motivo e **validade**; expira sozinho ([plans-and-limits.md](plans-and-limits.md)) |
| Ver estado de provisionamento, cobrança e encerramento | Leitura, sem entrar nos dados do cliente |
| Entrar no tenant | Só por sessão de suporte ([authorization.md](authorization.md)) |

Toda ação vai para a trilha de auditoria do tenant, com o ator real. O console passa pelas mesmas portas e use cases da aplicação — console que grava direto nas tabelas vira o segundo lugar onde a regra mora.

No porte pequeno, um roteiro escrito com os comandos e o registro manual de quem fez o quê substitui o console; é contorno, logo dívida com gatilho (ex.: décimo cliente).

## 3. Saúde, carga e custo por tenant

- **Todo log e trace carrega `tenantId` e o plano**: dá para responder "o que aconteceu com este cliente?" e "o plano X está degradado?".
- **Métrica agregada por plano**, não por tenant, quando há muitos tenants (rótulo por tenant explode a cardinalidade — skill `prometheus`). Visão por tenant sai dos logs ou de uma tabela de uso.
- **Tenant quente aparece**: consumo de um tenant muito acima do plano (requisições, jobs, armazenamento, tokens de IA) gera alerta antes de degradar os vizinhos.
- **Alerta por sintoma do cliente**: taxa de erro e latência por plano; processos em etapas parados por tenant; tenants sem atividade após o cadastro (sinal de provisionamento quebrado).
- **Custo atribuído**: separe o custo-base compartilhado do variável por tenant (armazenamento, processamento, chamadas a fornecedor pago por uso, IA). Custo por plano comparado à receita por plano é dado de produto — é o que diz se um plano precisa de limite.

| Porte | Mínimo |
|---|---|
| Pequeno | `tenantId` nos logs; consulta manual quando um cliente reclama |
| Médio | + painel por plano, alerta de tenant quente, tabela de uso por tenant |
| Escala | + custo por tenant, objetivos de disponibilidade por plano, página de status |

## 4. Onde o tenant mora: colocação, movimento e restauração

Só se aplica com modelo híbrido ou mais de uma região ([tenancy.md](tenancy.md)).

1. **A colocação é dado do registro** (§1); o adaptador escolhe a conexão por ela. Código de negócio não sabe onde o tenant está.
2. **Mover um tenant é operação em etapas** (skill `software-architecture`, pack `multi-step-operations.md`): bloquear escrita → copiar → conferir contagens → trocar a colocação → reabrir → remover a origem depois de um prazo. Cada etapa retomável.
3. **Dado derivado é refeito no destino** (cache, índice de busca, vetores) antes de reabrir.
4. **Restauração tem escopo decidido**: restaurar um tenant sem voltar os outros no tempo exige exportação por tenant ou banco próprio; com tabelas compartilhadas, a restauração individual é uma importação seletiva a partir de um backup restaurado à parte. Decida e ensaie antes de prometer em contrato.
5. **Região de dados** prometida a um cliente inclui backups, logs, arquivos e fornecedores — confira cada linha do mapa de dados ([tenant-lifecycle.md](tenant-lifecycle.md)).

## 5. Mudança sem parada

Todos os tenants recebem o mesmo deploy ao mesmo tempo: não existe "janela do cliente".

- **Migration compatível com a versão anterior do código** (expandir, migrar, contrair) — skill `postgresql`, pack `migrations-safety.md`.
- **Liberação gradual por tenant** usa sinalizador de liberação ([plans-and-limits.md](plans-and-limits.md)), começando por tenants internos.
- **Schema ou banco por tenant** multiplica cada migration: a rotina percorre os tenants com estado por tenant, retomável, e o código tolera as duas versões enquanto ela roda.

## 6. E-mail transacional

Convite, recuperação de senha e aviso de cobrança que caem no spam são falha do produto.

- **Domínio de envio autenticado** (SPF, DKIM e DMARC), separado do domínio de marketing.
- **Devolução e reclamação tratadas**: endereço que devolve deixa de receber; taxa alta derruba a reputação de todos os tenants.
- **Envio em nome do cliente** (domínio próprio do tenant) só com o domínio verificado por ele.
- Fornecedor atrás de porta; envio é efeito secundário com repetição.

## 7. Evidência para conformidade

Certificação e auditoria de cliente (ISO 27001, SOC 2, questionário de segurança) pedem **prova** de que o controle existe e funciona. Quase tudo já é produzido por esta skill — guarde de forma recuperável: trilha de auditoria, registros de sessão de suporte, resultados das camadas de teste de segurança ([security-baseline.md](security-baseline.md)), inventário criptográfico, mapa de dados, comprovantes de exclusão, ensaios de restauração e de rotação de chave. Qual norma se aplica é decisão de negócio; pergunte antes de montar o processo.

## 8. Revisão (achados graves)

- Estado de tenant alterado direto no banco, sem use case e sem auditoria (porte médio em diante).
- Ajuste por cliente sem validade ou sem aprovador.
- Log sem `tenantId`; rótulo de métrica por tenant em base com muitos tenants.
- Movimento de tenant sem conferência de contagens ou sem etapa retomável.
- Promessa contratual de restauração individual ou de região sem ensaio.
