# Modo Estrito — Criptografia

Regras adicionais, aplicáveis SOMENTE quando o `AGENTS.md` do projeto declarar `Rigor do projeto: strict`.

1. **Inventário criptográfico completo e sem exceção vencida** — toda exceção a clássico assimétrico tem gatilho e data de revisão; exceção vencida bloqueia a entrega.
2. **Troca de chaves híbrida exigida em toda conexão sob controle do projeto** (borda, entre serviços, banco), conferida por teste de fumaça a cada deploy; reserva clássica na borda pública só com data de corte.
3. **Assinatura pós-quântica onde todos os verificadores suportam** (ML-DSA-65 ou superior).
4. **Parâmetros do perfil exigido em contrato** — perfil de segurança nacional pede ML-KEM-1024, ML-DSA-87 e SHA-384.
5. **Campo sensível cifrado na aplicação**, em envelope, com chave mestra em cofre; banco e backups guardam só o cifrado.
6. **Chave por dono do dado** (em SaaS, por tenant) quando o contrato pedir: excluir a chave torna o dado ilegível em todo lugar, inclusive nos backups.
7. **Rotação de chave ensaiada** em intervalo definido, com a contagem de cifrados por versão de chave como evidência.
8. **Uso de criptografia verificado por ferramenta** — regra de análise estática falha o CI para algoritmo fora da lista e para import de biblioteca de criptografia fora do adaptador.
9. **Chave mestra em módulo de segurança de hardware** (HSM ou cofre com esse nível) quando o contrato pedir, com acesso auditado.
