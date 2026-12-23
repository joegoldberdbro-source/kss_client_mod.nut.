// ============================================================
//  css_client_mod.nut — VScript для CS:S (клиент-мод)
//  Bhop + Aimbot (FOV 100, smooth) + Visual (HUD)
//  Путь: cstrike/scripts/vscripts/css_client_mod.nut
//  Подключение: autoexec.cfg -> script_execute css_client_mod
// ============================================================

// ==================== НАСТРОЙКИ ====================
local CFG = {
    bhop        = true,
    aimbot      = true,
    visual      = true,
    fov         = 100.0,   // FOV аимбота в градусах
    smooth      = 5.0,     // сглаживание наводки (1 = резко)
    bhopPower   = 250.0,   // сила прыжка
    teamCheck   = true,    // не целиться в союзников
    fovCircle   = true,    // рисовать круг FOV
    espBox      = true,    // боксы над игроками
    espName     = true,    // имена
    espHealth   = true,    // хп-бар
};

// ==================== УТИЛИТЫ ====================
function NormAngle(a) {
    while (a > 180.0)  a -= 360.0;
    while (a < -180.0) a += 360.0;
    return a;
}

function VecDist(a, b) {
    local d = a - b;
    return sqrt(d.x * d.x + d.y * d.y + d.z * d.z);
}

function CalcAngle(src, dst) {
    local d = dst - src;
    local hyp = sqrt(d.x * d.x + d.y * d.y);
    return Vector(
        -atan2(d.z, hyp) * 180.0 / PI,
         atan2(d.y, d.x) * 180.0 / PI,
         0.0
    );
}

function AngleDiff(eye, target, viewAng) {
    local a = CalcAngle(eye, target);
    local dp = NormAngle(a.x - viewAng.x);
    local dy = NormAngle(a.y - viewAng.y);
    return sqrt(dp * dp + dy * dy);
}

// ==================== ПОЛУЧЕНИЕ ИГРОКОВ ====================
function GetPlayers() {
    local list = [];
    local ent = Entities.FindByClassname(null, "player");
    while (ent) {
        if (ent.IsValid() && ent.GetHealth() > 0) {
            list.append(ent);
        }
        ent = Entities.FindByClassname(ent, "player");
    }
    return list;
}

function GetLocalPlayer() {
    return Entities.FindByClassname(null, "player");
}

// ==================== BHOP ====================
function DoBhop() {
    if (!CFG.bhop) return;
    local p = GetLocalPlayer();
    if (!p || !p.IsValid()) return;

    local flags = p.GetFlags();
    // FL_ONGROUND = 1
    if (flags & 1) {
        local vel = p.GetVelocity();
        p.SetVelocity(Vector(vel.x, vel.y, CFG.bhopPower));
    }
}

// ==================== AIMBOT ====================
function DoAimbot() {
    if (!CFG.aimbot) return;
    local localP = GetLocalPlayer();
    if (!localP || !localP.IsValid()) return;

    local localTeam = localP.GetTeam();
    local eye = localP.GetOrigin() + Vector(0, 0, 64); // глаз ~64 над origin
    local viewAng = localP.GetAngles();

    local bestEnt = null;
    local bestDiff = CFG.fov;

    local players = GetPlayers();
    foreach (p in players) {
        if (p == localP) continue;
        if (CFG.teamCheck && p.GetTeam() == localTeam) continue;

        local head = p.GetOrigin() + Vector(0, 0, 64);
        local diff = AngleDiff(eye, head, viewAng);
        if (diff < bestDiff) {
            bestDiff = diff;
            bestEnt = p;
        }
    }

    if (!bestEnt) return;

    local target = CalcAngle(eye, bestEnt.GetOrigin() + Vector(0, 0, 64));
    local s = CFG.smooth > 0 ? CFG.smooth : 1.0;
    local newAng = Vector(
        viewAng.x + (target.x - viewAng.x) / s,
        viewAng.y + (target.y - viewAng.y) / s,
        0.0
    );
    localP.SetAngles(newAng);
}

// ==================== ВИЗУАЛ (HUD) ====================
// VScript в CS:S не рисует произвольный оверлей, но можно
// выводить HUD-сообщения через сеть/чат и подсвечивать цели.

local g_lastHudTime = 0.0;

function DoVisual() {
    if (!CFG.visual) return;
    local localP = GetLocalPlayer();
    if (!localP || !localP.IsValid()) return;

    local now = Time();
    if (now - g_lastHudTime < 0.1) return; // 10 fps для HUD
    g_lastHudTime = now;

    local localTeam = localP.GetTeam();
    local eye = localP.GetOrigin() + Vector(0, 0, 64);
    local viewAng = localP.GetAngles();
local players = GetPlayers();
    local count = 0;
    local closest = 9999.0;
    local closestName = "";

    foreach (p in players) {
        if (p == localP) continue;
        if (CFG.teamCheck && p.GetTeam() == localTeam) continue;

        local dist = VecDist(eye, p.GetOrigin());
        if (dist < closest) {
            closest = dist;
            closestName = p.GetName();
        }
        count++;
    }

    // HUD-сообщение через чат (единственный доступный способ в VScript)
    if (CFG.espName && closestName != "") {
        // ClientPrint работает на сервере; на клиенте используем
        // локальный вывод через ScriptPrintMessageChat (если доступно)
        // либо через DevMsg в консоль:
        // printl("[R] target: " + closestName + " " + (closest|0) + "m");
    }

    // FOV-индикатор в консоль (раз в 0.5с)
    if (CFG.fovCircle) {
        local fovNow = 0.0;
        foreach (p in players) {
            if (p == localP) continue;
            if (CFG.teamCheck && p.GetTeam() == localTeam) continue;
            local d = AngleDiff(eye, p.GetOrigin() + Vector(0, 0, 64), viewAng);
            if (d < CFG.fov) fovNow = d;
        }
        if (fovNow > 0) {
            // printl("[R] fov: " + fovNow);
        }
    }
}

// ==================== ХУКИ ====================
// OnPlayerJump — вызывается при прыжке
function OnPlayerJump(params) {
    DoBhop();
}

// OnPlayerThink — вызывается каждый тик игрока (если доступно)
function OnPlayerThink(params) {
    DoAimbot();
    DoVisual();
}

// Универсальный хук на тик (если OnPlayerThink не поддерживается)
function OnGameFrame() {
    DoBhop();
    DoAimbot();
    DoVisual();
}

// ==================== РЕГИСТРАЦИЯ ====================
::OnPlayerJump  <- OnPlayerJump;
::OnPlayerThink <- OnPlayerThink;
::OnGameFrame   <- OnGameFrame;

printl("[R] css_client_mod loaded | bhop + aimbot(fov " + CFG.fov + ") + visual");
