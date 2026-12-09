# Identidade: autenticação e sessão

Autenticar (provar quem é) é problema resolvido e caro de errar. Autorizar (decidir o que pode) é regra do seu negócio. A primeira parte pode ser terceirizada; a segunda, não — ver [authorization.md](authorization.md).

## 1. As quatro opções

| Opção | O que é | Você ganha | Você paga |
|---|---|---|---|
| **Serviço gerenciado** | Identidade como serviço (ex.: Cognito, Auth0, Entra External ID; a autenticação da plataforma quando o projeto já usa uma, como Supabase) | Login, MFA, recuperação, login social e SSO sem operar nada | Preço por usuário ativo; SSO corporativo costuma ser plano caro; dados de login fora do seu banco; saída trabalhosa |
| **Biblioteca no próprio app** | Biblioteca de autenticação da stack, gravando no seu banco | Sem serviço extra, sem preço por usuário, dados com você | Você atualiza a biblioteca e opera sessão, e-mail e limite de tentativas; SSO corporativo dá trabalho |
| **IdP auto-hospedado** | Servidor de identidade que você opera (ex.: Keycloak, Zitadel, Authentik) | Controle total, SSO e federação completos, sem preço por usuário, dado onde você decidir | Um serviço crítico a mais: alta disponibilidade, atualização, backup, correção de segurança |
| **Própria** | Hash de senha, tokens, recuperação e MFA escritos no projeto | Liberdade total | Toda a superfície de ataque é sua, para sempre |

## 2. Como escolher

| Situação | Opção |
|---|---|
| Validação, time pequeno, sem exigência especial | Serviço gerenciado (ou a autenticação da plataforma já em uso) |
| Produto com custo por usuário pesando, ou dado de login que precisa ficar no seu banco | Biblioteca no próprio app |
| Vários sistemas com login único, clientes corporativos com SSO, exigência de região ou instalação no cliente — **e** alguém para operar | IdP auto-hospedado |
| Requisito que nenhuma das anteriores atende (protocolo incomum, ambiente sem internet) | Própria, com ADR que diga qual requisito |

Perguntas que decidem: quem opera às 3h da manhã? Algum cliente vai exigir SSO corporativo nos próximos 12 meses? Qual o custo com 10× os usuários de hoje? O dado de login pode sair do país? Quanto custa trocar de fornecedor depois?

Escolher identidade é decisão cara de reverter: **ADR** (skill `software-architecture`, pack `adr.md`). O produto concreto vem de `get_approved_stack`, quando disponível.

## 3. O que continua seu em qualquer opção

1. **Usuário interno com id próprio.** A tabela de usuários guarda seu id e o par `(emissor, sujeito)` do provedor. O resto do sistema referencia o seu id — trocar de provedor não reescreve chaves.
2. **Vínculo usuário×tenant e papel** ficam no seu banco ou no recurso de organizações do provedor: **uma** fonte da verdade, escolhida e registrada. Duas fontes divergem.
3. **Permissões no seu domínio.** Claim de papel no token é atalho de leitura, nunca a única defesa: token emitido antes da remoção do vínculo continua válido até expirar.
4. **Provedor atrás de porta.** A porta fala a língua do negócio (`verifySession(token) → { userId, tenantId }`, `inviteUser(email)`); só o adaptador conhece claims, SDK e endpoints.
5. **Validação completa do token no adaptador**: assinatura pela chave pública do emissor, algoritmo fixado, emissor, audiência e expiração conferidos. Token sem um desses é recusado.
6. **Revogação com efeito rápido.** Remover um membro corta o acesso em minutos: token de acesso curto e vínculo conferido no servidor a cada pedido (com cache curto, se preciso).
7. **Cadastro é operação em etapas.** Criar o usuário no provedor e o tenant no seu banco são dois efeitos que não cabem numa transação — skill `software-architecture`, pack `multi-step-operations.md`.
8. **Eventos de identidade na trilha de auditoria**: login de administrador, troca de e-mail, ativação e remoção de MFA, convite, remoção de membro ([audit-and-privacy.md](audit-and-privacy.md)).
9. **Limite de tentativas nos seus endpoints** (convite, troca de tenant, chaves de API), mesmo que o provedor limite o login.

## 4. Tenants dentro do provedor

| Desenho | Quando |
|---|---|
| **Um diretório para todos**; vínculo e papel no seu banco | Padrão. Simples, um usuário em vários tenants sem esforço |
| **Recurso de organizações do provedor**; id da organização no token | Quando o SSO por cliente (cada empresa com o próprio provedor corporativo) entra no escopo |
| **Um diretório (pool, realm) por tenant** | Só com exigência contratual de separação ou política de senha por cliente; custo operacional cresce a cada tenant |

O id que o provedor dá à organização é traduzido para o seu `tenantId` no adaptador. Não use o id do fornecedor como chave das suas tabelas.

## 5. SSO corporativo (quando o cliente traz o próprio diretório)

Entra no escopo com o primeiro cliente que exige; antes disso, não construa.

1. **Domínio verificado pelo cliente** (registro DNS) antes de qualquer regra por domínio de e-mail. Sem verificação, qualquer tenant reivindica `@empresa.com` e captura os logins de outro.
2. **Roteamento do login pelo domínio do e-mail**: a tela pede o e-mail e encaminha ao provedor do tenant dono do domínio; a resposta não revela se o domínio é cliente.
3. **Criação no primeiro acesso** (just-in-time) só para domínio verificado, com o papel padrão definido pelo administrador do tenant — nunca dono.
4. **SSO obrigatório é configuração do tenant**: ligado, senha e login social deixam de valer para aquele tenant. Mantenha um caminho de emergência para o dono, auditado, para quando o diretório do cliente cair.
5. **Desligamento automático** (SCIM ou sincronização de diretório): remover a pessoa no diretório do cliente remove o vínculo e encerra as sessões. Sem isso, ex-funcionário mantém acesso até alguém lembrar.
6. **Grupo do diretório mapeia para papel do sistema** por tabela do tenant; o catálogo de permissões continua seu ([authorization.md](authorization.md)).
7. **Configuração feita pelo próprio cliente**, por tela ou portal do provedor: suporte digitando metadados de SSO não escala e erra.

Tudo acima é do provedor de identidade ou do adaptador; o domínio continua vendo `userId`, `tenantId` e papel.

## 6. Defesa contra tomada de conta

Vale em qualquer opção — parte é configuração do provedor, parte é sua:

- **Limite de tentativas e atraso crescente** em login, recuperação e código de MFA, por conta e por origem.
- **Aviso ao usuário** em login de dispositivo novo, troca de e-mail, de senha e de MFA.
- **Sessões encerradas** na troca de senha e na remoção de MFA.
- **Proteção contra automação** (desafio ou serviço antirrobô, por categoria) em cadastro, login e recuperação, ligada por sinal de abuso — não para todo usuário sempre.
- **Recuperação de conta não é atalho**: o fluxo de "perdi o MFA" tem o mesmo rigor do login, ou vira a porta de entrada.

## 7. Sessão

- **Web**: sessão em cookie `HttpOnly`, `Secure` e `SameSite`, com proteção contra CSRF nas rotas que alteram estado. Token guardado em armazenamento acessível a script fica ao alcance de qualquer XSS.
- **App móvel e integrações**: token de acesso curto + token de renovação rotativo, guardado no cofre do sistema operacional.
- **Sair encerra no servidor**: sessão ou token de renovação revogado, não só o cookie apagado.
- **Tenant ativo** faz parte da sessão ou do token; trocar de tenant emite outro, depois de conferir o vínculo.
- **Prazos são parâmetro** (duração de sessão, inatividade, validade de convite): [plans-and-limits.md](plans-and-limits.md).

## 8. Se a identidade for própria (ou por biblioteca)

O que o serviço gerenciado entregaria passa a ser sua lista. A base está no pack de autenticação da skill do framework (ex.: `nestjs`, pack `auth.md`: argon2id, token curto com renovação rotativa, limite de tentativas, resposta idêntica para usuário inexistente). Acrescente:

1. **Verificação de e-mail** antes de liberar o que depende dele (convites, recuperação).
2. **Recuperação de senha**: token de uso único, vida curta, guardado como hash; a resposta não revela se o e-mail existe; concluir a troca encerra as outras sessões.
3. **MFA** (aplicativo autenticador ou passkey), com códigos de recuperação guardados como hash; obrigatório para papéis administrativos a partir do porte médio.
4. **Sessões listáveis e revogáveis** pelo próprio usuário.
5. **Senha recusada se constar em vazamento conhecido** e comprimento mínimo no lugar de regras de composição.
6. **Troca de e-mail e de senha** pedem reautenticação e avisam o endereço antigo.
7. **Sem enumeração** em cadastro, login, recuperação e convite: mesma resposta e mesmo tempo aproximado para conta existente e inexistente.

Cada item é teste, não intenção. Se a lista parecer grande, é o argumento a favor de terceirizar.

## 9. Revisão (achados graves)

- Claim do provedor (ou tipo do SDK) circulando em domínio ou use case.
- Id do fornecedor usado como chave primária ou estrangeira nas tabelas do sistema.
- Token aceito sem conferir assinatura, emissor, audiência ou expiração.
- Papel ou tenant lidos só do token, sem conferência do vínculo, em token de vida longa.
- Vínculo ou papel mantidos em dois lugares sem dono definido.
- Cadastro que cria usuário no provedor e tenant no banco sem controle de etapas.
- Regra por domínio de e-mail (roteamento, criação automática) sem verificação de posse do domínio.
- SSO obrigatório sem caminho de emergência auditado, ou sem desligamento automático de usuário.
- Identidade própria sem ADR.
