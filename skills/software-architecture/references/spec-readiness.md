# Revisão de prontidão (spec, plano e issues)

Roda nos três portões do fluxo: ao fechar a **spec**, ao fechar o **plano** e antes de criar as **issues**. O objetivo é achar no Markdown, onde corrigir é barato, o que o desenvolvedor teria de adivinhar no código.

## Método

Leia o artefato como **um desenvolvedor sem contexto**: sem a conversa que o gerou, sem acesso a quem escreveu. Para cada ponto em que você teria de escolher entre duas leituras, supor um valor ou inventar um comportamento, registre uma **lacuna**. Não preencha a lacuna por conta própria: quem decide regra de negócio é o humano.

## Checklist

**Spec**
- [ ] Todo requisito tem cenário de sucesso **e** de falha (o que acontece quando a regra é violada).
- [ ] Limites e prazos têm número e unidade ("em até 24h", não "em pouco tempo").
- [ ] Estados e quem pode provocar cada mudança de estado estão nomeados.
- [ ] Termos do negócio são usados com um só sentido (sem dois nomes para a mesma coisa).
- [ ] O que está fora do escopo está escrito.
- [ ] Nenhum requisito contradiz outro, a constituição ou um ADR aceito.

**Plano**
- [ ] Segue o porte registrado na constituição: nem mais camada/processo, nem menos ([project-sizing.md](project-sizing.md)).
- [ ] Feature com regra tem "Modelo de Domínio" aprovado; toda regra da spec aparece nele como invariante, transição ou parâmetro.
- [ ] Efeito em outro módulo diz como acontece (chamada na mesma transação ou evento depois do commit) e quem é o dono do dado.
- [ ] Toda operação em etapas com efeito externo (cobrar, notificar, enviar arquivo) tem a tabela "Processos em etapas": o que fica inconsistente se o processo morrer depois de cada etapa e quem retoma; o desenho (síncrono com controle, outbox ou fila/eventos) está escolhido ([multi-step-operations.md](multi-step-operations.md)).
- [ ] Decisão cara de reverter tem ADR; ADR alterado traz a lista do que afeta.
- [ ] Erros têm código e mensagem definidos; contrato de API tem exemplo de entrada e saída.

**Tasks e issues**
- [ ] Cada uma é implementável sem perguntar nada: objetivo, referências que existem, critérios verificáveis por teste (incluindo os de erro).
- [ ] Critérios dizem o comportamento, não a implementação.
- [ ] Dependências declaradas — inclusive entre issues que mexem nos mesmos arquivos.
- [ ] Nenhuma issue depende de decisão ainda aberta (se depender, nasce bloqueada com o motivo).

## Saída

```markdown
## Revisão de prontidão — <artefato>
**Veredito:** PRONTO | PRONTO COM LACUNAS MENORES | NÃO PRONTO
**Porte considerado:** <pequeno | médio | escala>

### Lacunas (o desenvolvedor teria de adivinhar)
1. <trecho/seção> — <o que falta> — bloqueia: <sim | não>

### Decisões para o humano
#### Decisão: <a pergunta em uma linha>
- **Contexto:** <onde apareceu>
- **Opção A (recomendada):** <o que é> — consequência: <...>
- **Opção B:** <o que é> — consequência: <...>
- **Afeta:** <specs, issues, PRs e ADRs>

### Dose
<excesso ou falta de processo/arquitetura para o porte — ou "adequada">
```

Regras: uma decisão por bloco, sempre com recomendação; lacuna que bloqueia impede o avanço de fase; "PRONTO" sem ter lido o artefato inteiro não existe — diga o que foi lido.
