# Chaves e cifra de campo

Leia ao cifrar um campo na aplicação, criar uma chave ou desenhar rotação.

## 1. Regras

1. **Uma chave por finalidade.** A chave que cifra dado não assina token.
2. **Chave mestra vive no cofre** (skill `hashicorp-vault` ou o cofre da nuvem), nunca em repositório nem em arquivo; a aplicação recebe acesso por identidade de máquina.
3. **Cifra em envelope**: chave de dados aleatória (por dono do dado ou por registro) cifra o campo; a chave mestra, no cofre, cifra a chave de dados. A chave mestra é tão forte quanto a de dados ou mais.
4. **O cifrado carrega algoritmo e versão da chave.** Sem isso não há rotação nem troca de algoritmo.
5. **Dado adicional autenticado amarra o cifrado ao dono**: o dono do dado (em SaaS, o tenant) e o id do registro entram como dado adicional — cifrado copiado para outro dono ou outro registro não abre.
6. **Atrás de porta** (`FieldCipher`): domínio e use case não importam biblioteca de criptografia.

## 2. Exemplo (Node)

```ts
import { createCipheriv, createDecipheriv, randomBytes } from 'node:crypto';

const ALG = 'A256GCM';
type Sealed = { alg: string; keyVersion: string; nonce: Buffer; ciphertext: Buffer; tag: Buffer };
type Owner = { tenantId: string; recordId: string };

const aad = (o: Owner) => Buffer.from(`${o.tenantId}:${o.recordId}`, 'utf8');

export function seal(dek: Buffer, keyVersion: string, owner: Owner, plaintext: Buffer): Sealed {
  const nonce = randomBytes(12);
  const cipher = createCipheriv('aes-256-gcm', dek, nonce);
  cipher.setAAD(aad(owner));
  const ciphertext = Buffer.concat([cipher.update(plaintext), cipher.final()]);
  return { alg: ALG, keyVersion, nonce, ciphertext, tag: cipher.getAuthTag() };
}

export function open(dek: Buffer, owner: Owner, sealed: Sealed): Buffer {
  if (sealed.alg !== ALG) throw new CryptoError('UNSUPPORTED_ALGORITHM');
  const decipher = createDecipheriv('aes-256-gcm', dek, sealed.nonce);
  decipher.setAAD(aad(owner));
  decipher.setAuthTag(sealed.tag);
  try {
    return Buffer.concat([decipher.update(sealed.ciphertext), decipher.final()]);
  } catch {
    throw new CryptoError('DECRYPTION_FAILED');
  }
}
```

## 3. Testes

```ts
describe('cifra de campo', () => {
  const dek = randomBytes(32);
  const mine = { tenantId: TENANT_A, recordId: 'rec-1' };
  const sealed = seal(dek, 'v1', mine, Buffer.from('dado sensível'));

  it('abre com o mesmo dono', () => {
    expect(open(dek, mine, sealed).toString()).toBe('dado sensível');
  });

  it('não abre como outro dono nem como outro registro', () => {
    expect(() => open(dek, { ...mine, tenantId: TENANT_B }, sealed)).toThrow(expect.objectContaining({ code: 'DECRYPTION_FAILED' }));
    expect(() => open(dek, { ...mine, recordId: 'rec-2' }, sealed)).toThrow(expect.objectContaining({ code: 'DECRYPTION_FAILED' }));
  });

  it('recusa cifrado adulterado e algoritmo fora da lista', () => {
    const flipped = Buffer.from(sealed.ciphertext);
    flipped[0] ^= 0xff;
    const tampered = { ...sealed, ciphertext: flipped };
    expect(() => open(dek, mine, tampered)).toThrow(expect.objectContaining({ code: 'DECRYPTION_FAILED' }));
    expect(() => open(dek, mine, { ...sealed, alg: 'A128CBC' })).toThrow(expect.objectContaining({ code: 'UNSUPPORTED_ALGORITHM' }));
  });

  it('duas cifragens do mesmo texto diferem', () => {
    const again = seal(dek, 'v1', mine, Buffer.from('dado sensível'));
    expect(again.nonce.equals(sealed.nonce)).toBe(false);
    expect(again.ciphertext.equals(sealed.ciphertext)).toBe(false);
  });
});
```

`TENANT_A` e `TENANT_B` são dois donos distintos do arranjo; num sistema sem tenant, use o id do dono do dado (usuário, conta).

## 4. Rotação

1. Crie a nova versão da chave no cofre; a anterior continua disponível só para abrir.
2. Toda cifragem nova usa a versão atual; a leitura escolhe a chave pela versão gravada no cifrado.
3. Uma rotina recifra o estoque antigo em lotes, com controle de onde parou (skill `software-architecture`, pack `multi-step-operations.md`).
4. Quando nenhuma linha usa a versão antiga, ela é desativada no cofre — e só então.

**Pronto quando:** a contagem de cifrados por versão de chave mostra zero na antiga, e o procedimento foi ensaiado fora de produção.
