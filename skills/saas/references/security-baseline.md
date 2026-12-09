# Segurança em SaaS: padrão e sugerido

A lista de algoritmos é da skill `cryptography`; as camadas de teste, da skill `security-testing`. Este pack diz **o que entra em um SaaS de cada uma, por porte**, e o que o modelo multi-tenant acrescenta. Não repete o como — siga a skill citada.

**P** = padrão: o agente aplica, e sair dele é decisão do projeto, registrada (`deviation-policy`) · **S** = sugerido: entra se o projeto quiser · **—** = não se aplica ao porte.

## 1. Criptografia

| Item | Pequeno | Médio | Escala | Detalhe |
|---|---|---|---|---|
| Só algoritmo da lista permitida (AES-256-GCM, SHA-256, HMAC-SHA-256, Argon2id, ML-KEM-768, ML-DSA-65) | P | P | P | `cryptography` §2 |
| TLS 1.3 em toda comunicação externa | P | P | P | `cryptography` §2 |
| Troca de chaves híbrida pós-quântica (X25519MLKEM768) na borda, declarada no código de infraestrutura | P onde a plataforma oferece | P | P | `cryptography`, pack `post-quantum.md` |
| Híbrido também entre serviços e com o banco | S | P onde os dois lados suportam | P, com teste de fumaça a cada deploy | idem |
| Token de convite, recuperação, sessão e chave de API: 32 bytes aleatórios, guardado como hash | P | P | P | `cryptography` §2 |
| Senha em Argon2id (só com identidade própria ou por biblioteca) | P | P | P | `cryptography` §4 |
| Clássico assimétrico (RSA, curva elíptica) só como exceção registrada | P | P | P, com data de revisão | `cryptography`, pack `crypto-inventory.md` |
| Inventário criptográfico | S | P | P | idem |
| Campo sensível cifrado na aplicação, em envelope, **amarrado ao tenant e ao registro** | S | P | P | `cryptography`, pack `field-encryption.md` |
| Chave de dados por tenant | — | S | P quando o contrato pedir | idem |
| Rotação de chave ensaiada | — | S | P | idem |
| Assinatura pós-quântica (ML-DSA) em token próprio | — | S | P onde todos os verificadores suportam | `cryptography`, pack `post-quantum.md` |

O que SaaS acrescenta à skill `cryptography`:

- **O dono do dado é o tenant.** O dado adicional autenticado da cifra de campo leva `tenantId` e id do registro: cifrado copiado para outro tenant não abre.
- **Chave por tenant viabiliza a exclusão com comprovante** — excluir a chave torna o dado ilegível também nos backups ([tenant-lifecycle.md](tenant-lifecycle.md)).
- **Token do provedor de identidade é a exceção clássica típica**: vida curta, validado no adaptador, linha no inventário ([identity.md](identity.md)).

## 2. Testes de segurança

Numeração das camadas conforme a skill `security-testing` §2.

| # | Camada | Quando roda | Pequeno | Médio | Escala |
|---|---|---|---|---|---|
| 1 | Suíte própria de segurança (§3 abaixo) | Todo PR | P | P | P |
| 2 | Segredo no diff | Todo PR | P | P | P |
| 3 | Falha conhecida em dependência (reprova em alta ou crítica) | Todo PR | P | P | P |
| 4 | Alerta e atualização de dependência, com aviso no canal do time | Diário e semanal | P | P | P |
| 5 | Análise estática de segurança | Todo PR | S | P | P |
| 6 | Lint de segurança da linguagem | Todo PR | S | S | P |
| 7 | Assinatura e procedência de pacotes | Todo PR | S | P | P |
| 8 | Varredura da imagem de container | No deploy | — sem container | P | P |
| 9 | Varredura do código de infraestrutura | PR de infraestrutura | S | P | P |
| 10 | Inventário de componentes (SBOM) | Push nas branches de ambiente | — | S | P |
| 11 | Segredo no histórico inteiro | Semanal | S | P | P |
| 12 | Varredura dinâmica passiva | Semanal | — | P | P |
| 13 | Fuzzing de API | Semanal | — | P | P |
| 14 | Varredura dinâmica ativa, autenticada com um usuário de cada tenant | Manual, ambiente descartável | — | S | P |
| 15 | Fuzzing profundo | Manual, ambiente descartável | — | S | P |
| 16 | Modelos de falhas conhecidas | Manual, ambiente descartável | — | S | P |
| 17 | Pentest por agente de IA | Manual, só no CI, ambiente descartável | — | S | P |
| 18 | Pentest externo | Antes do lançamento e a cada mudança grande de acesso | — | S | P |

Registre as camadas adotadas pelo template da skill `security-testing` (pack `plan-template.md`), com o gatilho das que ficaram de fora.

## 3. Suíte própria: o que SaaS acrescenta

Os grupos gerais (inventário de rotas, permissão, anti-enumeração, sessão, entrada, privacidade) estão na skill `security-testing`, pack `security-suite.md`. Em SaaS o "dono" é o tenant, e entram estes grupos:

| Grupo | O que prova | Padrão a partir de |
|---|---|---|
| Isolamento entre tenants | Para cada rota com id: usuário do tenant A pedindo recurso do B recebe o mesmo 404 do inexistente, e o recurso do B fica idêntico ([tenancy.md](tenancy.md)) | Pequeno |
| Id estrangeiro no payload | `projectId` de outro tenant ao criar tarefa é recusado e nada é gravado | Pequeno |
| Vínculo removido | Token ainda válido de quem saiu do tenant é recusado no pedido seguinte | Pequeno |
| Limite de plano | N−1 e N passam; N+1 é recusado sem gravar ([plans-and-limits.md](plans-and-limits.md)) | Pequeno |
| Acesso por plano | Plano sem a funcionalidade recusa sem gravar; conta em somente leitura não escreve, mas paga e exporta ([plan-access.md](plan-access.md)) | Pequeno (quando há plano pago) |
| Inventário de plano | Toda rota declara efeito e funcionalidade; a matriz commitada é a gerada | Médio |
| Webhook de cobrança | Assinatura inválida é recusada; repetido e fora de ordem não duplica nem regride o estado ([billing.md](billing.md)) | Médio (quando há cobrança) |
| Equipe interna | Papel interno não funciona fora da sessão de suporte; sessão expirada é recusada; tudo deixa auditoria ([authorization.md](authorization.md)) | Médio |
| Limite de taxa por tenant | O limite de um tenant não afeta o vizinho | Médio |
| Cifra por tenant | Cifrado de um tenant não abre com o contexto de outro | Médio (quando há campo cifrado) |
| Funcionalidade de IA | Conteúdo de um tenant com instrução embutida não faz o modelo revelar nem alterar dado de outro; o orçamento de um tenant não é consumido pelo vizinho | Pequeno (quando há IA) |

## 4. Teste ativo em SaaS

Siga o runbook da skill `security-testing` (pack `active-testing.md`). O que muda:

- O ambiente descartável nasce com **dois tenants** fictícios e um usuário de cada papel em cada um.
- Varredura dinâmica "autenticada" com usuário de um tenant só não enxerga acesso cruzado — a falha que mais importa aqui — e conta como achado grave na revisão.
- Todo acesso cruzado encontrado é crítico: vira teste de isolamento antes da correção.
