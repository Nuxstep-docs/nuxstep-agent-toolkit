# Ciclo de vida do tenant

Do cadastro à exclusão, cada passagem é uma operação em etapas (skill `software-architecture`, pack `multi-step-operations.md`) e uma transição do agregado (skill `domain-driven-design`). Todas vão para a trilha de auditoria.

## 1. Cadastro

1. **Dois efeitos, uma operação controlada**: criar o usuário (no provedor de identidade) e o tenant com o vínculo de dono (no banco). Intenção gravada antes, etapas idempotentes, retomada que conclui ou desfaz.
2. **Repetir o cadastro não cria dois tenants**: a chave de idempotência nasce do pedido; duplo clique e nova tentativa caem no mesmo registro.
3. **Quem cria é o dono.** Todo tenant tem ao menos um dono durante toda a vida ([authorization.md](authorization.md)).
4. **Identificador público (slug, subdomínio)** é único, validado contra uma lista de reservados (`admin`, `api`, `www`...) e não é chave interna — o id do tenant não muda quando o cliente renomeia a empresa.
5. **Plano e prazo de teste** vêm do catálogo; a data de fim do teste é gravada no cadastro.
6. **Provisionamento demorado é assíncrono e visível**: o tenant nasce em `provisioning`, a tela mostra o andamento e o registro de tenants guarda o estado ([operations.md](operations.md)). Tenant parado em provisionamento gera alerta.
7. **Um caminho só**: cadastro pelo site e cliente fechado pela equipe comercial passam pelo mesmo use case — onboarding manual paralelo diverge.
8. **Dado inicial é do tenant**: exemplos e modelos são criados com o `tenant_id` dele, marcados para remoção fácil.

### Abuso de cadastro e de teste

Teste gratuito e plano grátis atraem automação: contas em massa, uso do recurso caro (envio de e-mail, IA, armazenamento) e fraude de cartão.

- **E-mail verificado antes do que custa dinheiro**; recurso caro do plano gratuito tem cota baixa e limite de taxa próprio ([plans-and-limits.md](plans-and-limits.md)).
- **Proteção contra automação no cadastro** e limite de tenants criados por origem e por identidade.
- **Um teste por cliente**: decida o que identifica "o mesmo cliente" (e-mail verificado, domínio, meio de pagamento) — é regra de negócio.
- **Sinal de abuso suspende, não apaga**: a suspensão é transição auditada e reversível.

## 2. Convites e vínculos

- **Convite**: token de uso único, vida curta (parâmetro), guardado como hash, ligado ao e-mail convidado e ao papel definido por quem convidou.
- **Aceite**: só por identidade autenticada cujo e-mail **verificado** é o do convite. Link encaminhado a outra pessoa não dá acesso.
- **Sem enumeração**: convidar responde igual para e-mail com e sem conta.
- **Quem convida precisa de permissão** e não concede papel acima do próprio.
- **Remoção tem efeito imediato** (pack [identity.md](identity.md), revogação); o que a pessoa criou continua do tenant.
- **Sair e transferir**: o último dono não sai nem é rebaixado sem transferir a posse.
- **Convites pendentes contam no limite de usuários** do plano, senão o limite é contornável.

## 3. Encerramento em etapas

Cancelar não é apagar. O cliente pode ter se enganado, pode querer os dados e pode haver obrigação legal de guarda. Cada etapa tem prazo vindo de parâmetro e é executada por rotina idempotente que responde "e se cair aqui?".

| Etapa | Estado | O que o cliente consegue | Quem avança |
|---|---|---|---|
| 0 | Cancelamento pedido | Tudo, até o fim do período pago | Fim do período |
| 1 | Somente leitura | Ler e exportar; reativar | Prazo de leitura |
| 2 | Bloqueado | Só o dono entra, para exportar ou reativar | Prazo de retenção |
| 3 | Exclusão agendada | Nada; aviso final enviado | Rotina de exclusão |
| 4 | Excluído | — | Fim |

- **Reativar é possível até a etapa 2** e volta ao estado ativo pela cobrança ([billing.md](billing.md)).
- **Avisos antes de cada mudança** (efeito secundário: falha de e-mail não trava a etapa, mas é repetida).
- **A exclusão (etapa 4) é irreversível e pede confirmação reforçada** quando antecipada pelo cliente: reautenticação do dono.
- No porte pequeno: cancelar bloqueia o acesso e a exclusão é um procedimento manual **escrito** (o mapa de dados do §5).

## 4. Exportação

1. **Feita pelo próprio cliente**, sem depender do suporte (porte médio em diante), por quem tem a permissão.
2. **Job assíncrono** com estado; arquivo em armazenamento privado, entregue por URL assinada de vida curta; o arquivo expira.
3. **Formato legível por máquina e documentado** (CSV ou JSON por entidade, anexos em pasta), suficiente para o cliente levar o dado a outro sistema.
4. **Só dado do tenant**: gerada pelos mesmos repositórios filtrados. Fica de fora o que é interno (anotações de suporte, sinais antifraude).
5. **Auditada e limitada**: quem pediu, quando, e teto de exportações por período — exportação em massa é também o caminho de quem quer levar o dado indevidamente.
6. **Disponível até o fim da etapa 2** do encerramento.

## 5. Exclusão

Apagar "o tenant" exige saber onde ele está. Mantenha um **mapa de dados** no repositório do projeto, atualizado na mesma entrega que cria um novo lugar de guarda.

```markdown
### Mapa de dados do tenant
| Onde | O que guarda | Como se exclui | Prazo |
|---|---|---|---|
| Banco principal | Entidades com tenant_id | Rotina de exclusão, por tabela, em lotes | Etapa 4 |
| Arquivos | Anexos em /{tenantId}/ | Remoção do prefixo | Etapa 4 |
| Cache e busca | Chaves e índice do tenant | Expiração / remoção do índice | Etapa 4 |
| Provedor de identidade | Usuários sem outro vínculo | API do provedor | Etapa 4 |
| Provedor de pagamento | Cliente e assinatura | Cancelar; guarda conforme o provedor | — |
| Backups | Cópia completa | Expiram pela retenção | <N dias> |
| Notas fiscais | Documento fiscal emitido | Guarda legal; não se exclui | <prazo legal> |
| Trilha de auditoria | Ids e códigos, sem dado pessoal | Mantida | <retenção> |
```

- **A rotina de exclusão é idempotente e retomável**: lotes, estado por etapa, pode cair e continuar.
- **O que tem guarda legal fica**, reduzido ao mínimo e separado do resto; registre qual lei ou contrato justifica.
- **Usuário que pertence a outros tenants não é apagado** — só o vínculo.
- **A trilha de auditoria sobrevive** porque guarda ids e códigos, não dado pessoal ([audit-and-privacy.md](audit-and-privacy.md)); o último registro do tenant é a própria exclusão, com contagens por tabela — o comprovante.
- **Backups**: o dado some quando o backup expira; declare esse prazo nos termos em vez de prometer exclusão imediata.

## 6. Papel na LGPD

Em SaaS B2B o cliente costuma ser o **controlador** dos dados que insere e o SaaS, o **operador**: pedido de titular (acesso, correção, exclusão) é atendido pelo cliente, com ferramentas que o sistema oferece. Em B2C o SaaS é o controlador. A classificação muda quem responde a quê e precisa constar no contrato — confirme com o jurídico; a skill só garante que o sistema **consegue** exportar e excluir.

## 7. Perguntas a fazer

- Quais são os prazos de cada etapa do encerramento? Reativação recupera tudo?
- O que entra na exportação e em qual formato?
- Que dado tem guarda legal ou contratual depois da exclusão?
- O cliente pode antecipar a exclusão?

## 8. Testes

- **Cadastro repetido** com a mesma chave cria um tenant; queda entre as etapas é concluída pela retomada.
- **Limite de cadastros por origem**: a tentativa N+1 é recusada com código próprio e nenhum tenant é criado.
- **Convite**: expirado, já usado e aceito por e-mail diferente são recusados com código próprio, e nenhum vínculo é criado.
- **Último dono** não sai nem é rebaixado.
- **Cada prazo do encerramento**: antes, no dia e depois (relógio por porta).
- **Exportação com vizinho**: o arquivo contém só os registros do tenant.
- **Exclusão com vizinho**: depois da rotina, o tenant some de cada lugar do mapa e o vizinho fica idêntico; rodar de novo não falha.

## 9. Revisão (achados graves)

- Cancelamento que apaga dados na hora.
- Prazo do encerramento como literal no código.
- Convite aceito sem conferir o e-mail verificado, ou token guardado em texto puro.
- Exportação síncrona na requisição, em bucket público ou sem auditoria.
- Exclusão que não percorre o mapa de dados, ou novo local de guarda criado sem atualizar o mapa.
- Rotina de exclusão que não pode ser repetida.
