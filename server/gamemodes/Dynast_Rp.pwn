#include <a_samp>
#include <a_mysql>

#pragma tabsize 0

#define DIALOG_LOGIN       1000
#define DIALOG_REGISTER    1001
#define DIALOG_CHAR_NAME   1002
#define DIALOG_GENDER      1003
#define DIALOG_INFO        1004
#define DIALOG_BIRTH       1005

#define COLOR_WHITE  0xFFFFFFFF
#define COLOR_YELLOW 0xFFD700FF
#define COLOR_RED    0xE74C3CFF
#define COLOR_GREEN  0x2ECC71FF

// Configure com os dados do seu banco. Troque a senha que foi exposta no chat.
#define MYSQL_HOST "SEU_HOST_MYSQL"
#define MYSQL_USER "SEU_USUARIO_MYSQL"
#define MYSQL_PASS "SUA_NOVA_SENHA"
#define MYSQL_DB   "SEU_BANCO_MYSQL"

new MySQL:g_SQL;
new bool:g_Logged[MAX_PLAYERS];
new bool:g_AccountExists[MAX_PLAYERS];
new g_Password[MAX_PLAYERS][65];
new g_CharacterName[MAX_PLAYERS][25];
new g_BirthDate[MAX_PLAYERS][11];
new g_Gender[MAX_PLAYERS]; // 1 = masculino, 2 = feminino
new g_Model[MAX_PLAYERS];
new PlayerText:g_Hud[MAX_PLAYERS];
new bool:g_HudCreated[MAX_PLAYERS];

forward OnDatabaseReady();
forward OnAccountCheck(playerid);
forward OnLoginCheck(playerid);
forward OnAccountCreated(playerid);
forward OnCharacterSaved(playerid);
forward OnCharacterLoaded(playerid);

main()
{
    print("\n----------------------------------");
    print("       DYNAST RP - GAMEMODE");
    print("----------------------------------\n");
}

public OnGameModeInit()
{
    SetGameModeText("Dynast Rp | Roleplay");
    ShowPlayerMarkers(1);
    ShowNameTags(1);
    AllowAdminTeleport(0);
    UsePlayerPedAnims();

    g_SQL = mysql_connect(MYSQL_HOST, MYSQL_USER, MYSQL_PASS, MYSQL_DB);
    if (g_SQL == MYSQL_INVALID_HANDLE)
    {
        print("[DYNAST] ERRO: nao foi possivel conectar ao MySQL.");
    }
    else
    {
        print("[DYNAST] Conectado ao MySQL. Preparando tabelas...");
        mysql_tquery(g_SQL,
            "CREATE TABLE IF NOT EXISTS `dynast_accounts` (\
            `id` INT NOT NULL AUTO_INCREMENT,\
            `username` VARCHAR(24) NOT NULL,\
            `password_hash` CHAR(64) NOT NULL,\
            `character_name` VARCHAR(24) DEFAULT NULL,\
            `birth_date` VARCHAR(10) DEFAULT NULL,\
            `gender` TINYINT DEFAULT 0,\
            `skin` INT DEFAULT 0,\
            `x` FLOAT DEFAULT 1958.3783,\
            `y` FLOAT DEFAULT 1343.1572,\
            `z` FLOAT DEFAULT 15.3746,\
            `angle` FLOAT DEFAULT 270.1425,\
            `interior` INT DEFAULT 0,\
            `vw` INT DEFAULT 0,\
            `money` INT DEFAULT 5000,\
            PRIMARY KEY (`id`), UNIQUE KEY (`username`)\
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;");
    }
    return 1;
}

public OnGameModeExit()
{
    if (g_SQL != MYSQL_INVALID_HANDLE) mysql_close(g_SQL);
    return 1;
}

public OnPlayerConnect(playerid)
{
    g_Logged[playerid] = false;
    g_AccountExists[playerid] = false;
    g_Password[playerid][0] = EOS;
    g_CharacterName[playerid][0] = EOS;
    g_HudCreated[playerid] = false;
    TogglePlayerSpectating(playerid, true);
    SendClientMessage(playerid, COLOR_YELLOW, "Bem-vindo ao Dynast Rp! Verificando sua conta...");

    if (g_SQL == MYSQL_INVALID_HANDLE)
    {
        SendClientMessage(playerid, COLOR_RED, "Banco de dados indisponivel. Avise a administracao.");
        return 1;
    }

    new username[MAX_PLAYER_NAME], query[256];
    GetPlayerName(playerid, username, sizeof(username));
    mysql_format(g_SQL, query, sizeof(query),
        "SELECT `id` FROM `dynast_accounts` WHERE `username`='%e' LIMIT 1", username);
    mysql_tquery(g_SQL, query, "OnAccountCheck", "i", playerid);
    return 1;
}

public OnPlayerDisconnect(playerid, reason)
{
    if (g_Logged[playerid]) SavePlayerData(playerid);
    if (g_HudCreated[playerid]) PlayerTextDrawDestroy(playerid, g_Hud[playerid]);
    g_HudCreated[playerid] = false;
    g_Logged[playerid] = false;
    return 1;
}

public OnAccountCheck(playerid)
{
    if (!IsPlayerConnected(playerid)) return 1;
    if (cache_num_rows() > 0)
    {
        g_AccountExists[playerid] = true;
        ShowPlayerDialog(playerid, DIALOG_LOGIN, DIALOG_STYLE_PASSWORD,
            "Dynast Rp | Entrar", "Digite sua senha para entrar na sua conta:", "Entrar", "Sair");
    }
    else
    {
        g_AccountExists[playerid] = false;
        ShowPlayerDialog(playerid, DIALOG_REGISTER, DIALOG_STYLE_PASSWORD,
            "Dynast Rp | Criar conta", "Bem-vindo! Crie uma senha para sua conta:", "Registrar", "Sair");
    }
    return 1;
}

public OnDialogResponse(playerid, dialogid, response, listitem, inputtext[])
{
    if (dialogid == DIALOG_LOGIN)
    {
        if (!response) return Kick(playerid);
        if (strlen(inputtext) < 4 || strlen(inputtext) > 64)
        {
            ShowPlayerDialog(playerid, DIALOG_LOGIN, DIALOG_STYLE_PASSWORD,
                "Dynast Rp | Entrar", "Senha invalida. Digite novamente:", "Entrar", "Sair");
            return 1;
        }
        format(g_Password[playerid], 65, "%s", inputtext);
        new username[MAX_PLAYER_NAME], query[512];
        GetPlayerName(playerid, username, sizeof(username));
        mysql_format(g_SQL, query, sizeof(query),
            "SELECT * FROM `dynast_accounts` WHERE `username`='%e' AND `password_hash`=SHA2('%e',256) LIMIT 1",
            username, inputtext);
        mysql_tquery(g_SQL, query, "OnLoginCheck", "i", playerid);
        return 1;
    }
    if (dialogid == DIALOG_REGISTER)
    {
        if (!response) return Kick(playerid);
        if (strlen(inputtext) < 4 || strlen(inputtext) > 64)
        {
            ShowPlayerDialog(playerid, DIALOG_REGISTER, DIALOG_STYLE_PASSWORD,
                "Dynast Rp | Criar conta", "A senha precisa ter entre 4 e 64 caracteres:", "Registrar", "Sair");
            return 1;
        }
        format(g_Password[playerid], 65, "%s", inputtext);
        new username[MAX_PLAYER_NAME], query[512];
        GetPlayerName(playerid, username, sizeof(username));
        mysql_format(g_SQL, query, sizeof(query),
            "INSERT INTO `dynast_accounts` (`username`,`password_hash`) VALUES ('%e',SHA2('%e',256))",
            username, inputtext);
        mysql_tquery(g_SQL, query, "OnAccountCreated", "i", playerid);
        return 1;
    }
    if (dialogid == DIALOG_CHAR_NAME)
    {
        if (!response) return Kick(playerid);
        if (strlen(inputtext) < 3 || strlen(inputtext) > 24)
        {
            ShowPlayerDialog(playerid, DIALOG_CHAR_NAME, DIALOG_STYLE_INPUT,
                "Criacao de personagem | Nome", "Digite um nome com 3 a 24 caracteres (ex.: Joao_Silva):", "Continuar", "Sair");
            return 1;
        }
        for (new i = 0; inputtext[i] != EOS; i++)
        {
            if (!((inputtext[i] >= 'A' && inputtext[i] <= 'Z') ||
                  (inputtext[i] >= 'a' && inputtext[i] <= 'z') ||
                  (inputtext[i] >= '0' && inputtext[i] <= '9') || inputtext[i] == '_'))
            {
                ShowPlayerDialog(playerid, DIALOG_CHAR_NAME, DIALOG_STYLE_INPUT,
                    "Criacao de personagem | Nome", "Use apenas letras, numeros e underline (_):", "Continuar", "Sair");
                return 1;
            }
        }
        format(g_CharacterName[playerid], 25, "%s", inputtext);
        ShowPlayerDialog(playerid, DIALOG_GENDER, DIALOG_STYLE_LIST,
            "Criacao de personagem | Genero", "Masculino\nFeminino", "Escolher", "Voltar");
        return 1;
    }
    if (dialogid == DIALOG_GENDER)
    {
        if (!response)
        {
            ShowPlayerDialog(playerid, DIALOG_CHAR_NAME, DIALOG_STYLE_INPUT,
                "Criacao de personagem | Nome", "Escolha o nome do seu personagem:", "Continuar", "Sair");
            return 1;
        }
        g_Gender[playerid] = (listitem == 0) ? 1 : 2;
        g_Model[playerid] = (g_Gender[playerid] == 1) ? 23 : 12;
        ShowPlayerDialog(playerid, DIALOG_BIRTH, DIALOG_STYLE_INPUT,
            "Criacao de personagem | Nascimento", "Digite sua data de nascimento no formato DD/MM/AAAA:", "Continuar", "Sair");
        return 1;
    }
    if (dialogid == DIALOG_BIRTH)
    {
        if (!response) return Kick(playerid);
        if (strlen(inputtext) != 10 || inputtext[2] != '/' || inputtext[5] != '/')
        {
            ShowPlayerDialog(playerid, DIALOG_BIRTH, DIALOG_STYLE_INPUT,
                "Criacao de personagem | Nascimento", "Formato invalido. Use DD/MM/AAAA:", "Continuar", "Sair");
            return 1;
        }
        format(g_BirthDate[playerid], 11, "%s", inputtext);
        SaveNewCharacter(playerid);
        return 1;
    }
    return 0;
}

public OnLoginCheck(playerid)
{
    if (!IsPlayerConnected(playerid)) return 1;
    if (cache_num_rows() == 0)
    {
        g_Password[playerid][0] = EOS;
        ShowPlayerDialog(playerid, DIALOG_LOGIN, DIALOG_STYLE_PASSWORD,
            "Dynast Rp | Entrar", "Senha incorreta. Tente novamente:", "Entrar", "Sair");
        return 1;
    }
    g_Logged[playerid] = true;
    cache_get_value_name(0, "character_name", g_CharacterName[playerid], 25);
    cache_get_value_name_int(0, "gender", g_Gender[playerid]);
    cache_get_value_name_int(0, "skin", g_Model[playerid]);
    if (g_CharacterName[playerid][0] == EOS || g_Gender[playerid] == 0)
    {
        ShowCharacterNameDialog(playerid);
        return 1;
    }
    LoadPlayerData(playerid);
    return 1;
}

public OnAccountCreated(playerid)
{
    if (!IsPlayerConnected(playerid)) return 1;
    g_Logged[playerid] = true;
    SendClientMessage(playerid, COLOR_GREEN, "Conta criada com sucesso! Agora vamos criar seu personagem.");
    ShowCharacterNameDialog(playerid);
    return 1;
}

stock ShowCharacterNameDialog(playerid)
{
    ShowPlayerDialog(playerid, DIALOG_CHAR_NAME, DIALOG_STYLE_INPUT,
        "Criacao de personagem | Nome", "Primeiro, escolha o nome do seu personagem (ex.: Joao_Silva):", "Continuar", "Sair");
    return 1;
}

stock SaveNewCharacter(playerid)
{
    new username[MAX_PLAYER_NAME], query[512];
    GetPlayerName(playerid, username, sizeof(username));
    mysql_format(g_SQL, query, sizeof(query),
        "UPDATE `dynast_accounts` SET `character_name`='%e',`birth_date`='%e',`gender`=%d,`skin`=%d,`x`=1958.3783,`y`=1343.1572,`z`=15.3746,`angle`=270.1425,`interior`=0,`vw`=0 WHERE `username`='%e'",
        g_CharacterName[playerid], g_BirthDate[playerid], g_Gender[playerid], g_Model[playerid], username);
    mysql_tquery(g_SQL, query, "OnCharacterSaved", "i", playerid);
    return 1;
}

public OnCharacterSaved(playerid)
{
    if (!IsPlayerConnected(playerid)) return 1;
    SendClientMessage(playerid, COLOR_GREEN, "Personagem criado! Bem-vindo ao Dynast Rp.");
    SpawnDynastPlayer(playerid);
    return 1;
}

stock LoadPlayerData(playerid)
{
    new username[MAX_PLAYER_NAME], query[256];
    GetPlayerName(playerid, username, sizeof(username));
    mysql_format(g_SQL, query, sizeof(query),
        "SELECT * FROM `dynast_accounts` WHERE `username`='%e' LIMIT 1", username);
    mysql_tquery(g_SQL, query, "OnCharacterLoaded", "i", playerid);
    return 1;
}

public OnCharacterLoaded(playerid)
{
    if (!IsPlayerConnected(playerid) || cache_num_rows() == 0) return 1;
    cache_get_value_name(0, "character_name", g_CharacterName[playerid], 25);
    cache_get_value_name_int(0, "gender", g_Gender[playerid]);
    cache_get_value_name_int(0, "skin", g_Model[playerid]);
    new Float:x, Float:y, Float:z, Float:angle;
    new interior, vw, money;
    cache_get_value_name_float(0, "x", x);
    cache_get_value_name_float(0, "y", y);
    cache_get_value_name_float(0, "z", z);
    cache_get_value_name_float(0, "angle", angle);
    cache_get_value_name_int(0, "interior", interior);
    cache_get_value_name_int(0, "vw", vw);
    cache_get_value_name_int(0, "money", money);
    SetSpawnInfo(playerid, 0, g_Model[playerid], x, y, z, angle, 0, 0, 0, 0, 0, 0);
    SetPlayerInterior(playerid, interior);
    SetPlayerVirtualWorld(playerid, vw);
    ResetPlayerMoney(playerid);
    GivePlayerMoney(playerid, money);
    SpawnPlayer(playerid);
    return 1;
}

stock SpawnDynastPlayer(playerid)
{
    SetSpawnInfo(playerid, 0, g_Model[playerid], 1958.3783, 1343.1572, 15.3746, 270.1425, 0, 0, 0, 0, 0, 0);
    SetPlayerInterior(playerid, 0);
    SetPlayerVirtualWorld(playerid, 0);
    ResetPlayerMoney(playerid);
    GivePlayerMoney(playerid, 5000);
    SpawnPlayer(playerid);
    return 1;
}

stock SavePlayerData(playerid)
{
    if (g_SQL == MYSQL_INVALID_HANDLE) return 0;
    new username[MAX_PLAYER_NAME], query[512];
    new Float:x, Float:y, Float:z, Float:angle;
    GetPlayerName(playerid, username, sizeof(username));
    GetPlayerPos(playerid, x, y, z);
    GetPlayerFacingAngle(playerid, angle);
    mysql_format(g_SQL, query, sizeof(query),
        "UPDATE `dynast_accounts` SET `x`=%f,`y`=%f,`z`=%f,`angle`=%f,`interior`=%d,`vw`=%d,`money`=%d WHERE `username`='%e'",
        x, y, z, angle, GetPlayerInterior(playerid), GetPlayerVirtualWorld(playerid), GetPlayerMoney(playerid), username);
    mysql_tquery(g_SQL, query);
    return 1;
}

public OnPlayerSpawn(playerid)
{
    if (!g_Logged[playerid])
    {
        TogglePlayerSpectating(playerid, true);
        return 1;
    }
    SetPlayerInterior(playerid, 0);
    TogglePlayerClock(playerid, 0);
    SetCameraBehindPlayer(playerid);
    CreateDynastHUD(playerid);
    return 1;
}

stock CreateDynastHUD(playerid)
{
    if (g_HudCreated[playerid]) PlayerTextDrawDestroy(playerid, g_Hud[playerid]);
    new hudText[96];
    format(hudText, sizeof(hudText), "~y~DYNAST RP ~w~| ~g~%s", g_CharacterName[playerid]);
    g_Hud[playerid] = CreatePlayerTextDraw(playerid, 20.0, 420.0, hudText);
    PlayerTextDrawLetterSize(playerid, g_Hud[playerid], 0.20, 0.9);
    PlayerTextDrawColor(playerid, g_Hud[playerid], 0xFFFFFFFF);
    PlayerTextDrawSetOutline(playerid, g_Hud[playerid], 1);
    PlayerTextDrawBackgroundColor(playerid, g_Hud[playerid], 0x000000AA);
    PlayerTextDrawFont(playerid, g_Hud[playerid], 1);
    PlayerTextDrawShow(playerid, g_Hud[playerid]);
    g_HudCreated[playerid] = true;
    return 1;
}

public OnPlayerDeath(playerid, killerid, reason)
{
    if (g_Logged[playerid]) SavePlayerData(playerid);
    return 1;
}