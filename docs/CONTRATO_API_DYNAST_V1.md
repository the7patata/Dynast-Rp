# Contrato da API Dynast v1

**Status:** contrato proposto para implementação. Nenhum endpoint descrito aqui deve ser considerado ativo até ser implantado e testado.

Prefixo lógico: `/v1`  
Transporte: HTTPS  
Formato: JSON UTF-8  
Content-Type: `application/json`

## Convenções

- IDs são UUIDs opacos.
- Datas são UTC em ISO 8601.
- Erros usam o formato:
  ```json
  {
    "error": {
      "code": "INVALID_CREDENTIALS",
      "message": "Não foi possível entrar com esses dados."
    }
  }
  ```
- Nunca retornar hash de senha, token de serviço, segredo interno ou dados privados desnecessários.
- Não diferenciar conta inexistente de senha incorreta na resposta pública de login.

## Endpoints de jogador

### POST /auth/register

Entrada:
```json
{
  "email": "jogador@example.com",
  "password": "senha fornecida pelo jogador",
  "characterName": "Nome RP",
  "gender": "male"
}
```

Regras:
- Validar e normalizar e-mail.
- Exigir política de senha definida pelo backend.
- Nome de personagem deve respeitar tamanho e caracteres permitidos e ser único conforme regra do servidor.
- `gender`: `male` ou `female`.
- Criar conta e personagem em transação.
- Nunca devolver senha ou hash.

Resposta 201:
```json
{
  "accountId": "uuid",
  "character": {
    "characterId": "uuid",
    "characterName": "Nome RP",
    "gender": "male",
    "modelKey": "dynast_male_base"
  }
}
```

### POST /auth/login

Entrada:
```json
{
  "email": "jogador@example.com",
  "password": "senha fornecida pelo jogador"
}
```

Resposta 200:
```json
{
  "session": {
    "accessToken": "token-opaco-aleatorio",
    "expiresAt": "2026-12-22T00:00:00Z"
  },
  "character": {
    "characterId": "uuid",
    "characterName": "Nome RP",
    "gender": "male",
    "modelKey": "dynast_male_base"
  }
}
```

O token é exibido acima apenas como exemplo. Em produção, gerar valor criptograficamente aleatório, armazenar somente seu hash e nunca registrar o valor integral em logs.

### POST /auth/logout

Autenticação: token de jogador.  
Ação: revogar a sessão atual.  
Resposta: 204 sem corpo.

### GET /auth/session

Autenticação: token de jogador.  
Resposta 200: sessão válida e dados mínimos do personagem.  
Resposta 401: ausente, inválida, expirada ou revogada.

## Endpoints internos do servidor de jogo

Estes endpoints exigem autenticação máquina-a-máquina por segredo mantido exclusivamente no host open.mp, além de HTTPS. Não podem ser chamados diretamente pelo APK.

### POST /internal/sessions/validate

Entrada:
```json
{
  "accessToken": "token-opaco-do-jogador"
}
```

Resposta 200:
```json
{
  "valid": true,
  "accountId": "uuid",
  "character": {
    "characterId": "uuid",
    "characterName": "Nome RP",
    "gender": "male",
    "modelKey": "dynast_male_base"
  },
  "permissions": {
    "adminLevel": 0,
    "banned": false
  }
}
```

Resposta 401 para sessão inválida/expirada/revogada.

## Códigos de erro mínimos

- `INVALID_INPUT` — entrada inválida.
- `INVALID_CREDENTIALS` — credenciais não aceitas.
- `ACCOUNT_DISABLED` — conta desativada, sem expor detalhes internos.
- `CHARACTER_NAME_UNAVAILABLE` — nome indisponível.
- `SESSION_EXPIRED` — sessão expirada.
- `SESSION_REVOKED` — sessão revogada.
- `RATE_LIMITED` — limite de tentativas atingido.
- `INTERNAL_ERROR` — falha inesperada, sem stack trace público.

## Compatibilidade com o Pawn existente

O gamemode atual `dynast_core.pwn` envia `email` e `password` para um endpoint legado Floot e espera `characterName`, `gender` e `modelKey`. O contrato acima preserva os nomes dos campos do personagem, mas adiciona sessão explícita e separa a validação interna do servidor.

**Não trocar o URL legado ainda.** Primeiro implementar e testar os endpoints; depois adaptar o Pawn para o fluxo de sessão e configurar o endereço por ambiente.