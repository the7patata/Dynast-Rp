# Relatório de implementação — API Dynast Rp

Data: 2026-12-21  
Escopo: implementação inicial de API independente do Floot.

## Arquivos adicionados

- `server/api/package.json` — Node.js 20+, Express 5, PostgreSQL, Argon2id, rate limit e Helmet.
- `server/api/src/server.js` — inicialização e encerramento gracioso.
- `server/api/src/app.js` — health check, cadastro, login, logout, consulta de sessão e validação interna pelo open.mp.
- `server/api/src/db.js` — pool PostgreSQL.
- `server/api/src/security.js` — Argon2id, tokens aleatórios, hash de sessão, comparação de segredo e validação de campos.
- `server/api/test/security.test.js` — testes automatizados de utilitários de segurança.
- `server/api/Dockerfile` — imagem de execução.
- `server/api/.env.example` — nomes de variáveis sem credenciais reais.
- `server/api/README.md` — instruções de configuração e limites.
- `.github/workflows/dynast-api.yml` — workflow de verificação automatizada.

## Implementado no código

- Cadastro transacional de conta e personagem.
- Hash de senha Argon2id.
- Login com token opaco aleatório; somente o hash SHA-256 do token é persistido.
- Expiração de sessão configurável (limite máximo de 7 dias).
- Logout com revogação da sessão.
- Endpoint para consultar sessão do jogador.
- Endpoint interno de validação de sessão, protegido por segredo máquina-a-máquina.
- Comparação do segredo interno em tempo constante.
- Rate limit nas rotas de autenticação, limite de corpo JSON e cabeçalhos HTTP de segurança.
- Mensagens públicas de login sem distinguir e-mail inexistente de senha incorreta.

## Ainda não concluído

- A migração SQL ainda não foi aplicada em um PostgreSQL real.
- A API não foi implantada em hospedagem.
- O workflow foi criado, mas ainda não há resultado de execução confirmado nesta auditoria.
- Os testes automatizados estão escritos, mas ainda não foram executados em ambiente com dependências instaladas.
- O open.mp ainda não foi adaptado para chamar a rota interna com o segredo mantido no host.
- O cliente Godot ainda não foi conectado à API.
- Ainda falta política e endpoint interno de auditoria para ações administrativas/economia.
- Ainda falta configurar TLS, domínio, firewall, backup, monitoramento e rotação de segredo.

## Segurança operacional

- Não existe segredo real no repositório.
- `.env.example` contém somente marcadores de preenchimento.
- Nunca colocar `DYNAST_SERVICE_KEY`, senha de banco ou credenciais no APK ou em arquivos versionados.
- A API deve ficar atrás de HTTPS; a porta PostgreSQL não deve ser pública.
- O endpoint de validação interna não deve ser exposto sem TLS e proteção de rede.

## Próxima etapa técnica

1. Obter/selecionar hospedagem privada e PostgreSQL.
2. Aplicar migração e executar testes de API.
3. Criar credencial de serviço no host.
4. Adaptar o gamemode open.mp escolhido para validar sessão sem enviar o segredo ao cliente.
5. Integrar o fluxo de login do Godot.

**Conclusão:** existe agora uma implementação inicial de API no repositório, mas não há backend em produção nem integração funcional com o jogo confirmada.
