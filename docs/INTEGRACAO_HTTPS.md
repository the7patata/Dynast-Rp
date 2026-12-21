# Dynast Rp — ponte de autenticação open.mp ↔ Floot

## O que já está no código-fonte

`dynast_core.pwn` agora contém a ponte de login usando o plugin `https_samp`:

1. O jogador informa e-mail e senha no diálogo Pawn.
2. O gamemode escapa os caracteres especiais e cria o JSON `{ "email": "...", "password": "..." }`.
3. O gamemode envia um `POST` HTTPS para `https://dynast7rp.floot.app/_api/server/login`.
4. O cabeçalho `Authorization: Bearer ...` usa a chave privada lida do arquivo `scriptfiles/dynast_server_key.txt` no host.
5. O callback trata falhas de transporte, HTTP 401, HTTP 429 e demais códigos não-2xx.
6. Em HTTP 2xx, extrai `characterName`, `gender` e `modelKey` da resposta JSON.
7. Só libera o spawn depois da validação do personagem.
8. Se o jogador sair enquanto aguarda a API, o callback é cancelado/ignorado.

A chamada é assíncrona e não deve travar a thread principal do servidor. A API do plugin documenta `https(index, type, url, data, callback)`, `https_set_header`, `https_set_bearer_once` e callback com `index`, `response`, `status`, `error`.

## Configuração necessária no servidor

- Instalar open.mp e o componente/plugin `https_samp` correspondente ao host (Linux i686 ou Windows i686 conforme a máquina).
- Copiar `https_samp.inc` para a pasta de includes do compilador.
- Colocar o binário do plugin na pasta `components` (modo nativo recomendado) ou configurar o modo de plugin legado conforme a documentação do `https_samp`.
- Criar `scriptfiles/dynast_server_key.txt` com a chave que corresponde ao secret `DYNAST_SERVER_API_KEY` conectado ao projeto Floot. Uma linha, sem aspas. Restringir permissões do arquivo ao usuário do processo do servidor.
- Compilar `dynast_core.pwn` para `.amx` e configurar o gamemode em `config.json`.

**Não** colocar a chave em `dynast_core.pwn`, no APK, no cliente, no site público, em prints ou no repositório.

## Contrato esperado da API

O código chama `POST /_api/server/login` com JSON contendo `email` e `password`. O endpoint deve responder HTTP 200 e JSON contendo strings `characterName`, `gender` e `modelKey` (no objeto raiz ou em qualquer nível, pois o extrator procura pelas chaves). Os valores esperados de `modelKey` são `dynast_male_base` e `dynast_female_base`; os gêneros aceitos são `male`/`masculino` e `female`/`feminino`.

Respostas HTTP 401 e 429 são tratadas separadamente. Qualquer outro erro HTTP ou erro de transporte não libera o jogador.

## Pendências que impedem chamar isso de funcional em produção

- Ainda não foi possível conferir a rota e o formato exato da resposta contra o backend publicado, pois o limite diário de ações do Floot bloqueou as leituras/verificações do projeto até o reset indicado pela própria plataforma.
- O código Pawn não foi compilado neste ambiente: não há compilador Pawn nem servidor open.mp instalado aqui.
- O plugin `https_samp` ainda não foi instalado/testado em um host open.mp real.
- Os IDs `26` e `12` são skins SA-MP provisórias para validar o fluxo; não são os personagens 3D finais nem substituem os modelos customizados do ReSA.
- Ainda falta provisionar e configurar um host de servidor acessível pela internet e validar a conexão com o cliente ReSA.

## Fontes técnicas

- Plugin `https_samp`: https://github.com/NullSablex/https_samp
- Uso/callback: https://github.com/NullSablex/https_samp/blob/master/docs/usage.md
- API Pawn: https://github.com/NullSablex/https_samp/blob/master/docs/api-reference.md
- Instalação open.mp: https://open.mp/pt-BR/docs/server/Installation