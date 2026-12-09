---
name: security-testing
description: >-
  Camadas de teste de segurança da Nuxstep no pipeline e fora dele, com o que é
  padrão e o que é sugerido em cada porte de projeto: suíte própria de
  segurança, segredo no diff, auditoria e procedência de dependências, análise
  estática, varredura de imagem e de infraestrutura, SBOM, varredura dinâmica,
  fuzzing de API, pentest por agente de IA e pentest externo. Use ao montar ou
  revisar o CI de um projeto, ao escrever testes de permissão, de acesso
  cruzado ou de enumeração, ao planejar um pentest e ao tratar um achado de
  segurança — também em pedidos implícitos como "o que preciso rodar de
  segurança no pipeline?", "configura o scanner", "roda um ZAP / fuzzing nessa
  API", "posso apontar o pentest para produção?" ou "o Dependabot acusou uma
  falha".
license: Proprietary
metadata:
  globs: "**/.github/workflows/**,**/*security*.{test,spec}.*,**/test/security/**"
  category: security
  visibility: "public"
---

# Testes de Segurança

Todo sistema exposto é testado o tempo inteiro por varredura automática — hoje também por agentes de IA que encadeiam ataques sozinhos. A resposta é atacar o próprio sistema antes, de forma contínua e em camadas: cada camada pega uma classe de falha que as outras não veem.

Esta skill diz **quais camadas existem e a dose por porte**. O como de cada workflow (snippets, pin por SHA, permissões) está na skill `github-actions`, pack `security-scanning.md`; o método de teste, na skill `tdd`.

## 1. Antes de montar, pergunte

- **Qual o porte do projeto?** (skill `software-architecture`, pack `project-sizing.md` — vale o sinal de risco mais alto.)
- **Há API com OpenAPI publicado?** Varredura dinâmica e fuzzing partem dele.
- **Há container e código de infraestrutura?** Sem eles, as camadas 8 e 9 não se aplicam.
- **Existe ambiente descartável** (criado e destruído por execução, com dado fictício)? Sem ele, nada de varredura ativa.
- **Algum contrato ou certificação exige pentest** ou prazo de correção?

## 2. As camadas

**P** = padrão: o agente aplica, e sair dele é decisão do projeto, registrada (`deviation-policy`) · **S** = sugerido: entra se o projeto quiser · **—** = não se aplica ao porte.

| # | Camada | O que pega | Quando roda | Pequeno | Médio | Escala |
|---|---|---|---|---|---|---|
| 1 | **Suíte própria de segurança** (§3) | Falha de regra de negócio: acesso ao dado de outro dono, rota sem permissão, enumeração, limite de taxa | Todo PR | P | P | P |
| 2 | **Segredo no diff** (ex.: gitleaks) | Senha, chave ou token que entrou num commit | Todo PR | P | P | P |
| 3 | **Falha conhecida em dependência** (auditoria do gerenciador de pacotes) — reprova em alta ou crítica | Biblioteca com vulnerabilidade publicada | Todo PR | P | P | P |
| 4 | **Alerta e atualização de dependência** (ex.: Dependabot, Renovate), com aviso no canal do time | Falha nova em biblioteca já instalada | Diário (alertas), semanal (atualizações) | P | P | P |
| 5 | **Análise estática de segurança** (ex.: Semgrep, CodeQL) com regras OWASP e da linguagem | Padrão inseguro no código: injeção, API perigosa | Todo PR | S | P | P |
| 6 | **Lint de segurança** da linguagem, dentro do lint | Segunda análise estática, mais rasa e mais rápida | Todo PR | S | S | P |
| 7 | **Assinatura e procedência de pacotes** | Pacote adulterado ou que não veio do registro oficial | Todo PR | S | P | P |
| 8 | **Varredura da imagem de container** (ex.: Trivy, Grype) | Falha no sistema e nas bibliotecas da imagem | No deploy, antes de publicar | — se não há container | P | P |
| 9 | **Varredura do código de infraestrutura** (ex.: Trivy, Checkov) | Porta aberta, bucket público, permissão ampla | PR que muda infraestrutura | S | P | P |
| 10 | **Inventário de componentes (SBOM)**, guardado por versão | Saber se a versão no ar contém a biblioteca de uma falha nova | Cada push nas branches de ambiente | — | S | P |
| 11 | **Segredo no histórico inteiro** | Segredo anterior à regra ou fora do diff | Semanal | S | P | P |
| 12 | **Varredura dinâmica passiva** (ex.: OWASP ZAP) a partir do OpenAPI | Cabeçalho ausente, configuração insegura, erro exposto na API em execução | Semanal | — | P | P |
| 13 | **Fuzzing de API** (ex.: Schemathesis) a partir do OpenAPI | Entrada inesperada que causa 500 ou quebra o contrato | Semanal | — | P | P |
| 14 | **Varredura dinâmica ativa**, autenticada com dois usuários de donos diferentes | Ataque real: injeção, acesso cruzado, escalada | Manual, ambiente descartável | — | S | P |
| 15 | **Fuzzing profundo** (mais exemplos por rota) | O que o semanal não alcança | Manual, ambiente descartável | — | S | P |
| 16 | **Modelos de falhas conhecidas** (ex.: Nuclei) | Configuração insegura e falha catalogada | Manual, ambiente descartável | — | S | P |
| 17 | **Pentest por agente de IA** (categoria; produto a escolher) | Ataques encadeados que varredura por regra não compõe | Manual, só no CI, ambiente descartável | — | S | P |
| 18 | **Pentest externo** por empresa especializada | O que só um humano experiente encontra; exigência de contrato | Antes do lançamento e a cada mudança grande de acesso | — | S | P |

Como ler a dose:

- **Pequeno** fica com o que custa minutos: a suíte própria e as três varreduras que não exigem ambiente no ar (2, 3, 4).
- **Médio** — há dinheiro ou dado de terceiros: tudo o que roda sozinho passa a ser padrão (5, 7–9, 11–13). O que pede ambiente descartável e leitura humana do relatório é sugerido.
- **Escala** — tudo é padrão, e os itens manuais ganham agenda ([strict-mode.md](references/strict-mode.md)).

Ferramenta é citada por **categoria**, com exemplos; o produto do projeto vem da tool MCP `get_approved_stack`, quando disponível — sem ela, registre a escolha no plano. Não antecipe a coluna da direita: registre o gatilho que faz subir (primeiro pagamento, primeiro dado sensível, primeiro contrato).

## 3. Suíte própria de segurança

É a camada que nenhuma ferramenta genérica substitui: scanner não sabe que o pedido 42 é de outro cliente. Testes de ponta a ponta contra a aplicação real e **banco real**, marcados (tag `security`) para rodar em todo PR como check exigido. Grupos e o que cada um prova em [security-suite.md](references/security-suite.md).

1. **Rota nova entra na suíte na mesma entrega.**
2. **Cada achado de varredura, fuzzing ou pentest vira um teste aqui antes de ser corrigido** — RED primeiro (skill `tdd`). É assim que o achado não volta.
3. **Mesma régua do resto dos testes**: erro conferido pelo código, recusa conferindo que nada foi gravado, dois donos de dado no arranjo.

## 4. Regras

1. **Varredura ativa nunca roda contra produção nem contra ambiente com dado real.** Camadas 14 a 17 exigem ambiente descartável — roteiro em [active-testing.md](references/active-testing.md).
2. **Reprova por severidade, com exceção escrita.** Alta e crítica bloqueiam. Sem correção disponível: exceção no arquivo da ferramenta, com motivo e **data de validade** — nunca desligando o job.
3. **Regra ruidosa é desligada uma vez, com motivo** no arquivo de configuração; lint que grita sempre ensina o time a ignorar.
4. **Instalação reprodutível, com período de espera.** Instale pelo arquivo de trava (`npm ci` e equivalentes), sem resolver versão nova no CI. A partir do porte médio, adote versão recém-publicada só depois de alguns dias — a maioria dos pacotes maliciosos é removida nesse intervalo (no npm, `min-release-age`; no Dependabot, `cooldown`, que vale para atualizações de versão e não para correções de segurança).
5. **O scanner também é cadeia de suprimentos.** Ferramenta de segurança roda com acesso ao código e aos segredos do pipeline, e já foi alvo: em março de 2026 as tags da action de um scanner de imagens popular foram reescritas para roubar credenciais. Action fixada por SHA completo, binário com checksum conferido, imagem por digest e permissões mínimas no job (skill `github-actions`).
6. **Fuzzing que acha 500 achou um bug**: todo 500 do relatório vira item de trabalho.
7. **Achado tem dono e prazo.** Crítico: corrigir antes de qualquer outra entrega. Alto: dias. Médio e baixo: backlog com data.
8. **Checks exigidos na branch protegida** para as camadas de PR; agendadas e manuais abrem issue quando falham e avisam no canal do time — pipeline vermelho que ninguém vê não protege.

## 5. Revisão (achados graves)

- PR sem a suíte própria de segurança rodando, ou rota nova com id sem caso de acesso cruzado.
- Scanner calado com `continue-on-error`, nível de severidade rebaixado ou regra inteira desligada sem motivo.
- Exceção sem data de validade.
- Varredura ativa, fuzzing profundo ou agente de IA apontados para produção ou para ambiente com dado real.
- Varredura dinâmica "autenticada" com um usuário só.
- Achado de pentest corrigido sem teste que o reproduza.
- Action ou imagem de scanner referenciada por tag mutável, ou job de varredura com permissão de escrita ou acesso a segredo de deploy.

## Não faça

- ❌ Confiar só em scanner genérico → ✅ suíte própria cobrindo a regra do negócio (quem pode ver e fazer o quê)
- ❌ Calar o scanner com `continue-on-error` ou baixar a severidade para o PR passar → ✅ exceção escrita, com motivo e validade
- ❌ Varredura ativa, fuzzing profundo ou agente de IA contra produção → ✅ ambiente descartável com dado fictício
- ❌ Corrigir o achado do pentest direto no código → ✅ teste que reproduz primeiro, correção depois
- ❌ Action de scanner por tag (`@v1`, `@master`) → ✅ SHA completo, checksum e permissões mínimas
- ❌ Todas as 18 camadas num projeto em validação → ✅ a coluna do porte, com o gatilho de subida registrado

## Quando ler o quê

- [security-suite.md](references/security-suite.md) — grupos da suíte própria (acesso cruzado, inventário de rotas, permissão, anti-enumeração, limite de taxa, sessão, entrada, criptografia, privacidade) com exemplo de teste. Leia ao criar rota ou escrever teste de segurança.
- [active-testing.md](references/active-testing.md) — runbook do ambiente descartável, varredura dinâmica ativa, fuzzing profundo, agente de IA atacante e pentest externo. Leia antes de qualquer teste que ataque de verdade.
- [plan-template.md](references/plan-template.md) — template literal da seção "Testes de segurança" do plano do projeto. Leia ao montar o CI.
- [strict-mode.md](references/strict-mode.md) — regras adicionais para projetos `Rigor do projeto: strict`.
