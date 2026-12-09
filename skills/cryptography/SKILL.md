---
name: cryptography
description: >-
  Lista fechada de criptografia da Nuxstep e postura pós-quântica: quais
  algoritmos, modos e parâmetros usar para cifrar dado, guardar senha, gerar
  token, assinar e configurar TLS; o que já é resistente a computador quântico,
  o que é exigido hoje e onde o clássico ainda entra como exceção registrada.
  Use antes de cifrar, assinar, fazer hash, gerar token ou segredo, guardar
  senha, escolher algoritmo de JWT, configurar TLS ou certificado e ao revisar
  código que faça qualquer uma dessas coisas — também em pedidos implícitos
  como "criptografa esse campo", "qual hash uso para senha?", "gera um token de
  convite", "isso é seguro contra computador quântico?" ou "pode usar bcrypt /
  RSA / MD5 aqui?".
license: Proprietary
metadata:
  globs: "**/crypto/**,**/*cipher*,**/*crypt*,**/*hash*,**/*token*,**/*password*"
  category: security
  visibility: "public"
---

# Criptografia

Duas ameaças orientam esta skill. A de hoje: ataque automatizado contínuo, que encontra qualquer algoritmo fraco ou parâmetro frouxo. A de amanhã: o computador quântico, que quebra RSA e curvas elípticas — e que já importa agora, porque tráfego cifrado pode ser **gravado hoje para ser aberto depois**.

Lista conferida em dezembro de 2026 (NIST e OWASP; fontes em [post-quantum.md](references/post-quantum.md)). Algoritmo aprovado muda devagar; suporte em produto muda rápido.

## 1. Postura

1. **Só algoritmo da lista do §2.** Nada de primitiva escrita à mão, de modo escolhido de memória ou de exemplo de tutorial. O que não está na lista pede ADR.
2. **Resistente a quântico por padrão** — o §3 diz o que isso significa para cada item da lista.
3. **Híbrido conta como pós-quântico — e é o preferido para troca de chaves.** Clássico + pós-quântico protege se qualquer um dos dois resistir.
4. **Clássico assimétrico sozinho é exceção registrada.** RSA, ECDSA, EdDSA e ECDH entram só onde o ecossistema ainda não oferece alternativa, com linha no inventário e gatilho de migração ([crypto-inventory.md](references/crypto-inventory.md)).
5. **Prefira o desenho que dispensa o assimétrico.** Sessão opaca, HMAC e cifra em envelope com chave simétrica no cofre já são resistentes a quântico e funcionam em qualquer plataforma hoje.
6. **Todo artefato diz como foi feito** — cifrado com algoritmo e versão da chave, hash de senha com parâmetros — para poder ser trocado sem reescrita.

## 2. Lista permitida

| Uso | Use (padrão em negrito) | Não use |
|---|---|---|
| Cifra de dado | **AES-256-GCM** (cifra autenticada) | ECB; CBC ou CTR sem autenticação; DES, 3DES, RC4; cifra própria |
| Hash | **SHA-256**; SHA-384, SHA-512, SHA-3 | MD5, SHA-1, SHA-224 |
| Autenticação de mensagem | **HMAC-SHA-256** com chave de 256 bits | Hash simples da mensagem com segredo concatenado |
| Senha | **Argon2id**; scrypt; PBKDF2 só com exigência de FIPS (§4) | Hash rápido (SHA-*), MD5; bcrypt em sistema novo |
| Derivação de chave | **HKDF-SHA-256** | Hash direto de segredo de baixa entropia |
| Aleatório | **Gerador do sistema** (`crypto.randomBytes`, `randomUUID` e equivalentes) | `Math.random` e similares; semente por tempo |
| Token opaco (convite, recuperação, chave de API, sessão) | **32 bytes aleatórios**, guardado como SHA-256 | Token previsível; token guardado em texto puro |
| Transporte | **TLS 1.3 com troca de chaves híbrida X25519MLKEM768** | TLS 1.1 ou anterior; TLS 1.2 fora de integração legada registrada |
| Encapsulamento de chave | **ML-KEM-768**; ML-KEM-1024 | RSA para cifrar chave (fora de exceção registrada) |
| Assinatura | **ML-DSA-65**; ML-DSA-87; SLH-DSA para o que precisa valer por décadas | RSA abaixo de 3072 bits, PKCS#1 v1.5, DSA; clássico sem exceção registrada |

Notas:

- **GCM tem limite**: nonce aleatório de 96 bits, nunca repetido, e no máximo 2³² cifragens por chave — motivo para chave de dados por dono ou por registro.
- **Comparação de segredo em tempo constante** (`timingSafeEqual` e equivalentes), nunca `===`.
- **Verificador de token aceita lista fechada de algoritmos**; o algoritmo declarado no token nunca escolhe a verificação sozinho, e `none` é recusado.
- **AES-128** continua aprovado pelo NIST; o padrão da casa é 256 porque o custo é o mesmo e é a margem contra o quântico (§3).

## 3. O que é pós-quântico nesta lista

"Pós-quântico" é o nome de uma família de algoritmos **assimétricos** novos. Simétrico e hash não fazem parte dela — e não precisam: já resistem, desde que tenham tamanho suficiente. A lista mistura as duas coisas de propósito:

| Item | Classe | Diante do computador quântico |
|---|---|---|
| ML-KEM, ML-DSA, SLH-DSA | **Pós-quântico por desenho** (FIPS 203, 204, 205) | Feitos para resistir |
| X25519MLKEM768 | **Híbrido** | Protegido pela parte ML-KEM; a parte X25519 sozinha não resistiria |
| AES-256-GCM | Simétrico | **Resistente**: o melhor ataque quântico conhecido (Grover) reduz a força a cerca de 128 bits, ainda inviável |
| SHA-256, SHA-384, SHA-512, SHA-3, HMAC, HKDF | Hash | **Resistente**: o NIST mantém a família sem troca |
| Argon2id, scrypt, PBKDF2 | Hash de senha | **Resistente**: não depende de problema que o quântico quebra; o ponto fraco continua sendo senha fraca |
| Token opaco de 32 bytes | Aleatório | **Resistente**: 256 bits de entropia |
| RSA, ECDSA, EdDSA, ECDH, X25519 sozinho | Clássico assimétrico | **Quebrado** por computador quântico (algoritmo de Shor) — só como exceção registrada |

Regra prática: **o que precisa ser substituído é o assimétrico clássico.** O resto da lista já está do lado seguro com os tamanhos indicados.

## 4. Senhas

Só se aplica quando o sistema guarda senha; com identidade terceirizada, o provedor cuida.

| Algoritmo | Parâmetros mínimos (OWASP) | Quando |
|---|---|---|
| **Argon2id** | 19 MiB de memória (`m=19456`), 2 iterações, paralelismo 1 | Padrão |
| scrypt | `N=2^17`, `r=8`, `p=1` | Sem Argon2id na plataforma |
| PBKDF2-HMAC-SHA-256 | 600.000 iterações | Só com exigência de FIPS |
| bcrypt | Custo 10 ou mais; entrada limitada a 72 bytes | Apenas legado, em migração |

- **O hash guarda os próprios parâmetros.** No login bem-sucedido, hash com parâmetro antigo ou algoritmo legado é refeito com o atual — a base migra sem troca forçada de senha.
- **Parâmetro é dado**, calibrado para o servidor (alvo: algumas centenas de milissegundos), nunca abaixo do mínimo.
- **Sal único por senha**, gerado pela biblioteca. Pimenta (segredo fora do banco, no cofre) é defesa adicional opcional.
- **Limite de tamanho de senha** generoso e explícito (ex.: 128 caracteres): hash caro com entrada ilimitada é vetor de negação de serviço.

## 5. Chaves

1. **Uma chave por finalidade.** A chave que cifra dado não assina token.
2. **Chave mestra vive no cofre** (skill `hashicorp-vault` ou o cofre da nuvem), nunca em repositório, arquivo ou banco; a aplicação recebe acesso por identidade de máquina.
3. **Campo sensível usa cifra em envelope**, amarrada ao dono do dado e atrás de porta — regras, exemplo e rotação em [field-encryption.md](references/field-encryption.md).

## 6. Dose por porte

Porte pela skill `software-architecture` (pack `project-sizing.md`).

| Porte | Padrão | Sugerido |
|---|---|---|
| Pequeno | Lista do §2; TLS 1.3, com híbrido onde a plataforma oferece; token aleatório guardado como hash; senha conforme §4 | Inventário criptográfico de uma página |
| Médio | + inventário criptográfico; campo sensível cifrado em envelope; híbrido exigido nas conexões sob controle do projeto; análise estática barrando o proibido | Teste de fumaça da negociação de TLS a cada deploy; rotação de chave ensaiada |
| Escala | + o [strict-mode.md](references/strict-mode.md) | — |

O produto concreto (biblioteca, cofre) vem da tool MCP `get_approved_stack`, quando disponível; sem ela, registre a escolha em ADR.

## 7. Testes e revisão

Siga a skill `tdd`. O que criptografia acrescenta:

- **Cifra de campo**: abre com o mesmo dono; não abre como outro dono nem como outro registro; recusa cifrado adulterado e algoritmo fora da lista; duas cifragens do mesmo texto diferem (exemplo em [field-encryption.md](references/field-encryption.md)).
- **Senha**: hash com parâmetro antigo é refeito no login; senha errada não refaz nada.
- **Token**: assinatura com algoritmo fora da lista e `alg: none` são recusados.
- **Negociação conferida no ambiente**: teste de fumaça confirma que a borda negocia o grupo híbrido (`openssl s_client -connect host:443 -groups X25519MLKEM768`) e recusa TLS 1.1.
- **Análise estática barra o proibido** no pipeline (skill `security-testing`): MD5, SHA-1, ECB, gerador não criptográfico e algoritmo de token fora da lista.

Achados graves na revisão:

- Algoritmo, modo ou tamanho de chave fora do §2 sem ADR.
- Clássico assimétrico novo sem linha no inventário.
- Nonce fixo, repetido ou derivado de contador não persistido.
- Cifrado sem versão de chave, ou sem amarração ao dono do dado.
- Chave mestra em variável de ambiente em texto puro, repositório ou banco.
- Segredo comparado com `===`; token guardado em texto puro.
- Política de TLS do balanceador deixada no padrão da ferramenta.

## Não faça

- ❌ Algoritmo ou parâmetro escolhido de memória ou de tutorial → ✅ a lista do §2
- ❌ bcrypt, SHA-256 puro ou MD5 para senha em sistema novo → ✅ Argon2id com os parâmetros do §4
- ❌ RSA ou curva elíptica novos "porque sempre foi assim" → ✅ desenho simétrico, ML-KEM/ML-DSA, ou exceção registrada com gatilho
- ❌ Token de convite ou de recuperação guardado em texto puro e comparado com `===` → ✅ 32 bytes aleatórios, SHA-256 no banco, comparação em tempo constante
- ❌ Cifrado sem algoritmo nem versão de chave → ✅ todo cifrado carrega os dois; rotação é procedimento ensaiado
- ❌ Política de TLS no padrão da ferramenta de infraestrutura → ✅ TLS 1.3 com grupo híbrido declarado no código

## Quando ler o quê

- [post-quantum.md](references/post-quantum.md) — onde o pós-quântico já existe (TLS, tokens, cofres), onde ainda é exceção, híbrido ou puro, fontes e o que não foi confirmado. Leia ao configurar TLS, escolher algoritmo de assinatura ou responder "isso resiste a quântico?".
- [field-encryption.md](references/field-encryption.md) — cifra em envelope, amarração ao dono do dado, exemplo com testes e runbook de rotação. Leia ao cifrar um campo ou criar uma chave.
- [crypto-inventory.md](references/crypto-inventory.md) — agilidade de algoritmo e o template literal do inventário criptográfico. Leia ao criar um uso novo de criptografia ou registrar uma exceção.
- [strict-mode.md](references/strict-mode.md) — regras adicionais para projetos `Rigor do projeto: strict`.
