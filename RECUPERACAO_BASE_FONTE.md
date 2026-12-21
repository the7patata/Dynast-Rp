# Dynast Rp — base-fonte recuperada

Data: 2026-12-21

Esta base foi restaurada a partir dos arquivos preservados na Biblioteca do usuário. Os originais da Biblioteca não foram alterados ou removidos.

## Cliente Godot
- `project.godot`
- `Main.tscn`
- `main.gd`
- `scripts/player.gd`

## Servidor open.mp / Pawn
- `server/gamemodes/dynast_core.pwn` — núcleo de autenticação HTTPS.
- `server/gamemodes/Dynast_Rp.pwn` — gamemode anterior com cadastro/personagem e MySQL. Linha legada alternativa; não compilar junto com dynast_core.

## Documentação
- `docs/INTEGRACAO_HTTPS.md`
- `docs/COMPILAR_E_TESTAR.md`
- `docs/LEIA-ME.txt`

## Lacunas confirmadas
- O ZIP citado como `Dynast_Rp_API_Login.zip` não foi recuperado como arquivo binário; apenas sua referência histórica foi localizada.
- Não localizados nesta recuperação: `config.json`, exportação SQL, binário/include do plugin `https_samp`, mapas e modelos 3D finais, APK.
- Nenhum gamemode foi compilado ou testado nesta recuperação.
- A base Godot é protótipo, não a cidade RioRise completa.
- `main.gd` requer `scripts/player.gd`; ambos estão presentes no caminho correto.

## Segurança
Não adicionar chaves, senhas, tokens ou `dynast_server_key.txt` ao repositório. Segredos pertencem somente ao host privado.

A cópia ZIP distribuível foi validada estruturalmente com `unzip -t`. Isso valida o arquivo compactado, não a execução do jogo.
