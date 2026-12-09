# Modo Estrito — SaaS

Regras adicionais, aplicáveis SOMENTE quando o `AGENTS.md` do projeto declarar `Rigor do projeto: strict`. Correspondem à coluna **Escala** da dose por porte.

## Isolamento

1. **RLS obrigatória em toda tabela de dado de cliente**, com teste de integração que conecta com o papel da aplicação e prova: sem contexto de tenant, nenhuma linha; com o tenant A, nenhuma linha do B; gravação com tenant trocado, recusada.
2. **Filtro de tenant verificado por ferramenta** — lint ou teste de arquitetura falha o CI ao encontrar método de repositório sem tenant ou consulta a tabela de cliente fora de repositório.
3. **Suíte de isolamento no CI contra banco real** — para cada rota com id, o pedido de outro tenant responde 404; rota nova sem caso na suíte falha o inventário.
4. **Tenant com contrato de isolamento** vai para banco próprio pelo mesmo código (o adaptador escolhe a conexão pelo tenant); restauração individual ensaiada.

## Acesso

5. **MFA obrigatório para papéis administrativos** e para toda a equipe interna.
6. **Matriz de autorização testada** — tabela papel × permissão × rota gerada do código e conferida por teste; mudança na matriz aparece no diff.
7. **Sessão de suporte com aprovação** do cliente ou de uma segunda pessoa, prazo máximo curto e aviso ao administrador do tenant.
8. **SSO por tenant** (SAML/OIDC) com provisionamento e desligamento automáticos de usuários; desligar no provedor do cliente corta o acesso.

## Prova

9. **Cadeia de hashes na trilha de auditoria.** Cada registro guarda o hash do anterior e o próprio: `hash = H(hash_anterior ‖ registro em forma canônica)`.
   - **Uma cadeia por tenant**, com a ponta numa linha travada (`select ... for update`) na transação da gravação — cadeia única global serializa o sistema inteiro.
   - **Forma canônica fixa** (ordem de campos, formato de data) e versionada; mudar a forma sem versão invalida a verificação.
   - **Rotina de verificação** percorre as cadeias e alerta em qualquer quebra.
   - **Âncora externa**: a ponta de cada cadeia é publicada periodicamente em armazenamento imutável fora do banco. Sem âncora, quem consegue reescrever a tabela reescreve a cadeia inteira.
10. **Leitura de dado sensível também é auditada** (quem abriu qual registro), não só a alteração.
11. **Retenção da trilha definida em contrato** e exportável pelo cliente.

## Dados

12. **Campo sensível cifrado na aplicação** (cifra em envelope, chave mestra em cofre — skill `hashicorp-vault` ou o cofre da nuvem), atrás de porta. O banco e os backups guardam só o cifrado.
13. **Chave por tenant** quando o contrato pedir: excluir a chave torna o dado ilegível em todo lugar, inclusive nos backups — é a exclusão com comprovante.
14. **Rotação de chave ensaiada**, com a versão da chave gravada junto do dado.
15. **Exclusão com comprovante** — a rotina grava contagens por local do mapa de dados e o registro final entra na cadeia de hashes.
16. **Restauração por tenant ensaiada** em intervalo definido; backup nunca testado não conta.

## Criptografia e testes de segurança

17. **Modo estrito da skill `cryptography` inteiro** (pack `strict-mode.md`): inventário sem exceção vencida, híbrido em toda conexão sob controle do projeto, assinatura pós-quântica onde todos os verificadores suportam, parâmetros do perfil do contrato.
18. **Modo estrito da skill `security-testing` inteiro** (pack `strict-mode.md`): as 18 camadas como padrão, as manuais em agenda fixa e pentest externo antes do lançamento.
19. **Coluna Escala de [security-baseline.md](security-baseline.md) sem item pendente** — o que não se aplica é registrado com motivo.
20. **Rota com id sem caso de isolamento na suíte própria falha o inventário.**
21. **Varredura ativa e pentest sempre com dois tenants** e um usuário de cada papel em cada um.

## Planos

28. **Versão publicada imutável no banco** — gatilho recusa alteração em linha de versão `published`; o papel da aplicação não tem `update` nem `delete` nelas.
29. **Teste de comportamento gerado da matriz**: para toda rota com funcionalidade paga, um caso com plano que inclui e outro com plano que não inclui; para toda rota, a tabela nível de conta × efeito.
30. **Migração de versão ensaiada e reversível**, com métrica de tenants por versão e teto de versões vivas por plano.
31. **Histórico de versões por assinatura exportável**, e aviso prévio de mudança com prazo de contrato registrado e medido.

## Operação

22. **Limite de taxa e teto de jobs por tenant** em toda rota e toda fila, com métrica de uso por tenant nos logs (não em rótulo de métrica).
23. **Conciliação diária com o provedor de pagamento**, com alerta em qualquer divergência.
24. **Objetivos de disponibilidade publicados** e página de status; incidente segue a skill `incident-response`.
25. **Migration sem parada**: todos os tenants compartilham o deploy — mudança de schema compatível com a versão anterior do código (skill `postgresql`, pack `migrations-safety.md`).
26. **Cadeia de suprimentos**: dependências fixadas, verificação de vulnerabilidade e inventário de componentes no CI (skill `github-actions`).
27. **Achado de segurança com prazo contratado** — crítico e alto têm prazo máximo de correção escrito, e o cumprimento é medido.
