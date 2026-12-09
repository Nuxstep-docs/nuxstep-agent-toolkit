# Auditoria e privacidade

Log e trilha de auditoria respondem perguntas diferentes e não se substituem.

| | Log | Trilha de auditoria |
|---|---|---|
| Responde | "O que o sistema fez?" (diagnóstico) | "Quem fez o quê, com que direito?" (prova) |
| Leitor | Engenharia | Cliente, suporte, auditor |
| Gravação | Melhor esforço, fora da transação | Na mesma transação da mudança |
| Alteração | Rotaciona e expira | Só inclusão |
| Conteúdo | Ids, códigos, contagens, durações | Ator, ação, alvo, momento — por ids e códigos |

## 1. Trilha de auditoria

### O que registra

Vínculos e papéis (convite, aceite, remoção, mudança de papel) · plano, assinatura e ajustes por cliente · parâmetros do sistema · exportação e exclusão de dados · chaves de API · sessões de suporte e tudo o que for feito nelas · eventos de identidade de administradores · qualquer ação que o domínio classifique como sensível. No modo estrito, também a **leitura** de dado sensível.

### Regras

1. **Mesma transação da mudança.** Se o registro não grava, a mudança não acontece. Auditoria por evento assíncrono perde justamente os casos de falha.
2. **Só inclusão, garantida pelo banco**: o papel da aplicação tem `insert` e `select` na tabela; `update`, `delete` e `truncate` são revogados. Convenção no código não é garantia.
3. **Sem dado pessoal.** Referencie ator e alvo por id; guarde códigos e, quando útil, o nome do campo alterado — não o valor. Assim a exclusão de um usuário não exige reescrever a trilha.
4. **Ator real.** Em sessão de suporte, o ator é a pessoa da equipe interna, com a sessão referenciada ([authorization.md](authorization.md)). Em rotina automática, o ator é o sistema, com o nome da rotina.
5. **Ação com código estável** (`member.role_changed`), do mesmo jeito que erro tem código.
6. **O domínio decide o que é sensível**: o registro nasce no use case junto com a mudança, não num interceptador genérico que grava toda requisição.

```sql
create table audit_event (
  id           uuid primary key,
  tenant_id    uuid not null,
  occurred_at  timestamptz not null,
  actor_type   text not null,         -- 'user' | 'staff' | 'api_key' | 'system'
  actor_id     text not null,
  action       text not null,         -- 'member.role_changed'
  target_type  text not null,
  target_id    text not null,
  metadata     jsonb not null default '{}',  -- ids e códigos; nunca valor de campo pessoal
  support_code text
);
create index audit_event_tenant_time on audit_event (tenant_id, occurred_at desc);

revoke update, delete, truncate on audit_event from app_role;
```

### Dose

| Porte | Forma |
|---|---|
| Pequeno | A tabela acima, para as ações sensíveis |
| Médio | + tela de consulta para o administrador do tenant, com os acessos de suporte |
| Escala | + cadeia de hashes, retenção definida e exportação ([strict-mode.md](strict-mode.md)) |

## 2. Dado pessoal fora do log por construção

"Lembrar de mascarar" falha no dia em que alguém escreve `log.info(user)`. A defesa é o logger **não aceitar** dado pessoal.

1. **Campos fechados.** O logger recebe um nome de evento e um conjunto tipado de campos permitidos: ids, códigos, contagens, durações. Sem objeto livre, sem interpolação de string.
2. **Entidade, DTO e corpo de requisição nunca são argumento de log.** O tipo impede.
3. **Erro é registrado por código** e pilha; mensagem de erro de fornecedor pode trazer e-mail ou documento e não é copiada.
4. **O mesmo vale para onde o log não é "log"**: rastreador de erros, traces, eventos de analytics, mensagens em fila de erro.
5. **URL não carrega dado pessoal nem token**: query string acaba em log de acesso de servidor, proxy e navegador. E-mail e token viajam no corpo ou no cabeçalho.
6. **`tenantId` e `userId` são permitidos**: são ids opacos. Se o id for o próprio dado (e-mail ou documento como chave), troque a chave.

```ts
type LogFields = Partial<{
  tenantId: string; userId: string; entityId: string;
  code: string; count: number; durationMs: number; supportCode: string;
}>;

export interface Logger {
  info(event: string, fields?: LogFields): void;
  error(event: string, fields: LogFields & { code: string }, cause?: unknown): void;
}

// uso
this.log.info('subscription.activated', { tenantId, entityId: subscription.id, durationMs });
```

Campo novo entra no tipo por revisão — é o momento em que alguém pergunta "isto identifica uma pessoa?". O adaptador do logger registra de `cause` só o tipo do erro e a pilha.

### Teste canário

```ts
it('nenhum dado pessoal do cadastro aparece no log', async () => {
  const personal = { email: 'canario@example.com', name: 'Nome Canario', document: '52998224725' };

  await signUp.execute({ ...personal, companyName: 'Empresa Canario' });

  const output = logSink.lines().join('\n');
  expect(output).toContain('tenant.signed_up');
  for (const value of [...Object.values(personal), 'Empresa Canario']) {
    expect(output).not.toContain(value);
  }
});
```

A primeira asserção prova que o log aconteceu — sem ela, um logger desligado no teste faria o canário passar. Repita o canário no caminho de **erro** (cadastro recusado, fornecedor falhando): é onde o dado costuma escapar.

## 3. Onde mais o dado pessoal vaza

| Lugar | Regra |
|---|---|
| Resposta de erro | Código e mensagem genérica; nunca o valor recusado de outro registro ("e-mail já usado por ...") |
| E-mails e notificações | O mínimo; link para o sistema no lugar do conteúdo sensível |
| Ambientes de teste | Dado fictício; cópia de produção só anonimizada |
| Fornecedores | Envie o necessário para a função; liste quem recebe o quê no mapa de dados ([tenant-lifecycle.md](tenant-lifecycle.md)) |
| Modelos de IA | Só dado do tenant do pedido, e só o necessário; confira a política de retenção do fornecedor |

Campo sensível cifrado na aplicação e chave por tenant: [strict-mode.md](strict-mode.md).

## 4. Testes

- **Ação sensível grava um registro** com ator, ação, alvo e tenant corretos; a recusa não grava nenhum.
- **Mesma transação**: a gravação da auditoria falha (dublê) e a mudança não persiste.
- **Só inclusão**: com o papel da aplicação, `update` e `delete` na tabela são recusados pelo banco (teste de integração).
- **Vizinho**: a consulta da trilha devolve só eventos do tenant.
- **Canário** no caminho feliz e no de erro.

## 5. Revisão (achados graves)

- Ação sensível sem registro, ou registro gravado fora da transação.
- Papel da aplicação com permissão de alterar ou apagar a trilha.
- Valor de campo pessoal em `metadata` da auditoria ou em qualquer log.
- Logger que aceita objeto livre; entidade, DTO ou corpo de requisição passados ao log.
- Dado pessoal ou token em query string.
- Auditoria feita por interceptador genérico de requisições no lugar da decisão do domínio.
