# Decisões de SaaS (template)

Preencha no início do projeto, logo depois de classificar o porte (skill `software-architecture`, pack `project-sizing.md`), e cole na constituição ao lado da seção "Porte e Dose". Refaça quando um gatilho disparar.

Como preencher:

- **Uma opção por linha**, com o motivo em uma frase. "A decidir" é resposta válida se vier com a data ou o evento que força a decisão.
- **Escolha a opção mais simples que atende o porte de hoje** e escreva o gatilho que faz subir. A coluna da direita é para quando o gatilho disparar, não antes.
- **Decisão cara de reverter vira ADR**: modelo de isolamento diferente do compartilhado, identidade, provedor de pagamento, qualquer exceção a um princípio.
- **Os princípios não entram como opção**: tenant vindo da identidade, nega por padrão, logs sem dado pessoal, erro com código e a lista permitida de criptografia valem em todas as combinações.
- Onde a linha pede um produto, consulte `get_approved_stack`, quando disponível; sem a tool, registre a escolha e o motivo em ADR.

## Template

```markdown
## Decisões de SaaS

**Tenant:** <empresa | pessoa> — usuário em mais de um tenant: <sim | não>
**Perfil:** <pequeno (validação) | médio (produto) | escala (contrato)> — sinal que decidiu: <...>
**Dado dos clientes:** <comum | pessoal de terceiros | sensível/regulado> — papel na LGPD: <operador | controlador>

| Decisão | Escolha | Motivo | Gatilho para rever | ADR |
|---|---|---|---|---|
| Modelo de isolamento | <tabelas compartilhadas \| schema por tenant \| banco por tenant \| híbrido> | | | |
| Segunda barreira no banco (RLS) | <não \| sim> | | | |
| Resolução do tenant | <claim no token \| subdomínio + vínculo \| caminho + vínculo> | | | |
| Identidade | <serviço gerenciado \| biblioteca no app \| IdP auto-hospedado \| própria> — produto: <...> | | | |
| Fonte do vínculo usuário×tenant | <banco do sistema \| organizações do provedor> | | | |
| MFA | <opcional \| obrigatório para administradores \| obrigatório para todos> | | | |
| SSO por cliente | <não \| sim, por plano> | | | |
| Autorização | <papéis fixos \| permissões por capacidade \| papéis por tenant \| motor de política> | | | |
| Acesso de suporte | <banco com registro manual \| sessão de suporte auditada \| + aprovação> | | | |
| Planos e limites | <arquivo no código \| catálogo no banco \| serviço de direitos> | | | |
| Modelo de entrada | <teste sem cartão \| teste com cartão \| gratuito permanente \| teste reverso \| só pago> | | | |
| Fim do teste e conta expirada | <plano gratuito \| bloqueio \| exclusão após bloqueio> — prazos: carência <N>d, leitura <N>d, bloqueio <N>d | | | |
| Mudança de plano para quem já assina | <manter \| manter até renovar \| migrar com aviso> — aviso <N>d | | | |
| Matriz de acesso por plano | <não há \| gerada e conferida no CI> | | | |
| Cobrança | <manual \| checkout hospedado \| + cobrança por uso> — provedor: <...> | | | |
| Nota fiscal | <manual \| automática> — fornecedor: <...> | | | |
| Operações em etapas | <síncrono com controle \| outbox + worker \| fila/eventos> | | | |
| Trilha de auditoria | <tabela só de inclusão \| + tela do cliente \| + cadeia de hashes> | | | |
| Sigilo em repouso | <disco do provedor \| + campo sensível cifrado em envelope \| + chave por tenant> | | | |
| Exceções a pós-quântico | <nenhuma \| lista no inventário criptográfico> — ex.: certificado público, token do provedor | | | |
| Testes de segurança | <camadas de PR \| + agendadas \| + manuais em ambiente descartável> — pentest externo: <não \| antes do lançamento> | | | |
| Endereço do tenant | <caminho \| subdomínio \| + domínio próprio do cliente> | | | |
| Ações da equipe sobre tenants | <roteiro escrito \| console interno auditado \| + aprovação> | | | |
| Medição de uso | <não há \| contador local \| + envio ao provedor de cobrança> | | | |
| Encerramento | <bloqueio + exclusão manual \| etapas automáticas> — prazos: leitura <N>d, retenção <N>d | | | |
| Exportação | <pelo suporte \| pelo próprio cliente> | | | |

**Deliberadamente fora por enquanto:** <ex.: SSO, papéis por tenant, cobrança por uso>
**Gatilhos para subir de perfil:** <ex.: primeiro pagamento em produção; primeiro cliente com contrato; primeiro dado sensível>
```

## Template curto (porte pequeno)

No porte pequeno use **só este**, não o template completo: uma página, sem ADR além dos que a linha pede.

```markdown
## Decisões de SaaS (validação)

**Tenant:** <empresa | pessoa> · **Sinal que decidiu o porte:** <...>

| Decisão | Escolha | Gatilho para rever |
|---|---|---|
| Isolamento | Tabelas compartilhadas com `tenant_id` + teste do vizinho | <primeiro dado sensível → RLS> |
| Identidade | Serviço gerenciado: <produto> | <cliente pede SSO> |
| Papéis | Fixos por vínculo: <dono, membro> | <"admin pode tudo" deixa de descrever o produto> |
| Pagamento | <manual | link do provedor> — situação gravada como estado, alteração auditada | <primeiro pagamento automático> |
| Quem não paga | <somente leitura por ação manual | nada por enquanto> | <...> |
| Suporte | Acesso ao banco com registro (quem, quando, por quê) | <segunda pessoa operando> |
| Operação | Backup com restauração testada · ambiente separado de produção · captura de erros | — |
| No PR | Testes de isolamento · segredo no diff · auditoria de dependências | <primeiro pagamento → análise estática> |

**Fica para depois (uma linha cada, com gatilho):** <...>
```

## Combinações de partida

Ponto de partida, não receita: ajuste pelas respostas do §1 da skill.

| Decisão | Pequeno (validação) | Médio (produto) | Escala (contrato) |
|---|---|---|---|
| Isolamento | Compartilhado | Compartilhado + RLS | Híbrido |
| Identidade | Serviço gerenciado | Serviço gerenciado ou biblioteca | Gerenciado com SSO ou IdP auto-hospedado |
| Vínculo | Banco do sistema | Banco do sistema | Organizações do provedor, se houver SSO por cliente |
| Autorização | Papéis fixos | Permissões por capacidade | Papéis por tenant |
| Planos | Arquivo com versões | Catálogo no banco | Catálogo + ajustes por tenant |
| Conta expirada | Somente leitura por ação manual | Escada automática | + avisos e prazos por contrato |
| Acesso por plano nas rotas | Declaração + guard | + inventário e matriz gerada | + teste gerado da matriz |
| Cobrança | Manual ou link | Checkout hospedado | + uso medido e conciliação diária |
| Etapas | Síncrono com controle | + outbox para secundários | Fila onde o fluxo pede |
| Auditoria | Tabela | + tela do cliente | + cadeia de hashes |
| Encerramento | Bloqueio + manual escrito | Etapas automáticas | + comprovante de exclusão |
| Sigilo em repouso | Disco do provedor | Campo sensível em envelope | Chave por tenant |
| Testes de segurança | Camadas de PR | + agendadas | + manuais e pentest externo |

## Sinais de dose errada

- **Excesso** — banco por tenant sem contrato que peça; IdP auto-hospedado sem quem opere; motor de política para três papéis; fila para um fluxo de duas etapas; catálogo de parâmetros editável antes do primeiro cliente.
- **Falta** — cobrança em produção sem webhook conferido; plano vendido editado no lugar; teste gratuito sem destino definido para o fim; segundo cliente pagante sem teste do vizinho; dado sensível com filtro só no repositório; suporte entrando no banco sem registro; cancelamento que apaga.
