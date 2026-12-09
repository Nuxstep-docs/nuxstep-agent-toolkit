# Desenho de casos e de asserções

O RED prova que o teste veio antes do código. Não prova que o teste é **forte**: um teste pode falhar sem a implementação e continuar passando com a implementação errada. Este pack cobre o que torna um teste capaz de pegar o erro — quais casos listar, o que afirmar e como provar.

## 1. Lista de casos por tipo de entrada

Percorra as entradas e regras da operação. Cada linha aplicável vira pelo menos um caso.

| A operação recebe ou decide… | Casos obrigatórios |
|---|---|
| **Id de um registro** | **Vizinho**: arranje um segundo registro de outro dono (conta, usuário, tenant). O alvo muda; o vizinho fica idêntico. Id do vizinho usado por quem não é dono → recusado como inexistente. Com um registro só no arranjo, a falta do filtro passa despercebida |
| **Limite** (quantidade, valor, prazo) | Três casos: N−1, N e N+1 — o erro mora na troca de `<` por `<=` |
| **Booleano / flag** | Os dois sentidos; um só não prova que a flag é lida |
| **Gravação que cria e altera** | Criar e alterar; alterar preserva os campos que não vieram |
| **Estado** | Cada transição permitida e cada transição proibida do modelo |
| **Lista** | Vazia, um item, vários; ordem e limite de página quando existem |
| **Tempo** | Antes, exatamente no prazo e depois (relógio por port) |
| **Regra que recusa** | Uma violação por caso (não várias juntas: não se sabe qual recusou) |
| **Etapas com efeito externo** | Queda depois de cada etapa e repetição sem duplicar (pack `multi-step-operations.md` da skill `software-architecture`) |

## 2. O que afirmar

1. **Valor esperado escrito à mão no teste.** Nunca calculado pela função em teste, por uma cópia da regra dentro do teste, nem comparado com o texto de uma consulta: nos três casos o teste repete a implementação e passa com ela errada.
2. **Depois de toda recusa, nada mudou.** Além do erro, afirme que o estado ficou igual (repositório com os mesmos registros) e que nenhum efeito saiu (spy de e-mail, cobrança ou evento vazio). Recusar depois de gravar é o defeito mais comum que o "lançou erro" não pega.
3. **Erro pelo motivo certo.** Tipo e código do erro, não só "lançou" ou só o status HTTP: 403 por perfil e 403 por conta alheia são regras diferentes.
4. **Efeito pelo conteúdo.** Para quem foi, com o quê — não apenas que o port foi chamado.
5. **O vizinho.** Sempre que houve um segundo registro no arranjo, afirme que ele não mudou.

## 3. Asserções que não provam nada

| ❌ Parece teste | Por que não prova | ✅ Em vez disso |
|---|---|---|
| `toHaveBeenCalled()` sem argumentos | Passa chamando com o dado errado | Verifique os argumentos, ou o estado no fake |
| Só o status HTTP | Não distingue qual regra respondeu | Status + código do erro + nada gravado |
| Asserção dentro de `if` ou de laço sobre lista que pode vir vazia | Não executa e o teste passa | Afirme antes o tamanho/condição, sem ramificar |
| `skip` condicional (por ambiente, por dado) | Some sem ninguém ver | Falhe com mensagem clara quando o pré-requisito falta |
| `toBeDefined()`, `toBeTruthy()`, "não lançou" | Quase qualquer retorno passa | O valor exato |
| Esperado calculado pela função em teste | Tautologia | Literal escrito à mão |
| `try/catch` no teste sem falhar quando não lança | O caminho sem erro passa em silêncio | `rejects`/`raises` do runner |
| Texto da consulta (SQL gerado) | Fixa a forma, não o resultado | Efeito no banco real |

## 4. Prova por mutação

O complemento do `verify-red.sh`: depois do verde, **quebre a regra no código e veja o teste falhar**.

1. Para cada guarda, filtro, id e limite que a mudança introduziu, faça uma mutação por vez: remova o `if`, troque `<` por `<=`, tire o filtro de dono, use o id errado, inverta o booleano.
2. Rode os testes da unidade. **Algum teste tem de falhar.** Nenhum falhou → a regra está sem proteção: falta um caso.
3. Desfaça a mutação e registre: linha mutada → teste que falhou (ou "nenhum").

Regra de autorização, de dono do dado e de dinheiro **sem teste que falhe na mutação** é achado grave em revisão. Quem recebeu os testes prontos (escritos por outro agente) não escreve o teste que falta alinhado ao próprio código: reporta a lacuna, e o caso volta para quem escreve os testes a partir da especificação.

Ferramenta de mutação automática rodando no CI é assunto do [strict-mode.md](strict-mode.md).

## 5. Tabela de casos (template do relatório)

```markdown
| Caso | Critério / invariante de origem | Implementação errada que este caso pega |
|---|---|---|
| Cancela assinatura de outra conta → recusado como inexistente | CA-3; invariante "só o dono cancela" | Buscar por id sem filtrar pela conta |
| Limite de 3 tentativas: a 3ª passa, a 4ª é recusada | CA-5 | `<=` no lugar de `<` |
| Recusa por saldo: nada gravado, nada cobrado | CA-2 | Cobrar antes de validar |
```

A terceira coluna é o teste do teste: se você não consegue nomear a implementação errada que o caso pegaria, o caso não acrescenta nada.
