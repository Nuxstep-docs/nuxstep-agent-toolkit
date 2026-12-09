<!-- INSTRUÇÃO PARA O AGENTE: Este é o artefato da FASE 2: PLAN. O agente local DEVE OBRIGATORIAMENTE ler o arquivo `spec.md` gerado anteriormente E as "Skills" globais antes de preencher este plano. Crie em /specs/features/nome-da-feature/plan.md -->
# Plano Técnico: {{FEATURE_NAME}}

## 1. Resumo da Solução
(Breve explicação de alto nível de como resolveremos a `spec` em termos de engenharia. Qual é o plano de ataque?)

## 2. Modelo de Domínio
(Preencha ANTES do banco: a tabela é consequência do modelo. CRUD sem regra de negócio, frontend puro ou infraestrutura: escreva "N/A — <motivo>". Template completo e critério de pronto: skill `domain-driven-design`, pack `domain-model-template.md`.)
- **Agregados e invariantes:** (quem é dono de quê; o que nunca pode ser verdade)
- **Value objects:** (dado com regra, formato ou unidade — e a regra que cada um concentra)
- **Estados e transições:** (de → para, método de negócio, e o que é PROIBIDO)
- **Portas para outros módulos:** (efeito que acontece junto = porta síncrona na mesma transação; efeito secundário = evento após o commit)
- **Parâmetros:** (prazos e limites que são dado de configuração, não constante)
- **Dúvidas abertas para o humano:**

## 3. Alterações de Banco de Dados / Estado
(Se não houver, escreva "N/A")
- **Migrations SQL necessárias:** (Ex: `ALTER TABLE ...`)
- **Novas Tabelas / Índices:**
- **Esquemas NoSQL / Filas Kafka:**

## 4. Componentes e Arquivos Afetados
Liste os diretórios e principais componentes arquiteturais que serão criados ou editados. Use a árvore de pastas.
- `src/domain/...`
- `src/application/use-cases/...`
- `src/infrastructure/adapters/...`

## 5. Integrações de Rede e Segurança
- **Chamadas Externas (Outbound):** Nós chamaremos quais APIs de terceiros? Quais são os Timeouts? Tem Circuit Breaker?
- **Processos em etapas (falha parcial):** alguma operação faz dois ou mais efeitos que não cabem na mesma transação (cobrar e ativar, gravar e notificar, gerar e enviar arquivo)? Para cada uma, preencha a tabela do pack `multi-step-operations.md` (skill `software-architecture`): etapa, idempotência, o que fica inconsistente se o processo morrer depois dela e quem retoma — e diga o desenho escolhido (síncrono com controle, outbox + worker ou fila/eventos). Nenhuma: escreva "N/A".
- **Segurança (Inbound):** Qual a regra de autenticação (JWT)? Tem rate limiting? Quais *roles* podem acessar?

## 6. Observabilidade (Instrumentação)
Como saberemos que a funcionalidade está saudável em produção?
- **Métricas Prometheus:** (Ex: Criar métrica `payment_processed_total`)
- **Logs:** Onde injetaremos logs JSON de erro/auditoria?

## 7. Estratégia de Testes
- **Testes de queda:** para cada processo em etapas, o teste que derruba o fluxo depois de uma etapa e prova que a retomada termina sem duplicar o efeito.
- **Testes Unitários:** Quais invariantes e transições proibidas do modelo viram teste? O que vamos substituir por dublê? (apenas ports)
- **Testes de Integração:** O que precisa de um container de banco (ex: Testcontainers) para testar a rota inteira?
