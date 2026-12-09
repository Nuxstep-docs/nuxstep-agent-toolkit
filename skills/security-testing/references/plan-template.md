# Template — seção "Testes de segurança" do plano

Copie para o plano do projeto e preencha. Remova as linhas das camadas que o porte não pede e registre-as em "Fora por enquanto", com o gatilho.

```markdown
### Testes de segurança
| Camada | Ferramenta | Gatilho | Bloqueia? | Onde avisa |
|---|---|---|---|---|
| Suíte própria [security] | <runner de testes> | Todo PR | Sim | Check do PR |
| Segredo no diff | <...> | Todo PR | Sim | Check do PR |
| Dependências | <...> | Todo PR | Alta/crítica | Check do PR |
| Análise estática | <...> | Todo PR | Severidade alta | Check do PR |
| Imagem de container | <...> | Deploy | Alta/crítica | Canal do time |
| Varredura dinâmica | <...> | Semanal | Abre issue | Canal do time |
| Fuzzing de API | <...> | Semanal | Abre issue | Canal do time |
| <manuais> | <...> | Manual, ambiente descartável | — | Relatório no PR/issue |

**Fora por enquanto (e gatilho para entrar):** <ex.: pentest externo — antes do primeiro cliente com contrato>
**Exceções vigentes:** <achado, motivo, validade>
```

Achado sem dono e sem prazo não entra em "Exceções vigentes": entra no backlog.
