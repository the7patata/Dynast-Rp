# Dynast Rp API — implementação inicial

Esta pasta contém uma implementação inicial da API descrita em `docs/CONTRATO_API_DYNAST_V1.md`.

## Requisitos

- Node.js 20+
- PostgreSQL 13+
- HTTPS provido por proxy reverso/host confiável em produção
- Variáveis de ambiente privadas

## Configuração local/host

1. Criar banco PostgreSQL e usuário de aplicação com permissões mínimas.
2. Aplicar `server/database/migrations/001_initial_schema.sql`.
3. Definir `DATABASE_URL`, `DYNAST_SERVICE_KEY`, `SESSION_TTL_HOURS` e `NODE_ENV`.
4. Instalar dependências com `npm install`.
5. Executar `npm run check` e depois `npm start`.
6. Publicar somente atrás de HTTPS. Não expor PostgreSQL à internet.

## Rotas

- `GET /health`
- `POST /v1/auth/register`
- `POST /v1/auth/login`
- `POST /v1/auth/logout` (Bearer)
- `GET /v1/auth/session` (Bearer)
- `POST /v1/internal/sessions/validate` (header `x-dynast-service-key`)

## Segurança e limites atuais

- Senhas usam Argon2id.
- Tokens de sessão são aleatórios e somente o SHA-256 do token é armazenado.
- Limite de tentativas de autenticação e limite de corpo JSON.
- Segredo máquina-a-máquina fica em variável de ambiente e comparação em tempo constante.
- Não há endpoint público para promover administradores, alterar saldo ou conceder cargos.
- Atribuição de admin/cargos e operações de economia ainda exigem endpoints internos auditados e política de autorização específica.
- O nome de modelo retornado é uma chave lógica provisória; os modelos finais ainda precisam ser integrados.

## Antes de produção

Esta é uma primeira implementação, não uma implantação. Ainda é necessário:
- executar a migração em banco real;
- corrigir/definir o hash Argon2 dummy no host para reduzir diferenças de tempo de login;
- adicionar testes automatizados e auditoria operacional;
- configurar TLS, firewall, backups, alertas e rotação de segredos;
- validar a integração open.mp e o cliente Godot;
- adaptar o fluxo Pawn atual, que ainda aponta para o endpoint legado Floot.

Não copie segredos reais para o repositório, APK, cliente ou logs.
