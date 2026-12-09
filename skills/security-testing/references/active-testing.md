# Testes que atacam de verdade (runbook)

Vale para as camadas 14 a 18: varredura dinâmica ativa, fuzzing profundo, modelos de falhas conhecidas, pentest por agente de IA e pentest externo.

## 1. Ambiente descartável

1. **Crie o ambiente para a execução**, pelo mesmo código de infraestrutura dos demais, em conta ou projeto de nuvem separado da produção.
2. **Popule com dado fictício de pelo menos dois donos** (usuários, contas ou tenants) e um usuário de teste para cada um — sem isso o teste não enxerga acesso cruzado.
3. **Sem segredo de produção**: credenciais geradas para o ambiente; integrações externas apontam para sandbox ou dublê.
4. **Restrinja a rede de saída** do executor ao alvo.
5. **Rode com tempo máximo** definido no job.
6. **Destrua o ambiente ao fim**, inclusive em falha (etapa que roda sempre).

**Pronto quando:** o relatório está anexado ao PR ou à issue, o ambiente não existe mais e nenhum segredo de produção esteve no job.

## 2. Varredura dinâmica ativa e fuzzing profundo

- Parta do OpenAPI publicado pelo próprio build — o mesmo contrato que os clientes usam.
- Autentique com um usuário de **cada dono**; a ferramenta precisa tentar o recurso de um com a sessão do outro.
- Todo 500 do relatório é bug e vira item de trabalho; todo acesso cruzado é crítico.
- Falso positivo é registrado no arquivo de configuração da ferramenta, com motivo.

## 3. Agente de IA atacante

- **Só no CI**, nunca na máquina de alguém nem com acesso ao repositório de produção além do necessário para ler o código.
- **Isolado**: credenciais de teste, rede de saída restrita ao alvo, tempo e orçamento máximos.
- **Ferramenta de ataque é dependência de terceiro como outra qualquer**: versão fixada, origem conferida, produto escolhido por `get_approved_stack` quando disponível (sem a tool, registre a escolha em ADR).
- **O relatório é lido por uma pessoa.** "Passos para reproduzir" viram teste na suíte própria antes da correção; achado que não reproduz é descartado com nota.

## 4. Pentest externo

- **Quando**: antes do lançamento e a cada mudança grande de acesso (novo modelo de permissão, novo tipo de login, nova superfície pública); em contrato, no intervalo que ele exigir.
- **Escopo escrito**: alvos, janelas, contas de teste de dois donos, o que está fora (negação de serviço, engenharia social).
- **Ambiente**: o descartável ou um de homologação sem dado real; produção só com autorização escrita e escopo restrito.
- **Entrada do achado**: cada item vira issue com severidade, dono e prazo, e um teste que o reproduz.
- **Reteste** dos itens críticos e altos pelo mesmo fornecedor, com o resultado guardado como evidência.
