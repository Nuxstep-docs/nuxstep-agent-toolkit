# Agilidade e inventário criptográfico

Leia ao criar qualquer uso novo de criptografia e ao planejar uma migração de algoritmo.

## 1. Agilidade

Algoritmo vai ser trocado — a pergunta é se a troca é uma configuração ou uma reescrita.

- **Algoritmo é configuração atrás de porta**, nunca literal espalhado.
- **Todo artefato diz como foi feito**: cifrado com algoritmo e versão de chave; hash de senha com parâmetros; assinatura com identificador de chave.
- **Verificador aceita lista fechada de algoritmos.** O algoritmo declarado no token nunca escolhe a verificação sozinho; `none` é recusado.
- **Rotação de chave é procedimento escrito e ensaiado**, não plano para o dia do incidente.

## 2. Template do inventário

```markdown
### Inventário criptográfico
| Onde | Para quê | Algoritmo e parâmetros | Resistente a quântico? | Onde fica a chave | Exceção: motivo e gatilho de migração |
|---|---|---|---|---|---|
| Borda HTTPS | Transporte | TLS 1.3, X25519MLKEM768 | Sim (híbrido) | — | Reserva clássica para clientes antigos; cortar quando < 1% |
| Certificado público | Autenticação do servidor | ECDSA P-256 | Não | Plataforma | Sem certificado pós-quântico público; migrar quando houver emissão |
| Campo `documento` | Sigilo em repouso | AES-256-GCM, envelope | Sim | Cofre (chave mestra AES-256) | — |
| Token de sessão | Sessão | Opaco, 32 bytes, SHA-256 no banco | Sim | — | — |
| Token do provedor de identidade | Autenticação | RS256, 10 min | Não | Provedor | Provedor não oferece pós-quântico; rever a cada renovação de contrato |
| Senha | Verificação | Argon2id m=19456, t=2, p=1 | Sim | — | — |
```

Mantenha no repositório do projeto, atualizado na mesma entrega que cria um novo uso de criptografia.

## 3. Quando uma exceção vence

O gatilho de cada exceção é um fato observável ("autoridade pública emite certificado pós-quântico", "provedor de identidade oferece ML-DSA", "clientes sem híbrido abaixo de 1%"). Quando o fato acontece, a migração entra no backlog como entrega planejada; a linha do inventário muda na mesma entrega.
