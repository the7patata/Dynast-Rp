# Dynast Rp — pacote de teste de autenticação (open.mp)

## Situação real

Este pacote contém o gamemode Pawn e uma configuração de servidor de teste privado. Ele **ainda não é um servidor executável pronto**: o `.pwn` precisa ser compilado para `.amx`, o `https_samp` precisa ser instalado e o servidor precisa ser hospedado com uma porta UDP pública.

## Componentes confirmados pela documentação

- open.mp aceita gamemodes Pawn compilados para `.amx` e usa `pawn.main_scripts` no `config.json`.
- Plugins legados são configurados em `pawn.legacy_plugins` e ficam em `/plugins`.
- `https_samp` documenta `https(index, type, url, data, callback)`, `https_set_header`, `https_set_bearer_once`, `https_set_timeout_once`, `https_cancel` e callback de quatro argumentos.
- O plugin é assíncrono, usa TLS baseado em rustls e funciona no open.mp em modo plugin legado ou componente nativo.

## Arquivos que o host precisa receber

1. `gamemodes/dynast_core.pwn` — fonte (depois da compilação, também `gamemodes/dynast_core.amx`).
2. `plugins/https_samp.so` — binário Linux i686 do plugin.
3. `qawno/include/https_samp.inc` — include Pawn da mesma versão do plugin.
4. `config.json` — usar o modelo deste pacote, ajustando a porta se o host exigir.
5. `scriptfiles/dynast_server_key.txt` — arquivo privado com o mesmo segredo de API configurado no Floot. **Nunca enviar para GitHub, APK, site, print ou chat.**

O plugin README indica que, em modo legado, ele entra em `pawn.legacy_plugins`; em modo nativo, o binário fica em `components/` sem registro em `config.json`. Este pacote escolhe o modo legado por ser o caminho de configuração mais simples em hosts de jogos compartilhados.

## Compilação

Usar o compilador Pawn/Qawno distribuído com open.mp e incluir a pasta `qawno/include` e o include `https_samp.inc`. A documentação oficial do open.mp orienta colocar o `.pwn` em `gamemodes`, os includes em `qawno/include` e o `.amx` em `pawn.main_scripts`.

Comando de referência (ajuste caminhos conforme a instalação):

```sh
qawno/pawncc gamemodes/dynast_core.pwn -i qawno/include -o gamemodes/dynast_core.amx
```

## Chave de API — bloqueio identificado

O Floot informou que o valor atualmente conectado a `DYNAST_SERVER_API_KEY` tem **10 caracteres**. O gamemode exige no mínimo 64 caracteres, portanto ele recusa essa chave e não inicia o login. É necessário substituir por um segredo aleatório forte de pelo menos 64 caracteres e usar exatamente o mesmo valor no Floot e no arquivo privado do host. O valor secreto não deve ser enviado ao repositório.

## Observação sobre personagens

O modelo masculino 26 e o feminino 40 são skins temporárias do GTA SA para validar o caminho de login/spawn. Não são os modelos 3D customizados finais. Os modelos definitivos ReSA exigem os arquivos de modelo e o mapeamento de IDs customizados, em etapa posterior.

## Primeiro teste real

1. O host inicia e carrega `dynast_core.amx` e `https_samp.so` sem erros.
2. O jogador entra e recebe o diálogo de e-mail.
3. O jogador informa e-mail e senha de uma conta já criada e autorizada no site Dynast Rp.
4. O servidor recebe HTTP 200 e os campos do personagem, ou apresenta 401/429 de forma controlada.
5. Somente com HTTP 200 e personagem válido o jogador nasce no mundo de teste.
6. Uma conta com senha errada não consegue nascer.

## Requisitos de rede

- Abrir a porta UDP 7777 (ou a porta atribuída pelo host) para conexão do ReSA.
- O servidor precisa fazer conexões HTTPS de saída para `dynast7rp.floot.app`.
- A porta de jogo UDP e a conexão HTTPS de saída são coisas diferentes.