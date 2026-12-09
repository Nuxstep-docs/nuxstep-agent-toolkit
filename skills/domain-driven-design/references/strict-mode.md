# Modo Estrito — Domain-Driven Design

Regras adicionais, aplicáveis SOMENTE quando o `AGENTS.md` do projeto declarar `Rigor do projeto: strict`.

1. **Modelo de domínio como gate** — todo módulo com regra de negócio tem a seção "Modelo de domínio" aprovada pelo humano antes da primeira task de código; PR que muda agregado, transição ou porta sem atualizar a seção é reprovável.
2. **Teste de arquitetura por lista do que é PERMITIDO** — cada camada declara o que pode importar (domínio: só o próprio módulo e o núcleo compartilhado; aplicação: domínio e portas). Lista só do proibido deixa cada biblioteca nova passar despercebida.
3. **Globais indeterminísticos barrados por lint** — relógio, gerador aleatório, gerador de id e leitura de variável de ambiente são proibidos em domínio e aplicação por regra de lint, com mensagem que aponta a porta correta.
4. **Fronteira entre módulos verificada por ferramenta** — import de `domain/`, `application/` ou `infrastructure/` de outro módulo falha no CI; só a API pública do módulo é importável.
5. **Toda transição da tabela de estados tem teste** — permitidas e proibidas; a tabela do modelo e a suíte não podem divergir.
6. **Efeito entre módulos exige ADR** — toda porta síncrona ou evento novo entre módulos é registrado (origem, dono da regra, transação, o que acontece na falha).
7. **Dinheiro nunca em ponto flutuante** — value object único no núcleo compartilhado, em unidade mínima inteira (centavos) com moeda.
