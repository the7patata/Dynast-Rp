/*
 * Dynast Rp - núcleo de autenticação open.mp + Floot
 * Requer: open.mp e plugin/componente https_samp.
 * A chave de API é lida exclusivamente de scriptfiles/dynast_server_key.txt.
 * Nunca inclua esse arquivo de chave no APK, no cliente ou no repositório.
 */

#include <open.mp>
#include <https_samp>

#define DIALOG_DYNAST_EMAIL       (24000)
#define DIALOG_DYNAST_PASSWORD    (24001)
#define DIALOG_DYNAST_INFO        (24002)

#define COLOR_WHITE       0xFFFFFFFF
#define COLOR_YELLOW      0xFFD34EFF
#define COLOR_RED         0xE34B4BFF
#define COLOR_GREEN       0x55D68BFF

#define MAX_DYNAST_EMAIL  (255)
#define MAX_DYNAST_NAME   (48)
#define MAX_DYNAST_KEY    (512)
#define MAX_DYNAST_JSON   (2048)

#define DYNAST_LOGIN_URL  "https://dynast7rp.floot.app/_api/server/login"

// Ponto provisório: será trocado pelas coordenadas do mapa oficial.
#define SPAWN_X  (1481.0)
#define SPAWN_Y  (-1771.0)
#define SPAWN_Z  (18.8)
#define SPAWN_A  (90.0)

// IDs provisórios SA-MP. Não são os modelos 3D finais do Dynast/ReSA.
#define DYNAST_TEMP_MALE_SKIN    (26)
#define DYNAST_TEMP_FEMALE_SKIN  (12)

new bool:g_DynastAuthenticated[MAX_PLAYERS];
new bool:g_DynastHasCharacter[MAX_PLAYERS];
new bool:g_DynastLoginPending[MAX_PLAYERS];
new g_DynastEmail[MAX_PLAYERS][MAX_DYNAST_EMAIL];
new g_DynastCharacterName[MAX_PLAYERS][MAX_DYNAST_NAME];
new g_DynastGender[MAX_PLAYERS]; // 1 masculino, 2 feminino
new g_DynastModel[MAX_PLAYERS];
new g_DynastLoginStage[MAX_PLAYERS]; // 0=email, 1=senha, 2=aguardando API
new g_DynastRequestId[MAX_PLAYERS];
new g_DynastNextRequestId = 100000;
new g_DynastServerKey[MAX_DYNAST_KEY];
new bool:g_DynastKeyLoaded;

forward Dynast_OnHttpLogin(index, response[], status, error);

main() {}

public OnGameModeInit()
{
    SetGameModeText("Dynast Rp | Alpha");
    ShowPlayerMarkers(PLAYER_MARKERS_MODE_OFF);
    ShowNameTags(true);
    SetWorldTime(12);
    SetWeather(10);
    UsePlayerPedAnims();

    g_DynastKeyLoaded = Dynast_LoadServerKey();
    if (g_DynastKeyLoaded)
        print("[DYNAST] Chave privada carregada do arquivo do servidor.");
    else
        print("[DYNAST] ERRO: chave ausente. Login externo ficará bloqueado.");

    print("[DYNAST] Núcleo open.mp + ponte HTTPS inicializado.");
    return 1;
}

public OnGameModeExit()
{
    // Limpa a chave da memória antes de encerrar o gamemode.
    for (new i = 0; i < MAX_DYNAST_KEY; i++) g_DynastServerKey[i] = 0;
    print("[DYNAST] Núcleo encerrado.");
    return 1;
}

stock bool:Dynast_LoadServerKey()
{
    if (!fexist("scriptfiles/dynast_server_key.txt")) return false;

    new File:keyFile = fopen("scriptfiles/dynast_server_key.txt", io_read);
    if (keyFile == File:0) return false;

    fread(keyFile, g_DynastServerKey, sizeof(g_DynastServerKey));
    fclose(keyFile);

    // Remove CR/LF final do arquivo.
    new pos = strfind(g_DynastServerKey, "\r", true);
    if (pos != -1) g_DynastServerKey[pos] = EOS;
    pos = strfind(g_DynastServerKey, "\n", true);
    if (pos != -1) g_DynastServerKey[pos] = EOS;

    return (strlen(g_DynastServerKey) >= 24);
}

public OnPlayerConnect(playerid)
{
    g_DynastAuthenticated[playerid] = false;
    g_DynastHasCharacter[playerid] = false;
    g_DynastLoginPending[playerid] = false;
    g_DynastEmail[playerid][0] = EOS;
    g_DynastCharacterName[playerid][0] = EOS;
    g_DynastGender[playerid] = 0;
    g_DynastModel[playerid] = 0;
    g_DynastLoginStage[playerid] = 0;
    g_DynastRequestId[playerid] = 0;

    TogglePlayerSpectating(playerid, true);
    SendClientMessage(playerid, COLOR_YELLOW, "Bem-vindo ao Dynast Rp.");
    if (!g_DynastKeyLoaded)
    {
        ShowPlayerDialog(playerid, DIALOG_DYNAST_INFO, DIALOG_STYLE_MSGBOX,
            "Dynast Rp | Indisponível",
            "O serviço de autenticação está temporariamente indisponível. Tente novamente mais tarde.",
            "Sair", "");
        return 1;
    }
    SendClientMessage(playerid, COLOR_WHITE, "Entre com a conta cadastrada no site oficial.");
    ShowPlayerDialog(playerid, DIALOG_DYNAST_EMAIL, DIALOG_STYLE_INPUT,
        "Dynast Rp | Login", "Digite o e-mail da sua conta:", "Continuar", "Sair");
    return 1;
}

public OnPlayerDisconnect(playerid, reason)
{
    #pragma unused reason
    if (g_DynastLoginPending[playerid] && g_DynastRequestId[playerid] != 0)
        https_cancel(g_DynastRequestId[playerid]);

    g_DynastAuthenticated[playerid] = false;
    g_DynastHasCharacter[playerid] = false;
    g_DynastLoginPending[playerid] = false;
    g_DynastEmail[playerid][0] = EOS;
    g_DynastCharacterName[playerid][0] = EOS;
    g_DynastLoginStage[playerid] = 0;
    g_DynastRequestId[playerid] = 0;
    return 1;
}

public OnDialogResponse(playerid, dialogid, response, listitem, inputtext[])
{
    #pragma unused listitem

    if (dialogid == DIALOG_DYNAST_EMAIL)
    {
        if (!response) { Kick(playerid); return 1; }
        if (strlen(inputtext) < 5 || strlen(inputtext) >= MAX_DYNAST_EMAIL)
        {
            SendClientMessage(playerid, COLOR_RED, "E-mail inválido. Tente novamente.");
            ShowPlayerDialog(playerid, DIALOG_DYNAST_EMAIL, DIALOG_STYLE_INPUT,
                "Dynast Rp | Login", "Digite um e-mail válido:", "Continuar", "Sair");
            return 1;
        }
        format(g_DynastEmail[playerid], MAX_DYNAST_EMAIL, "%s", inputtext);
        g_DynastLoginStage[playerid] = 1;
        ShowPlayerDialog(playerid, DIALOG_DYNAST_PASSWORD, DIALOG_STYLE_PASSWORD,
            "Dynast Rp | Login", "Digite sua senha:", "Entrar", "Voltar");
        return 1;
    }

    if (dialogid == DIALOG_DYNAST_PASSWORD)
    {
        if (!response)
        {
            g_DynastLoginStage[playerid] = 0;
            ShowPlayerDialog(playerid, DIALOG_DYNAST_EMAIL, DIALOG_STYLE_INPUT,
                "Dynast Rp | Login", "Digite o e-mail da sua conta:", "Continuar", "Sair");
            return 1;
        }
        if (strlen(inputtext) < 1 || strlen(inputtext) > 128)
        {
            SendClientMessage(playerid, COLOR_RED, "Senha inválida.");
            ShowPlayerDialog(playerid, DIALOG_DYNAST_PASSWORD, DIALOG_STYLE_PASSWORD,
                "Dynast Rp | Login", "Digite sua senha:", "Entrar", "Voltar");
            return 1;
        }
        if (!g_DynastKeyLoaded)
        {
            SendClientMessage(playerid, COLOR_RED, "Autenticação indisponível no momento.");
            Kick(playerid);
            return 1;
        }

        g_DynastLoginStage[playerid] = 2;
        TogglePlayerSpectating(playerid, true);
        SendClientMessage(playerid, COLOR_YELLOW, "Verificando sua conta com segurança...");
        Dynast_SendLoginRequest(playerid, inputtext);
        // A senha não é copiada para uma variável global nem registrada em logs.
        inputtext[0] = EOS;
        return 1;
    }

    if (dialogid == DIALOG_DYNAST_INFO)
    {
        Kick(playerid);
        return 1;
    }
    return 0;
}

stock Dynast_SendLoginRequest(playerid, const password[])
{
    new body[MAX_DYNAST_JSON];
    new emailEscaped[512], passwordEscaped[512];
    Dynast_JsonEscape(g_DynastEmail[playerid], emailEscaped, sizeof(emailEscaped));
    Dynast_JsonEscape(password, passwordEscaped, sizeof(passwordEscaped));
    format(body, sizeof(body), "{\"email\":\"%s\",\"password\":\"%s\"}", emailEscaped, passwordEscaped);

    // Cabeçalhos temporários: só acompanham esta chamada HTTPS.
    https_set_header("Content-Type", "application/json; charset=utf-8");
    https_set_bearer_once(g_DynastServerKey);

    g_DynastNextRequestId++;
    if (g_DynastNextRequestId < 100000) g_DynastNextRequestId = 100000;
    g_DynastRequestId[playerid] = g_DynastNextRequestId;
    g_DynastLoginPending[playerid] = true;

    https_set_timeout_once(15000);
    new queued = https(g_DynastRequestId[playerid], HTTPS_POST, DYNAST_LOGIN_URL, body, "Dynast_OnHttpLogin");
    // O plugin copia o payload durante a submissão; limpamos a cópia local.
    for (new i = 0; i < sizeof(body); i++) body[i] = 0;
    for (new i = 0; i < sizeof(passwordEscaped); i++) passwordEscaped[i] = 0;

    if (!queued)
    {
        g_DynastLoginPending[playerid] = false;
        g_DynastRequestId[playerid] = 0;
        Dynast_LoginTransportFailure(playerid, "Não foi possível iniciar a verificação. Tente novamente.");
        return 0;
    }
    return 1;
}

stock Dynast_JsonEscape(const source[], dest[], maxlen)
{
    new out = 0;
    for (new i = 0; source[i] != EOS && out < maxlen - 2; i++)
    {
        switch (source[i])
        {
            case '\\', '"': { dest[out++] = '\\'; dest[out++] = source[i]; }
            case '\n': { dest[out++] = '\\'; dest[out++] = 'n'; }
            case '\r': { dest[out++] = '\\'; dest[out++] = 'r'; }
            case '\t': { dest[out++] = '\\'; dest[out++] = 't'; }
            default:
            {
                if (source[i] < 32) continue;
                dest[out++] = source[i];
            }
        }
    }
    dest[out] = EOS;
    return out;
}

// Extrai uma string JSON por chave, inclusive quando está dentro de "character".
// Trata escapes comuns; os campos esperados do endpoint são strings UTF-8.
stock bool:Dynast_JsonGetString(const json[], const key[], dest[], maxlen)
{
    new needle[64];
    format(needle, sizeof(needle), "\"%s\"", key);
    new pos = strfind(json, needle, true);
    if (pos == -1) return false;
    pos += strlen(needle);

    while (json[pos] == ' ' || json[pos] == '\t' || json[pos] == '\r' || json[pos] == '\n') pos++;
    if (json[pos] != ':') return false;
    pos++;
    while (json[pos] == ' ' || json[pos] == '\t' || json[pos] == '\r' || json[pos] == '\n') pos++;
    if (json[pos] != '"') return false;
    pos++;

    new out = 0;
    while (json[pos] != EOS && out < maxlen - 1)
    {
        if (json[pos] == '"')
        {
            dest[out] = EOS;
            return true;
        }
        if (json[pos] == '\\')
        {
            pos++;
            switch (json[pos])
            {
                case '"', '\\', '/': dest[out++] = json[pos];
                case 'n': dest[out++] = '\n';
                case 'r': dest[out++] = '\r';
                case 't': dest[out++] = '\t';
                default: dest[out++] = json[pos];
            }
            pos++;
            continue;
        }
        dest[out++] = json[pos++];
    }
    dest[out] = EOS;
    return false;
}

public Dynast_OnHttpLogin(index, response[], status, error)
{
    new playerid = INVALID_PLAYER_ID;
    for (new i = 0; i < MAX_PLAYERS; i++)
    {
        if (g_DynastLoginPending[i] && g_DynastRequestId[i] == index)
        {
            playerid = i;
            break;
        }
    }
    if (playerid == INVALID_PLAYER_ID || !IsPlayerConnected(playerid)) return 1;

    g_DynastLoginPending[playerid] = false;
    g_DynastRequestId[playerid] = 0;

    if (error != HTTPS_ERROR_NONE || status == 0)
    {
        printf("[DYNAST] Falha de transporte HTTPS (error=%d).", error);
        Dynast_LoginTransportFailure(playerid, "Não foi possível alcançar o serviço de contas. Tente novamente.");
        return 1;
    }
    if (status == 401)
    {
        Dynast_LoginRejected(playerid, "E-mail ou senha incorretos, ou conta sem autorização.");
        return 1;
    }
    if (status == 429)
    {
        Dynast_LoginRejected(playerid, "Muitas tentativas. Aguarde alguns minutos antes de tentar novamente.");
        return 1;
    }
    if (status < 200 || status >= 300)
    {
        printf("[DYNAST] API de login respondeu HTTP %d.", status);
        Dynast_LoginTransportFailure(playerid, "O serviço de contas está temporariamente indisponível.");
        return 1;
    }

    new characterName[MAX_DYNAST_NAME], genderText[16], modelKey[64];
    if (!Dynast_JsonGetString(response, "characterName", characterName, sizeof(characterName))
        || !Dynast_JsonGetString(response, "gender", genderText, sizeof(genderText))
        || !Dynast_JsonGetString(response, "modelKey", modelKey, sizeof(modelKey)))
    {
        // Resposta 2xx sem personagem: a conta precisa concluir a criação no site.
        SendClientMessage(playerid, COLOR_YELLOW, "Sua conta foi encontrada, mas não há personagem válido vinculado.");
        SendClientMessage(playerid, COLOR_WHITE, "Acesse o site do Dynast Rp, conclua a criação do personagem e entre novamente.");
        g_DynastLoginStage[playerid] = 0;
        g_DynastEmail[playerid][0] = EOS;
        ShowPlayerDialog(playerid, DIALOG_DYNAST_EMAIL, DIALOG_STYLE_INPUT,
            "Dynast Rp | Login", "Digite o e-mail da sua conta:", "Continuar", "Sair");
        return 1;
    }

    new gender = 0, modelid = 0;
    if (!strcmp(genderText, "male", true) || !strcmp(genderText, "masculino", true) || !strcmp(genderText, "m", true))
    {
        gender = 1;
        if (!strcmp(modelKey, "dynast_male_base", true)) modelid = DYNAST_TEMP_MALE_SKIN;
    }
    else if (!strcmp(genderText, "female", true) || !strcmp(genderText, "feminino", true) || !strcmp(genderText, "f", true))
    {
        gender = 2;
        if (!strcmp(modelKey, "dynast_female_base", true)) modelid = DYNAST_TEMP_FEMALE_SKIN;
    }

    if (gender == 0 || modelid == 0 || strlen(characterName) < 1)
    {
        printf("[DYNAST] modelKey/gender sem mapeamento: %s / %s.", modelKey, genderText);
        Dynast_LoginTransportFailure(playerid, "O modelo do seu personagem ainda não está disponível nesta versão do servidor.");
        return 1;
    }

    Dynast_OnLoginResult(playerid, true, characterName, gender, modelid);
    return 1;
}

stock Dynast_LoginRejected(playerid, const message[])
{
    g_DynastAuthenticated[playerid] = false;
    g_DynastLoginStage[playerid] = 0;
    g_DynastEmail[playerid][0] = EOS;
    SendClientMessage(playerid, COLOR_RED, message);
    ShowPlayerDialog(playerid, DIALOG_DYNAST_EMAIL, DIALOG_STYLE_INPUT,
        "Dynast Rp | Login", "Digite novamente o e-mail da sua conta:", "Continuar", "Sair");
    return 1;
}

stock Dynast_LoginTransportFailure(playerid, const message[])
{
    g_DynastAuthenticated[playerid] = false;
    g_DynastLoginStage[playerid] = 0;
    g_DynastEmail[playerid][0] = EOS;
    SendClientMessage(playerid, COLOR_RED, message);
    ShowPlayerDialog(playerid, DIALOG_DYNAST_EMAIL, DIALOG_STYLE_INPUT,
        "Dynast Rp | Login", "Digite o e-mail da sua conta:", "Continuar", "Sair");
    return 1;
}

// Chamado somente após resposta HTTP 200 e campos de personagem validados.
stock Dynast_OnLoginResult(playerid, bool:success, const characterName[], gender, modelid)
{
    if (!IsPlayerConnected(playerid) || g_DynastLoginStage[playerid] != 2) return 0;
    if (!success)
    {
        Dynast_LoginRejected(playerid, "Não foi possível validar sua conta. Confira os dados e tente novamente.");
        return 1;
    }
    if (strlen(characterName) < 1 || strlen(characterName) >= MAX_DYNAST_NAME
        || (gender != 1 && gender != 2) || modelid < 0 || modelid > 311)
    {
        SendClientMessage(playerid, COLOR_RED, "Os dados do personagem retornados pelo servidor são inválidos.");
        Kick(playerid);
        return 1;
    }

    g_DynastAuthenticated[playerid] = true;
    g_DynastHasCharacter[playerid] = true;
    format(g_DynastCharacterName[playerid], MAX_DYNAST_NAME, "%s", characterName);
    g_DynastGender[playerid] = gender;
    g_DynastModel[playerid] = modelid;
    g_DynastLoginStage[playerid] = 3;
    g_DynastEmail[playerid][0] = EOS;

    SetSpawnInfo(playerid, 0, g_DynastModel[playerid], SPAWN_X, SPAWN_Y, SPAWN_Z, SPAWN_A, 0, 0, 0, 0, 0, 0);
    TogglePlayerSpectating(playerid, false);
    SpawnPlayer(playerid);
    SendClientMessage(playerid, COLOR_GREEN, "Conta validada. Bem-vindo ao Dynast Rp!");
    return 1;
}

public OnPlayerRequestClass(playerid, classid)
{
    #pragma unused classid
    if (!g_DynastAuthenticated[playerid])
    {
        TogglePlayerSpectating(playerid, true);
        return 0;
    }
    return 1;
}

public OnPlayerSpawn(playerid)
{
    if (!g_DynastAuthenticated[playerid] || !g_DynastHasCharacter[playerid])
    {
        TogglePlayerSpectating(playerid, true);
        return 0;
    }
    SetPlayerSkin(playerid, g_DynastModel[playerid]);
    SetPlayerColor(playerid, COLOR_WHITE);
    return 1;
}

public OnPlayerCommandText(playerid, cmdtext[])
{
    if (!strcmp(cmdtext, "/ajuda", true))
    {
        SendClientMessage(playerid, COLOR_YELLOW, "Dynast Rp | Comandos: /ajuda e /status");
        return 1;
    }
    if (!strcmp(cmdtext, "/status", true))
    {
        SendClientMessage(playerid, COLOR_YELLOW, "Dynast Rp | Núcleo Alpha.");
        if (g_DynastAuthenticated[playerid])
            SendClientMessage(playerid, COLOR_GREEN, "Conta autenticada nesta sessão.");
        else
            SendClientMessage(playerid, COLOR_RED, "Conta não autenticada; acesso ao mundo bloqueado.");
        return 1;
    }
    return 0;
}