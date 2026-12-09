# Estratégia de teste por componente

O ciclo (red-green-refactor) diz COMO; este pack diz **o que testar onde** ao planejar a suíte de uma feature ou auditar cobertura existente.

## Pirâmide como orçamento

Muitos testes de unidade (rápidos, focados), alguns de integração (médios), poucos e2e (lentos, alta confiança). Pirâmide invertida — e2e pesado sobre unidade rala — é suíte que demora, flake-a e ninguém roda.

## Por tipo de componente

| Componente | Testar com | O que importa |
|---|---|---|
| **Regra de negócio / use case** | Unidade, estilo Chicago (objetos reais) | Todas as variações da regra; é aqui que mora a maioria dos testes |
| **Endpoint/API** | Unidade na regra + integração na camada HTTP (status, validação, serialização) | Contrato: um consumidor existente não pode quebrar sem o teste acusar |
| **Repositório/adapter de banco** | Integração com banco real (Testcontainers — skill da stack), pela bateria de contrato do port (pack `test-doubles.md`) | O **efeito**: o que foi gravado e o que a leitura devolve, com filtros de conta/excluído. Asserção sobre o texto da consulta não prova nada; mock de ORM também não |
| **Pipeline/consumer de dados** | Unidade na transformação + **idempotência** (processar 2× = mesmo resultado) e validação de entrada | Mensagem duplicada/malformada é o caso normal (skills `kafka`/`rabbitmq`) |
| **Frontend** | Componente por comportamento (`getByRole`) + e2e dos fluxos críticos (skill `playwright`) + a11y | O que o usuário vê e faz, não detalhes de render |
| **Infra/deploy** | Smoke test pós-deploy nos fluxos-chave | "Subiu e responde" verificado por máquina, não por fé |

## Segurança em API com autenticação

Onde o teste entra faz diferença: testar token vencido em cada rota é repetição; não testar o dono do dado em cada rota é buraco.

**Uma vez por aplicação**
- Autenticação no guard: sem token, token vencido e token forjado (assinatura inválida) são recusados.
- **Lista fixa de rotas públicas**: um teste enumera as rotas registradas e compara as públicas com uma lista escrita à mão. Rota nova que nasce pública sem entrar na lista quebra o teste.
- **Matriz perfil × permissão**: uma tabela no teste (perfil, rota, permitido?) conferida por laço. Mudou a permissão, muda a tabela — de propósito, num diff que o revisor vê.

**Em cada rota protegida**
- Recusa com o **perfil mais próximo** do exigido (o imediatamente abaixo), não com um usuário sem perfil algum.
- **Conta alheia por todo canal que carrega id**: caminho, query, corpo e cabeçalho. Cada um é um caso; o defeito típico é validar o id do caminho e confiar no do corpo.
- **Sujeito em estado inválido**: usuário excluído ou bloqueado com token ainda válido é recusado.

Aplicação sem perfis ou sem dado por dono: marque N/A, não invente a matriz.

## Jornada ponta a ponta

Uma jornada por **fluxo crítico** da especificação (ex.: cadastrar → assinar → usar → cancelar), por HTTP real e banco real, só com terceiros externos substituídos. É ela que prova que as peças testadas em separado funcionam juntas. Uma por fluxo crítico, não uma por endpoint: o detalhe continua na unidade.

## O que cobrir, o que pular

- **Cobrir**: caminho crítico de negócio, tratamento de erro (o caminho triste é onde mora o incidente), segurança (seção acima), integridade de dados, casos por tipo de entrada (pack [case-design.md](case-design.md)).
- **Pular**: getters/setters triviais, código do framework, script descartável. Teste que nunca pode falhar é custo sem informação.

## Plano de teste (saída ao planejar)

Para cada área da feature: o que testar · tipo de teste · exemplo de caso. Lacunas de cobertura apontadas contra o caminho crítico, não contra percentual (percentual é assunto do strict-mode).
