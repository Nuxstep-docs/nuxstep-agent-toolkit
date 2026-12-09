# Modo Estrito — Arquitetura

Regras adicionais, aplicáveis SOMENTE quando o `AGENTS.md` do projeto declarar `Rigor do projeto: strict`.

1. **Regras de dependência verificadas por ferramenta** — ArchUnit (Java), dependency-cruiser (TS/JS), import-linter (Python) rodando no CI; a regra "domínio não importa framework" vira teste, não convenção.
2. **Hexágono completo obrigatório** em todo serviço com regra de negócio — a escada da dose certa para no último degrau; exceção exige ADR.
3. **Desvio arquitetural = ADR antes do merge** — qualquer dependência nova entre camadas, atalho ou acoplamento deliberado é registrado em `specs/adr/` com motivo e prazo de revisão.
4. **Mapeamento domínio ↔ persistência explícito** — entidade do ORM nunca é a entidade do domínio; mapper no adapter (MapStruct, funções puras), mesmo quando os campos coincidem hoje.
5. **Efeitos indeterminísticos barrados por ferramenta** — a regra "hora, id e acaso por port" já é essencial (corpo da skill); aqui ela vira lint/teste de arquitetura que falha o CI ao encontrar relógio, random, gerador de id ou env lidos direto em domínio/aplicação.
6. **Queda testada em toda etapa** — operação em etapas (pack `multi-step-operations.md`) tem teste de queda **depois de cada etapa**, não só de uma, e alerta de processo parado configurado antes de ir a produção.
7. **Revisão de dependências no PR** — adicionar biblioteca que o domínio importaria é grave; dependência nova entra por adapter.
