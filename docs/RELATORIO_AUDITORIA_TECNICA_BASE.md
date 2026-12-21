# Dynast Rp — auditoria técnica da base recuperada
Data: 2026-12-21

## Correção aplicada
- Main.tscn referencia res://scripts/main.gd.
- O código principal recuperado estava apenas na raiz como main.gd.
- Foi criada a cópia scripts/main.gd, sem remover o original da raiz. O caminho referenciado pela cena agora existe.
- scripts/player.gd já existe e é carregado pelo script principal.

## Cliente Godot
Protótipo 3D procedural com terreno, ruas, quadras, prédios provisórios, comunidade em patamares, orla, letreiros, personagem cápsula, joystick/câmera por toque e HUD. Economia, inventário e painel local são protótipos offline, não economia multiplayer autoritativa. Ainda não há login/conexão de rede, seleção de personagem, veículos funcionais, interiores ou mapa clássico oficial do RioRise. O mapa atual é geometria provisória.

## Servidor Pawn
### dynast_core.pwn
Linha mais recente de autenticação HTTPS, mas ainda aponta para dynast7rp.floot.app. Depende de open.mp, include/componente https_samp e endpoint compatível. Modelos e coordenadas são provisórios. Não foi compilado nem executado.

### Dynast_Rp.pwn
Linha legada com a_samp/a_mysql. Usa SHA-256 simples via SHA2(...,256), sem salt/algoritmo moderno; não aprovar para produção. Não combinar com dynast_core.pwn no mesmo build.

## Bloqueios
- Não há executável Godot, compilador Pawn ou servidor open.mp neste ambiente; sem validação de compilação/execução.
- Plugin/include HTTPS e API de autenticação não foram recuperados/validados.
- Assets finais de mapa, personagens, veículos e interiores não constam nesta base.
- Segredos devem ficar fora do Git.

## Próxima ordem recomendada
1. Definir backend independente do Floot e contrato de autenticação.
2. Escolher um único gamemode; usar Argon2id ou bcrypt no backend, nunca SHA-256 simples.
3. Tornar economia e permissões autoritativas no servidor; retirar confiança no painel local DONO.
4. Integrar rede Godot ↔ servidor e fluxo de login/personagem.
5. Integrar mapa/assets e sistemas de RP conforme especificações aprovadas.

Nenhum arquivo da Biblioteca foi removido ou sobrescrito. A cópia scripts/main.gd é adicional; main.gd na raiz foi mantido.