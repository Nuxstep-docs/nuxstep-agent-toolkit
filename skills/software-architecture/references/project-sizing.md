# Porte do projeto e dose de processo

Classifique o porte **antes** de escrever a constituição e registre na seção "Porte e Dose" dela. O porte decide quanta cerimônia o projeto carrega: processo de sistema crítico num site institucional é desperdício; processo de site num sistema que move dinheiro é dívida que cobra em produção.

## 1. Sinais

| Sinal | Pequeno | Médio | Escala |
|---|---|---|---|
| Regra de negócio | CRUD, conteúdo, automação | Alguns módulos com regra e estados | Domínio rico, vários módulos que se afetam |
| Dinheiro, dado sensível ou obrigação legal | Não | Em um ponto isolado | No centro do produto |
| Vida útil | Semanas a meses; descartável | Anos, com evolução moderada | Anos, com evolução contínua |
| Quem desenvolve em paralelo | 1 pessoa ou agente | 2–3 | Vários agentes/pessoas em fila |
| Carga e disponibilidade | Baixa; queda tolerável | Uso diário; queda incomoda | Queda custa receita ou contrato |
| Integrações externas | 0–1 | Algumas | Muitas, com contrato |

**Regra de classificação:** vale o sinal de **risco** mais alto (dinheiro, dado sensível, obrigação legal, custo de queda), não a média. Um sistema pequeno que cobra cartão é, no mínimo, médio. Na dúvida entre dois portes, comece pelo menor e registre o gatilho que faz subir.

## 2. Dose por porte

| Prática | Pequeno | Médio | Escala |
|---|---|---|---|
| Fluxo SDD (spec → plan → tasks) | Spec curta; plan e tasks só em feature não trivial | Completo por feature | Completo por feature |
| Arquitetura (skill `software-architecture`) | Função pura separada de I/O | Ports para persistência e APIs; use cases onde há regra | Hexágono completo, pastas por módulo |
| Modelo de domínio escrito | Não | Nos módulos com regra | Em todo módulo com regra + mapa de módulos |
| Operação em etapas com efeito externo ([multi-step-operations.md](multi-step-operations.md)) | Síncrono com controle onde houver dinheiro ou acesso | Síncrono com controle; outbox para efeitos secundários | Outbox, fila ou eventos conforme o fluxo |
| ADR | Só exceção a padrão | Decisão cara de reverter | Idem + análise de impacto em toda mudança de ADR |
| Testes | Comportamento principal coberto | TDD em regra de negócio; RED provado no PR | Idem + testes de arquitetura no CI + integração real |
| Quem escreve o teste | O próprio desenvolvedor | Agente separado em regra de negócio | Agente separado em regra de negócio |
| Backlog e papéis (skills `github-*`) | Lista simples | Issues com critérios; desenvolvedor e revisor separados | Idem + limite de fluxo e fila de decisão |
| Revisão de prontidão ([spec-readiness.md](spec-readiness.md)) | Uma passada na spec | Spec e plano | Spec, plano e issues |
| `Rigor do projeto` | `essential` | `essential` (ou `strict` nos módulos de risco) | `strict` |

## 3. Sinais de dose errada

- **Excesso** — ADR para escolha reversível; camadas e ports sem regra para proteger; issue de uma linha com oito critérios; mais tempo em processo do que em entrega num projeto sem risco.
- **Falta** — regra de negócio espalhada sem modelo; decisão reaberta a cada PR; revisor encontrando erro de desenho em código pronto; dois agentes mexendo no mesmo arquivo sem dependência declarada.

## 4. Reclassificar

O porte é revisto quando um sinal muda (primeiro pagamento, primeiro dado sensível, segundo agente em paralelo, primeiro cliente com contrato). Subir de porte é decisão registrada: atualize a constituição e, se mudar a arquitetura, abra ADR.

## Template (seção da constituição)

```markdown
## Porte e Dose
- **Porte:** pequeno | médio | escala — <sinal que decidiu>
- **Rigor do projeto:** essential | strict
- **Práticas ligadas:** <as da coluna do porte; cite o que foi deliberadamente deixado de fora>
- **Gatilhos para subir de porte:** <ex.: primeiro pagamento em produção>
```
