# Modo Estrito — Testes de Segurança

Regras adicionais, aplicáveis SOMENTE quando o `AGENTS.md` do projeto declarar `Rigor do projeto: strict`. Correspondem à coluna **Escala**.

1. **Todas as 18 camadas são padrão.**
2. **Camadas manuais em agenda fixa** — varredura ativa, fuzzing profundo, modelos de falhas e agente de IA a cada versão maior ou trimestre, o que vier primeiro.
3. **Pentest externo antes do lançamento** e no intervalo do contrato, com reteste dos itens críticos e altos.
4. **Rota com id sem caso de acesso cruzado falha o inventário** — o teste de inventário cruza a lista de rotas com os casos da suíte.
5. **Prazo de correção escrito e medido**: crítico e alto têm prazo máximo, e o cumprimento vira indicador.
6. **SBOM guardado por versão publicada**, consultável quando uma falha nova é divulgada.
7. **Dependências fixadas e com procedência conferida**; período de espera para versão nova como padrão.
8. **Exceção vencida bloqueia a entrega** — a data de validade é conferida pelo pipeline.
9. **Resultados guardados como evidência** (relatórios, execuções agendadas, retestes) pelo prazo que o contrato ou a certificação exigir.
