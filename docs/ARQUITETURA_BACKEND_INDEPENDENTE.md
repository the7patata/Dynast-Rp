# Arquitetura de backend independente do Floot

**Projeto:** Dynast Rp  
**Status:** especificação técnica — ainda não implantada nem testada em servidor.

## Objetivo

Retirar a dependência de autenticação e dados hospedados no Floot, mantendo o cliente Godot e o gamemode open.mp como componentes separados. O backend será a autoridade para contas, personagens, sessões, permissões e economia persistente.

## Componentes

1. **Cliente Godot (Android):** interface, entrada de credenciais, seleção/apresentação do personagem e renderização. Não decide saldo, cargos, permissões ou resultados econômicos.
2. **Servidor open.mp:** mundo multiplayer, movimentação sincronizada e validação das ações de jogo. Solicita autenticação e operações privilegiadas ao backend por HTTPS.
3. **API privada Dynast:** autenticação, contas, personagens, sessões, permissões administrativas, auditoria e persistência.
4. **Banco de dados:** armazenamento privado, com migrações versionadas e backups.
5. **Segredos do host:** chaves de serviço e credenciais ficam somente em variáveis de ambiente/secret manager do servidor. Nunca no APK, cliente Godot ou Git.

## Regras de segurança obrigatórias

- Senhas armazenadas com Argon2id (preferencial) ou bcrypt com parâmetros atuais; nunca SHA-256 simples, texto puro ou hash no cliente.
- HTTPS obrigatório em toda comunicação externa.
- Tokens de sessão aleatórios, expirados e revogáveis; armazenar somente hash do token no banco.
- Rate limit e atraso progressivo contra tentativas repetidas de login.
- Respostas de login não revelam se o e-mail/usuário existe.
- Validar tamanho, formato e limites de todos os campos.
- Permissões administrativas verificadas no servidor em cada operação; nunca confiar em botão, variável ou painel local.
- Economia e inventário são autoritativos no servidor; o cliente apenas solicita ações.
- Registrar auditoria de ações administrativas e alterações de saldo.
- Não registrar senhas, tokens completos ou chaves nos logs.
- CORS, quando aplicável, não substitui autenticação.
- Chaves diferentes para ambiente de teste e produção, com rotação documentada.

## Fluxo de autenticação previsto

1. Cliente envia credenciais por canal seguro ao servidor/API.
2. API verifica hash de senha e estado da conta.
3. API cria sessão com validade limitada e retorna token opaco.
4. Servidor open.mp valida a sessão com a API usando credencial de serviço mantida somente no host.
5. API devolve dados mínimos do personagem: nome, gênero, identificador do modelo e permissões necessárias.
6. O servidor aplica os dados e autoriza o spawn.
7. Logout, expiração, banimento ou revogação invalidam a sessão.

O token do jogador não deve ser confundido com a chave de serviço do servidor. A chave de serviço nunca é enviada ao Android.

## Escolha de implantação

A hospedagem ainda precisa ser definida. A especificação não pressupõe Floot, Replit, Supabase ou outro fornecedor. A escolha deve atender a:
- API HTTPS persistente;
- banco relacional com backup;
- variáveis secretas privadas;
- logs e monitoramento;
- capacidade de manter serviço disponível junto ao open.mp;
- custo compatível com um servidor privado pequeno.

## Migração sem quebrar a base

- Manter o código atual como referência histórica.
- Implementar a API nova em diretório próprio, sem apagar arquivos existentes.
- Só alterar o endpoint do Pawn quando a API nova estiver implantada e testada.
- Não combinar os dois gamemodes Pawn existentes no mesmo build: escolher uma única linha após validar dependências.
- Remover a dependência Floot apenas depois de validar cadastro, login, sessão e recuperação de conta no novo backend.

## Critérios para considerar esta etapa concluída

- [ ] Fornecedor/host escolhido e acessível.
- [ ] API implementada e implantada em ambiente de teste.
- [ ] Banco e migrações versionados.
- [ ] Hash de senha Argon2id/bcrypt validado.
- [ ] Cadastro, login, logout, expiração e revogação testados.
- [ ] open.mp autenticando sem expor segredo ao cliente.
- [ ] Godot consumindo a API sem autoridade local sobre economia/permissões.
- [ ] Testes de abuso, rate limit e logs sem segredos.

**Importante:** este documento define a arquitetura e os critérios. Não significa que a API, banco, hospedagem ou autenticação já estejam implementados.