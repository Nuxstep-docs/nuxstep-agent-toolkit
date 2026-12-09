# Pós-quântico: o que já existe e o que ainda é exceção

Conferido em dezembro de 2026. Suporte em produto muda rápido — reconfira a tabela antes de decidir, e trate versão de produto como fato dinâmico (tool MCP `get_approved_stack`, quando disponível; sem ela, a nota de versão do próprio produto).

## 1. Por que agora

- **Gravar hoje, abrir depois.** Tráfego cifrado com troca de chaves clássica pode ser guardado e aberto quando houver computador quântico. Sigilo é retroativo; por isso a troca de chaves vem primeiro.
- **Assinatura não é retroativa.** Forjar exige o computador quântico no momento do uso — a assinatura pós-quântica segue o calendário do ecossistema.
- **Calendário do NIST** (IR 8547): RSA, ECDSA, EdDSA e ECDH depreciados depois de 2030 e proibidos depois de 2035, em todos os tamanhos de chave.

## 2. Situação por ponto do sistema

| Ponto | Situação | O que fazer |
|---|---|---|
| Troca de chaves em TLS 1.3 | Padronizada (RFC 10024) e ligada por padrão em OpenSSL 3.5+, Node 22.20+ e 24.5+, Go 1.24+ | **Exigir.** Em balanceador ou borda de nuvem, declare a política pós-quântica no código de infraestrutura — o padrão da ferramenta pode ser a política antiga |
| Conexão com banco e entre serviços | Depende da versão de TLS da biblioteca dos dois lados | Exigir onde os dois lados suportam; registrar onde não |
| Assinatura de token (JOSE) | ML-DSA padronizado (RFC 9964), suportado em Node 24.7+ e na biblioteca `jose` 6.1+ | Viável quando **todos** os verificadores suportam. Token fica com cerca de 4,5 KB: não cabe em cookie |
| Certificado TLS público | Nenhuma autoridade pública emite certificado com assinatura pós-quântica | **Exceção**: certificado clássico + troca de chaves híbrida. O sigilo fica protegido; a autenticação migra quando as autoridades emitirem |
| Token do provedor de identidade | Provedores gerenciados assinam com RSA ou curva elíptica | **Exceção**: token de vida curta; a validação fica no adaptador, pronta para trocar |
| Cofre de chaves da nuvem | Varia: há cofres com chaves ML-DSA e ML-KEM, e há cofres só com RSA, curva elíptica e AES — é o caso do Azure Key Vault | Use chave **simétrica** AES-256 no cofre para cifra em envelope (já resistente). Assinatura pós-quântica com chave em cofre: só onde o cofre suporta |
| Cliente antigo na borda pública | Navegador ou integração sem suporte ao híbrido | **Exceção**: aceitar o clássico como reserva, medir a proporção e definir data de corte |

Cada exceção entra no inventário ([crypto-inventory.md](crypto-inventory.md)) com dono e gatilho. Quando um item "ainda não" virar "já existe", migrar é entrega planejada, não iniciativa de alguém.

## 3. Híbrido ou puro

Híbrido combina um algoritmo clássico com um pós-quântico e protege se qualquer um dos dois resistir. É o padrão de fato da web para troca de chaves e a recomendação do órgão alemão (BSI); o NIST aceita; a agência americana de segurança nacional mira o pós-quântico puro. Padrão da casa: **híbrido na troca de chaves**; puro só quando um contrato exigir.

## 4. Fontes e o que não foi confirmado

Lidas na fonte: NIST IR 8547 (versão final, outubro de 2026 — calendário 2030/2035 e categorias de segurança); FIPS 203, 204 e 205; RFC 10024 (TLS híbrido) e RFC 9964 (ML-DSA em JOSE); OWASP *Password Storage*, *Cryptographic Storage* e *Key Management Cheat Sheets*; OWASP Top 10 2025, A04 *Cryptographic Failures*; notas de versão de OpenSSL, Node e Go; documentação de tipos de chave do Azure Key Vault.

Vistas só em fonte secundária — confirme antes de basear uma decisão nelas: suporte a chaves pós-quânticas em AWS KMS, Google Cloud KMS, Vault e OpenBao; padrão por navegador; situação da emissão de certificados pós-quânticos públicos; configuração de grupos híbridos em PostgreSQL e nginx; detalhes do perfil CNSA 2.0 e a posição da agência francesa (ANSSI).

Em aberto no NIST: FIPS 206 (FN-DSA) e o padrão do HQC não foram publicados; a revisão do GCM (SP 800-38D) está em consulta.
