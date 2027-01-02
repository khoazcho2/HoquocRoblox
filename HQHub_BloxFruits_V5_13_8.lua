--[[
      HQ HUB Blox Fruits — v5.13.8
      * v5.13.8: TP To Target (ACT.tpToTarget + CMB.tpNear: instant <= TPInstantMax else forced flight, snap-back fallback, fallback to nearest player) · Skill luon ngam PLAYER (AIM.forcePlayers) · Mouse.Hit override khong con phu thuoc Silent Aim · flyStep khong con nuot loi im lang. CHUA chay thu trong game.
      * v5.13.7: Fix Auto Farm Level khong bay toi quai nhiem vu (tat xung dot AutoFarm thuong, tat FlyCancelOnMove khi farm tu dong, reset timer CMB.startFly, chuyen thang sang hoverAbove khi toi noi, them requestEntrance teleporter). Them tinh nang tu BananaHub: Farm Material, Auto Kill Boss / All Boss, Dojo Trainer, Dragon Talon Upgrade, Hydra Ember, FireFlower, Farm Observation, Auto Race V3/V4, Reduce Lag, Hide Mob, Server Status.
      * v5.13: Shop (Fighting / Abilities / Misc), Auto Buy Haki Color / Trade Bone / Legendary Sword, Sniper Shop, Set Spawn, Spin Position (port tu BananaHub, xem cuoi file).
      * v5.12: UI song ngu (ten tieng Anh + ghi chu tieng Viet duoi moi dong, 315 muc) · quet map chia nho qua nhieu frame
        (T.hmodels / humanoidModels / LVL.islandModel) de het khung hinh dut quang.
      * v5.12: FIX CHUI XUONG DAT KHI FARM LEVEL (nguyen nhan that). Noclip bat khi bay toi NPC quest / diem spawn
        nhung khong co gi giu nhan vat lai khi den noi (goPos tra true, khong dat CFrame moi frame) -> trong luc
        roi xuyen dat. Them "HQClip" (BodyVelocity dung yen, giong BodyClip cua BananaHub) trong luc noclip bat,
        tu go sau 0.6s. Chua chay trong Roblox.
      * v5.9.3: FIX KẸT TRONG LÒNG ĐẤT (học từ topos() của BananaHub).
        (1) CMB.flyStep: đi ngang ở cao độ cố định, chỉ tụt THẲNG XUỐNG khi đã ở trên đầu điểm hạ cánh
            (bản cũ lao chéo xuống khi còn cách 30 studs -> xuyên qua địa hình).
        (2) T.floorY / T.safeLandY: raycast lấy mặt đất thật tại (x,z); Y hạ cánh không bao giờ thấp hơn
            mặt đất -> không còn "bay tới nhận nhiệm vụ rồi tự chui xuống đất".
        (3) T.unstick: phát hiện nhân vật nằm dưới mặt đất và đưa ngược lên (watchdog 2s trong levelStep).
        (4) CMB.fly timeout 20s -> 45s.
      * v5.9.2: THE WHOLE CHRISTMAS EVENT PAGE IS GONE — no Xmas tab, no event toggles, no event
        settings, no delivery routine, no chimney / fireplace / gift-box / hourly-present code and
        no winter-fruit code. Removed modules: the christmas state block, the event step machine,
        the island / NPC / house navigation, the gift-box fighter and the event UI rows.
        The generic helpers the rest of the script still uses (T.evtPatterns / T.evtMatch /
        T.evtParts / T.evtFindBoxes / T.evtClickDialog / T.evtFindNPC / T.evtNearestNPC) are kept;
        they are called by Weapon Hunt and the farm code. Everything else is identical to v5.9.1.
      * v5.9.1: Remote Spy records the ProximityPrompt you trigger by hand plus new dialog buttons.
      * v5.9:   NPC talk (4 press methods), scroll-safe UI taps, short no-collide after farm attacks,
                noclip hook, remote spy.
      * v5.8 / v5.7: Stack Farm - Raid page ported from BananaHub (Elite Hunter, Dough King,
                Darkbeard, Rip Indra, Soul Reaper, Farm Bone, Katakuri, Auto Raid, Awaken, Factory).
      * v5.5:   Farm Level with the real quest table (85 rows), Farm tab first.
      * v5.3:   Banana Utils page (server hop, teleport island, shop, redeem code, ESP).
      * v4.x:   Auto Weapon from the wiki tables, Fast Hit Inf Range, Silent Skill Aim, Mouse.Hit
                override, FOV circle, Speed / Super Jump / No Clip / Walk On Water.
      Static review only — NOT run inside Roblox. Syntax is checked with a real Lua/Luau parser.
]]--

--==================== GUARD ====================
if getgenv then
    local prev = getgenv().HQ_UNLOAD
    if type(prev) == "function" then pcall(prev) end
    getgenv().HQ_UNLOAD = nil
end

--==================== SERVICES ====================
local Players         = game:GetService("Players")
local RS              = game:GetService("ReplicatedStorage")
local RunService      = game:GetService("RunService")
local UIS             = game:GetService("UserInputService")
local TweenService    = game:GetService("TweenService")
local WS              = game:GetService("Workspace")
local VU              = game:GetService("VirtualUser")
local TeleportService = game:GetService("TeleportService")
local HttpService     = game:GetService("HttpService")
local LP              = Players.LocalPlayer

local VIM = nil
pcall(function() VIM = game:GetService("VirtualInputManager") end)

--==================== REMOTES ====================
local function findRemote(names)
    local root = RS:FindFirstChild("Remotes")
    local containers = {root, RS}
    for i = 1, #containers do
        local c = containers[i]
        if c then
            for j = 1, #names do
                local r = c:FindFirstChild(names[j])
                if r then return r end
            end
        end
    end
    return nil
end

local CommF = findRemote({"CommF_", "CommF", "CommFunction"})
local CommE = findRemote({"CommE", "CommEvent"})

--==================== PLACE IDS ====================
local BF_PLACES = {
    [2753915549] = "Sea 1",
    [4442272183] = "Sea 2",
    [7449423635] = "Sea 3",
    [100117331123089] = "Sea 3",   -- seen on your client (v30.1.9-Sea3)
}
local SeaName = BF_PLACES[game.PlaceId] or "Sea ?"

-- fallback when the PlaceId is not in the table: the game's own "vX.Y.Z-SeaN" label, then
-- Workspace.Map.HauntedCastle (Sea 3). A PlaceId for Sea 1 / Sea 2 on your client was never seen.
local function detectSea()
    local known = BF_PLACES[game.PlaceId]
    if known then return known end

    -- the game prints its own build label bottom-left, e.g. "v30.1.9-Sea1 : d59f40f9" (seen in your
    -- screenshots for Sea 1 and Sea 3): read the sea number from there
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    if pg then
        local okD, list = pcall(function() return pg:GetDescendants() end)
        if okD then
            for i = 1, #list do
                local o = list[i]
                if o:IsA("TextLabel") then
                    local okT, txt = pcall(function() return o.Text end)
                    if okT and type(txt) == "string" and #txt < 64 then
                        local n = string.match(txt, "v[%d%.]+%-Sea(%d)")
                        if n then return "Sea " .. n end
                    end
                end
            end
        end
    end

    local map = WS:FindFirstChild("Map")
    if map and map:FindFirstChild("HauntedCastle") then return "Sea 3" end
    return nil
end
SeaName = detectSea() or SeaName

--==================== STATE ====================
local S = {
    -- FARM
    AutoFarm     = false,
    FarmRange    = 150,
    AttackDelay  = 0.10,
    AutoCollect  = false,
    AutoChest    = false,
    AutoLevel    = false, -- v4.2: farm theo quest từng cấp (bật trong tab Farm)
    AutoSecret   = false, -- v4.2: 40 secret quest Update 30 Sea 1 (bật trong tab Farm)
    -- BOUNTY
    BountyHunt   = false,
    BountyFollow = true,
    MinBounty    = 0,
    LockName     = nil,
    ReturnAfter  = false,
    KillAura     = true,   -- v3.7: on by default: hold a Melee / Sword and it attacks nearby enemies
    AuraRate     = 0.04,   -- seconds between two aura clicks (the game's own M1 cooldown still applies)
    AuraChase    = true,   -- glide next to the target when it is farther than AuraReach
    AuraReach    = 7,      -- UNCALIBRATED melee reach in studs
    FarmWeapon   = "Melee", -- weapon type held for Farm / Farm Level / Kill Aura: Melee / Blox Fruit / Sword / Gun
    FarmOverhead = true,   -- hover above the monster instead of standing next to it
    FarmHeight   = 6,      -- studs above the monster's root (UNCALIBRATED: melee hit boxes are short, raise it if you get hit)
    FarmUseSkills = true,  -- Blox Fruit held: press the skill keys too
    FarmSkillKeys = "ZXCV",
    AuraEquipIfEmpty = true,
    AutoRaid     = false,  -- v4.7: see the RAID module
    RaidType     = "Flame",
    RaidLoop     = true,
    AutoGacha    = false,
    AutoFruitPick = false,
    AutoFruitStore = true,
    FruitPatterns = "fruit",
    FastHit      = true,   -- EXPERIMENTAL: replay a RegisterHit call learned from one of your real hits
    AuraRange    = 26,
    AutoStats    = false,
    StatName     = "Melee",
    AntiAfk      = true,
    EspPlayers   = false,
    Speed        = 60,
    JumpPower    = 120,
    HopNoTarget  = false,
    -- [FIX v2.5] HIỆU NĂNG / CHỐNG GIẬT
    HoldDistance   = 12,      -- chỉ TP lại khi xa hơn ngưỡng này
    FaceRate       = 6,       -- Hz xoay mặt theo target
    TickEsp        = 1 / 10,  -- nhịp ESP
    -- [FIX v2.5] ESP
    EspNpc         = false,
    EspNames       = true,
    EspRange       = 2500,
    EspHpBar       = true,
    -- [FIX v2.5] FLEE
    AutoFlee       = true,
    FleeHp         = 30,
    FleeExit       = 45,
    FleeTime       = 6,
    FleeDist       = 45,
    -- [FIX v2.4] BOUNTY LIFECYCLE
    StickyTarget   = true,    -- bám dai
    StickyTime     = 5,       -- giây
    StickyRange    = 600,     -- studs
    MaxTargetTime  = 0,       -- 0 = không giới hạn thời gian 1 target
    OnlyBountyGt0  = false,   -- chỉ săn người có bounty > 0
    AutoDodge      = true,    -- né khi HP thấp
    DodgeHp        = 30,      -- % HP kích hoạt
    DodgeTime      = 1.5,     -- giây đứng ngoài trước khi đánh lại
    DodgeDist      = 60,      -- studs né ra
    AntiReset      = true,    -- chặn remote reset nhân vật
    AmbushRange    = 60,      -- studs phát hiện phục kích
    KillWait       = 0.5,     -- chờ sau kill trước khi chọn target mới
    ReturnDelay    = 3,       -- giây đứng yên sau kill mới được quay về
    -- PHE
    FactionMode       = "Auto",   -- Auto / Marine / Pirate
    OnlyOtherFaction  = true,     -- chỉ săn/đánh người KHÁC phe
    UnknownIsEnemy    = true,     -- người chưa rõ phe thì coi là địch
    -- HAKI
    AutoBuso      = true,
    BusoDelay     = 1.2,
    AutoKen       = true,
    KenDelay      = 1.2,
    AutoRace      = true,      -- v4.6: on by default (presses T every RaceDelay seconds: a press during cooldown does nothing)
    RaceDelay     = 4,
    RaceUseEnergy = false,     -- only press T when the RaceEnergy value (unverified name) reaches RaceEnergyAt
    RaceKey       = "T",
    RaceEnergyAt  = 1,         -- UNVERIFIED scale of the race energy value (the log prints the real one)
    AutoV4        = true,      -- v4.6: on by default: presses V4Key when the awakening gauge is full
    V4RageAt      = 0,         -- 0 = detect "full" by itself (value stops rising at the highest value seen)
    V4BlindDelay  = 6,         -- gauge value not readable: press V4Key every N seconds (does nothing when not full)
    V4Key         = "Y",       -- UNVERIFIED: the usual PC key for the V4 awakening
    DodgeSkills   = false,     -- EXPERIMENTAL: sidestep when an enemy starts an attack animation facing you
    DodgeSkillRange = 45,
    DodgeStep     = 16,
    DodgeSkillCD  = 1.5,
    -- AIMBOT
    AimBot        = false,
    SkillAim      = true,
    MagicBullet   = true,
    AimRange      = 2000,
    FastHitInf    = false,     -- [v4.3.1] replay RegisterHit vào mọi khung R15, không giới hạn tầm (xuyên bản đồ)
    InfRate       = 0.08,      -- giây giữa 2 lượt quét R15 (càng nhỏ càng nhiều hit server nhân)
    AimFov        = 0,
    AimSmooth     = 0.45,
    AimPart       = "Head",
    AimPred       = true,
    AimHold       = false,
    AimOnlyEnemy  = true,      -- [v3.3.2] was false: aim, skill-aim and TP To Target picked teammates too
    AimPreferPlayer = true,
    AimWindow     = 0.55,
    AutoSkill     = false,     -- v2.9: tắt mặc định (bật thì sẽ bay tới người chơi)
    SkillWithMelee = true,     -- [FIX v2.5] vừa chiêu vừa đánh tay
    SkillDelay    = 0.35,
    SkillRange    = 60,
    AutoEquipFruit= true,
    SkillTP       = false,
    SkillChase    = true,    -- AutoSkill: bay (TP) toi dich roi moi combo
    AimPlayersOnly= true,    -- aim/skill chi khoa nguoi choi (quai chi khi Auto Farm bat)
    AimOnClick    = false,   -- M1 (cam tool) cung aim vao dich
    AimLead       = 0.12,    -- giay du doan huong chay
    MouseClickFallback = false, -- mouse1click khi khong cam tool (chi PC; tren dien thoai se hien con tro)
    SpeedOn       = false,
    SpeedMode     = "Auto",        -- Auto / WalkSpeed / CFrame
    SuperJump     = false,
    WaterWalk     = false,
    WaterMode     = "Auto",        -- Auto / Terrain / Part
    FpsBoost      = false,
    PerfAuto      = true,
    AimTarget     = "Player",      -- Player / Mob / Both
    AimSelect     = "Distance",    -- Distance / FOV
    FovCircle     = false,
    AuraTarget    = "Both",        -- Mob / Player / Both
    AuraWeapon    = "Held",        -- Held (Melee/Sword in hand) / Any / Melee / Sword / Gun / Blox Fruit  (Tool.ToolTip, UNVERIFIED)
    AuraAutoEquip = false,
    AttackMethod  = "Tool",        -- Tool / VirtualUser / Both
    MacroOn       = false,
    MacroMelee    = true,
    MacroFruit    = true,
    MacroSword    = true,
    MacroGun      = true,
    MacroM1       = true,
    MacroMeleeDist = 6,                        -- studs: Melee / Sword combos keep this close (UNCALIBRATED reach)
    BringMob = true,           -- pull the monsters of the same name onto the one you hit (Banana style)
    GunHold       = true,      -- guns: hold the fire button instead of single taps
    GunHoldTime   = 1.5,       -- seconds the macro holds the fire button per gun turn
    AuraGunRange  = 70,        -- Kill Aura fires a held gun at targets this close (studs)
    WaterSnap     = true,                      -- lift you onto the water platform when you sink below it
    MacroOrder    = "Melee,Fruit,Sword,Gun",   -- order of the combo groups (names: Melee, Fruit, Sword, Gun)
    MacroKeysMelee = "ZXCVF",                 -- skill keys pressed for each group, left to right
    MacroKeysFruit = "ZXCVF",
    MacroKeysSword = "ZXCVF",
    MacroKeysGun   = "ZXCVF",                 -- guns without skills are detected and skipped after 3 misses
    MacroDelay    = 0.3,       -- gap AFTER a skill really fired (v3.6: skills that did not fire are skipped at once)
    MacroAdaptive = true,      -- v3.6: key pressed but no aim remote fired = on cooldown -> next skill immediately
    MacroCheck    = 0.15,      -- seconds to wait for the remote before calling it a miss
    FloatButtons  = true,
    KeyMenu       = "RightShift",
    KeyCamLock    = "",
    KeyTP         = "",
    KeyMacro      = "",
    TPCombo       = true,          -- TP To Target also starts MACRO
    EspBox        = true,
    EspTracers    = true,
    EspOffscreen  = true,
    EspLastSeen   = true,
    EspChams      = false,         -- Highlight inside the character (optional, heavier)
    MagicScope    = "Tool+BF",     -- Tool+BF / Any
    RemoteSpy     = false,
    FovLimit      = false,         -- true: only targets inside the circle (off = 360° silent aim)
    FovSize       = 180,           -- circle radius in PIXELS
    NoClip        = false,
    WaterY        = 0,             -- 0 = auto-detect; otherwise the water surface Y you set
    FastAttack    = false,
    FastRate      = 0.08,
    FastRange     = 60,
    FastWeapon    = "Blox Fruit",
    FastAim       = true,
    ProjSpeed     = 0,             -- studs/s of your projectile; 0 = fixed lead only
    -- [FIX v2.4] SKILL AIM
    SkillMode      = "Silent", -- Silent (camera untouched) / Camera / Both
    MouseHook      = true,     -- Mouse.Hit / Mouse.Target read the target while Skill Aim is on
    SkillFace      = true,     -- turn the CHARACTER (not the camera) toward the target on a cast
    SkillTPBefore  = false,     -- TP vào trước khi bắn nếu > 12 studs
    SkillForcePlayer = true,    -- [v5.13.8] skills always aim at a PLAYER: any range, any angle, ignores the FOV limit
    SkillAnyPlayerFallback = true, -- [v5.13.8] no other-faction player -> aim the nearest alive player instead of nothing
    SkillLockCheck = true,      -- báo khi bấm mà remote không phát
    -- HIỆU NĂNG
    TPRate        = 6,      -- [FIX v2.5] hạ mặc định cho êm máy
    SmoothFly     = true,   -- far targets are reached by flying, not by one instant CFrame jump
    FlySpeed      = 200,    -- studs/second while flying (UNCALIBRATED: lower it if you get pulled back)
    FlyAltitude   = 35,     -- studs above the higher of start/goal while cruising
    SnapMax       = 12,     -- closer than this the old instant TP is used (v3.5.1: was 60; following a moving target now glides)
    FlyCancelOnMove = true, -- touching the joystick cancels the flight
    TPInstantMax  = 300,    -- [v5.13.8] TP To Target port of Banana topos(): up to this distance = one instant CFrame set
    TPSpeed       = 350,    -- [v5.13.8] studs/s of the forced TP To Target flight (Banana TweenSpeed = 350; UNCALIBRATED here)
    TPAnyFallback = true,   -- [v5.13.8] no other-faction target -> TP to the nearest alive player instead of failing
    TPClearFarm   = true,   -- [v5.13.8] TP To Target drops the hover / old flight so Auto Farm cannot drag you back
    StopVelocity  = true,
    TickFast      = 0.10,   -- farm/đánh
    TickAim       = 0.15,   -- chọn mục tiêu aim
    TickMid       = 0.30,   -- cache quái, nhặt tiền
    TickSlow      = 1.00,   -- ESP, UI, haki
}

if S.SkillMode == "Magic" then S.SkillMode = "Silent" end   -- old name

local Hitch = {
    buso = -999,
    ken  = -999,
    race = -999,
}

local Running = true

--==================== UTILS ====================
local U = {}
U.Conn = {}

-- [FIX v2.5] bảng tên drop dùng chung cho tracker + collect
U.DROP_NAMES = {Money = true, Beli = true, Coin = true, Cash = true, Drop = true, Fragments = true}

function U.addConn(c)
    if c then table.insert(U.Conn, c) end
    return c
end

function U.now()
    return os.clock()
end

function U.lower(s)
    return string.lower(tostring(s or ""))
end

function U.has(s, sub)
    return string.find(U.lower(s), U.lower(sub), 1, true) ~= nil
end

function U.S(x, y, z)
    return Vector3.new(x, y, z)
end

-- khoảng cách phẳng (bỏ trục Y)
function U.flat(a, b)
    if not a or not b then return 999999 end
    local d = a - b
    return Vector3.new(d.X, 0, d.Z).Magnitude
end

function U.hrp()
    local c = LP.Character
    if not c then return nil end
    return c:FindFirstChild("HumanoidRootPart")
end

function U.hum()
    local c = LP.Character
    if not c then return nil end
    return c:FindFirstChildOfClass("Humanoid")
end

function U.rootOf(model)
    if not model then return nil end
    local r = model:FindFirstChild("HumanoidRootPart")
    if r then return r end
    local ok, alt = pcall(function() return model.HumanoidRootPart end)
    if ok then return alt end
    return nil
end

function U.alive(model)
    if not model or not model.Parent then return false end
    local h = model:FindFirstChildOfClass("Humanoid")
    return h ~= nil and h.Health > 0
end

function U.hasChildAny(model, names)
    if not model then return false end
    for i = 1, #names do
        if model:FindFirstChild(names[i]) then return true end
    end
    return false
end

function U.invoke(name, ...)
    if not CommF then return nil end
    local args = table.pack(...)
    local ok, res = pcall(function()
        return CommF:InvokeServer(name, table.unpack(args, 1, args.n))
    end)
    if ok then return res end
    return nil
end

function U.fire(name, ...)
    if not CommE then return false end
    local args = table.pack(...)
    return (pcall(function()
        return CommE:FireServer(name, table.unpack(args, 1, args.n))
    end))
end

-- thử lần lượt nhiều tên remote, dừng ở cái đầu tiên không lỗi
function U.fireMulti(names, ...)
    local sent = false
    for i = 1, #names do
        local n = names[i]
        if U.fire(n, ...) then sent = true end
        if U.invoke(n, ...) ~= nil then sent = true end
        if sent then return true end
    end
    return sent
end

-- safe Enum.KeyCode lookup (Enum.KeyCode["junk"] throws)
function U.keyCode(k)
    if typeof(k) == "EnumItem" then return k end
    if type(k) ~= "string" or k == "" then return nil end
    local ok, v = pcall(function() return Enum.KeyCode[k] end)
    if ok then return v end
    return nil
end

-- keypress()/keyrelease() take Windows virtual-key codes, not Roblox Enum values.
-- Roblox: A-Z = 97..122 (lowercase ASCII); Windows VK: 'A'-'Z' = 65..90; digits match.
local function vkOf(kc)
    local v = kc.Value
    if v >= 97 and v <= 122 then return v - 32 end
    if v >= 48 and v <= 57 then return v end
    return nil
end

-- tap a key; ALWAYS released after `hold` seconds
function U.press(kc, hold)
    kc = U.keyCode(kc)
    if not kc then return false end
    hold = tonumber(hold) or 0.05
    if VIM then
        local ok = pcall(function()
            VIM:SendKeyEvent(true, kc, false, game)
            task.delay(hold, function()
                pcall(function() VIM:SendKeyEvent(false, kc, false, game) end)
            end)
        end)
        if ok then return true end
    end
    if keypress and keyrelease then
        local vk = vkOf(kc)
        if vk and pcall(keypress, vk) then
            task.delay(hold, function() pcall(keyrelease, vk) end)
            return true
        end
    end
    return false
end

-- .Value that never throws (child may not be a ValueBase)
function U.valueOf(obj)
    if not obj then return nil end
    local ok, v = pcall(function() return obj.Value end)
    if ok then return v end
    return nil
end

-- [FIX v2.5] bọc an toàn: 1 chức năng lỗi KHÔNG kéo cả vòng lặp, log 1 lần/3s
U.errAt = {}
function U.safe(name, fn)
    local busy = false
    return function(...)
        if busy then return end
        busy = true
        local ok, err = pcall(fn, ...)
        busy = false
        if not ok then
            local now = os.clock()
            if now - (U.errAt[name] or -999) > 3 then
                U.errAt[name] = now
                U.log("LỖI " .. tostring(name) .. ": " .. tostring(err))
            end
        end
    end
end

-- log nhỏ hiện ở đáy menu (giúp thấy aim/haki có chạy hay không)
U.logs = {}
function U.log(msg)
    local t = os.date("%H:%M:%S")
    table.insert(U.logs, 1, "[" .. t .. "] " .. tostring(msg))
    while #U.logs > 6 do table.remove(U.logs) end
    if U.onLog then pcall(U.onLog) end
end

U.logAt = {}
function U.logEvery(key, gap, msg)
    local now = os.clock()
    if now - (U.logAt[key] or -999) < gap then return end
    U.logAt[key] = now
    U.log(msg)
end

--==================== TP / COMBAT ====================
local CMB = {}
CMB.tokens   = 3
CMB.vt       = 0      -- thời gian ảo, cộng dồn dt từ Heartbeat
CMB.lastFill = 0
CMB.lastTP   = -999
CMB.lastAttack = -999

function CMB.pump(dt)
    if dt and dt > 0 then CMB.vt = CMB.vt + dt end
end

-- token bucket: không cho TP quá nhanh -> hết lag
function CMB.budget()
    local rate = math.max(1, tonumber(S.TPRate) or 8)
    local gap = 1 / rate

    CMB.tokens = math.min(4, CMB.tokens + (CMB.vt - CMB.lastFill) * rate)
    CMB.lastFill = CMB.vt

    if CMB.vt - CMB.lastTP < gap then return false end
    if CMB.tokens < 1 then return false end

    CMB.tokens = CMB.tokens - 1
    CMB.lastTP = CMB.vt
    return true
end

function CMB.freezeVel(root)
    if not S.StopVelocity then return end
    if root and root.AssemblyLinearVelocity then
        pcall(function() root.AssemblyLinearVelocity = Vector3.zero end)
    end
end

function CMB.setCF(cf, force)
    if not cf then return false end
    local root = U.hrp()
    if not root then return false end
    if not force and not CMB.budget() then return false end
    root.CFrame = cf
    CMB.freezeVel(root)
    return true
end

function CMB.setPos(pos, force)
    if not pos then return false end
    local root = U.hrp()
    if not root then return false end
    if (root.Position - pos).Magnitude < 0.6 then return false end
    return CMB.setCF(CFrame.new(pos.X, pos.Y + 2.2, pos.Z), force)
end

function CMB.faceTo(pos)
    local root = U.hrp()
    if not root or not pos then return end
    local dx, dz = pos.X - root.Position.X, pos.Z - root.Position.Z
    if (dx * dx + dz * dz) < 0.09 then return end
    local look = Vector3.new(root.Position.X + dx, root.Position.Y, root.Position.Z + dz)
    root.CFrame = CFrame.lookAt(root.Position, look)
end

-- Far targets are reached by FLYING (CMB.flyStep), not by one instant CFrame jump: a teleport of
-- hundreds or thousands of studs is what the server tends to undo ("snaps back to where you
-- started"). That cause is an inference, not verified on your build.
function CMB.startFly(targetRoot, above)
    local f = CMB.fly
    local root = U.hrp()
    if f then
        if f.target ~= targetRoot then
            f.target = targetRoot
            f.t0 = CMB.vt
            if root then f.startY = root.Position.Y end
        end
        f.above = above
        return false              -- already flying: callers skip this tick
    end
    if not root then return false end
    CMB.fly = {target = targetRoot, startY = root.Position.Y, t0 = CMB.vt, above = above}
    return true
end

-- keep you `h` studs above a target (a monster) every frame while the caller keeps refreshing it
function CMB.hoverAbove(tr, h)
    CMB.hoverT = {target = tr, h = h, at = CMB.vt}
end

function CMB.hoverStep()
    local ht = CMB.hoverT
    if not ht then return end
    local root = U.hrp()
    if CMB.fly or not root or not ht.target or not ht.target.Parent or CMB.vt - ht.at > 1.0 then
        if not (CMB.vt - ht.at <= 1.0 and CMB.fly) then CMB.hoverT = nil end
        return
    end
    local tp = ht.target.Position
    -- v5.13 Spin Position (học từ BananaHub): đổi điểm đứng 4 hướng quanh đầu quái mỗi 0.1 giây; bán kính <= 12 để farmAttack không bay lại
    local ox, oz = 0, 0
    if S.SpinPos then
        local r = math.clamp(tonumber(S.SpinRadius) or 8, 0, 12)
        local k = math.floor(CMB.vt / 0.1) % 4
        if k == 0 then oz = -r elseif k == 1 then ox = -r elseif k == 2 then oz = r else ox = r end
    end
    local pos = Vector3.new(tp.X + ox, tp.Y + ht.h, tp.Z + oz)
    root.CFrame = CFrame.lookAt(pos, Vector3.new(tp.X, pos.Y, tp.Z + 0.01))
    CMB.freezeVel(root)
end

function CMB.flyStep(dt)
    local f = CMB.fly
    if not f then return end
    local root, hum = U.hrp(), U.hum()
    local tgt = f.target
    if not root or not hum or hum.Health <= 0 or not tgt or not tgt.Parent or CMB.vt - f.t0 > 45 then
        CMB.fly = nil
        return
    end
    if S.FlyCancelOnMove and not f.force and not (S.AutoLevel or S.AutoFarm or T.stackActive) and hum.MoveDirection.Magnitude > 0.1 and CMB.vt - f.t0 > 0.3 then
        CMB.fly = nil
        return
    end

    local tp, rp = tgt.Position, root.Position
    local dx, dz = rp.X - tp.X, rp.Z - tp.Z
    local dm = math.sqrt(dx * dx + dz * dz)
    if dm < 0.5 then dx, dz, dm = 0, 3, 3 end
    local goal = f.above and Vector3.new(tp.X, tp.Y + f.above, tp.Z) or Vector3.new(tp.X + dx / dm * 3, tp.Y + 2.2, tp.Z + dz / dm * 3)

    local gx, gz = goal.X - rp.X, goal.Z - rp.Z
    local horiz = math.sqrt(gx * gx + gz * gz)
    -- v5.9.3 (học từ topos() của BananaHub): đi NGANG ở một cao độ cố định, chỉ tụt THẲNG XUỐNG khi đã
    -- ở trên đầu điểm hạ cánh. Bản cũ lao chéo xuống khi còn cách 30 studs -> xuyên qua địa hình.
    local alt = tonumber(S.FlyAltitude) or 35
    local aim = goal
    if horiz > 6 then
        aim = Vector3.new(goal.X, math.max(f.startY, goal.Y) + alt, goal.Z)
    end

    local diff = aim - rp
    local dist = diff.Magnitude
    if horiz <= 6 and dist <= 2 then
        local aboveH = f.above
        CMB.fly = nil
        CMB.flyDone = CMB.vt
        root.CFrame = CFrame.lookAt(goal, Vector3.new(tp.X, goal.Y, tp.Z))
        CMB.freezeVel(root)
        if aboveH then CMB.hoverAbove(tgt, aboveH) end
        return
    end
    local speed = math.clamp(tonumber(f.speed or S.FlySpeed) or 200, 40, 600)
    local step = math.min(dist, speed * dt)
    local newPos = rp + diff.Unit * step
    local fx, fz = tp.X - newPos.X, tp.Z - newPos.Z
    if fx * fx + fz * fz > 0.25 then
        root.CFrame = CFrame.lookAt(newPos, Vector3.new(tp.X, newPos.Y, tp.Z))
    else
        root.CFrame = CFrame.new(newPos)
    end
    CMB.freezeVel(root)
end

-- TP sát mục tiêu, có ngân sách -> không spam
function CMB.engage(targetRoot, force)
    local root = U.hrp()
    if not root or not targetRoot then return false end
    local tp = targetRoot.Position
    local dir = root.Position - tp
    dir = Vector3.new(dir.X, 0, dir.Z)
    if dir.Magnitude < 0.5 then
        dir = Vector3.new(0, 0, 3)
    else
        dir = dir.Unit * 3
    end
    local finalPos = tp + dir + Vector3.new(0, 2.2, 0)
    local lookAt = Vector3.new(tp.X, finalPos.Y, tp.Z)   -- yaw only: a pitched root makes the Humanoid wobble
    local cf
    if (finalPos - lookAt).Magnitude > 0.3 then
        cf = CFrame.lookAt(finalPos, lookAt)
    else
        cf = CFrame.new(finalPos)
    end
    if CMB.fly then
        CMB.fly.target = targetRoot      -- keep flying, never mix a snap into a flight
        return false
    end
    if S.SmoothFly and (root.Position - finalPos).Magnitude > (tonumber(S.SnapMax) or 60) then
        return CMB.startFly(targetRoot)
    end
    return CMB.setCF(cf, force)
end

-- [v5.13.8] TP To Target core (port of Banana topos(): <= S.TPInstantMax studs is one instant CFrame set,
-- further away is a forced flight that ignores the joystick-cancel). Returns "instant" | "fly" | nil, reason.
function CMB.tpNear(targetRoot)
    local root, hum = U.hrp(), U.hum()
    if not root or not hum or hum.Health <= 0 then return nil, "nhân vật chưa sẵn sàng" end
    if not targetRoot or not targetRoot.Parent then return nil, "mục tiêu không còn" end
    CMB.fly = nil                                   -- a stale flight (old target) must not swallow this TP
    if S.TPClearFarm then CMB.hoverT = nil end
    local tp = targetRoot.Position
    local dir = Vector3.new(root.Position.X - tp.X, 0, root.Position.Z - tp.Z)
    if dir.Magnitude < 0.5 then dir = Vector3.new(0, 0, 3) else dir = dir.Unit * 3 end
    local finalPos = tp + dir + Vector3.new(0, 2.2, 0)
    if (root.Position - finalPos).Magnitude <= (tonumber(S.TPInstantMax) or 300) then
        root.CFrame = CFrame.lookAt(finalPos, Vector3.new(tp.X, finalPos.Y, tp.Z))
        CMB.freezeVel(root)
        CMB.tpVerify = {target = targetRoot, at = CMB.vt}
        return "instant"
    end
    CMB.fly = {target = targetRoot, startY = root.Position.Y, t0 = CMB.vt, force = true, speed = tonumber(S.TPSpeed) or 350}
    return "fly"
end

-- if the server pulled an instant TP back (still far from the target 0.4s later), fly there instead
function CMB.tpVerifyStep()
    local v = CMB.tpVerify
    if not v then return end
    if CMB.vt - v.at < 0.4 then return end
    CMB.tpVerify = nil
    local root = U.hrp()
    if not root or not v.target or not v.target.Parent or CMB.fly then return end
    local d = (root.Position - v.target.Position).Magnitude
    if d > 40 then
        U.log("TP tức thì bị kéo lại (" .. tostring(math.floor(d)) .. " studs) -> chuyển sang bay")
        CMB.fly = {target = v.target, startY = root.Position.Y, t0 = CMB.vt, force = true, speed = tonumber(S.TPSpeed) or 350}
    end
end

function CMB.attack(minGap)
    local now = CMB.vt
    if now - CMB.lastAttack < (minGap or tonumber(S.AttackDelay) or 0.1) then return end
    CMB.lastAttack = now

    local c = LP.Character
    if not c then return end

    local method = S.AttackMethod or "Tool"
    local tool = c:FindFirstChildOfClass("Tool")
    if tool and method ~= "VirtualUser" then
        pcall(function() tool:Activate() end)
    end
    if method == "VirtualUser" or method == "Both" then
        pcall(function()
            VU:CaptureController()
            VU:ClickButton1(Vector2.new(0, 0))
        end)
    end
    -- synthetic mouse clicks draw a cursor on phones and click blindly: opt-in, desktop only
    if not tool and S.MouseClickFallback and not UIS.TouchEnabled and mouse1click then
        pcall(mouse1click)
    end
end

--==================== PHE (FACTION) ====================
local FR = {}
FR.cache = {}
FR.MY = nil
FR.lastMine = 0

local FACTION_KEYS = {"Team", "Faction", "Side", "Alignment", "Camp", "Nation", "Group"}
local FACTION_HOLDERS = {"Data", "PlayerData", "Stats", "PlayerStats", "Info", "Profile"}

function FR.norm(str)
    if str == nil then return nil end
    local s = U.lower(str)
    if U.has(s, "marine") or U.has(s, "navy") or U.has(s, "hai quan") or U.has(s, "hải quân") then
        return "Marine"
    end
    if U.has(s, "pirate") or U.has(s, "hai tac") or U.has(s, "hải tặc") then
        return "Pirate"
    end
    return nil
end

local function scanFactionValue(obj)
    if not obj then return nil end
    for i = 1, #FACTION_KEYS do
        local c = obj:FindFirstChild(FACTION_KEYS[i])
        if c then
            local raw = U.valueOf(c)
            if raw == nil then raw = c.Name end
            local f = FR.norm(raw)
            if f then return f end
        end
    end
    return nil
end

function FR.detect(plr)
    if not plr then return nil end

    -- 1) Roblox Team
    local ok, team = pcall(function() return plr.Team end)
    if ok and team then
        local f = FR.norm(team.Name)
        if f then return f end
    end

    -- 2) attribute
    for i = 1, #FACTION_KEYS do
        local okA, v = pcall(function() return plr:GetAttribute(FACTION_KEYS[i]) end)
        if okA and v ~= nil then
            local f = FR.norm(v)
            if f then return f end
        end
    end

    -- 3) ValueObject gắn thẳng vào player
    local f = scanFactionValue(plr)
    if f then return f end

    -- 4) ValueObject trong Data / PlayerData / Stats ...
    for i = 1, #FACTION_HOLDERS do
        f = scanFactionValue(plr:FindFirstChild(FACTION_HOLDERS[i]))
        if f then return f end
    end

    -- 5) marker trên nhân vật
    local ch = plr.Character
    if ch then
        for _, tag in ipairs({"Marine", "Pirate", "Navy"}) do
            if ch:FindFirstChild(tag) then
                return FR.norm(tag)
            end
        end
    end
    return nil
end

function FR.of(plr, force)
    if not plr then return nil end
    local rec = FR.cache[plr]
    local now = CMB.vt
    if not force and rec and (now - rec.t) < 5 then
        return rec.f
    end
    local f = FR.detect(plr)
    FR.cache[plr] = {f = f, t = now}
    return f
end

function FR.mine(force)
    local now = CMB.vt
    if S.FactionMode == "Marine" then
        FR.MY = "Marine"
    elseif S.FactionMode == "Pirate" then
        FR.MY = "Pirate"
    elseif not force and FR.MY and (now - FR.lastMine) < 5 then
        return FR.MY
    else
        FR.MY = FR.detect(LP) or FR.MY
        FR.lastMine = now
    end
    return FR.MY
end

-- có được phép đánh / săn người này không
function FR.enemy(plr)
    if not plr or plr == LP then return false end
    local other = FR.of(plr)
    if not S.OnlyOtherFaction then return true end

    -- [v3.3.2] same Roblox Team as me = teammate, even if the team name is not Marine/Pirate
    local okT, sameTeam = pcall(function() return plr.Team ~= nil and plr.Team == LP.Team end)
    if okT and sameTeam then return false end

    local me = FR.mine()
    if not me or not other then
        return S.UnknownIsEnemy
    end
    return other ~= me
end

function FR.label(f)
    if f == "Marine" then return "Hải Quân" end
    if f == "Pirate" then return "Hải Tặc" end
    return "?"
end

--==================== WORKSPACE TRACKER [FIX v2.5] ====================
-- [FIX v2.5] KHÔNG quét Workspace mỗi tick nữa (đó là lý do bị giật):
-- chỉ lắng nghe DescendantAdded / Removing rồi lọc theo danh sách nhỏ.
local WATCH = {}
WATCH.models = {}
WATCH.mset = {}
WATCH.drops = {}
WATCH.dset = {}
WATCH.dirty = false

function WATCH.add(inst)
    -- hot path: runs for EVERY descendant added to Workspace (skill effects spam it).
    -- cheap tests only, no pcall, no closures.
    local cn = inst.ClassName
    if cn == "Humanoid" then
        local m = inst.Parent
        if m and m.ClassName == "Model" and not WATCH.mset[m] then
            WATCH.mset[m] = true
            WATCH.models[#WATCH.models + 1] = m
        end
        return
    end
    if U.DROP_NAMES[inst.Name] and inst:IsA("BasePart") and not WATCH.dset[inst] then
        WATCH.dset[inst] = true
        WATCH.drops[#WATCH.drops + 1] = inst
    end
end

function WATCH.remove(inst)
    if WATCH.mset[inst] then
        WATCH.mset[inst] = nil
        WATCH.dirty = true
    end
    if WATCH.dset[inst] then
        WATCH.dset[inst] = nil
        WATCH.dirty = true
    end
    if inst.ClassName == "Humanoid" then
        local m = inst.Parent
        if m and WATCH.mset[m] then
            WATCH.mset[m] = nil
            WATCH.dirty = true
        end
    end
end

function WATCH.compact()
    if not WATCH.dirty then return end
    WATCH.dirty = false
    local m, d = {}, {}
    for i = 1, #WATCH.models do
        local x = WATCH.models[i]
        if x and WATCH.mset[x] then m[#m + 1] = x end
    end
    for i = 1, #WATCH.drops do
        local x = WATCH.drops[i]
        if x and WATCH.dset[x] then d[#d + 1] = x end
    end
    WATCH.models = m
    WATCH.drops = d
end

U.addConn(WS.DescendantAdded:Connect(WATCH.add))
U.addConn(WS.DescendantRemoving:Connect(WATCH.remove))

-- quét 1 lần lúc load (chia nhỏ để không khựng)
task.spawn(function()
    pcall(function()
        local list = WS:GetDescendants()
        for i = 1, #list do
            pcall(WATCH.add, list[i])
            if i % 400 == 0 then task.wait() end
        end
    end)
end)

--==================== NPC CACHE ====================
local EN = {}
EN.list = {}

-- [FIX v2.5] chỉ lọc từ danh sách đã theo dõi -> O(số model), không phải O(cả map)
function EN.refresh()
    WATCH.compact()
    local out = {}
    local n = 0
    local myChar = LP.Character
    local cap = 240
    local models = WATCH.models
    local enFolder = WS:FindFirstChild("Enemies")

    for i = 1, #models do
        local m = models[i]
        if m and m.Parent and m ~= myChar and (not enFolder or m:IsDescendantOf(enFolder)) then
            local h = m:FindFirstChildOfClass("Humanoid")
            if h and h.Health > 0 then
                local r = m:FindFirstChild("HumanoidRootPart")
                local owner = Players:GetPlayerFromCharacter(m)
                    or Players:FindFirstChild(m.Name)
                if r and not owner then
                    n = n + 1
                    out[n] = m
                    if n >= cap then break end
                end
            end
        end
    end
    EN.list = out
end

function EN.nearest(maxRange)
    local root = U.hrp()
    if not root then return nil end
    local best, bestD = nil, nil
    local p = root.Position
    for i = 1, #EN.list do
        local m = EN.list[i]
        local r = m:FindFirstChild("HumanoidRootPart")
        if r then
            local d = (p - r.Position).Magnitude
            if (not maxRange or d <= maxRange) and (not bestD or d < bestD) then
                best, bestD = m, d
            end
        end
    end
    return best
end

--==================== BOUNTY DATA ====================
local BQ = {}
BQ.targets = {}

local BOUNTY_PATHS = {
    {"Bounty"}, {"Data", "Bounty"}, {"leaderstats", "Bounty"},
    {"Stats", "Bounty"}, {"PlayerData", "Bounty"}, {"PlayerStats", "Bounty"},
}

function BQ.of(plr)
    if not plr then return nil end
    for i = 1, #BOUNTY_PATHS do
        local path = BOUNTY_PATHS[i]
        local obj = plr
        local ok = true
        for j = 1, #path do
            obj = obj and obj:FindFirstChild(path[j])
            if not obj then ok = false break end
        end
        if ok and obj then
            local v = U.valueOf(obj)
            if type(v) == "number" then return v end
        end
    end
    local okA, attr = pcall(function() return plr:GetAttribute("Bounty") end)
    if okA and type(attr) == "number" then return attr end
    return nil
end

function BQ.valid(plr)
    if not plr or plr == LP then return false end
    local c = plr.Character
    if not c then return false end
    local h = c:FindFirstChildOfClass("Humanoid")
    local r = c:FindFirstChild("HumanoidRootPart")
    return h ~= nil and h.Health > 0 and r ~= nil
end

function BQ.pick()
    local root = U.hrp()
    if not root then return nil end

    if S.LockName then
        local locked = Players:FindFirstChild(S.LockName)
        if BQ.valid(locked) and FR.enemy(locked) then return locked end
        S.LockName = nil
    end

    local best, bestD = nil, nil
    local p = root.Position
    local list = Players:GetPlayers()

    for i = 1, #list do
        local plr = list[i]
        if BQ.valid(plr) and FR.enemy(plr) then
            local b = BQ.of(plr)
            local pass = true
            if S.MinBounty > 0 then
                pass = (b ~= nil and b >= S.MinBounty)
            end
            if pass then
                local r = U.rootOf(plr.Character)
                local d = r and (p - r.Position).Magnitude or 999999
                if not bestD or d < bestD then
                    best, bestD = plr, d
                end
            end
        end
    end
    return best
end

--==================== HAKI ====================
local HK = {}

HK.BUSO_NAMES = {"HasBuso", "Buso", "Haki", "BusoActive", "BusoOn", "Hardening"}   -- "HasBuso": UNVERIFIED, community name
HK.KEN_NAMES  = {"Ken", "Observation", "KenActive", "KenOn", "ObservationHaki", "HakiObservation"}
HK.RACE_CALLS = {"RaceV3", "RaceV4", "Race", "AwakenRace", "RaceAbility", "UseRace", "RaceSkill", "ActivateRace"}

local function attrTrue(plr, key)
    local ok, v = pcall(function() return plr:GetAttribute(key) end)
    return ok and v == true
end

function HK.busoOn()
    local c = LP.Character
    if c and U.hasChildAny(c, HK.BUSO_NAMES) then return true end
    if attrTrue(LP, "Buso") then return true end
    return false
end

function HK.kenOn()
    local c = LP.Character
    if c and U.hasChildAny(c, HK.KEN_NAMES) then return true end
    if attrTrue(LP, "Ken") or attrTrue(LP, "Observation") then return true end
    return false
end

-- bắn Buso: CommE "Buso" là tên chuẩn của Blox Fruits
function HK.fireBuso()
    -- ONE call on purpose: Buso toggles, so sending several remotes could switch it on and off again
    if CommF then
        return (pcall(function() return CommF:InvokeServer("Buso") end))
    end
    return U.fire("Buso")
end

function HK.fireKen()
    -- UNVERIFIED argument shape; community scripts send ("Ken", true)
    if U.fire("Ken", true) then return true end
    return U.fireMulti({"Ken", "Observation", "KenHaki"})
end

HK.busoTries = 0
HK.kenTries = 0

function HK.stepBuso()
    if not S.AutoBuso then return end
    if HK.busoOn() then
        HK.busoTries = 0
        return
    end
    local now = CMB.vt
    if now - Hitch.buso < math.max(tonumber(S.BusoDelay) or 1.2, 4) then return end
    if HK.busoTries >= 3 then
        S.AutoBuso = false
        U.log("Buso: gửi 3 lần mà không thấy trạng thái đổi -> tắt Auto Buso (tránh bật/tắt liên tục)")
        return
    end
    Hitch.buso = now
    HK.busoTries = HK.busoTries + 1
    if HK.fireBuso() then
        U.log("Buso -> đã gửi")
    end
end

function HK.stepKen()
    if not S.AutoKen then return end
    if HK.kenOn() then
        HK.kenTries = 0
        return
    end
    local now = CMB.vt
    if now - Hitch.ken < math.max(tonumber(S.KenDelay) or 1.2, 4) then return end
    if HK.kenTries >= 3 then
        -- the state names are unverified, so "no change seen" proves nothing: keep Auto Ken on, retry later
        HK.kenTries = 0
        Hitch.ken = now + 16
        U.log("Ken: gửi 3 lần chưa xác nhận được trạng thái -> thử lại sau ~20 giây (không tắt Auto Ken)")
        return
    end
    Hitch.ken = now
    HK.kenTries = HK.kenTries + 1
    if HK.fireKen() then
        U.log("Ken (Haki Quan sát) -> đã gửi")
    end
end

-- Names below are community names, NOT verified on your build: use "Xem giá trị nhân vật" to see
-- the real ValueBase names under your character, then tell me.
HK.RACE_ENERGY = {"RaceEnergy"}
HK.RACE_ACTIVE = {"RaceTransformed"}

function HK.findValue(names)
    local c = LP.Character
    if not c then return nil end
    for i = 1, #names do
        local o = c:FindFirstChild(names[i])
        if o then
            local ok, v = pcall(function() return o.Value end)
            if ok then return v end
        end
    end
    return nil
end

-- lists every ValueBase (NumberValue / BoolValue / StringValue ...) and attribute on your character
function HK.dumpValues()
    local c = LP.Character
    if not c then
        U.log("[VALUES] chưa có nhân vật")
        return
    end
    local parts = {}
    local kids = c:GetChildren()
    for i = 1, #kids do
        local o = kids[i]
        if o:IsA("ValueBase") then
            local ok, v = pcall(function() return o.Value end)
            parts[#parts + 1] = o.Name .. "<" .. o.ClassName .. ">=" .. tostring(ok and v or "?")
        end
    end
    local okA, attrs = pcall(function() return c:GetAttributes() end)
    if okA and attrs then
        for k, v in pairs(attrs) do parts[#parts + 1] = "@" .. tostring(k) .. "=" .. tostring(v) end
    end
    if #parts == 0 then
        U.log("[VALUES] nhân vật không có ValueBase / attribute nào")
        return
    end
    local chunk = {}
    for i = 1, #parts do
        chunk[#chunk + 1] = parts[i]
        if #chunk == 5 or i == #parts then
            U.log("[VALUES] " .. table.concat(chunk, " · "))
            chunk = {}
        end
        if i >= 60 then break end
    end
end

-- Auto Race V3: presses the race key only when the race energy looks full and V3 is not already
-- running. If the values are not found it falls back to pressing every RaceDelay seconds.
-- (v3.6 and older fired guessed remote names like "RaceV3" / "AwakenRace" here; those were invented
-- and are gone.)
function HK.stepRace()
    if not S.AutoRace then return end
    local now = CMB.vt
    if HK.findValue(HK.RACE_ACTIVE) == true then return end      -- V3 already running (name unverified)

    if S.RaceUseEnergy then
        local energy = HK.findValue(HK.RACE_ENERGY)
        if type(energy) == "number" then
            U.logEvery("racea", 8, "[RACE] energy = " .. tostring(energy) .. " (ngưỡng " .. tostring(S.RaceEnergyAt) .. ")")
            if energy < (tonumber(S.RaceEnergyAt) or 1) then return end
        end
    end

    if now - Hitch.race < math.max(tonumber(S.RaceDelay) or 4, 2) then return end
    Hitch.race = now

    local k = tostring(S.RaceKey or "T"):upper()
    local kc = U.keyCode(k)
    if kc and U.press(kc) then
        U.logEvery("racep", 15, "[RACE] bấm " .. k .. " (V3 tự bật lại mỗi khi hết hồi chiêu)")
    else
        U.logEvery("racec", 5, "[RACE] không bấm được phím " .. k .. " (executor thiếu keypress?)")
    end
end

-- Rage: the console error you posted names "Workspace.Characters.<you>.Rage" as a NumberValue
function HK.rageValue()
    local c = LP.Character
    local r = c and c:FindFirstChild("Rage")
    if not r then
        local chars = WS:FindFirstChild("Characters")
        local m = chars and chars:FindFirstChild(LP.Name)
        r = m and m:FindFirstChild("Rage")
    end
    if not r then return nil end
    local ok, v = pcall(function() return r.Value end)
    if ok and type(v) == "number" then return v end
    return nil
end

function HK.stepV4()
    if not S.AutoV4 then return end
    local now = CMB.vt
    local key = tostring(S.V4Key or "Y"):upper()
    local kc = U.keyCode(key)
    if not kc then return end

    local v = HK.rageValue()
    local fire = false
    if v == nil then
        -- no readable gauge value: Y with a gauge that is not full does nothing, so just press on a timer
        U.logEvery("v4a", 25, "[V4] không đọc được thanh nộ: bấm " .. key .. " mỗi " .. tostring(S.V4BlindDelay) .. " giây (vô hại khi thanh chưa đầy)")
        if now - (HK.v4At or -999) >= math.max(tonumber(S.V4BlindDelay) or 6, 3) then fire = true end
    else
        HK.rageMax = math.max(HK.rageMax or 0, v)
        if v ~= HK.rageLast then HK.rageLast, HK.rageChangedAt = v, now end
        local need = tonumber(S.V4RageAt) or 0
        local atCap = HK.rageMax > 0 and v >= HK.rageMax * 0.98 and now - (HK.rageChangedAt or now) >= 1.5
        local full = (need > 0 and v >= need) or atCap
        U.logEvery("v4b", 8, "[V4] Rage = " .. tostring(v) .. " · đỉnh đã thấy " .. tostring(HK.rageMax)
            .. (need > 0 and (" · ngưỡng " .. tostring(need)) or " · ngưỡng tự nhận") .. (full and " · ĐẦY" or ""))
        if full and now - (HK.v4At or -999) >= 3 then fire = true end
    end
    if fire then
        HK.v4At = now
        if U.press(kc) then
            U.log("[V4] bấm " .. key .. (v and (" (Rage " .. tostring(v) .. ")") or ""))
        end
    end
end

-- EXPERIMENTAL dodge: polls the playing animation tracks of enemies near you. A freshly started,
-- non-looping Action-priority track from an enemy that is facing you triggers one sidestep.
-- It reacts to the enemy's attack ANIMATION, not to the real hitbox, so M1 hits can trigger it too.
HK.dg = {seen = {}, clearAt = 0, last = -999, flip = false}

function HK.stepDodgeSkills()
    if not S.DodgeSkills then return end
    local root, hum = U.hrp(), U.hum()
    if not root or not hum or hum.Health <= 0 then return end
    local now = os.clock()
    local dg = HK.dg
    if now > dg.clearAt then
        dg.seen = {}
        dg.clearAt = now + 10
    end
    local range = tonumber(S.DodgeSkillRange) or 45
    local list = Players:GetPlayers()
    for i = 1, #list do
        local plr = list[i]
        if plr ~= LP and FR.enemy(plr) then
            local ch = plr.Character
            local er = ch and ch:FindFirstChild("HumanoidRootPart")
            local eh = ch and ch:FindFirstChildOfClass("Humanoid")
            if er and eh and eh.Health > 0 and (er.Position - root.Position).Magnitude <= range then
                local an = eh:FindFirstChildOfClass("Animator")
                local okT, tracks = false, nil
                if an then okT, tracks = pcall(function() return an:GetPlayingAnimationTracks() end) end
                if okT and tracks then
                    for j = 1, #tracks do
                        local tr = tracks[j]
                        if not dg.seen[tr] then
                            dg.seen[tr] = true
                            local okP, prio = pcall(function() return tr.Priority.Value end)
                            local okL, looped = pcall(function() return tr.Looped end)
                            local okN, tpos = pcall(function() return tr.TimePosition end)
                            if okP and okL and okN and prio >= Enum.AnimationPriority.Action.Value
                                and not looped and tpos < 0.35 and now - dg.last >= (tonumber(S.DodgeSkillCD) or 1.5) then
                                local toMe = root.Position - er.Position
                                toMe = Vector3.new(toMe.X, 0, toMe.Z)
                                local lv = er.CFrame.LookVector
                                if toMe.Magnitude > 0.5 and (lv.X * toMe.X + lv.Z * toMe.Z) / toMe.Magnitude > 0.35 then
                                    dg.last = now
                                    dg.flip = not dg.flip
                                    local side = Vector3.new(-toMe.Z, 0, toMe.X).Unit * (dg.flip and 1 or -1)
                                    CMB.setPos(root.Position + side * (tonumber(S.DodgeStep) or 16), true)
                                    local id = ""
                                    pcall(function() id = tostring(tr.Animation.AnimationId) end)
                                    U.log("[DODGE] né đòn của " .. tostring(plr.Name) .. " (anim " .. id .. ")")
                                    return
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

function HK.statusText()
    local b = HK.busoOn() and "ON" or "OFF"
    local k = HK.kenOn() and "ON" or "OFF"
    return "Buso:" .. b .. " · Ken:" .. k
end

--==================== TASK: FARM / BOUNTY / AURA ====================
local AIM = {}   -- declared here: T.auraStep / T.farmStep use it before the AIMBOT section below
local T = {}
T.farmTarget = nil
T.bountyTarget = nil
T.wasHunting = false
T.savedCF = nil
-- [FIX v2.4] trạng thái lifecycle của bounty
T.targetSince  = 0      -- lúc chọn target (để giới hạn thời gian)
T.sticky       = nil    -- {plr = Player, until = thời điểm hết sticky}
T.dodgeUntil   = 0      -- đang né tới lúc này
T.dodgeCD      = -999   -- lần né trước
T.returnAt     = nil    -- hẹn quay về sau kill
T.killWait     = 0      -- chờ 0.5s sau kill
T.ambushAt     = -999   -- throttle quét phục kích
T.killed       = 0      -- tổng số kill
-- [FIX v2.5] chống giật + fle e
T.tpPos        = nil    -- vị trí target lúc TP gần nhất
T.tpAt         = -999   -- thời điểm TP gần nhất
T.fleeing      = false  -- đang bỏ chạy
T.fleeUntil    = 0
T.fleeNext     = -999
T.fleeCool     = 0      -- no re-trigger before this time
T.tgtAlive     = false  -- target was seen alive (used to detect kills)

-- root part of a threat/target that may be a Player OR an NPC Model
function T.targetRoot(t)
    if typeof(t) ~= "Instance" then return nil end
    if t:IsA("Player") then
        local c = t.Character
        return c and U.rootOf(c) or nil
    end
    if t:IsA("Model") then return U.rootOf(t) end
    if t:IsA("BasePart") then return t end
    return nil
end

function T.farmStep()
    if S.AutoLevel or T.stackActive then return end      -- AutoLevel / Stack Farm owns the character right now
    local root = U.hrp()
    if not root then return end
    local now = CMB.vt
    -- [FIX v2.5] yếu máu thì chạy, không farm
    if T.fleeCheck(now) then return end

    local t = T.farmTarget
    if not (t and t.Parent and U.alive(t)) then
        T.farmTarget = EN.nearest(S.FarmRange) or EN.nearest(nil)
        t = T.farmTarget
    end
    if not t then return end

    local tr = t:FindFirstChild("HumanoidRootPart")
    if not tr then return end

    T.farmAttack(t, tr, root)
end

-- [FIX v2.4] HP của 1 player (nil nếu không đọc được)
local function healthOf(plr)
    local c = plr and plr.Character
    if not c then return nil, nil end
    local h = c:FindFirstChildOfClass("Humanoid")
    if not h then return nil, nil end
    return h.Health, h.MaxHealth
end

-- [FIX v2.4] xoá target + nhả sticky (dùng cho chết / out game / nút bấm)
function T.clearTarget(reason)
    if T.bountyTarget and reason then
        U.log("bỏ target (" .. tostring(reason) .. "): " .. tostring(T.bountyTarget.Name))
    end
    T.bountyTarget = nil
    T.sticky = nil
    T.targetSince = 0
    T.wasHunting = false
    T.tgtAlive = false
end

-- [FIX v2.4] chọn target: sticky 5s + ưu tiên người yếu máu + lọc phe/bounty
function T.pickTarget()
    local now = CMB.vt
    local root = U.hrp()
    if not root then return nil end
    local myPos = root.Position

    -- 1) Sticky: giữ target cũ nếu còn sống, còn hạn, còn trong 600 studs
    if S.StickyTarget and T.sticky then
        local sp = T.sticky.plr
        local okAlive = BQ.valid(sp) and FR.enemy(sp)
        local r = okAlive and U.rootOf(sp.Character) or nil
        local dist = r and (myPos - r.Position).Magnitude or nil
        if okAlive and dist and dist <= (tonumber(S.StickyRange) or 600) and now <= T.sticky.exp then
            return sp
        end
        T.sticky = nil
    end

    -- 2) chọn mới: người < 30% HP được ưu tiên tuyệt đối
    local best, bestScore = nil, nil
    local list = Players:GetPlayers()
    for i = 1, #list do
        local plr = list[i]
        if plr ~= LP and BQ.valid(plr) and FR.enemy(plr) then
            local b = BQ.of(plr)
            local pass = true
            if S.OnlyBountyGt0 then pass = (b ~= nil and b > 0) end
            if pass and (tonumber(S.MinBounty) or 0) > 0 then
                pass = (b ~= nil and b >= S.MinBounty)
            end
            if pass then
                local r = U.rootOf(plr.Character)
                local hp, maxhp = healthOf(plr)
                local d = r and (myPos - r.Position).Magnitude or 999999
                local lowHp = 1
                if hp and maxhp and maxhp > 0 and (hp / maxhp) < 0.3 then lowHp = 0 end
                local score = lowHp * 100000 + d
                if not bestScore or score < bestScore then
                    best, bestScore = plr, score
                end
            end
        end
    end

    if best then
        T.sticky = {plr = best, exp = now + (tonumber(S.StickyTime) or 5)}
    end
    return best
end

-- [FIX v2.4] phục kích: player khác trong 60 studs (khác target hiện tại)
function T.findAmbush(current, now)
    if (tonumber(S.AmbushRange) or 0) <= 0 then return nil end
    if now - T.ambushAt < 0.3 then return nil end
    T.ambushAt = now
    local root = U.hrp()
    if not root then return nil end
    local list = Players:GetPlayers()
    local best, bestD = nil, nil
    for i = 1, #list do
        local plr = list[i]
        if plr ~= LP and plr ~= current and BQ.valid(plr) and FR.enemy(plr) then
            local r = U.rootOf(plr.Character)
            if r then
                local d = (root.Position - r.Position).Magnitude
                if d <= S.AmbushRange and (not bestD or d < bestD) then
                    best, bestD = plr, d
                end
            end
        end
    end
    return best
end

-- [FIX v2.4] Auto Dodge: HP thấp -> TP ngược hướng + Buso/Ken ngay
function T.dodgeCheck(now)
    if not S.AutoDodge then return false end
    if now < T.dodgeUntil then return true end        -- đang trong 1.5s né
    local h = U.hum()
    local root = U.hrp()
    if not h or not root then return false end
    local maxhp = h.MaxHealth
    if not maxhp or maxhp <= 0 then return false end
    local pct = (h.Health / maxhp) * 100
    if pct > (tonumber(S.DodgeHp) or 30) then return false end
    if now - T.dodgeCD < 3 then return false end     -- chống spam né

    T.dodgeCD = now
    T.dodgeUntil = now + (tonumber(S.DodgeTime) or 1.5)

    -- vector ngược: từ kẻ địch gần nhất -> mình
    local e = T.nearestThreat(400)
    local away = Vector3.new(1, 0, 0)
    if e then
        local er = T.targetRoot(e)
        if er then
            local v = root.Position - er.Position
            if v.Magnitude > 0.1 then away = v.Unit end
        end
    end
    local pos = root.Position + away * (tonumber(S.DodgeDist) or 60) + Vector3.new(0, 10, 0)
    CMB.setPos(pos, true)   -- force: né khẩn cấp, bỏ qua token bucket

    -- bật Buso + Ken NGAY (không chờ delay)
    Hitch.buso = -999
    Hitch.ken = -999
    pcall(HK.stepBuso)
    pcall(HK.stepKen)
    U.log(("[DODGE] HP %d%% -> né khẩn cấp + Buso/Ken"):format(math.floor(pct)))
    return true
end

-- [FIX v2.5] kẻ địch gần nhất (player + NPC) dùng cho flee/dodge
function T.nearestThreat(maxRange)
    local root = U.hrp()
    if not root then return nil end
    local p = root.Position
    local best, bestD = nil, nil
    local list = Players:GetPlayers()
    for i = 1, #list do
        local plr = list[i]
        if plr ~= LP and BQ.valid(plr) and FR.enemy(plr) then
            local r = U.rootOf(plr.Character)
            if r then
                local d = (p - r.Position).Magnitude
                if (not maxRange or d <= maxRange) and (not bestD or d < bestD) then
                    best, bestD = plr, d
                end
            end
        end
    end
    local e = EN.nearest(maxRange)
    if e then
        local r = e:FindFirstChild("HumanoidRootPart")
        if r then
            local d = (p - r.Position).Magnitude
            if not bestD or d < bestD then best, bestD = e, d end
        end
    end
    return best, bestD
end

-- [FIX v2.5] HP thấp -> BỎ CHẠY (giữ bounty), hồi máu mới quay lại đánh
function T.fleeCheck(now)
    if not S.AutoFlee then return false end
    local h = U.hum()
    local root = U.hrp()
    if not h or not root or not h.MaxHealth or h.MaxHealth <= 0 then return false end
    local pct = (h.Health / h.MaxHealth) * 100

    if not T.fleeing then
        if now < (T.fleeCool or 0) then return false end
        if pct > (tonumber(S.FleeHp) or 30) then return false end
        T.fleeing = true
        T.fleeUntil = now + (tonumber(S.FleeTime) or 6)
        T.fleeNext = -999
        Hitch.buso = -999
        Hitch.ken = -999
        pcall(HK.stepBuso)
        pcall(HK.stepKen)
        U.log(("[FLEE] HP %d%% -> chạy trốn (giữ bounty)"):format(math.floor(pct)))
    else
        if pct >= (tonumber(S.FleeExit) or 45) then
            T.fleeing = false
            U.log("[FLEE] hồi máu -> quay lại đánh")
            return false
        elseif now >= (T.fleeUntil or 0) then
            T.fleeing = false
            T.fleeCool = now + 3
            U.log("[FLEE] hết thời gian chạy -> quay lại đánh")
            return false
        end
    end

    if now - (T.fleeNext or -999) >= 0.4 then
        T.fleeNext = now
        local e = T.nearestThreat(400)
        local away = Vector3.new(1, 0, 0)
        if e then
            local er = T.targetRoot(e)
            if er then
                local v = root.Position - er.Position
                if v.Magnitude > 0.1 then away = v.Unit end
            end
        end
        local pos = root.Position + away * (tonumber(S.FleeDist) or 45) + Vector3.new(0, 6, 0)
        CMB.setCF(CFrame.new(pos), true)
    end
    return true
end

-- [FIX v2.5] TP thông minh: chỉ dịch khi thật sự xa, tránh ghi CFrame liên tục
function T.engageSmart(tr, now)
    if not tr then return false end
    local root = U.hrp()
    if not root then return false end
    local d = (root.Position - tr.Position).Magnitude
    if d <= (T.holdOverride or tonumber(S.HoldDistance) or 10) then return false end
    if T.tpPos and (T.tpPos - tr.Position).Magnitude < 6
        and (now - (T.tpAt or -999)) < 0.8 then
        return false
    end
    T.tpPos = tr.Position
    T.tpAt = now
    return CMB.engage(tr)
end

function T.bountyStep()
    local root = U.hrp()
    if not root then return end
    local now = CMB.vt

    -- [FIX v2.5] yếu máu -> chạy trước, sau đó mới tới né
    if T.fleeCheck(now) then return end
    if T.dodgeCheck(now) then return end

    local t = T.bountyTarget

    -- [FIX v2.4] lifecycle: chết / out game / mất hợp lệ -> clear + log
    if t then
        local hp = healthOf(t)
        if hp and hp > 0 then T.tgtAlive = true end
        -- [FIX v2.4] out game = không còn Parent, hoặc không còn là Player trong Players
        local outGame = (not t.Parent)
            or (t.Parent ~= Players and Players:FindFirstChild(t.Name) ~= t)
        if outGame then
            U.log("target out game: " .. tostring(t.Name))
            T.returnAt = now + (tonumber(S.ReturnDelay) or 3)
            T.killWait = now + (tonumber(S.KillWait) or 0.5)
            T.clearTarget(nil)
        elseif (hp ~= nil and hp <= 0) or (hp == nil and T.tgtAlive) then
            local b = BQ.of(t) or 0
            T.killed = (T.killed or 0) + 1
            U.log("✔ Kill " .. tostring(t.Name) .. " (+" .. tostring(b) .. ")")
            T.returnAt = now + (tonumber(S.ReturnDelay) or 3)
            T.killWait = now + (tonumber(S.KillWait) or 0.5)
            T.clearTarget(nil)
        elseif not FR.enemy(t) then
            T.clearTarget("khác phe")
        elseif not BQ.valid(t) then
            T.clearTarget("mất dấu")
        end
    end

    -- [FIX v2.4] chờ 0.5s sau kill rồi mới chọn target mới, KHÔNG TP lung tung
    if not T.bountyTarget and now < (T.killWait or -999) then return end

    -- [FIX v2.4] quay về CHỈ sau kill + đứng yên ReturnDelay giây
    if T.returnAt and not T.bountyTarget and now >= T.returnAt then
        T.returnAt = nil
        if S.ReturnAfter and T.savedCF then
            CMB.setCF(T.savedCF, true)
            U.log("quay về vị trí đã lưu (sau kill)")
        end
        return
    end

    -- chọn target nếu chưa có
    if not T.bountyTarget then
        local picked = T.pickTarget()
        T.bountyTarget = picked
        T.targetSince = now
        if not picked then return end
        U.log("target mới: " .. picked.Name .. " [" .. FR.label(FR.of(picked)) .. "]")
    end

    local cur = T.bountyTarget

    -- [FIX v2.4] giới hạn thời gian 1 target (0 = không giới hạn)
    local limit = tonumber(S.MaxTargetTime) or 0
    if limit > 0 and (now - T.targetSince) > limit then
        T.clearTarget("quá " .. tostring(limit) .. "s")
        return
    end

    -- [FIX v2.4] bị phục kích -> đổi sang thằng đang bắn mình
    local amb = T.findAmbush(cur, now)
    if amb then
        U.log("bị phục kích -> đổi target: " .. amb.Name)
        T.bountyTarget = amb
        T.sticky = {plr = amb, exp = now + (tonumber(S.StickyTime) or 5)}
        T.targetSince = now
        cur = amb
    end

    if not (BQ.valid(cur) and FR.enemy(cur)) then return end
    T.wasHunting = true

    local tr = U.rootOf(cur.Character)
    if not tr then return end
    local d = (root.Position - tr.Position).Magnitude

    if S.BountyFollow and d > (tonumber(S.HoldDistance) or 10) then
        T.engageSmart(tr, now)
        return
    elseif d > 0.1 then
        CMB.faceTo(tr.Position)
    end

    CMB.attack()
end

function T.auraStep()
    local now = CMB.vt
    local rate = math.max(tonumber(S.AuraRate) or 0.04, 0.02)
    if now - (T.auraAt or -999) < rate then return end
    T.auraAt = now

    local root = U.hrp()
    if not root then return end
    local range = tonumber(S.AuraRange) or 26

    -- Held = whatever Melee / Sword you hold attacks by itself; Any = any tool you hold
    local weapon = S.AuraWeapon or "Held"
    local isGun = false
    if weapon == "Held" or weapon == "Any" then
        local tool = LP.Character and LP.Character:FindFirstChildOfClass("Tool")
        local tip = ""
        if tool then
            local okT, v = pcall(function() return tool.ToolTip end)
            if okT and v then tip = tostring(v) end
        end
        isGun = (tip == "Gun")
        if not tool and S.AuraEquipIfEmpty ~= false and CMB.vt - (T.auraEquipAt or -999) > 1.2 then
            T.auraEquipAt = CMB.vt
            pcall(CMB.equipType, S.FarmWeapon or "Melee")         -- nothing in your hands: hold the farm weapon
        end
        if not tool then
            if T.auraHolding then
                T.auraHolding = false
                CMB.holdFire(false)
            end
            U.logEvery("aura2", 6, "[AURA] chưa cầm vũ khí, đang tự cầm " .. tostring(S.FarmWeapon) .. " (đang cầm: "
                .. (tool and (tool.Name .. " / tooltip '" .. tip .. "'") or "không có") .. ")")
            return
        end
    end
    if isGun then range = tonumber(S.AuraGunRange) or 70 end
    local mode = S.AuraTarget or "Mob"
    local p = root.Position
    local best, bestPart, bestD = nil, nil, nil

    -- scan for targets at most every 0.12 s; in between reuse the last one while it is still valid
    local cache = T.auraCache
    local needScan = true
    if cache and now - cache.at < 0.12 and cache.part.Parent then
        local dc = (p - cache.part.Position).Magnitude
        if dc <= range then
            best, bestPart, bestD = cache.best, cache.part, dc
            needScan = false
        end
    end

    if needScan and mode ~= "Mob" then
        local list = Players:GetPlayers()
        for i = 1, #list do
            local plr = list[i]
            if plr ~= LP and (not S.AimOnlyEnemy or FR.enemy(plr)) then
                local ch = plr.Character
                local r = ch and U.rootOf(ch)
                local h = ch and ch:FindFirstChildOfClass("Humanoid")
                if r and h and h.Health > 0 then
                    local d = (p - r.Position).Magnitude
                    if d <= range and (not bestD or d < bestD) then
                        best, bestPart, bestD = plr, r, d
                    end
                end
            end
        end
    end
    if needScan and mode ~= "Player" then
        for i = 1, #EN.list do
            local m = EN.list[i]
            local r = m and m:FindFirstChild("HumanoidRootPart")
            if r then
                local d = (p - r.Position).Magnitude
                if d <= range and (not bestD or d < bestD) then
                    best, bestPart, bestD = m, r, d
                end
            end
        end
    end

    if needScan then
        T.auraCache = best and {best = best, part = bestPart, at = now} or nil
    end

    if not best then
        T.auraProbe = nil
        if T.auraHolding then
            T.auraHolding = false
            CMB.holdFire(false)
        end
        U.logEvery("aura0", 6, "[AURA] không có mục tiêu trong " .. tostring(range) .. " studs (" .. mode .. ")")
        return
    end

    if S.AuraAutoEquip and weapon ~= "Held" and weapon ~= "Any" then pcall(CMB.equipType, weapon) end
    AIM.faceSilent(bestPart)

    local mdl = (typeof(best) == "Instance" and best.ClassName == "Player") and best.Character or best
    -- keep the target inside melee reach: glide next to it (CMB.engage flies when far)
    if S.AuraChase and not isGun and bestD > (tonumber(S.AuraReach) or 7) and now - (T.auraEngageAt or -999) > 0.5 then
        T.auraEngageAt = now
        CMB.engage(bestPart)
    end

    if isGun then
        -- a gun: keep the button held while an enemy is inside AuraGunRange
        T.auraHolding = true
        AIM.aimCast(bestPart, 0.3)
        CMB.holdFire(true)
        return
    end

    CMB.attack(rate)
    if S.FastHitInf and AIM.infHit(mdl, bestPart) then
        -- v4.3.1: quét đủ khung R15 rồi thì bỏ lượt fastHit đơn để khỏi gửi trùng
    elseif S.FastHit then AIM.fastHit(mdl, bestPart) end

    -- RegisterAttack is the remote the game fires per swing: if clicking for 2 s produced none,
    -- Tool:Activate() is not starting your attack, so switch the click method to Both once
    local ra = AIM.hitCap.attack
    local seen = ra and ra.count or 0
    local pr = T.auraProbe
    if not pr then
        T.auraProbe = {since = now, seen = seen}
    elseif seen > pr.seen then
        T.auraProbe = {since = now, seen = seen, ok = true}
    elseif not pr.ok and now - pr.since > 2 and AIM.magicHooked and (S.AttackMethod or "Tool") == "Tool" and not T.auraSwitched then
        T.auraSwitched = true
        S.AttackMethod = "Both"
        U.log("[AURA] bấm 2 giây mà game không phát RegisterAttack: thử Cách đánh = Both")
    end

    local held = LP.Character and LP.Character:FindFirstChildOfClass("Tool")
    U.logEvery("aura1", 4, "[AURA] " .. tostring(best.Name) .. " · " .. tostring(math.floor(bestD))
        .. " studs · tool: " .. (held and held.Name or "KHÔNG CẦM TOOL"))
end

--==================== TASK: COLLECT / CHEST ====================
local CO = {}
CO.DROP_NAMES = U.DROP_NAMES
CO.chestList = {}
CO.scanning = false
CO.nextScan = 0      -- [FIX v2.5] cooldown quét rương

function CO.collectStep()
    -- [FIX v2.5] dùng danh sách drop đã theo dõi, không quét Workspace
    WATCH.compact()
    local root = U.hrp()
    if not root then return end
    local myPos = root.Position
    local drops = WATCH.drops
    for i = 1, #drops do
        local v = drops[i]
        if v and v.Parent and v:IsA("BasePart") then
            if (myPos - v.Position).Magnitude < 4000 then
                CMB.setPos(v.Position)
                return
            end
        end
    end
end

function CO.startChestScan()
    if CO.scanning then return end
    CO.scanning = true

    task.spawn(function()
        local acc = {}
        local root = U.hrp()
        if not root then
            CO.scanning = false
            return
        end
        local myPos = root.Position
        local count = 0

        local ok = pcall(function()
            for _, d in pairs(WS:GetDescendants()) do
                if not Running then break end
                count = count + 1
                if count % 800 == 0 then task.wait() end
                if d:IsA("BasePart") then
                    local n = d.Name
                    if n == "Chest" or n == "Chest1" or n == "Chest2" or n == "Chest3" then
                        if (myPos - d.Position).Magnitude < 6000 then
                            acc[#acc + 1] = d
                        end
                    end
                end
            end
        end)

        if ok then
            table.sort(acc, function(a, b)
                local da = (myPos - a.Position).Magnitude
                local db = (myPos - b.Position).Magnitude
                return da < db
            end)
        end
        CO.chestList = acc
        CO.scanning = false
        -- [FIX v2.5] không có rương -> chờ 5s mới quét lại (chống khựng)
        if #acc == 0 then
            CO.nextScan = CMB.vt + 5
        else
            CO.nextScan = 0
        end
    end)
end

function CO.chestStep()
    if #CO.chestList == 0 then return end
    for i = 1, #CO.chestList do
        local c = CO.chestList[i]
        if c and c.Parent then
            CMB.setPos(c.Position)
            return
        end
    end
    CO.chestList = {}
end

--==================== TASK: ESP / MOVE / STATS ====================
local MISC = {}
MISC.esp = {}
MISC.lastSpeed = -1
MISC.lastJump = -1

-- [FIX v2.5] ESP 2 lớp: Highlight + BillboardGui (tên/khoảng cách/phe + thanh máu)
-- Mỗi nhân vật bọc pcall riêng: 1 người lỗi KHÔNG làm chết cả ESP (lỗi cũ).
MISC.esp = {}
MISC.npcEsp = {}
MISC.espWarn = -999

function MISC.makeEsp(model, label, color)
    local rec = {model = model}

    local ok, err = pcall(function()
        local hl = Instance.new("Highlight")
        hl.Name = "HQ_ESP"
        hl.FillTransparency = 0.62
        hl.OutlineTransparency = 0.1
        hl.FillColor = color
        hl.OutlineColor = Color3.fromRGB(255, 255, 255)
        pcall(function() hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop end)
        hl.Adornee = model
        hl.Parent = model
        rec.hl = hl

        local gui = Instance.new("BillboardGui")
        gui.Name = "HQ_ESP_GUI"
        gui.Size = UDim2.new(0, 150, 0, 30)
        gui.StudsOffset = Vector3.new(0, 3.4, 0)
        gui.AlwaysOnTop = true
        gui.MaxDistance = tonumber(S.EspRange) or 2500
        -- a BillboardGui inside a Model renders nothing unless it has an Adornee
        gui.Adornee = model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
        gui.Parent = model
        rec.gui = gui

        local txt = Instance.new("TextLabel")
        txt.BackgroundTransparency = 1
        txt.Size = UDim2.new(1, 0, 0, 16)
        txt.Font = Enum.Font.GothamBold
        txt.TextSize = 12
        txt.TextColor3 = color
        txt.TextStrokeTransparency = 0.35
        txt.Text = label
        txt.Parent = gui
        rec.txt = txt

        local bar = Instance.new("Frame")
        bar.Size = UDim2.new(1, 0, 0, 5)
        bar.Position = UDim2.new(0, 0, 0, 18)
        bar.BackgroundColor3 = Color3.fromRGB(50, 50, 58)
        bar.BorderSizePixel = 0
        bar.Parent = gui
        rec.bar = bar

        local fill = Instance.new("Frame")
        fill.Size = UDim2.new(1, 0, 1, 0)
        fill.BackgroundColor3 = Color3.fromRGB(80, 220, 120)
        fill.BorderSizePixel = 0
        fill.Parent = bar
        rec.fill = fill
    end)

    if not ok then
        local now = os.clock()
        if now - MISC.espWarn > 3 then
            MISC.espWarn = now
            U.log("ESP attach lỗi: " .. tostring(err))
        end
        return nil
    end
    return rec
end

function MISC.dropEsp(p)
    local rec = MISC.esp[p]
    if rec then
        if rec.hl then pcall(function() rec.hl:Destroy() end) end
        if rec.gui then pcall(function() rec.gui:Destroy() end) end
    end
    MISC.esp[p] = nil
    FR.cache[p] = nil
end

function MISC.clearEsp()
    local keys = {}
    for p in pairs(MISC.esp) do keys[#keys + 1] = p end
    for i = 1, #keys do MISC.dropEsp(keys[i]) end
    keys = {}
    for m in pairs(MISC.npcEsp) do keys[#keys + 1] = m end
    for i = 1, #keys do
        local rec = MISC.npcEsp[keys[i]]
        if rec then
            if rec.hl then pcall(function() rec.hl:Destroy() end) end
            if rec.gui then pcall(function() rec.gui:Destroy() end) end
        end
        MISC.npcEsp[keys[i]] = nil
    end
end

-- [FIX v2.5] ESP người chơi
function MISC.espStep()
    local list = Players:GetPlayers()
    local myRoot = U.hrp()
    local myPos = myRoot and myRoot.Position or nil

    for i = 1, #list do
        local p = list[i]
        if p ~= LP then
            local rec = MISC.esp[p]
            local ch = p.Character

            if not ch or not ch.Parent then
                if rec then MISC.dropEsp(p) end
            else
                local okP, errP = pcall(function()
                    -- tag mất / hỏng / nhân vật mới -> tạo lại
                    if not rec or not rec.hl or not rec.hl.Parent or rec.model ~= ch then
                        if rec then MISC.dropEsp(p) end
                        rec = MISC.makeEsp(ch, p.Name, Color3.fromRGB(255, 255, 255))
                        MISC.esp[p] = rec
                    end
                    if not rec then return end

                    local enemy = FR.enemy(p)
                    local col = enemy and Color3.fromRGB(255, 70, 70) or Color3.fromRGB(90, 180, 255)
                    rec.hl.FillColor = col
                    rec.txt.TextColor3 = col

                    local r = U.rootOf(ch)
                    if S.EspNames then
                        local txt = p.Name
                        if r and myPos then
                            txt = txt .. "  [" .. tostring(math.floor((myPos - r.Position).Magnitude)) .. "m]"
                        end
                        txt = txt .. "  " .. FR.label(FR.of(p))
                        rec.txt.Text = txt
                    else
                        rec.txt.Text = ""
                    end

                    if S.EspHpBar then
                        local h = ch:FindFirstChildOfClass("Humanoid")
                        if h and h.MaxHealth and h.MaxHealth > 0 then
                            local pct = math.clamp(h.Health / h.MaxHealth, 0, 1)
                            rec.fill.Size = UDim2.new(pct, 0, 1, 0)
                            rec.fill.BackgroundColor3 = (pct < 0.3)
                                and Color3.fromRGB(255, 80, 80)
                                or Color3.fromRGB(80, 220, 120)
                        end
                        rec.bar.Visible = true
                    else
                        rec.bar.Visible = false
                    end

                    rec.gui.MaxDistance = tonumber(S.EspRange) or 2500
                end)

                if not okP then
                    local now = os.clock()
                    if now - MISC.espWarn > 3 then
                        MISC.espWarn = now
                        U.log("ESP lỗi " .. tostring(p.Name) .. ": " .. tostring(errP))
                    end
                    MISC.dropEsp(p)
                end
            end
        end
    end
end

-- [FIX v2.5] ESP quái (NPC) — tuỳ chọn, cap 40 con gần nhất
function MISC.espNpcStep()
    local seen = {}
    local myRoot = U.hrp()
    local myPos = myRoot and myRoot.Position or nil
    local cap = 15   -- Roblox renders at most 31 Highlights at once; leave room for players

    for i = 1, #EN.list do
        if i > cap then break end
        local m = EN.list[i]
        if m and m.Parent then
            seen[m] = true
            local rec = MISC.npcEsp[m]
            if not rec or not rec.hl or not rec.hl.Parent then
                rec = MISC.makeEsp(m, "NPC", Color3.fromRGB(255, 190, 80))
                MISC.npcEsp[m] = rec
            end
            if rec then
                pcall(function()
                    local h = m:FindFirstChildOfClass("Humanoid")
                    local r = m:FindFirstChild("HumanoidRootPart")
                    rec.txt.Text = "NPC"
                    if S.EspNames and r and myPos then
                        rec.txt.Text = tostring(m.Name) .. "  ["
                            .. tostring(math.floor((myPos - r.Position).Magnitude)) .. "m]"
                    end
                    if S.EspHpBar and h and h.MaxHealth and h.MaxHealth > 0 then
                        local pct = math.clamp(h.Health / h.MaxHealth, 0, 1)
                        rec.fill.Size = UDim2.new(pct, 0, 1, 0)
                        rec.fill.BackgroundColor3 = (pct < 0.3)
                            and Color3.fromRGB(255, 80, 80)
                            or Color3.fromRGB(255, 190, 80)
                    end
                end)
            end
        end
    end

    local drop = {}
    for m in pairs(MISC.npcEsp) do
        if not seen[m] then drop[#drop + 1] = m end
    end
    for i = 1, #drop do
        local rec = MISC.npcEsp[drop[i]]
        if rec then
            if rec.hl then pcall(function() rec.hl:Destroy() end) end
            if rec.gui then pcall(function() rec.gui:Destroy() end) end
        end
        MISC.npcEsp[drop[i]] = nil
    end
end

function MISC.moveStep() end   -- replaced by the per-frame MOVE module

function MISC.statsStep()
    if not S.AutoStats then return end
    U.invoke("AddPoint", S.StatName, 1)
end

function MISC.hop()
    local requested = false
    local ok, err = pcall(function()
        local req = http_request or request or (syn and syn.request)
        if not req then error("executor has no http request function") end
        local cursor = nil
        for _ = 1, 3 do
            local url = "https://games.roblox.com/v1/games/" .. tostring(game.PlaceId)
                .. "/servers/Public?limit=100"
            if cursor then url = url .. "&cursor=" .. HttpService:UrlEncode(cursor) end
            local res = req({Url = url, Method = "GET"})
            if not res or not res.Body then error("empty response") end
            if res.StatusCode and res.StatusCode ~= 200 then
                error("HTTP " .. tostring(res.StatusCode))
            end
            local data = HttpService:JSONDecode(res.Body)
            local servers = data.data or {}
            for i = 1, #servers do
                local sv = servers[i]
                if type(sv.playing) == "number" and type(sv.maxPlayers) == "number"
                    and sv.playing < sv.maxPlayers - 1 and sv.id ~= game.JobId then
                    requested = true
                    TeleportService:TeleportToPlaceInstance(game.PlaceId, sv.id, LP)
                    return
                end
            end
            cursor = data.nextPageCursor
            if type(cursor) ~= "string" then break end
        end
    end)
    if not ok then
        U.log("Hop server lỗi: " .. tostring(err))
    elseif not requested then
        U.log("Hop: không thấy server phù hợp")
    end
    return ok and requested
end

U.addConn(LP.Idled:Connect(function()
    if not S.AntiAfk then return end
    pcall(function()
        VU:CaptureController()
        VU:ClickButton2(Vector2.new(0, 0))
    end)
end))

--==================== AIMBOT ====================
AIM.target   = nil
AIM.skillIdx = 0
AIM.lastSkill = -999
AIM.rightDown = false
AIM.holdUntil = 0
AIM.camLocked = false
AIM.savedCamType = nil
AIM.lastFace = -999
AIM.magicHooked = false
AIM.hookSeen = 0          -- [FIX v2.4] đếm số lần hook bẻ được tham số
AIM.aimCalls = 0          -- v3.6: remote calls that carried a Vector3 / CFrame (= a skill or gun shot was fired)
AIM.spy = {}               -- remote spy: "Name <ParentClass>" -> {n, sig}
AIM.pending = nil         -- [FIX v2.4] chờ kiểm tra "skill có phát không"
AIM.pressWarn = -999      -- [FIX v2.5] throttle log bấm phím thất bại
AIM.nextSkill = -999      -- [FIX v2.4] nhịp combo

AIM.heldKeys = {}           -- [key] = os.clock() while a skill key / M1 is physically down
AIM.SKILL_KEYS = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V}
AIM.COMBO = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V, Enum.KeyCode.F}
AIM.SKILL_SET = {
    [Enum.KeyCode.Z] = true, [Enum.KeyCode.X] = true,
    [Enum.KeyCode.C] = true, [Enum.KeyCode.V] = true,
    [Enum.KeyCode.F] = true,
}

function AIM.cam()
    return WS.CurrentCamera
end

AIM.castUntil = -999       -- os.clock() until which a skill cast is "open" (face the target, rewrite aim points)
AIM.mouseAim = nil         -- {cf, part, t}: what Mouse.Hit / Mouse.Target return while the override is on

-- Silent = the camera is never touched by a skill. Camera / Both keep the old camera lock.
function AIM.camMode()
    local m = S.SkillMode
    return m == "Camera" or m == "Both"
end
function AIM.silentMode()
    return S.SkillMode ~= "Camera"
end

-- one aim for an action (skill / macro step / fast attack)
function AIM.aimCast(part, window)
    if not part then return false end
    AIM.castUntil = os.clock() + (tonumber(window) or tonumber(S.AimWindow) or 0.55)
    if AIM.camMode() then
        return AIM.aimAt(part, window, true)
    end
    if S.SkillFace then AIM.faceSilent(part) end
    return true
end

function AIM.modelOf(t)
    if not t then return nil end
    local ok, tp = pcall(function() return typeof(t) end)
    if not ok then return nil end
    if tp == "Instance" then
        if t:IsA("Player") then
            local c = t.Character
            if c and c.Parent and U.alive(c) then return c end
            return nil
        end
        if t:IsA("Model") and t.Parent and U.alive(t) then return t end
    end
    return nil
end

function AIM.partOf(model)
    if not model then return nil end
    local want = tostring(S.AimPart or "Head")
    local p = model:FindFirstChild(want)
    if p and p:IsA("BasePart") then return p end
    local fallback = {"Head", "UpperTorso", "Torso", "HumanoidRootPart", "LowerTorso"}
    for i = 1, #fallback do
        local c = model:FindFirstChild(fallback[i])
        if c and c:IsA("BasePart") then return c end
    end
    return nil
end

function AIM.predict(part)
    if not part then return nil end
    local p = part.Position
    if S.AimPred then
        local ok, v = pcall(function() return part.AssemblyLinearVelocity end)
        if ok and v then
            local sp = v.Magnitude
            if sp > 1 and sp < 250 then          -- ignore teleport spikes
                local lead = math.clamp(tonumber(S.AimLead) or 0.12, 0, 0.5)
                local proj = tonumber(S.ProjSpeed) or 0
                if proj > 0 then                 -- travel time of the projectile
                    local root = U.hrp()
                    if root then lead = lead + math.min((root.Position - p).Magnitude / proj, 1.5) end
                end
                p = p + v * lead
            end
        end
    end
    return p
end

-- FOV theo pixel màn hình (chuẩn hơn dot product)
function AIM.inFov(pos)
    if not S.FovLimit then return true end          -- no limit: silent aim works all around you
    local c = AIM.cam()
    if not c then return true end
    local sp, onScreen = c:WorldToViewportPoint(pos)
    if not onScreen or sp.Z <= 0 then return false end
    local vp = c.ViewportSize
    local dx, dy = sp.X - vp.X * 0.5, sp.Y - vp.Y * 0.5
    return math.sqrt(dx * dx + dy * dy) <= math.clamp(tonumber(S.FovSize) or 180, 20, 1500)
end

-- Target priority: locked player > bounty target > best enemy PLAYER > NPC (only if allowed).
-- Players: nearest wins, <30% HP counts as closer, and the current target gets a bonus so the
-- aim does not flip between two similar candidates.
-- [v5.13.8] skills must hit a PLAYER: when on, target picking ignores range and the FOV limit and only looks at
-- players. Off while Auto Farm / Auto Level / Stack Farm own the fight, or when Aim Target is explicitly "Mob".
function AIM.forcePlayers()
    if not S.SkillForcePlayer then return false end
    if not (S.SkillAim or S.MagicBullet) then return false end
    if S.AutoFarm or S.AutoLevel or T.stackActive then return false end
    return (S.AimTarget or "Player") ~= "Mob"
end

function AIM.pick()
    local root = U.hrp()
    if not root then
        AIM.target = nil
        return
    end
    local myPos = root.Position
    local force = AIM.forcePlayers()
    local range = force and 1e9 or (tonumber(S.AimRange) or 400)

    -- 1) player locked from the PLAYERS tab
    if S.LockName then
        local locked = Players:FindFirstChild(S.LockName)
        if AIM.modelOf(locked) then
            AIM.target = locked
            return
        end
        S.LockName = nil
    end

    -- 2) current bounty target
    local bt = T.bountyTarget
    if bt and BQ.valid(bt) and FR.enemy(bt) then
        AIM.target = bt
        return
    end

    local best, bestScore = nil, nil
    local cur = AIM.target

    local function consider(cand, model)
        local part = AIM.partOf(model)
        local p = part and AIM.predict(part) or nil
        if not p then return end
        local d = (myPos - p).Magnitude
        if d > range or (not force and not AIM.inFov(p)) then return end
        local score = d
        if S.AimSelect == "FOV" then            -- angle to the camera look vector wins, distance breaks ties
            local c = AIM.cam()
            if c then
                local dir = p - c.CFrame.Position
                local mag = dir.Magnitude
                if mag > 0.1 then
                    local lv = c.CFrame.LookVector
                    local cosv = (lv.X * dir.X + lv.Y * dir.Y + lv.Z * dir.Z) / mag
                    score = math.deg(math.acos(math.clamp(cosv, -1, 1))) * 100 + d * 0.01
                end
            end
        end
        local h = model:FindFirstChildOfClass("Humanoid")
        if h and h.MaxHealth > 0 and (h.Health / h.MaxHealth) < 0.3 then score = score * 0.6 end
        if S.AimSelect == "Low HP" and h and h.MaxHealth > 0 then
            score = (h.Health / h.MaxHealth) * 1000 + d * 0.01     -- lowest HP% first, distance breaks ties
        end
        if cand == cur then score = score * 0.75 end
        if not bestScore or score < bestScore then best, bestScore = cand, score end
    end

    local tgtMode = force and "Player" or (S.AimTarget or "Player")
    -- 3) players
    local list = Players:GetPlayers()
    for i = 1, (tgtMode ~= "Mob") and #list or 0 do
        local plr = list[i]
        if plr ~= LP and (not S.AimOnlyEnemy or FR.enemy(plr)) then
            local m = AIM.modelOf(plr)
            if m then consider(plr, m) end
        end
    end

    -- 3b) [v5.13.8] nobody passes the faction filter -> nearest alive player of any faction
    if force and not best and S.SkillAnyPlayerFallback and S.AimOnlyEnemy then
        for i = 1, #list do
            local plr = list[i]
            if plr ~= LP then
                local m = AIM.modelOf(plr)
                if m then consider(plr, m) end
            end
        end
    end

    -- 4) NPCs: never when "players only" is on (unless Auto Farm owns the fight)
    if tgtMode ~= "Player" and (not best or not S.AimPreferPlayer) then
        for i = 1, #EN.list do
            local m = EN.list[i]
            if m and m.Parent then consider(m, m) end
        end
    end

    AIM.target = best
end

-- CameraType.Scriptable: đây là chỗ bản cũ fail (camera mặc định ghi đè mỗi frame)
-- [FIX v3.3.1] Scriptable camera does NOT follow the character. The old code only rotated the
-- camera at its old position, so after TP To Target (or any run/teleport) the view stayed behind
-- at the old spot. Now the camera position follows the character while the lock is active.
AIM.camDist   = nil   -- horizontal camera distance from the root, captured when the lock starts
AIM.camHeight = nil   -- camera height above the root, captured when the lock starts

function AIM.captureCamOffset(c)
    local dist, height = 12, 4                       -- default close to Roblox's default zoom
    local root = U.hrp()
    if root then
        local off = c.CFrame.Position - root.Position
        local flat = Vector3.new(off.X, 0, off.Z).Magnitude
        -- only trust the old camera position while it is still near the character (not stale)
        if off.Magnitude == off.Magnitude and off.Magnitude <= 60 and flat >= 4 then
            dist = math.clamp(flat, 6, 30)
            height = math.clamp(off.Y, 1, 15)
        end
    end
    AIM.camDist, AIM.camHeight = dist, height
end

function AIM.lockCam(on)
    local c = AIM.cam()
    if not c then return end
    if on then
        if not AIM.camLocked then
            pcall(function()
                AIM.savedCamType = c.CameraType
                AIM.captureCamOffset(c)
                c.CameraType = Enum.CameraType.Scriptable
            end)
            AIM.camLocked = true
        end
    else
        if AIM.camLocked then
            local back = AIM.savedCamType or Enum.CameraType.Custom
            if back == Enum.CameraType.Scriptable then back = Enum.CameraType.Custom end
            pcall(function()
                c.CameraType = back
                -- make sure the default camera follows YOUR humanoid again after a teleport
                local h = U.hum()
                if h and c.CameraSubject ~= h then c.CameraSubject = h end
            end)
            AIM.camLocked = false
            AIM.savedCamType = nil
            AIM.camDist, AIM.camHeight = nil, nil
        end
    end
end

function AIM.look(part, hard)
    local c = AIM.cam()
    if not c or not part then return end
    local p = AIM.predict(part)
    if not p then return end

    -- camera position: follow the character while we own the camera
    local camPos = c.CFrame.Position
    local root = U.hrp()
    if AIM.camLocked and root then
        local back = root.Position - p
        back = Vector3.new(back.X, 0, back.Z)
        if back.Magnitude < 0.5 then
            local lv = c.CFrame.LookVector
            back = Vector3.new(-lv.X, 0, -lv.Z)
        end
        if back.Magnitude < 0.01 then back = Vector3.new(0, 0, 1) end
        camPos = root.Position + back.Unit * (AIM.camDist or 12) + Vector3.new(0, AIM.camHeight or 4, 0)
    end

    if (p - camPos).Magnitude < 0.05 then return end
    local goal = CFrame.lookAt(camPos, p)
    local k = 1
    if not hard then
        k = math.clamp(tonumber(S.AimSmooth) or 0.45, 0.05, 1)
    end
    if k >= 0.99 then
        c.CFrame = goal
    else
        -- position snaps (so a teleport never leaves the view behind), only the rotation is smoothed
        c.CFrame = CFrame.new(camPos) * c.CFrame.Rotation:Lerp(goal.Rotation, k)
    end
end

function AIM.face(part)
    local root = U.hrp()
    if not root or not part then return end
    local p = AIM.predict(part)
    if not p then return end
    local dx, dz = p.X - root.Position.X, p.Z - root.Position.Z
    if (dx * dx + dz * dz) < 0.09 then return end
    local look = Vector3.new(root.Position.X + dx, root.Position.Y, root.Position.Z + dz)
    root.CFrame = CFrame.lookAt(root.Position, look)
end

-- silent cast: turn the character toward the target ONLY when it is more than ~8 degrees off.
-- (v3.4 wrote root.CFrame every frame during a cast window, which made the character jitter and
-- could interrupt attacks while the macro kept the window open.)
function AIM.faceSilent(part)
    local root = U.hrp()
    if not root or not part then return end
    local p = AIM.predict(part)
    if not p then return end
    local rp = root.Position
    local dx, dz = p.X - rp.X, p.Z - rp.Z
    local mag = math.sqrt(dx * dx + dz * dz)
    if mag < 0.3 then return end
    local lv = root.CFrame.LookVector
    local fl = math.sqrt(lv.X * lv.X + lv.Z * lv.Z)
    if fl > 0.001 and (lv.X * dx + lv.Z * dz) / (fl * mag) > 0.99 then return end
    root.CFrame = CFrame.lookAt(rp, Vector3.new(rp.X + dx, rp.Y, rp.Z + dz))
end

-- aim ngay 1 phát + mở "cửa sổ aim" cho SkillAim
function AIM.aimAt(part, window, hard)
    if not part then return false end
    AIM.lockCam(true)
    AIM.look(part, hard)
    AIM.face(part)
    if window and window > 0 then
        AIM.holdUntil = math.max(AIM.holdUntil, CMB.vt + window)
    end
    return true
end

function AIM.active()
    if not (S.AimBot or S.SkillAim) then return false end
    if S.AimHold and not AIM.rightDown then return false end
    return true
end

-- [FIX v2.5] cache part của target: không FindFirstChild mỗi frame
AIM.cacheTarget = nil
AIM.cachePart = nil
AIM.cacheAt = -999

function AIM.currentPart()
    local now = CMB.vt
    local p = AIM.cachePart
    if AIM.target ~= AIM.cacheTarget or now - AIM.cacheAt > 0.2 or not p or not p.Parent then
        AIM.cacheTarget = AIM.target
        AIM.cacheAt = now
        local m = AIM.modelOf(AIM.target)
        AIM.cachePart = m and AIM.partOf(m) or nil
    end
    return AIM.cachePart
end

function AIM.render()
    if not Running then return end

    local camSkill = AIM.camMode()          -- Silent mode: skills never move your camera
    local wantCam = false
    if S.AimBot and AIM.active() then wantCam = true end
    if camSkill and CMB.vt < AIM.holdUntil then wantCam = true end

    -- skill key still held (charge/hold skills): keep the lock. Stale entries expire after 3s.
    local held = false
    if next(AIM.heldKeys) ~= nil then
        local t = os.clock()
        for k, at in pairs(AIM.heldKeys) do
            if t - at > 3 then AIM.heldKeys[k] = nil else held = true end
        end
        if held and camSkill then wantCam = true end
    end

    local part = AIM.currentPart()
    AIM.refreshHookCache()

    if wantCam and part then
        AIM.lockCam(true)
        AIM.look(part, (held and camSkill) or (camSkill and CMB.vt < AIM.holdUntil))   -- hard snap during skills, smooth for plain AimBot
        -- xoay nhân vật theo mục tiêu 10Hz (giúp đánh tay / kiếm trúng hơn)
        if CMB.vt - (AIM.lastFace or -999) >= (1 / (tonumber(S.FaceRate) or 6)) then
            AIM.lastFace = CMB.vt
            AIM.face(part)
        end
    else
        AIM.lockCam(false)
        -- silent cast: only the character turns, the camera stays exactly where you put it
        if part and S.SkillFace and os.clock() < AIM.castUntil then
            local tnow = os.clock()
            if tnow - (AIM.lastSilentFace or -999) >= 1 / math.max(1, tonumber(S.FaceRate) or 6) then
                AIM.lastSilentFace = tnow
                AIM.faceSilent(part)
            end
        end
    end
end

--==================== SKILL ====================
function AIM.equipFruit()
    local c = LP.Character
    if not c then return false end
    local holding = c:FindFirstChildOfClass("Tool")
    if holding and holding.Name == "Blox Fruit" then return true end
    local h = U.hum()
    if not h then return false end
    local bag = LP:FindFirstChild("Backpack")
    local containers = {c, bag}
    for i = 1, #containers do
        local cont = containers[i]
        if cont then
            local kids = cont:GetChildren()
            for j = 1, #kids do
                local obj = kids[j]
                if obj:IsA("Tool") and obj.Name == "Blox Fruit" then
                    pcall(function() h:EquipTool(obj) end)
                    return true
                end
            end
        end
    end
    return false
end

-- [FIX v2.4] bấm chiêu đúng 4 bước: pick -> snap camera -> giữ aim -> press
function AIM.skillReady(kc)
    -- B1: chọn target (ưu tiên player khác phe, yếu máu)
    AIM.pick()
    AIM.hookCacheAt = -999
    AIM.refreshHookCache()
    local m = AIM.modelOf(AIM.target)
    local part = m and AIM.partOf(m) or nil
    local root = U.hrp()
    if not part or not root then
        U.logEvery("nt1", 3, "no target")
        return false
    end
    local dist = (root.Position - part.Position).Magnitude
    if dist > (tonumber(S.SkillRange) or 60) then
        U.logEvery("nt2", 3, "no target (ngoài tầm chiêu " .. tostring(math.floor(dist)) .. " studs)")
        return false
    end

    -- [FIX v2.4] TP vào trước khi bắn nếu quá 12 studs
    if (S.SkillTPBefore or S.SkillTP) and dist > 12 then
        CMB.engage(part, true)
    end

    -- B2 + B3: Silent = only face the target and open the cast window (camera untouched);
    -- Camera / Both = snap the camera as before
    AIM.aimCast(part, tonumber(S.AimWindow) or 0.55)

    -- B4: bấm phím SAU khi camera đã lock (lock là đồng bộ)
    local seen = AIM.hookSeen
    local pressed = false
    pcall(function() pressed = U.press(kc) end)

    -- [FIX v2.5] executor không có keypress/VIM -> báo 1 lần, không spam check
    if not pressed then
        local now = CMB.vt
        if now - (AIM.pressWarn or -999) > 3 then
            AIM.pressWarn = now
            U.log("không bấm được phím (thiếu keypress/VirtualInputManager)")
        end
        return false
    end

    -- [FIX v2.4] Skill Lock Check: kiểm ở nhịp aim, không dùng task.delay
    if S.SkillLockCheck and S.SkillMode ~= "Camera" then
        AIM.pending = {
            seen = seen,
            at = CMB.vt,
            key = tostring(kc and kc.Name or kc),
        }
    end
    return true
end

-- [FIX v2.4] kiểm tra sau 0.18s xem remote có phát không
function AIM.checkSkill()
    local p = AIM.pending
    if not p then return end
    if CMB.vt - p.at < 0.18 then return end
    AIM.pending = nil
    if AIM.hookSeen == p.seen then
        U.log("skill không phát (" .. tostring(p.key) .. ")")
    end
end

-- fly (rate-limited TP) next to the target before casting. Auto Farm / Bounty own movement.
function AIM.chase(now)
    if not S.SkillChase or S.AutoFarm or S.BountyHunt then return end
    local root = U.hrp()
    local tr = T.targetRoot(AIM.target)
    if not root or not tr then return end
    T.engageSmart(tr, now)      -- no-op inside HoldDistance, throttled, uses the TP token bucket
end

function AIM.skillStep()
    if not S.AutoSkill then return end
    if T.fleeing then return end
    local now = CMB.vt
    if now < (T.dodgeUntil or 0) then return end

    -- fresh target (max 5Hz), then close the distance, then cast
    if now - (AIM.chasePickAt or -999) >= 0.2 then
        AIM.chasePickAt = now
        AIM.pick()
    end
    AIM.chase(now)

    if now < AIM.nextSkill then return end
    AIM.nextSkill = now + (tonumber(S.SkillDelay) or 0.35)
    if S.AutoEquipFruit then pcall(AIM.equipFruit) end
    AIM.skillIdx = (AIM.skillIdx or 0) % #AIM.COMBO + 1
    AIM.skillReady(AIM.COMBO[AIM.skillIdx])
    if S.SkillWithMelee then          -- melee only with a real target in range
        local root, tr = U.hrp(), T.targetRoot(AIM.target)
        if root and tr and (root.Position - tr.Position).Magnitude <= (tonumber(S.SkillRange) or 60) then
            pcall(CMB.attack)
        end
    end
end

--==================== MAGIC BULLET ====================
-- The __namecall hook must not make namecalls itself (:IsA, :FindFirstChild, :Dot ...):
-- they overwrite the thread's namecall state before we forward to the original.
-- So the aim point is computed here, outside the hook, and the hook only reads it.
AIM.hookCache = nil
AIM.hookCacheAt = -999

function AIM.refreshHookCache()
    if not (AIM.magicOn() or (S.SkillAim and S.MouseHook and AIM.silentMode())) then
        AIM.hookCache = nil
        AIM.mouseAim = nil
        return
    end
    local t = os.clock()
    if t - AIM.hookCacheAt < 0.03 then return end
    AIM.hookCacheAt = t
    local m = AIM.modelOf(AIM.target)
    local part = m and AIM.partOf(m) or nil
    local root = U.hrp()
    local p = part and AIM.predict(part) or nil
    if not p or not root then
        AIM.hookCache = nil
        AIM.mouseAim = nil
        return
    end
    local c = AIM.cam()
    AIM.hookCache = {
        pos = p,
        root = root.Position,
        cam = c and c.CFrame.Position or root.Position,
        t = t,
    }
    AIM.mouseAim = {cf = CFrame.new(p), part = part, t = t}
end

-- Silent / Both rewrite aim points; Camera mode does not
function AIM.magicOn()
    return S.MagicBullet and AIM.silentMode()
end

-- plain reads only (called from the Mouse.Hit hook)
function AIM.mouseOn()
    if not Running or not S.MouseHook or not S.SkillAim then return false end
    local a = AIM.mouseAim
    return a ~= nil and (os.clock() - a.t) < 0.4
end

-- replace ONE argument. wide = Skill Aim is on: any distance, directions and CFrames included.
-- Vector3: a point (2 studs or more from you) becomes the target; a unit vector (not axis aligned)
--          becomes the direction to the target.
-- CFrame:  an origin-type CFrame (at you / at the camera) is re-aimed in place; a position-type CFrame
--          (e.g. Mouse.Hit) moves to the target.
-- table:   up to 2 levels deep, copied before editing (never mutates the game's own table).
function AIM.rewrite(v, aimPos, rootPos, camPos, wide, depth)
    local tp = typeof(v)
    local maxD = (S.FastHitInf and S.SkillAim) and 1e9 or (wide and 1e7 or 200)

    if tp == "Vector3" then
        local mag = v.Magnitude
        if mag ~= mag or mag == math.huge then return v, false end
        if wide and mag > 0.9 and mag < 1.1 then
            local nz = (v.X ~= 0 and 1 or 0) + (v.Y ~= 0 and 1 or 0) + (v.Z ~= 0 and 1 or 0)
            if nz >= 2 then
                local dir = aimPos - rootPos
                if dir.Magnitude > 0.1 then return dir.Unit, true end
            end
            return v, false
        end
        local d = (v - rootPos).Magnitude
        if d >= 2 and d <= maxD then return aimPos, true end
        return v, false
    end

    if tp == "CFrame" then
        local pos = v.Position
        if pos.X ~= pos.X then return v, false end
        local nearRoot = (pos - rootPos).Magnitude < 3
        local nearCam = (pos - camPos).Magnitude < 4
        if nearRoot or nearCam then
            if (aimPos - pos).Magnitude < 0.05 then return v, false end
            if not wide then
                local lv = v.LookVector
                local dir = aimPos - rootPos
                local mag = dir.Magnitude
                if mag < 0.1 or (lv.X * dir.X + lv.Y * dir.Y + lv.Z * dir.Z) / mag <= 0.6 then return v, false end
            end
            return CFrame.lookAt(pos, aimPos), true
        end
        local d = (pos - rootPos).Magnitude
        if d >= 2 and d <= maxD then return CFrame.new(aimPos) * v.Rotation, true end
        return v, false
    end

    if type(v) == "table" and (depth or 0) < 2 then
        local hit = false
        local copy = {}
        local n = 0
        local ok = pcall(function()
            for k, sub in pairs(v) do
                n = n + 1
                if n > 64 then break end
                local nv, h = AIM.rewrite(sub, aimPos, rootPos, camPos, wide, (depth or 0) + 1)
                copy[k] = nv
                if h then hit = true end
            end
        end)
        if ok and hit then return copy, true end
        return v, false
    end

    return v, false
end

-- ===== Fast Hit: learn from YOUR real hits, then replay =====
-- The spy shows two remotes that carry normal attacks: "RE/RegisterAttack" (number, number) and
-- "RE/RegisterHit" (Instance, table, nil, string). Their meaning is not documented anywhere I can
-- verify, so nothing here is invented: the hook stores a copy of the last REAL call of each, and
-- Kill Aura replays that copy with the hit Instance swapped to the current target. If the string
-- argument turns out to be a per-hit value, the server will simply ignore the replay.
AIM.hitCap = {}

function AIM.copyArg(v, depth)
    if type(v) == "table" and depth < 3 then
        local c, n = {}, 0
        for k, x in pairs(v) do
            n = n + 1
            if n > 64 then break end
            c[k] = AIM.copyArg(x, depth + 1)
        end
        return c
    end
    return v
end

function AIM.captureHit(inst, rl, args)
    local kind = string.find(rl, "registerhit", 1, true) and "hit" or "attack"
    local now = os.clock()
    local cap = AIM.hitCap[kind]
    if cap and now - cap.t < 0.25 then return end
    local copy = {n = args.n}
    for i = 1, args.n do copy[i] = AIM.copyArg(args[i], 0) end
    AIM.hitCap[kind] = {inst = inst, args = copy, t = now, count = ((cap and cap.count) or 0) + 1}
end

function AIM.swapInst(v, o, depth)
    local tv = typeof(v)
    if tv == "Instance" then
        if v == o.part then return o.newPart end
        if v == o.model then return o.newModel end
        if o.model then
            local okD, isD = pcall(function() return v:IsDescendantOf(o.model) end)
            if okD and isD then
                local okF, f = pcall(function() return o.newModel:FindFirstChild(v.Name, true) end)
                return (okF and f) or o.newPart
            end
        end
        return v
    end
    if type(v) == "table" and depth < 3 then
        local c = {}
        for k, x in pairs(v) do c[k] = AIM.swapInst(x, o, depth + 1) end
        return c
    end
    return v
end

function AIM.fastHit(model, part, force, skipAttack)
    local capH = AIM.hitCap.hit
    if not capH then
        return T.bnHit(model, part)     -- no hit captured by hand: Banana's direct RegisterAttack + RegisterHit
    end
    if not model or not part then return false end
    local now = os.clock()
    if not force and now - (AIM.lastFastHit or -999) < 0.05 then return false end
    if now - capH.t > 120 then
        U.logEvery("fh0", 8, "[FASTHIT] mẫu quá cũ (>2 phút): đánh trúng địch 1 lần bằng tay để học lại")
        return false
    end
    local inst = capH.inst
    if not inst or not inst.Parent then return false end
    local a = capH.args
    local origPart = a[1]
    if typeof(origPart) ~= "Instance" then
        U.logEvery("fh1", 8, "[FASTHIT] mẫu RegisterHit có arg1 không phải Instance: không replay được")
        return false
    end
    local okM, origModel = pcall(function() return origPart:FindFirstAncestorOfClass("Model") end)
    local o = {part = origPart, model = okM and origModel or nil, newPart = part, newModel = model}
    AIM.lastFastHit = now

    local capA = AIM.hitCap.attack
    if not skipAttack and capA and capA.inst and capA.inst.Parent then   -- one RegisterAttack per swing, not per limb
        pcall(function() capA.inst:FireServer(table.unpack(capA.args, 1, capA.args.n)) end)
    end
    local out = {}
    for i = 1, a.n do out[i] = AIM.swapInst(a[i], o, 0) end
    local ok, err = pcall(function() inst:FireServer(table.unpack(out, 1, a.n)) end)
    AIM.fastHits = (AIM.fastHits or 0) + 1
    U.logEvery("fh2", 5, "[FASTHIT] đã replay " .. tostring(AIM.fastHits) .. " đòn" .. (ok and "" or (" · lỗi: " .. tostring(err))))
    return ok
end

-- [v4.3.1] INF RANGE HIT: quét TẤT CẢ khung R15 của mục tiêu và replay gói RegisterHit cho TỪNG
-- khung. Server coi mỗi khung (Head / Torso / Arms / Legs) là một hitbox riêng, nên gửi đủ khung
-- maximise số hit server nhân mỗi nhịp. Không kiểm tra khoảng cách -> xuyên bản đồ.
function AIM.infHit(model, part)
    if not model or not part then return false end
    local now = os.clock()
    local rate = math.max(tonumber(S.InfRate) or 0.08, 0.02)
    if now - (AIM.lastInfHit or -999) < rate then return false end
    AIM.lastInfHit = now
    -- tên khung R15 trước, R6 fallback (Torso), rồi chính part được truyền vào
    local names = {"Head", "UpperTorso", "Torso", "LowerTorso", "LeftUpperArm", "LeftLowerArm",
        "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg",
        "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"}
    local parts, seen = {}, {}
    local function take(p)
        local okP, isP = pcall(function() return p and p:IsA("BasePart") end)
        if okP and isP and not seen[p] then
            seen[p] = true
            parts[#parts + 1] = p
        end
    end
    for i = 1, #names do take(model:FindFirstChild(names[i])) end
    take(part)
    if #parts == 0 then return false end
    local any = false
    for i = 1, #parts do
        if AIM.fastHit(model, parts[i], true, i > 1) then any = true end
    end
    if any then AIM.infHits = (AIM.infHits or 0) + 1 end
    U.logEvery("inf1", 4, "[INF HIT] quét " .. tostring(#parts) .. " khung R15 của " .. tostring(model.Name)
        .. " · " .. tostring(AIM.infHits or 0) .. " lượt replay")
    return any
end

function AIM.hitSummary()
    local any = false
    for kind, cap in pairs(AIM.hitCap) do
        any = true
        local sig = {}
        for i = 1, cap.args.n do
            local v = cap.args[i]
            local t = typeof(v)
            if t == "string" then t = "string(" .. #v .. " ký tự)" end
            sig[#sig + 1] = t
        end
        local nm = "?"
        pcall(function() nm = cap.inst.Name end)
        U.log("[FASTHIT] " .. kind .. ": " .. nm .. " (" .. table.concat(sig, ",") .. ") · bắt " .. tostring(cap.count) .. " lần · "
            .. tostring(math.floor(os.clock() - cap.t)) .. "s trước")
    end
    if not any then U.log("[FASTHIT] chưa học được gì: đánh trúng địch bằng tay 1 lần (cần Silent Aim / hook đang bật)") end
    if AIM.infHits then U.log("[FASTHIT] tổng lượt Inf Range replay: " .. tostring(AIM.infHits)) end
end

function AIM.installMagic()
    if AIM.magicHooked then return true end
    if type(hookmetamethod) ~= "function" or type(getnamecallmethod) ~= "function" then
        U.log("Executor không hỗ trợ hookmetamethod (Magic Bullet tắt)")
        return false
    end

    local BLOCK = {"teleport", "tween", "cframe", "join", "placeid", "move", "reset", "walk", "jump", "sprint", "emote", "chat", "sit"}
    local REMOTE_ROOT = RS:FindFirstChild("Remotes")

    -- no namecalls in here: only property reads (.Parent / .ClassName) and plain function calls
    local function getParent(n) return n.Parent end
    local function scopeOK(inst)
        if not inst then return false end
        if CommE and inst == CommE then return true end
        if S.MagicScope == "Any" then return true end
        local node = inst
        for _ = 1, 6 do
            local ok, parent = pcall(getParent, node)
            if not ok or not parent then return false end
            if parent == RS or parent == REMOTE_ROOT then return true end      -- anything under ReplicatedStorage
            if parent.ClassName == "Tool" then return true end                  -- fruit / sword / gun skill remotes
            if parent == LP.Character then return true end
            node = parent
        end
        return false
    end

    -- returns: false = drop the call, table = replacement args, nil = pass through
    local function handler(self, args)
        if not Running then return nil end
        local okName, rname = pcall(function() return self.Name end)
        local rl = (okName and rname) and string.lower(tostring(rname)) or ""

        if S.AntiReset and string.find(rl, "reset", 1, true) then
            U.log("[ANTI RESET] chặn remote " .. tostring(rname))
            return false
        end

        if S.RemoteSpy then
            local okP, parent = pcall(function() return self.Parent end)
            local pc = (okP and parent) and parent.ClassName or "?"
            local key = tostring(rname) .. " <" .. pc .. ">"
            local e = AIM.spy[key]
            if not e then
                local sig = {}
                for i = 1, math.min(args.n, 6) do sig[#sig + 1] = typeof(args[i]) end
                e = {n = 0, sig = table.concat(sig, ",")}
                AIM.spy[key] = e
                task.defer(U.log, "[SPY] " .. key .. "(" .. e.sig .. ")")
            end
            e.n = e.n + 1
        end

        if not scopeOK(self) then return nil end
        for i = 1, #BLOCK do
            if string.find(rl, BLOCK[i], 1, true) then return nil end
        end
        if checkcaller and checkcaller() then return nil end   -- our own remote calls

        AIM.hookSeen = AIM.hookSeen + 1

        if string.find(rl, "registerhit", 1, true) or string.find(rl, "registerattack", 1, true) then
            AIM.captureHit(self, rl, args)
        end
        if args.n >= 2 and args[1] == "StartQuest" and AIM.onQuest then AIM.onQuest(args) end
        if (rl == "commf_" or rl == "comme") and AIM.onCommF then AIM.onCommF(self, rl, args) end

        -- on phones the on-screen skill buttons raise no KeyCode, so open the cast window from
        -- here too (plain number writes, no namecall). Camera / Both also open the camera lock.
        local win = tonumber(S.AimWindow) or 0.55
        AIM.castUntil = os.clock() + win
        if AIM.camMode() then
            AIM.holdUntil = math.max(AIM.holdUntil, CMB.vt + win)
        end

        local hasAim = false
        for i = 1, args.n do
            local tpa = typeof(args[i])
            if tpa == "Vector3" or tpa == "CFrame" then hasAim = true break end
        end
        if hasAim then AIM.aimCalls = AIM.aimCalls + 1 end

        if not AIM.magicOn() then return nil end

        local function fmtv(v)
            local t = typeof(v)
            if t == "Vector3" then return string.format("(%.0f,%.0f,%.0f)", v.X, v.Y, v.Z) end
            if t == "CFrame" then local p = v.Position return string.format("CF(%.0f,%.0f,%.0f)", p.X, p.Y, p.Z) end
            return tostring(v)
        end

        local c = AIM.hookCache
        if not c or (os.clock() - c.t) > 0.4 then
            if hasAim then
                task.defer(U.logEvery, "aimnt", 2, "[AIM] " .. rl .. " mang điểm ngắm nhưng CHƯA có mục tiêu hợp lệ (AimTarget="
                    .. tostring(S.AimTarget) .. ", chỉ khác phe=" .. tostring(S.AimOnlyEnemy) .. ", tầm=" .. tostring(S.AimRange) .. ")")
            end
            return nil
        end

        local wide = (S.SkillAim or AIM.forcePlayers()) and true or false
        local out = {n = args.n}
        local changed = false
        local fi, ff, ft
        for i = 1, args.n do
            local nv, hit = AIM.rewrite(args[i], c.pos, c.root, c.cam, wide)
            out[i] = nv
            if hit then
                changed = true
                if not fi then fi, ff, ft = i, args[i], nv end
            end
        end
        if changed then
            task.defer(U.logEvery, "aimrw", 1, "[AIM] " .. rl .. " arg" .. tostring(fi) .. " " .. fmtv(ff) .. " -> " .. fmtv(ft))
            return out
        end
        if hasAim then
            task.defer(U.logEvery, "aimnc", 2, "[AIM] " .. rl .. " có Vector3/CFrame nhưng KHÔNG sửa được (xa/gần quá hoặc kiểu lạ)")
        end
        return nil
    end

    -- one hook per executor session; re-executing the script only swaps the handler
    local genv = getgenv and getgenv() or nil
    local shared = genv and genv.HQ_MAGIC_HOOK or nil
    if shared then
        shared.handler = handler
        AIM.magicShared = shared
        AIM.magicHooked = true
        return true
    end

    shared = {handler = handler}
    local ok = pcall(function()
        local old
        local function hooked(self, ...)
            local method = getnamecallmethod()
            local h = shared.handler
            if (method ~= "FireServer" and method ~= "InvokeServer") or not h then
                return old(self, ...)
            end
            local args = table.pack(...)
            local okH, act = pcall(h, self, args)
            if not okH then act = nil end
            if act == false then return nil end
            if setnamecallmethod then pcall(setnamecallmethod, method) end
            if type(act) == "table" then
                return old(self, table.unpack(act, 1, act.n))
            end
            return old(self, table.unpack(args, 1, args.n))
        end
        if newcclosure then hooked = newcclosure(hooked) end
        old = hookmetamethod(game, "__namecall", hooked)
    end)

    if ok then
        if genv then genv.HQ_MAGIC_HOOK = shared end
        AIM.magicShared = shared
    else
        U.log("Magic Bullet hook lỗi")
    end
    AIM.magicHooked = ok
    return ok
end

-- Mouse.Hit / Mouse.Target override: a skill that reads the mouse (or touch) position gets the target.
-- One __index hook per executor session; the hot path is two string compares + one table compare.
function AIM.installMouse()
    if AIM.mouseHooked then return true end
    if type(hookmetamethod) ~= "function" then
        U.log("Executor không hỗ trợ hookmetamethod (Mouse.Hit override tắt)")
        return false
    end
    local mouse
    pcall(function() mouse = LP:GetMouse() end)
    if not mouse then return false end

    local genv = getgenv and getgenv() or nil
    local shared = genv and genv.HQ_MOUSE_HOOK or nil
    if shared then
        shared.mouse = mouse
        shared.state = AIM
        AIM.mouseShared = shared
        AIM.mouseHooked = true
        return true
    end

    shared = {mouse = mouse, state = AIM}
    local ok = pcall(function()
        local old
        local function hooked(self, key)
            if (key == "Hit" or key == "Target") and self == shared.mouse then
                local st = shared.state
                if st and st.mouseOn() then
                    local a = st.mouseAim
                    if key == "Hit" then return a.cf end
                    return a.part
                end
            end
            return old(self, key)
        end
        if newcclosure then hooked = newcclosure(hooked) end
        old = hookmetamethod(game, "__index", hooked)
    end)
    if ok then
        if genv then genv.HQ_MOUSE_HOOK = shared end
        AIM.mouseShared = shared
    else
        U.log("Mouse.Hit hook lỗi")
    end
    AIM.mouseHooked = ok
    return ok
end

if S.MagicBullet then
    pcall(AIM.installMagic)
    if S.MouseHook then pcall(AIM.installMouse) end
end

--==================== RENDER STEP ====================
if RunService.BindToRenderStep then
    pcall(function()
        RunService:BindToRenderStep("HQ_AIM", Enum.RenderPriority.Camera.Value + 1, AIM.render)
    end)
end

--==================== INPUT ====================
-- a skill key (or M1) went down: pick the target and aim BEFORE the game fires its remote
function AIM.onSkillKey(key)
    AIM.pick()
    AIM.hookCacheAt = -999
    AIM.refreshHookCache()                      -- Magic Bullet reads this cache
    local m = AIM.modelOf(AIM.target)
    local part = m and AIM.partOf(m) or nil
    if not part then
        U.logEvery("nt3", 2, "no target (phím chiêu)")
        return
    end
    AIM.aimCast(part, tonumber(S.AimWindow) or 0.55)       -- Silent: face only · Camera / Both: camera lock too
    if AIM.camMode() then
        AIM.heldKeys[key] = os.clock()
    end
    local root = U.hrp()
    if (S.SkillTPBefore or S.SkillTP) and root and (root.Position - part.Position).Magnitude > 12 then
        CMB.engage(part, true)
    end
end

U.addConn(UIS.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        AIM.rightDown = true
        return
    end
    if not S.SkillAim then return end
    if AIM.SKILL_SET[input.KeyCode] then
        AIM.onSkillKey(input.KeyCode)
    elseif S.AimOnClick and input.UserInputType == Enum.UserInputType.MouseButton1 then
        local c = LP.Character
        if c and c:FindFirstChildOfClass("Tool") then AIM.onSkillKey(input.UserInputType) end
    end
end))

U.addConn(UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        AIM.rightDown = false
    end
    AIM.heldKeys[input.KeyCode] = nil
    AIM.heldKeys[input.UserInputType] = nil
end))

U.addConn(UIS.WindowFocusReleased:Connect(function()
    AIM.rightDown = false
end))

--==================== PERFORMANCE GOVERNOR ====================
local PERF = {mul = 1, level = 0, ema = 1 / 60, nextEval = 0}

function PERF.sample(dt)
    PERF.ema = PERF.ema * 0.96 + dt * 0.04
    local now = os.clock()
    if now < PERF.nextEval then return end
    PERF.nextEval = now + 1
    if not S.PerfAuto then
        PERF.level, PERF.mul = 0, 1
        return
    end
    local e, lvl = PERF.ema, PERF.level
    if e > 0.045 then
        lvl = 3
    elseif e > 0.034 then
        lvl = math.max(lvl, 2)
    elseif e > 0.026 then
        lvl = math.max(lvl, 1)
    elseif e < 0.020 then
        lvl = 0
    elseif e < 0.024 then
        lvl = math.min(lvl, 1)
    end
    PERF.level = lvl
    PERF.mul = ({[0] = 1, 1.25, 1.7, 2.5})[lvl]
end

--==================== FPS BOOST (fully restorable) ====================
local FPSB = {on = false, saved = {}, off = setmetatable({}, {__mode = "k"}), conn = nil}
local FX_CLASSES = {ParticleEmitter = true, Trail = true, Beam = true, Smoke = true, Fire = true, Sparkles = true}
local POST_CLASSES = {BloomEffect = true, BlurEffect = true, SunRaysEffect = true, DepthOfFieldEffect = true}

local function fxOff(inst)
    if FX_CLASSES[inst.ClassName] and inst.Enabled then
        FPSB.off[inst] = true
        inst.Enabled = false
    end
end

function FPSB.enable()
    if FPSB.on then return end
    FPSB.on = true
    local L = game:GetService("Lighting")
    pcall(function()
        FPSB.saved.shadows = L.GlobalShadows
        L.GlobalShadows = false
    end)
    pcall(function()
        local r = settings().Rendering
        FPSB.saved.quality = r.QualityLevel
        r.QualityLevel = Enum.QualityLevel.Level01
    end)
    local kids = L:GetChildren()
    for i = 1, #kids do
        local c = kids[i]
        if POST_CLASSES[c.ClassName] and c.Enabled then
            FPSB.off[c] = true
            c.Enabled = false
        end
    end
    FPSB.conn = WS.DescendantAdded:Connect(function(inst)
        if FX_CLASSES[inst.ClassName] then pcall(fxOff, inst) end
    end)
    task.spawn(function()
        local list = WS:GetDescendants()
        for i = 1, #list do
            if not FPSB.on or not Running then return end
            pcall(fxOff, list[i])
            if i % 600 == 0 then task.wait() end
        end
        U.log("FPS Boost: đã tắt particle / trail / beam / hậu kỳ")
    end)
end

function FPSB.disable()
    if not FPSB.on then return end
    FPSB.on = false
    if FPSB.conn then
        FPSB.conn:Disconnect()
        FPSB.conn = nil
    end
    local L = game:GetService("Lighting")
    pcall(function()
        if FPSB.saved.shadows ~= nil then L.GlobalShadows = FPSB.saved.shadows end
    end)
    pcall(function()
        if FPSB.saved.quality then settings().Rendering.QualityLevel = FPSB.saved.quality end
    end)
    for inst in pairs(FPSB.off) do
        pcall(function() inst.Enabled = true end)
        FPSB.off[inst] = nil
    end
    U.log("FPS Boost: đã khôi phục")
end

--==================== WEAPON EQUIP ====================
-- Matches Tool.ToolTip ("Melee" / "Sword" / "Gun" / "Blox Fruit"). That ToolTip convention is
-- from community scripts and is UNVERIFIED for your build; if nothing matches, the log says so.
function CMB.findTool(kind)
    local function scan(container)
        if not container then return nil end
        local kids = container:GetChildren()
        for i = 1, #kids do
            local t = kids[i]
            if t:IsA("Tool") then
                local ok, tip = pcall(function() return t.ToolTip end)
                if ok and tip == kind then return t end
            end
        end
        return nil
    end
    return scan(LP.Character) or scan(LP:FindFirstChildOfClass("Backpack"))
end

function CMB.equipType(kind)
    local c = LP.Character
    local hum = c and c:FindFirstChildOfClass("Humanoid")
    if not hum then return nil end
    local tool = CMB.findTool(kind)
    if not tool and kind == "Blox Fruit" then
        pcall(AIM.equipFruit)
        return c:FindFirstChildOfClass("Tool")
    end
    if not tool then return nil end
    if tool.Parent ~= c then pcall(function() hum:EquipTool(tool) end) end
    return tool
end

--==================== MOVEMENT: SPEED / SUPER JUMP / WATER WALK ====================
local WATER = {part = nil, top = nil, swimY = nil, solid = {}, mode = nil}
local MOVE = {
    origWS = nil, origJP = nil, jumpAt = 0, boundHum = nil, conns = {},
    clipOrig = setmetatable({}, {__mode = "k"}), clipParts = {}, clipAt = 0, waterAt = 0,
}

function WATER.findPlanes()
    local found = {}
    local map = WS:FindFirstChild("Map")
    if not map then return found end
    local kids = map:GetChildren()
    for i = 1, #kids do
        local c = kids[i]
        if c:IsA("BasePart") and string.find(string.lower(c.Name), "water", 1, true) then
            found[#found + 1] = c
        end
    end
    return found
end

-- top of the Terrain water column under `pos` (nil if there is no Terrain water there)
function WATER.surfaceY(pos)
    local ok, y = pcall(function()
        local region = Region3.new(
            Vector3.new(pos.X - 4, pos.Y - 28, pos.Z - 4),
            Vector3.new(pos.X + 4, pos.Y + 12, pos.Z + 4)
        ):ExpandToGrid(4)
        local mats, occ = WS.Terrain:ReadVoxels(region, 4)
        local size = mats.Size
        local min = region.CFrame.Position - region.Size / 2
        local ix = math.clamp(math.floor((pos.X - min.X) / 4) + 1, 1, size.X)
        local iz = math.clamp(math.floor((pos.Z - min.Z) / 4) + 1, 1, size.Z)
        for iy = size.Y, 1, -1 do
            local o = occ[ix][iy][iz]
            if mats[ix][iy][iz] == Enum.Material.Water and o > 0.05 then
                return min.Y + (iy - 1) * 4 + o * 4
            end
        end
        return nil
    end)
    if ok then return y end
    return nil
end

-- first thing below you that is water: a Terrain water hit (Material Water) or a part named *water*
function WATER.rayY(pos)
    local ok, y, why = pcall(function()
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        local ex = {}
        if LP.Character then ex[#ex + 1] = LP.Character end
        if WATER.part then ex[#ex + 1] = WATER.part end
        params.FilterDescendantsInstances = ex
        params.IgnoreWater = false
        local res = WS:Raycast(Vector3.new(pos.X, pos.Y + 6, pos.Z), Vector3.new(0, -250, 0), params)
        if not res then return nil end
        local nm = res.Instance and string.lower(res.Instance.Name) or ""
        if res.Material == Enum.Material.Water or string.find(nm, "water", 1, true) then
            return res.Position.Y, (nm ~= "" and nm or "terrain")
        end
        return nil
    end)
    if ok then return y, why end
    return nil
end

function WATER.parts()
    local now = os.clock()
    if WATER.partCache and now - (WATER.partCacheAt or 0) < 3 then return WATER.partCache end
    local list = {}
    local function scan(folder)
        if not folder then return end
        local kids = folder:GetChildren()
        for i = 1, #kids do
            local c = kids[i]
            if c:IsA("BasePart") and c ~= WATER.part then
                local okM, mat = pcall(function() return c.Material end)
                if string.find(string.lower(c.Name), "water", 1, true) or (okM and mat == Enum.Material.Water) then
                    list[#list + 1] = c
                end
            end
        end
    end
    scan(WS)
    scan(WS:FindFirstChild("Map"))
    WATER.partCache, WATER.partCacheAt = list, now
    return list
end

-- top of the water-looking part that is under you (X/Z inside its footprint, top within 40 studs of you)
function WATER.partY(pos)
    local ok, y = pcall(function()
        local best, bestD
        local list = WATER.parts()
        for i = 1, #list do
            local p = list[i]
            if p.Parent then
                local lp = p.CFrame:PointToObjectSpace(pos)
                local hs = p.Size * 0.5
                if math.abs(lp.X) <= hs.X and math.abs(lp.Z) <= hs.Z then
                    local top = p.Position.Y + hs.Y
                    local d = math.abs(pos.Y - top)
                    if d <= 40 and (not bestD or d < bestD) then best, bestD = top, d end
                end
            end
        end
        return best
    end)
    if ok then return y end
    return nil
end

function WATER.ensurePart()
    if WATER.part and WATER.part.Parent then return WATER.part end
    local p = Instance.new("Part")
    p.Name = "HQ_WaterWalk"
    p.Anchored = true
    p.CanCollide = true
    p.CanQuery = false
    p.CanTouch = false
    p.Transparency = 1
    p.Size = Vector3.new(40, 1, 40)
    p.Parent = WS
    WATER.part = p
    return p
end

function WATER.enable()
    WATER.top, WATER.swimY = nil, nil
    if S.WaterMode == "Part" then
        WATER.mode = "part"
        local planes = WATER.findPlanes()
        for i = 1, #planes do
            local p = planes[i]
            if WATER.solid[p] == nil then WATER.solid[p] = p.CanCollide end
            p.CanCollide = true
        end
        U.log("Walk on Water [Part]: CanCollide bật cho " .. tostring(#planes) .. " part 'water' (độ cao có thể sai, xem Water Debug)")
    else
        WATER.mode = "auto"
        U.log("Walk on Water [Auto]: Y thủ công > mực nước khi bơi > bề mặt Terrain")
    end
end

function WATER.disable()
    for p, orig in pairs(WATER.solid) do
        pcall(function() p.CanCollide = orig end)
        WATER.solid[p] = nil
    end
    if WATER.part then
        pcall(function() WATER.part:Destroy() end)
        WATER.part = nil
    end
    WATER.mode, WATER.top, WATER.swimY = nil, nil, nil
end

-- returns (platform top Y, source)
function WATER.level(hum, root)
    local manual = tonumber(S.WaterY) or 0
    if manual ~= 0 then return manual, "thủ công" end
    local ry, rwhy = WATER.rayY(root.Position)
    if ry then return ry, "raycast:" .. tostring(rwhy) end
    local py = WATER.partY(root.Position)
    if py then return py, "part" end
    local st = hum:GetState()
    if st == Enum.HumanoidStateType.Swimming or hum.FloorMaterial == Enum.Material.Water then
        WATER.swimY = root.Position.Y + 1        -- the root floats a little below the surface while swimming
        return WATER.swimY, "bơi"
    end
    local y = WATER.surfaceY(root.Position)
    if y then return y, "terrain" end
    if WATER.swimY and math.abs(root.Position.Y - WATER.swimY) < 12 then return WATER.swimY, "bơi-nhớ" end
    return nil, nil
end

function WATER.step(hum, root)
    if WATER.mode ~= "auto" then return end
    local now = os.clock()
    if now - MOVE.waterAt >= 0.1 then
        MOVE.waterAt = now
        local top, src = WATER.level(hum, root)
        if top and math.abs(root.Position.Y - top) < 15 then
            WATER.top = top
            U.logEvery("water", 6, "Walk on Water: mực nước Y=" .. tostring(math.floor(top * 10) / 10) .. " (" .. src .. ")")
        else
            WATER.top = nil
            local stt = hum:GetState()
            U.logEvery("waterno", 8, "Walk on Water: CHƯA dò được mặt nước · state=" .. tostring(stt)
                .. " · floor=" .. tostring(hum.FloorMaterial) .. " · bấm Water Debug rồi gửi log, hoặc đặt 'Mực nước Y' thủ công")
        end
    end
    local part = WATER.part
    if WATER.top then
        part = WATER.ensurePart()
        part.CFrame = CFrame.new(root.Position.X, WATER.top - 0.5, root.Position.Z)
        -- sunk below the platform (swimming, or the platform arrived late): lift onto it
        if S.WaterSnap and root.Position.Y < WATER.top + 1.5 then
            root.CFrame = root.CFrame + Vector3.new(0, (WATER.top + 3) - root.Position.Y, 0)
            local v = root.AssemblyLinearVelocity
            root.AssemblyLinearVelocity = Vector3.new(v.X, 0, v.Z)
            U.logEvery("watersnap", 8, "Walk on Water: đã nâng bạn lên mặt nước (Y=" .. tostring(math.floor(WATER.top * 10) / 10) .. ")")
        end
    elseif part then
        part.CFrame = CFrame.new(root.Position.X, -5000, root.Position.Z)
    end
end

function WATER.debug()
    local hum, root = U.hum(), U.hrp()
    if not hum or not root then
        U.log("[WATER] chưa có nhân vật")
        return
    end
    local pos = root.Position
    U.log("[WATER] Y=" .. string.format("%.1f", pos.Y) .. " · state=" .. tostring(hum:GetState())
        .. " · floor=" .. tostring(hum.FloorMaterial))
    local ty = WATER.surfaceY(pos)
    U.log("[WATER] terrain surface Y=" .. (ty and string.format("%.1f", ty) or "không có")
        .. " · WaterY thủ công=" .. tostring(S.WaterY))
    local ry, rwhy = WATER.rayY(pos)
    U.log("[WATER] raycast xuống: " .. (ry and string.format("nước tại Y=%.1f (%s)", ry, tostring(rwhy)) or "không chạm nước"))
    local planes = WATER.findPlanes()
    for i = 1, math.min(#planes, 4) do
        local p = planes[i]
        U.log("[WATER] part '" .. p.Name .. "' Y=" .. string.format("%.1f", p.Position.Y)
            .. " cao=" .. string.format("%.1f", p.Size.Y) .. " collide=" .. tostring(p.CanCollide))
    end
    if #planes == 0 then U.log("[WATER] không có part tên 'water' trực tiếp trong Workspace.Map") end
end

function MOVE.speedValue()
    return math.clamp(tonumber(S.Speed) or 16, 8, 300)
end

function MOVE.setSpeed(on)
    S.SpeedOn = on and true or false
    if not on then
        local h = U.hum()
        if h and MOVE.origWS then pcall(function() h.WalkSpeed = MOVE.origWS end) end
        MOVE.origWS = nil
    end
end

function MOVE.setWater(on)
    S.WaterWalk = on and true or false
    if on then WATER.enable() else WATER.disable() end
end

function MOVE.setNoClip(on)
    S.NoClip = on and true or false
    if not on then
        for p in pairs(MOVE.clipOrig) do
            pcall(function() p.CanCollide = true end)
            MOVE.clipOrig[p] = nil
        end
        MOVE.clipParts = {}
    end
end

function MOVE.jump(fromJumpState)
    if not S.SuperJump then return end
    local now = os.clock()
    if now - MOVE.jumpAt < 0.3 then return end          -- JumpRequest / Jump / StateChanged all fire
    local hum, root = U.hum(), U.hrp()
    if not hum or not root then return end
    if not fromJumpState and hum.FloorMaterial == Enum.Material.Air and hum:GetState() ~= Enum.HumanoidStateType.Jumping then return end
    MOVE.jumpAt = now
    local v = root.AssemblyLinearVelocity
    root.AssemblyLinearVelocity = Vector3.new(v.X, math.clamp(tonumber(S.JumpPower) or 120, 30, 400), v.Z)
end

function MOVE.bind(hum)
    for i = #MOVE.conns, 1, -1 do
        pcall(function() MOVE.conns[i]:Disconnect() end)
        MOVE.conns[i] = nil
    end
    MOVE.boundHum = hum
    MOVE.conns[#MOVE.conns + 1] = hum.StateChanged:Connect(function(_, new)
        if new == Enum.HumanoidStateType.Jumping then MOVE.jump(true) end
    end)
    MOVE.conns[#MOVE.conns + 1] = hum:GetPropertyChangedSignal("Jump"):Connect(function()
        if hum.Jump then MOVE.jump() end
    end)
end

-- BEFORE physics (Stepped + last render priority). A Heartbeat write lands after the physics
-- step, so a game that rewrites WalkSpeed every frame would always win.
function MOVE.pre(dt)
    local hum, root = U.hum(), U.hrp()
    if not hum or not root then return end
    if MOVE.boundHum ~= hum then MOVE.bind(hum) end

    if S.SpeedOn and S.SpeedMode ~= "CFrame" then
        if not MOVE.origWS then MOVE.origWS = hum.WalkSpeed end
        local sp = MOVE.speedValue()
        if hum.WalkSpeed ~= sp then hum.WalkSpeed = sp end
    end

    if S.SuperJump then
        if not MOVE.origJP then MOVE.origJP = hum.JumpPower end
        if not hum.UseJumpPower then hum.UseJumpPower = true end
        local jp = math.clamp(tonumber(S.JumpPower) or 120, 30, 400)
        if hum.JumpPower ~= jp then hum.JumpPower = jp end
    end

    if S.NoClip then
        local ch = LP.Character
        if ch then
            local now = os.clock()
            if now - MOVE.clipAt > 0.5 then
                MOVE.clipAt = now
                local list, d = {}, ch:GetDescendants()
                for i = 1, #d do
                    if d[i]:IsA("BasePart") then list[#list + 1] = d[i] end
                end
                MOVE.clipParts = list
            end
            for i = 1, #MOVE.clipParts do
                local p = MOVE.clipParts[i]
                if p.CanCollide then
                    MOVE.clipOrig[p] = true
                    p.CanCollide = false
                end
            end
        end
    end
end

-- AFTER physics: top up the speed if the game still holds it below the target
function MOVE.post(dt)
    local hum, root = U.hum(), U.hrp()
    if not hum or not root then return end

    if S.SpeedOn and S.SpeedMode ~= "WalkSpeed" then
        local md = hum.MoveDirection
        if md.Magnitude > 0.1 then
            local sp = MOVE.speedValue()
            local deficit
            if S.SpeedMode == "CFrame" then
                deficit = math.max(sp - 16, 0)
            else
                local v = root.AssemblyLinearVelocity
                deficit = math.max(sp - math.sqrt(v.X * v.X + v.Z * v.Z), 0)
            end
            if deficit > 0.5 then
                root.CFrame = root.CFrame + md.Unit * math.min(deficit * dt, 3)
            end
        end
    end

    if S.WaterWalk then WATER.step(hum, root) end
end

function MOVE.step(dt)      -- kept for the self-test
    MOVE.pre(dt)
    MOVE.post(dt)
end

function MOVE.cleanup()
    pcall(CMB.holdFire, false)
    MOVE.setSpeed(false)
    MOVE.setNoClip(false)
    WATER.disable()
    local h = U.hum()
    if h and MOVE.origJP then pcall(function() h.JumpPower = MOVE.origJP end) end
    MOVE.origJP = nil
    pcall(function() RunService:UnbindFromRenderStep("HQ_MOVE_PRE") end)
    for i = #MOVE.conns, 1, -1 do
        pcall(function() MOVE.conns[i]:Disconnect() end)
        MOVE.conns[i] = nil
    end
end

local function moveGuard(name, fn, dt)
    local ok, err = pcall(fn, dt)
    if not ok then U.logEvery("move" .. name, 5, "move lỗi (" .. name .. "): " .. tostring(err)) end
end

U.addConn(RunService.Stepped:Connect(function(_, dt)
    if Running then moveGuard("pre", MOVE.pre, dt) end
end))
pcall(function()
    RunService:BindToRenderStep("HQ_MOVE_PRE", Enum.RenderPriority.Last.Value, function(dt)
        if Running then moveGuard("render", MOVE.pre, dt) end
    end)
end)
U.addConn(RunService.Heartbeat:Connect(function(dt)
    if Running then moveGuard("post", MOVE.post, dt) end
end))
U.addConn(UIS.JumpRequest:Connect(function()
    if Running then moveGuard("jump", MOVE.jump) end
end))

--==================== MACRO (Melee / Blox Fruit / Sword / Gun) ====================
local MACRO = {idx = 0, nextAt = 0, seq = {}, sig = "", pickAt = -999}
local MACRO_KEYS = {Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V, Enum.KeyCode.F}

function MACRO.build()
    local seq = {}
    local enabled = {Melee = S.MacroMelee, ["Blox Fruit"] = S.MacroFruit, Sword = S.MacroSword, Gun = S.MacroGun}
    local keysOf = {Melee = S.MacroKeysMelee, ["Blox Fruit"] = S.MacroKeysFruit, Sword = S.MacroKeysSword, Gun = S.MacroKeysGun}
    local function add(kind)
        if not enabled[kind] then return end
        seq[#seq + 1] = {act = "equip", kind = kind}
        local keys = string.upper(tostring(keysOf[kind] or "ZXCVF"))
        for i = 1, #keys do
            local kc = U.keyCode(string.sub(keys, i, i))
            if kc then seq[#seq + 1] = {act = "skill", kind = kind, key = kc} end
        end
        if kind == "Gun" and S.GunHold ~= false then
            seq[#seq + 1] = {act = "hold", kind = kind}
        else
            local clicks = (kind == "Gun") and 3 or (S.MacroM1 and 2 or 0)
            for _ = 1, clicks do seq[#seq + 1] = {act = "click", kind = kind} end
        end
    end
    local done = {}
    for word in string.gmatch(tostring(S.MacroOrder or ""), "[^,%s]+") do
        local k = string.lower(word)
        local kind = (k == "melee" and "Melee") or ((k == "fruit" or k == "bloxfruit") and "Blox Fruit")
            or (k == "sword" and "Sword") or (k == "gun" and "Gun") or nil
        if kind and not done[kind] then
            done[kind] = true
            add(kind)
        end
    end
    local all = {"Melee", "Blox Fruit", "Sword", "Gun"}
    for i = 1, #all do
        if not done[all[i]] then add(all[i]) end
    end
    MACRO.seq = seq
    MACRO.idx = 0
end

function MACRO.skipKind(kind)
    local n = #MACRO.seq
    for _ = 1, n do
        local nxt = MACRO.seq[MACRO.idx % n + 1]
        if nxt.kind ~= kind then break end
        MACRO.idx = MACRO.idx % n + 1
    end
end

function MACRO.step()
    if not S.MacroOn then
        MACRO.pending = nil
        T.holdOverride = nil
        if CMB.macroHolding then
            CMB.macroHolding = false
            CMB.holdFire(false)
        end
        return
    end
    local now = CMB.vt
    if CMB.macroHolding and (now >= (MACRO.holdUntil or 0) or T.fleeing) then
        CMB.macroHolding = false
        CMB.holdFire(false)
    end
    -- v3.8: fleeCheck was only called by Farm / Bounty, so the macro alone never ran away at low HP
    if T.fleeCheck(now) or now < (T.dodgeUntil or 0) then return end
    if S.AutoKen then pcall(HK.stepKen) end
    if S.AutoBuso then pcall(HK.stepBuso) end

    if now - MACRO.pickAt >= 0.2 then
        MACRO.pickAt = now
        AIM.pick()
    end
    local tr = T.targetRoot(AIM.target)
    if not tr then
        U.logEvery("mac1", 3, "Macro: chưa có mục tiêu (" .. tostring(S.AimTarget) .. ")")
        return
    end
    T.holdOverride = (MACRO.curKind == "Melee" or MACRO.curKind == "Sword") and (tonumber(S.MacroMeleeDist) or 6) or nil
    AIM.chase(now)
    if now < MACRO.nextAt then return end

    -- adaptive: did the last skill key really fire a remote? If not (cooldown) go on at once
    local pend = MACRO.pending
    if pend then
        MACRO.pending = nil
        MACRO.dead = MACRO.dead or {}
        MACRO.miss = MACRO.miss or {}
        MACRO.ever = MACRO.ever or {}
        if AIM.aimCalls > pend.calls then
            MACRO.miss[pend.dk] = 0
            MACRO.ever[pend.dk] = true
            local gap = pend.at + math.max(tonumber(S.MacroDelay) or 0.3, 0.1)
            if now < gap then
                MACRO.nextAt = gap
                return
            end
        else
            U.logEvery("mac3", 4, "Macro: chiêu " .. pend.key .. " chưa phát (cooldown?) -> đổi chiêu khác ngay")
            MACRO.miss[pend.dk] = (MACRO.miss[pend.dk] or 0) + 1
            if MACRO.miss[pend.dk] >= 3 and not MACRO.ever[pend.dk] then
                MACRO.dead[pend.dk] = now + 60
                U.log("Macro: " .. pend.dk .. " 3 lần không phát: bỏ qua 60 giây (tool này có thể không có chiêu đó)")
            end
        end
    end

    local sig = table.concat({
        tostring(S.MacroMelee), tostring(S.MacroFruit), tostring(S.MacroSword),
        tostring(S.MacroGun), tostring(S.MacroM1), tostring(S.MacroOrder), tostring(S.MacroKeysMelee),
        tostring(S.MacroKeysFruit), tostring(S.MacroKeysSword), tostring(S.MacroKeysGun), tostring(S.GunHold),
    }, ",")
    if sig ~= MACRO.sig then
        MACRO.sig = sig
        MACRO.build()
    end
    local n = #MACRO.seq
    if n == 0 then return end

    MACRO.idx = MACRO.idx % n + 1
    local a = MACRO.seq[MACRO.idx]
    MACRO.curKind = a.kind
    MACRO.nextAt = now + math.max(tonumber(S.MacroDelay) or 0.35, 0.1)

    local tool = CMB.equipType(a.kind)
    if not tool then
        U.logEvery("mac2" .. a.kind, 6, "Macro: không thấy tool loại '" .. a.kind .. "' (bỏ qua nhóm này)")
        MACRO.skipKind(a.kind)
        return
    end
    if a.act == "equip" then
        if tool.Parent == LP.Character then
            MACRO.nextAt = now               -- already in hand: no wait
        else
            MACRO.nextAt = now + 0.25        -- let the equip finish before pressing anything
        end
        return
    end
    if tool.Parent ~= LP.Character then      -- not in hand yet: retry this step
        MACRO.idx = MACRO.idx - 1
        MACRO.nextAt = now + 0.2
        return
    end

    if a.act == "hold" then
        local hm = AIM.modelOf(AIM.target)
        local hp = hm and AIM.partOf(hm) or nil
        local dur = tonumber(S.GunHoldTime) or 1.5
        if hp then AIM.aimCast(hp, dur) end
        CMB.macroHolding = true
        CMB.holdFire(true)
        MACRO.holdUntil = now + dur
        MACRO.nextAt = MACRO.holdUntil
        return
    end

    if a.act == "skill" then
        local kname = tostring(a.key and a.key.Name or a.key)
        local dk = tostring(tool.Name) .. "|" .. kname
        MACRO.dead = MACRO.dead or {}
        if (MACRO.dead[dk] or 0) > now then
            MACRO.nextAt = now               -- learned: this tool has no such skill, go straight on
            return
        end
        local before = AIM.aimCalls
        local pressed = AIM.skillReady(a.key)
        if pressed and S.MacroAdaptive ~= false and AIM.magicHooked then
            MACRO.pending = {calls = before, at = now, key = kname, dk = dk}
            MACRO.nextAt = now + math.max(tonumber(S.MacroCheck) or 0.15, 0.08)
        end
    else
        local m = AIM.modelOf(AIM.target)
        local part = m and AIM.partOf(m) or nil
        if part then AIM.aimCast(part, 0.3) end
        CMB.attack()
        if S.FastHit and m and part then AIM.fastHit(m, part) end
    end
end

-- ===== FARM: weapon type + attacking from above =====
-- equip the chosen kind (Tool.ToolTip: Melee / Blox Fruit / Sword / Gun); a fruit also presses its skill keys
function T.farmWeapon(model)
    local kind = S.FarmWeapon or "Melee"
    local ch = LP.Character
    local tool = ch and ch:FindFirstChildOfClass("Tool")
    local tip = ""
    if tool then
        local okT, v = pcall(function() return tool.ToolTip end)
        if okT and v then tip = tostring(v) end
    end
    if not tool or tip ~= kind then
        if CMB.vt - (T.farmEquipAt or -999) > 1.2 then
            T.farmEquipAt = CMB.vt
            pcall(CMB.equipType, kind)
        end
        return
    end
    if kind == "Blox Fruit" and S.FarmUseSkills ~= false and CMB.vt - (T.farmSkillAt or -999) > 1.1 then
        T.farmSkillAt = CMB.vt
        local keys = string.upper(tostring(S.FarmSkillKeys or "ZXCV"))
        T.farmSkillIdx = ((T.farmSkillIdx or 0) % #keys) + 1
        local kc = U.keyCode(string.sub(keys, T.farmSkillIdx, T.farmSkillIdx))
        if kc and model then
            AIM.target = model
            AIM.refreshHookCache()
            pcall(AIM.skillReady, kc)
        end
    end
end

-- shared by T.farmStep and T.levelStep: go above the monster, keep above it, attack with the chosen weapon
function T.farmAttack(model, tr, root)
    T.nocAt = os.clock()        -- non-colliding for the next 0.6 s (see the Stepped hook at the end of the file)
    local kind = S.FarmWeapon or "Melee"
    T.farmWeapon(model)
    local h = tonumber(S.FarmHeight) or 6
    if S.FarmOverhead ~= false then
        local goal = tr.Position + Vector3.new(0, h, 0)
        if (root.Position - goal).Magnitude > 14 then
            CMB.startFly(tr, h)                      -- (re)targets the flight in progress
            return false
        end
        CMB.fly = nil
        CMB.hoverAbove(tr, h)
        if S.BringMob ~= false then pcall(T.bringMobs, model, tr) end
    else
        local d = U.flat(root.Position, tr.Position)
        if d > 6 then
            if not CMB.engage(tr) then return false end
        elseif d > 0.1 then
            CMB.faceTo(tr.Position)
        end
    end
    if kind == "Gun" then
        CMB.holdFire(true)                           -- guns fire while the button is held (released by CMB.holdWatch)
    else
        CMB.attack()
    end
    if S.FastHit then AIM.fastHit(model, tr) end
    return true
end

-- ===== hold-to-fire (a gun that keeps shooting while the button stays down) =====
-- Mouse button down at the screen centre through VirtualInputManager; without it, Tool:Activate()
-- is repeated every 0.05 s. Always released by: the macro / aura that started it, CMB.holdWatch
-- (4 s safety), or unload.
CMB.holdOn = false
CMB.holdViaMouse = false
CMB.holdMax = 0
CMB.macroHolding = false

function CMB.holdFire(on)
    local cam = WS.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    if on then
        CMB.holdMax = CMB.vt + 4
        if CMB.holdOn then return end
        CMB.holdOn = true
        CMB.holdViaMouse = false
        if VIM then
            CMB.holdViaMouse = (pcall(function() VIM:SendMouseButtonEvent(vp.X * 0.5, vp.Y * 0.5, 0, true, game, 0) end))
        end
    else
        if not CMB.holdOn then return end
        CMB.holdOn = false
        if CMB.holdViaMouse and VIM then
            pcall(function() VIM:SendMouseButtonEvent(vp.X * 0.5, vp.Y * 0.5, 0, false, game, 0) end)
        end
        CMB.holdViaMouse = false
    end
end

-- ===== shared helpers (kept after the Christmas page was removed) =====
function T.evtPatterns(csv)
    local list = {}
    for w in string.gmatch(string.lower(tostring(csv or "")), "[^,%s]+") do list[#list + 1] = w end
    return list
end

function T.evtMatch(name, list)
    local n = string.lower(tostring(name))
    for i = 1, #list do
        if string.find(n, list[i], 1, true) then return true end
    end
    return false
end

-- spatial query: cheap even on the huge map
function T.evtParts(center, radius)
    local ok, parts = pcall(function()
        local params = OverlapParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = LP.Character and {LP.Character} or {}
        params.MaxParts = 500
        return WS:GetPartBoundsInRadius(center, radius, params)
    end)
    if ok and parts then return parts end
    return {}
end


-- first visible TextLabel in PlayerGui that contains one of the (lowercase) needles
function T.evtGuiText(needles)
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    if not pg then return nil end
    local okD, list = pcall(function() return pg:GetDescendants() end)
    if not okD then return nil end
    for i = 1, #list do
        local o = list[i]
        if o:IsA("TextLabel") and o.Visible and not (T.ownGui and o:IsDescendantOf(T.ownGui)) then
            local okT, txt = pcall(function() return o.Text end)
            if okT and type(txt) == "string" and #txt > 6 and #txt < 200 then
                local low = string.lower(txt)
                for j = 1, #needles do
                    if string.find(low, needles[j], 1, true) then return txt end
                end
            end
        end
    end
    return nil
end

-- click a visible dialog BUTTON whose text contains one of the phrases
function T.evtClickDialog(phrases)
    if #phrases == 0 then return false end
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    if not pg then return false end
    local okD, list = pcall(function() return pg:GetDescendants() end)
    if not okD then return false end
    for i = 1, #list do
        local o = list[i]
        if (o:IsA("TextButton") or o:IsA("ImageButton")) and o.Visible and not (T.ownGui and o:IsDescendantOf(T.ownGui)) then
            local okT, txt = pcall(function() return o:IsA("TextButton") and o.Text or "" end)
            local low = string.lower(okT and tostring(txt) or "")
            for j = 1, #phrases do
                if low ~= "" and string.find(low, phrases[j], 1, true) then
                    local fired = false
                    if type(firesignal) == "function" then
                        fired = pcall(firesignal, o.MouseButton1Click) or pcall(firesignal, o.Activated)
                    end
                    if not fired and type(getconnections) == "function" then
                        pcall(function()
                            for _, c in ipairs(getconnections(o.MouseButton1Click)) do c:Fire() end
                        end)
                    end
                    return true, txt
                end
            end
        end
    end
    return false
end

-- Banana's direct hit: RegisterAttack(0.1) + RegisterHit(head, {{enemy, head}}) and LeftClickRemote for fruit / gun M1.
function T.bnHit(model, part)
    local now = os.clock()
    if now - (T.bnHitAt or -999) < 0.09 then return false end
    T.bnHitAt = now
    local root = U.hrp()
    local en = WS:FindFirstChild("Enemies")
    if not root or not en then return false end
    local range = math.min(tonumber(S.AuraRange) or 26, 60)
    local targets, main = {}, nil
    for _, m in ipairs(en:GetChildren()) do
        local hum, r, head = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart"), m:FindFirstChild("Head")
        if hum and hum.Health > 0 and r and head and (r.Position - root.Position).Magnitude <= range and not m:GetAttribute("IsBoat") then
            targets[#targets + 1] = {m, head}
            main = head
            if #targets >= 12 then break end
        end
    end
    if model then
        local head = model:FindFirstChild("Head") or part
        if head then main = main or head end
    end
    if not main then return false end
    local tool = LP.Character and LP.Character:FindFirstChildOfClass("Tool")
    local lc = tool and tool:FindFirstChild("LeftClickRemote")
    if lc then
        for i, t in ipairs(targets) do
            local r = t[1]:FindFirstChild("HumanoidRootPart")
            if r then pcall(function() lc:FireServer((r.Position - root.Position).Unit, i) end) end
        end
        return #targets > 0
    end
    local net = game:GetService("ReplicatedStorage"):FindFirstChild("Modules")
    net = net and net:FindFirstChild("Net")
    local atk = net and net:FindFirstChild("RE/RegisterAttack")
    local hit = net and net:FindFirstChild("RE/RegisterHit")
    if not (atk and hit) then
        U.logEvery("bn0", 10, "[BANANA-HIT] không thấy ReplicatedStorage.Modules.Net RE/RegisterAttack hoặc RE/RegisterHit")
        return false
    end
    local ok = pcall(function()
        atk:FireServer(0.1)
        hit:FireServer(main, #targets > 0 and targets or {{model, main}})
    end)
    U.logEvery("bn1", 6, "[BANANA-HIT] " .. (ok and "đã gửi" or "lỗi") .. " · " .. tostring(#targets) .. " mục tiêu")
    return ok
end

-- Banana "Bring Mob": pull the monsters of the same name onto the one being hit so one swing hits them all
function T.bringMobs(model, tr)
    if S.BringMob == false or not model or not tr then return end
    local now = os.clock()
    if now - (T.bringAt or -999) < 0.12 then return end
    T.bringAt = now
    local en = WS:FindFirstChild("Enemies")
    local root = U.hrp()
    if not en or not root then return end
    pcall(function()
        if type(sethiddenproperty) == "function" then sethiddenproperty(LP, "SimulationRadius", math.huge) end
    end)
    local hum0 = model:FindFirstChildOfClass("Humanoid")
    if hum0 then pcall(function() hum0.WalkSpeed = 0 end) end
    local n = 0
    for _, m in ipairs(en:GetChildren()) do
        if m ~= model and m.Name == model.Name then
            local hum, r = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
            if hum and r and hum.Health > 0 and (r.Position - root.Position).Magnitude <= 350 and (r.Position - tr.Position).Magnitude > 3 then
                pcall(function()
                    r.CanCollide = false
                    local head = m:FindFirstChild("Head")
                    if head then head.CanCollide = false end
                    hum.WalkSpeed = 0
                    r.Size = Vector3.new(50, 50, 50)
                    r.CFrame = tr.CFrame
                end)
                n = n + 1
                if n >= 8 then break end
            end
        end
    end
end

function CMB.holdWatch()
    if not CMB.holdOn then return end
    if CMB.vt > CMB.holdMax then
        CMB.macroHolding, T.auraHolding = false, false
        CMB.holdFire(false)
        return
    end
    if T.auraHolding and not S.KillAura then
        T.auraHolding = false
        CMB.holdFire(false)
        return
    end
    if CMB.macroHolding and not S.MacroOn then
        CMB.macroHolding = false
        CMB.holdFire(false)
        return
    end
    if not CMB.holdViaMouse then CMB.attack(0.05) end
end

--==================== FAST ATTACK / FRUIT M1 ====================
-- Clicks the chosen weapon type at a fixed rate with the camera on the target. The real limit is the
-- game's own cooldown for that tool; this does not call any game attack remote.
local FAST = {nextAt = 0, equipAt = 0}

function FAST.step()
    if not S.FastAttack then return end
    local now = CMB.vt
    local rate = math.max(tonumber(S.FastRate) or 0.08, 0.03)
    if now < FAST.nextAt then return end
    FAST.nextAt = now + rate
    if T.fleeing then return end

    local root = U.hrp()
    local tr = T.targetRoot(AIM.target)
    if not root or not tr then
        U.logEvery("fast0", 5, "Fast Attack: chưa có mục tiêu (" .. tostring(S.AimTarget) .. ")")
        return
    end
    if (root.Position - tr.Position).Magnitude > (tonumber(S.FastRange) or 60) then
        AIM.chase(now)                   -- no-op unless "bay tới địch" is on and Farm/Bounty are off
        return
    end

    if now - FAST.equipAt > 0.6 then
        FAST.equipAt = now
        CMB.equipType(S.FastWeapon or "Blox Fruit")
    end
    local held = LP.Character and LP.Character:FindFirstChildOfClass("Tool")
    if not held then
        U.logEvery("fast1", 5, "Fast Attack: không cầm tool loại '" .. tostring(S.FastWeapon) .. "'")
        return
    end
    if S.FastAim then
        local m = AIM.modelOf(AIM.target)
        local part = m and AIM.partOf(m) or nil
        if part then AIM.aimCast(part, 0.2) end
    end
    CMB.attack(rate)
end

U.addConn(RunService.Heartbeat:Connect(function()
    if Running and S.FastAttack then
        local ok, err = pcall(FAST.step)
        if not ok then U.logEvery("fastE", 5, "Fast Attack lỗi: " .. tostring(err)) end
    end
end))

--==================== UI ====================
-- v3.4 theme: ink background, hairline strokes, a single periwinkle accent.
local BG     = Color3.fromRGB(13, 14, 19)
local SIDE   = Color3.fromRGB(16, 17, 23)
local FIELD  = Color3.fromRGB(27, 29, 39)
local CARD   = Color3.fromRGB(20, 22, 30)
local CARD2  = Color3.fromRGB(31, 33, 45)
local HOVER  = Color3.fromRGB(42, 45, 60)
local TEXT   = Color3.fromRGB(233, 236, 245)
local DIM    = Color3.fromRGB(123, 130, 150)
local LINE   = Color3.fromRGB(37, 40, 54)
local ACCENT = Color3.fromRGB(124, 140, 255)
local RED    = Color3.fromRGB(255, 77, 94)
local GREEN  = Color3.fromRGB(58, 214, 156)
local BLUE   = Color3.fromRGB(96, 178, 255)

local UI = {}
UI.pages = {}
UI.tabs = {}
UI.tabLines = {}
UI.rows = {}
UI.ctl = {}                 -- named controls, so key binds / floating buttons can drive them
UI.floats = {}
UI.groups = {}
UI.refreshDirty = false
UI.W, UI.H = 560, 364
UI.query = ""
UI.current = "INFO"
UI.syncFloats = function() end

local logLabel, infoLabel, nearLabel   -- created by the INFO page

-- [FIX v2.4] khai báo sớm để selectTab dùng được (tránh biến thành global)
local PF = {}
local lastStatus, updateStatus   -- forward declared: the self-test button calls updateStatus
PF.enabled = true
PF.lastLog = -999
PF.na = 0
PF.total = 0

local function mk(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do
        pcall(function() o[k] = v end)
    end
    if parent then o.Parent = parent end
    return o
end

local function corner(parent, r)
    return mk("UICorner", {CornerRadius = UDim.new(0, r or 8)}, parent)
end

-- ==== ICONS (thin vector strokes) ====================
-- Roblox cannot display .svg files, so every icon is drawn from stroke primitives on a 24x24
-- grid (round-cap lines, circles, rounded rectangles) in the style of Lucide / Feather line icons.
local ICON = {}

function ICON.bez(x0, y0, cx, cy, x1, y1)
    local pts = {}
    for i = 0, 10 do
        local t = i / 10
        local a, b, c = (1 - t) * (1 - t), 2 * (1 - t) * t, t * t
        pts[#pts + 1] = a * x0 + b * cx + c * x1
        pts[#pts + 1] = a * y0 + b * cy + c * y1
    end
    return pts
end

function ICON.arc(cx, cy, r, a0, a1)
    local pts = {}
    local n = math.max(6, math.floor(math.abs(a1 - a0) / 15))
    for i = 0, n do
        local a = math.rad(a0 + (a1 - a0) * i / n)
        pts[#pts + 1] = cx + r * math.cos(a)
        pts[#pts + 1] = cy + r * math.sin(a)
    end
    return pts
end

do
    local function L(x1, y1, x2, y2) return {"L", x1, y1, x2, y2} end          -- line / dot
    local function PL(...) return {"P", {...}} end                              -- open polyline
    local function PG(...) return {"G", {...}} end                              -- closed polygon
    local function CI(cx, cy, r) return {"C", cx, cy, r} end                    -- circle outline
    local function RE(x, y, w, h, r) return {"R", x, y, w, h, r} end            -- rounded rect outline
    local function AR(cx, cy, r, a0, a1) return {"P", ICON.arc(cx, cy, r, a0, a1)} end
    local function BZ(x0, y0, cx, cy, x1, y1) return {"P", ICON.bez(x0, y0, cx, cy, x1, y1)} end

    ICON.defs = {
        info      = {CI(12, 12, 9), L(12, 11, 12, 16.5), L(12, 7.6, 12, 7.6)},
        sliders   = {L(3, 7, 6.8, 7), L(11.2, 7, 21, 7), L(3, 17, 12.8, 17), L(17.2, 17, 21, 17), CI(9, 7, 2.2), CI(15, 17, 2.2)},
        crosshair = {CI(12, 12, 7.5), L(12, 2.5, 12, 7), L(12, 17, 12, 21.5), L(2.5, 12, 7, 12), L(17, 12, 21.5, 12), L(12, 12, 12, 12)},
        eye       = {BZ(2, 12, 12, 3, 22, 12), BZ(22, 12, 12, 21, 2, 12), CI(12, 12, 3)},
        list      = {L(9, 6, 21, 6), L(9, 12, 21, 12), L(9, 18, 21, 18), L(3.8, 6, 3.8, 6), L(3.8, 12, 3.8, 12), L(3.8, 18, 3.8, 18)},
        keyboard  = {RE(2, 6, 20, 12, 3), L(6, 10, 6, 10), L(10, 10, 10, 10), L(14, 10, 14, 10), L(18, 10, 18, 10), L(7.5, 14, 16.5, 14)},
        sprout    = {L(12, 21, 12, 11), BZ(12, 14, 4.5, 14, 5, 6.5), BZ(5, 6.5, 12.5, 6.5, 12, 14),
                     BZ(12, 11, 19.5, 11, 19, 4.5), BZ(19, 4.5, 12, 4.5, 12, 11)},
        target    = {CI(12, 12, 9), CI(12, 12, 5), L(12, 12, 12, 12)},
        sparkle   = {PG(12, 3, 14.3, 9.7, 21, 12, 14.3, 14.3, 12, 21, 9.7, 14.3, 3, 12, 9.7, 9.7)},
        users     = {CI(9, 8, 3.4), AR(9, 21, 6.5, 180, 360), CI(17.5, 9, 2.6), AR(17.5, 20, 4, 215, 325)},
        user      = {CI(12, 8, 4), AR(12, 22, 8, 180, 360)},
        search    = {CI(10.5, 10.5, 6.5), L(15.3, 15.3, 20.5, 20.5)},
        chevdown  = {PL(6, 9.5, 12, 15.5, 18, 9.5)},
        chevup    = {PL(6, 14.5, 12, 8.5, 18, 14.5)},
        chevright = {PL(9.5, 6, 15.5, 12, 9.5, 18)},
        x         = {L(6, 6, 18, 18), L(18, 6, 6, 18)},
        minus     = {L(6, 12, 18, 12)},
        plus      = {L(12, 6, 12, 18), L(6, 12, 18, 12)},
        square    = {RE(6, 6, 12, 12, 2.5)},
        check     = {PL(5, 12.5, 10, 17.5, 19, 7)},
        scan      = {PL(3.5, 8, 3.5, 3.5, 8, 3.5), PL(16, 3.5, 20.5, 3.5, 20.5, 8), PL(20.5, 16, 20.5, 20.5, 16, 20.5),
                     PL(8, 20.5, 3.5, 20.5, 3.5, 16), CI(12, 12, 3)},
        nav       = {PG(12, 3, 20, 20.5, 12, 16, 4, 20.5)},
        bolt      = {PG(13, 2.5, 4.5, 13.5, 11, 13.5, 10, 21.5, 19.5, 10.5, 13, 10.5)},
        play      = {PG(7, 4.5, 19, 12, 7, 19.5)},
        snow      = {L(12, 3, 12, 21), L(4.2, 7.5, 19.8, 16.5), L(4.2, 16.5, 19.8, 7.5), L(9.6, 4.6, 12, 6.8), L(14.4, 4.6, 12, 6.8), L(9.6, 19.4, 12, 17.2), L(14.4, 19.4, 12, 17.2), CI(12, 12, 1.6)},
    }
end

-- flatten a definition into plain data (used by the renderer and by offline previews)
function ICON.flatten(name)
    local def = ICON.defs[name] or ICON.defs.info
    local lines, circles, rects = {}, {}, {}
    for i = 1, #def do
        local d = def[i]
        local k = d[1]
        if k == "L" then
            lines[#lines + 1] = {d[2], d[3], d[4], d[5]}
        elseif k == "P" or k == "G" then
            local p = d[2]
            for j = 1, #p - 3, 2 do
                lines[#lines + 1] = {p[j], p[j + 1], p[j + 2], p[j + 3]}
            end
            if k == "G" and #p >= 6 then
                lines[#lines + 1] = {p[#p - 1], p[#p], p[1], p[2]}
            end
        elseif k == "C" then
            circles[#circles + 1] = {d[2], d[3], d[4]}
        elseif k == "R" then
            rects[#rects + 1] = {d[2], d[3], d[4], d[5], d[6]}
        end
    end
    return lines, circles, rects
end

-- build an icon inside `parent` (size in pixels); returns {frame = Frame, set = function(color)}
function ICON.make(name, parent, size, color, thick)
    local lines, circles, rects = ICON.flatten(name)
    local k = size / 24
    local th = thick or math.max(1.15, 1.6 * k)
    local box = mk("Frame", {
        Size = UDim2.new(0, size, 0, size),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, parent)
    local fills, strokes = {}, {}
    for i = 1, #lines do
        local l = lines[i]
        local dx, dy = (l[3] - l[1]) * k, (l[4] - l[2]) * k
        local len = math.sqrt(dx * dx + dy * dy)
        local f = mk("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new((l[1] + l[3]) / 48, 0, (l[2] + l[4]) / 48, 0),
            Size = UDim2.new((len + th) / size, 0, th / size, 0),
            Rotation = math.deg((math.atan2 or math.atan)(dy, dx)),
            BackgroundColor3 = color,
            BorderSizePixel = 0,
        }, box)
        mk("UICorner", {CornerRadius = UDim.new(0.5, 0)}, f)
        fills[#fills + 1] = f
    end
    for i = 1, #circles do
        local c = circles[i]
        local f = mk("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(c[1] / 24, 0, c[2] / 24, 0),
            Size = UDim2.new(c[3] / 12, 0, c[3] / 12, 0),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
        }, box)
        mk("UICorner", {CornerRadius = UDim.new(0.5, 0)}, f)
        strokes[#strokes + 1] = mk("UIStroke", {Color = color, Thickness = th}, f)
    end
    for i = 1, #rects do
        local r = rects[i]
        local f = mk("Frame", {
            Position = UDim2.new(r[1] / 24, 0, r[2] / 24, 0),
            Size = UDim2.new(r[3] / 24, 0, r[4] / 24, 0),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
        }, box)
        mk("UICorner", {CornerRadius = UDim.new(math.min(0.5, r[5] / math.min(r[3], r[4])), 0)}, f)
        strokes[#strokes + 1] = mk("UIStroke", {Color = color, Thickness = th}, f)
    end
    return {
        frame = box,
        set = function(c)
            for i = 1, #fills do fills[i].BackgroundColor3 = c end
            for i = 1, #strokes do strokes[i].Color = c end
        end,
    }
end


local gui = Instance.new("ScreenGui")
T.ownGui = gui
gui.Name = "HQ_BF_MENU"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 999
do
    local ok = pcall(function() gui.Parent = game:GetService("CoreGui") end)
    if not ok then pcall(function() gui.Parent = LP:WaitForChild("PlayerGui") end) end
end

-- FOV circle: centre of the screen, radius = S.FovSize in PIXELS (same centre / radius AIM.inFov uses)
local fovCircle = mk("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0.5, 0, 0.5, 0),
    Size = UDim2.new(0, 360, 0, 360),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 5,
}, gui)
corner(fovCircle, 1000)
local fovStroke = mk("UIStroke", {Color = Color3.fromRGB(255, 255, 255), Thickness = 1.5, Transparency = 0.1}, fovCircle)

function UI.updateFov()
    local show = S.FovCircle and true or false
    fovCircle.Visible = show
    if show then
        local r = math.clamp(tonumber(S.FovSize) or 180, 20, 1500)
        fovCircle.Size = UDim2.new(0, 2 * r, 0, 2 * r)
        fovStroke.Color = S.FovLimit and ACCENT or Color3.fromRGB(255, 255, 255)
    end
end

-- Screen-space ESP: boxes / names / HP / tracers / off-screen arrows drawn in our own ScreenGui.
-- Does not depend on anything inside the game's tree (the game cannot remove it).
local ESPX = {recs = {}, last = {}, frame = 0, active = false}
local espLayer = mk("Frame", {
    Name = "HQ_ESP_LAYER",
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Active = false,
    ZIndex = 1,
}, gui)
local ESP_PARTS = {"box", "name", "barBg", "tracer", "arrow"}
local ESP_RED, ESP_BLUE, ESP_GREY = Color3.fromRGB(255, 70, 70), Color3.fromRGB(90, 180, 255), Color3.fromRGB(170, 170, 170)

local function espRec(plr)
    local r = ESPX.recs[plr]
    if r then return r end
    r = {}
    r.box = mk("Frame", {BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 2}, espLayer)
    r.stroke = mk("UIStroke", {Color = ESP_RED, Thickness = 1.5}, r.box)
    r.name = mk("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(0, 190, 0, 14), AnchorPoint = Vector2.new(0.5, 1),
        TextSize = 11, Font = Enum.Font.GothamBold, TextStrokeTransparency = 0.35,
        Visible = false, ZIndex = 3,
    }, espLayer)
    r.barBg = mk("Frame", {BackgroundColor3 = Color3.fromRGB(20, 20, 24), BorderSizePixel = 0, Visible = false, ZIndex = 2}, espLayer)
    r.barFill = mk("Frame", {
        AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = GREEN, BorderSizePixel = 0, ZIndex = 3,
    }, r.barBg)
    r.tracer = mk("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, Visible = false, ZIndex = 2}, espLayer)
    r.arrow = mk("TextLabel", {
        BackgroundTransparency = 1, Size = UDim2.new(0, 190, 0, 26), AnchorPoint = Vector2.new(0.5, 0.5),
        TextSize = 12, Font = Enum.Font.GothamBold, TextStrokeTransparency = 0.3,
        Visible = false, ZIndex = 3,
    }, espLayer)
    ESPX.recs[plr] = r
    return r
end

function ESPX.drop(plr)
    local r = ESPX.recs[plr]
    if r then
        for i = 1, #ESP_PARTS do
            local o = r[ESP_PARTS[i]]
            pcall(function() o:Destroy() end)
        end
        ESPX.recs[plr] = nil
    end
    ESPX.last[plr] = nil
end

function ESPX.clear()
    local keys = {}
    for p in pairs(ESPX.recs) do keys[#keys + 1] = p end
    for i = 1, #keys do ESPX.drop(keys[i]) end
end

local function espLine(frame, x1, y1, x2, y2, color)
    local dx, dy = x2 - x1, y2 - y1
    frame.Size = UDim2.new(0, math.sqrt(dx * dx + dy * dy), 0, 1.5)
    frame.Position = UDim2.new(0, (x1 + x2) * 0.5, 0, (y1 + y2) * 0.5)
    frame.Rotation = math.deg(math.atan2(dy, dx))
    frame.BackgroundColor3 = color
end

function ESPX.step()
    local cam = WS.CurrentCamera
    if not cam then return end
    local vp = cam.ViewportSize
    local cx, cy = vp.X * 0.5, vp.Y * 0.5
    local myRoot = U.hrp()
    local myPos = myRoot and myRoot.Position or nil
    local range = tonumber(S.EspRange) or 2500
    local now = os.clock()
    local list = Players:GetPlayers()

    for i = 1, #list do
        local plr = list[i]
        if plr ~= LP then
            local rec = espRec(plr)
            local ch = plr.Character
            local root = ch and U.rootOf(ch)
            local hum = ch and ch:FindFirstChildOfClass("Humanoid")
            local pos, live
            if root and hum and hum.Health > 0 then
                pos, live = root.Position, true
                ESPX.last[plr] = {pos = pos, t = now}
            elseif S.EspLastSeen then
                local l = ESPX.last[plr]
                if l and now - l.t < 600 then pos, live = l.pos, false end
            end

            local dist = (pos and myPos) and (myPos - pos).Magnitude or 0
            if not pos or dist > range then
                for k = 1, #ESP_PARTS do rec[ESP_PARTS[k]].Visible = false end
            else
                local col = (not live) and ESP_GREY or (FR.enemy(plr) and ESP_RED or ESP_BLUE)
                local f = FR.of(plr)
                local tag = (f == "Marine" and "M") or (f == "Pirate" and "P") or "?"
                local label = plr.Name .. "  " .. tostring(math.floor(dist)) .. "m  [" .. tag .. "]"
                if not live then label = label .. "  (vị trí cuối)" end

                local sp, onScr = cam:WorldToViewportPoint(pos)
                local onScreen = onScr and sp.Z > 0

                if onScreen then
                    local top = cam:WorldToViewportPoint(pos + Vector3.new(0, 3, 0))
                    local bot = cam:WorldToViewportPoint(pos - Vector3.new(0, 3.5, 0))
                    local h = math.clamp(math.abs(bot.Y - top.Y), 10, 700)
                    local w = h * 0.55

                    local showBox = S.EspBox and live
                    rec.box.Visible = showBox and true or false
                    if showBox then
                        rec.box.Size = UDim2.new(0, w, 0, h)
                        rec.box.Position = UDim2.new(0, sp.X - w * 0.5, 0, (top.Y + bot.Y) * 0.5 - h * 0.5)
                        rec.stroke.Color = col
                    end

                    if S.EspNames then
                        rec.name.Visible = true
                        rec.name.Text = label
                        rec.name.TextColor3 = col
                        rec.name.Position = UDim2.new(0, sp.X, 0, top.Y - 3)
                    else
                        rec.name.Visible = false
                    end

                    local showBar = S.EspHpBar and live and hum and hum.MaxHealth > 0
                    rec.barBg.Visible = showBar and true or false
                    if showBar then
                        local pct = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
                        rec.barBg.Size = UDim2.new(0, 3, 0, h)
                        rec.barBg.Position = UDim2.new(0, sp.X - w * 0.5 - 6, 0, top.Y)
                        rec.barFill.Size = UDim2.new(1, 0, pct, 0)
                        rec.barFill.BackgroundColor3 = (pct < 0.3) and ESP_RED or GREEN
                    end

                    if S.EspTracers then
                        espLine(rec.tracer, cx, vp.Y, sp.X, bot.Y, col)
                        rec.tracer.Visible = true
                    else
                        rec.tracer.Visible = false
                    end
                    rec.arrow.Visible = false
                else
                    rec.box.Visible = false
                    rec.name.Visible = false
                    rec.barBg.Visible = false
                    rec.tracer.Visible = false
                    if S.EspOffscreen then
                        local dx, dy = sp.X - cx, sp.Y - cy
                        if sp.Z < 0 then dx, dy = -dx, -dy end          -- behind the camera: mirror
                        local ax, ay = math.abs(dx), math.abs(dy)
                        if ax < 1e-3 and ay < 1e-3 then dy, ay = 1, 1 end
                        local tx = (ax > 1e-3) and ((cx - 60) / ax) or math.huge
                        local ty = (ay > 1e-3) and ((cy - 40) / ay) or math.huge
                        local t = math.min(tx, ty)
                        rec.arrow.Position = UDim2.new(0, cx + dx * t, 0, cy + dy * t)
                        local g = (ax > ay) and ((dx > 0) and ">>" or "<<") or ((dy > 0) and "v" or "^")
                        rec.arrow.Text = g .. "  " .. label
                        rec.arrow.TextColor3 = col
                        rec.arrow.Visible = true
                    else
                        rec.arrow.Visible = false
                    end
                end
            end
        end
    end
end

U.addConn(RunService.RenderStepped:Connect(function()
    if not Running then return end
    if not S.EspPlayers then
        if ESPX.active then
            ESPX.active = false
            ESPX.clear()
        end
        return
    end
    ESPX.active = true
    ESPX.frame = ESPX.frame + 1
    if PERF.level >= 2 and ESPX.frame % 2 == 0 then return end   -- lag governor
    local ok, err = pcall(ESPX.step)
    if not ok then U.logEvery("espx", 5, "ESP lỗi: " .. tostring(err)) end
end))


--------------------------------------------------------------- window
local vpInit = (WS.CurrentCamera and WS.CurrentCamera.ViewportSize) or Vector2.new(1280, 720)
UI.W, UI.H, UI.HEADER = 560, 364, 50
UI.baseScale = math.clamp(math.min(0.82 * vpInit.Y / UI.H, 0.62 * vpInit.X / UI.W), 0.5, 1.15)
UI.tabFx = {}

local main = mk("Frame", {
    Size = UDim2.new(0, UI.W, 0, UI.H),
    Position = UDim2.new(0.5, -UI.W * UI.baseScale * 0.5, 0.5, -UI.H * UI.baseScale * 0.5),
    BackgroundColor3 = BG,
    BackgroundTransparency = 0.02,
    BorderSizePixel = 0,
    ClipsDescendants = true,
}, gui)
corner(main, 16)
mk("UIStroke", {Color = LINE, Thickness = 1}, main)
UI.scale = mk("UIScale", {Scale = UI.baseScale}, main)

do  -- soft accent glow behind the header
    local glow = mk("Frame", {
        Size = UDim2.new(1, 0, 0, 120),
        BackgroundColor3 = ACCENT,
        BackgroundTransparency = 0.86,
        BorderSizePixel = 0,
    }, main)
    mk("UIGradient", {
        Rotation = 90,
        Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1)}),
    }, glow)
end

--------------------------------------------------------------- header
local header = mk("Frame", {
    Size = UDim2.new(1, 0, 0, UI.HEADER),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
}, main)
local closeBtn, minBtn

do
    local logo = mk("Frame", {
        Size = UDim2.new(0, 32, 0, 32),
        Position = UDim2.new(0, 14, 0, 9),
        BackgroundColor3 = ACCENT,
        BackgroundTransparency = 0.85,
        BorderSizePixel = 0,
    }, header)
    corner(logo, 10)
    mk("UIStroke", {Color = ACCENT, Thickness = 1.2}, logo)
    mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, 0),
        Text = "HQ",
        TextColor3 = ACCENT,
        TextSize = 12,
        Font = Enum.Font.GothamBold,
    }, logo)

    mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(0, 160, 0, 18),
        Position = UDim2.new(0, 54, 0, 8),
        Text = "HQ HUB",
        TextColor3 = TEXT,
        TextSize = 15,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, header)
    mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(0, 230, 0, 13),
        Position = UDim2.new(0, 54, 0, 28),
        Text = "Blox Fruits  ·  Farm  ·  PvP  ·  Macro",
        TextColor3 = DIM,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, header)

    local badges = mk("Frame", {
        AutomaticSize = Enum.AutomaticSize.X,
        Size = UDim2.new(0, 0, 0, 22),
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -124, 0.5, 0),
        BackgroundTransparency = 1,
    }, header)
    mk("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder,
        VerticalAlignment = Enum.VerticalAlignment.Center,
    }, badges)

    local function pill(text, col, order)
        local p = mk("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.X,
            Size = UDim2.new(0, 0, 0, 22),
            BackgroundTransparency = 1,
            Text = text,
            TextColor3 = col,
            TextSize = 10,
            Font = Enum.Font.GothamBold,
            LayoutOrder = order,
        }, badges)
        corner(p, 11)
        mk("UIStroke", {Color = col, Thickness = 1, Transparency = 0.45}, p)
        mk("UIPadding", {PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9)}, p)
        return p
    end
    local seaBadge = pill(string.upper(tostring(SeaName)), RED, 1)
    pill("v5.13.8", DIM, 2)

    task.spawn(function()   -- the map streams in late; retry for ~40s
        for _ = 1, 20 do
            if not Running then return end
            local s = detectSea()
            if s then
                SeaName = s
                seaBadge.Text = string.upper(s)
                return
            end
            task.wait(2)
        end
    end)

    -- window controls: ghost buttons with a vector icon
    local function headerBtn(x, hoverCol)
        local b = mk("TextButton", {
            Size = UDim2.new(0, 30, 0, 30),
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, x, 0, 10),
            BackgroundColor3 = HOVER,
            BackgroundTransparency = 1,
            Text = "",
            AutoButtonColor = false,
            BorderSizePixel = 0,
        }, header)
        corner(b, 9)
        local icons = {}
        local function add(nm)
            local ic = ICON.make(nm, b, 16, DIM)
            ic.frame.AnchorPoint = Vector2.new(0.5, 0.5)
            ic.frame.Position = UDim2.new(0.5, 0, 0.5, 0)
            icons[#icons + 1] = ic
            return ic
        end
        b.MouseEnter:Connect(function()
            pcall(function() TweenService:Create(b, TweenInfo.new(0.1), {BackgroundTransparency = 0.15}):Play() end)
            for i = 1, #icons do icons[i].set(hoverCol or TEXT) end
        end)
        b.MouseLeave:Connect(function()
            pcall(function() TweenService:Create(b, TweenInfo.new(0.1), {BackgroundTransparency = 1}):Play() end)
            for i = 1, #icons do icons[i].set(DIM) end
        end)
        return b, add
    end

    local cb, cAdd = headerBtn(-12, RED)
    cAdd("x")
    closeBtn = cb

    local mb, mAdd = headerBtn(-46)
    mAdd("square")
    mb.MouseButton1Click:Connect(function()
        UI.maxed = not UI.maxed
        UI.scale.Scale = UI.maxed and math.min(UI.baseScale * 1.25, 1.4) or UI.baseScale
    end)

    local nb, nAdd = headerBtn(-80)
    local minusIc = nAdd("minus")
    local plusIc = nAdd("plus")
    plusIc.frame.Visible = false
    minBtn = nb
    UI.setMinimized = function(on)
        minusIc.frame.Visible = not on
        plusIc.frame.Visible = on
    end

    mk("Frame", {
        Size = UDim2.new(1, 0, 0, 1),
        Position = UDim2.new(0, 0, 0, UI.HEADER),
        BackgroundColor3 = LINE,
        BorderSizePixel = 0,
    }, main)
end

--------------------------------------------------------------- sidebar + content
local scroller, statusDot, statusLabel, selectTab
local search

do
    local top = UI.HEADER + 10
    local side = mk("Frame", {
        Size = UDim2.new(0, 150, 1, -(top + 8)),
        Position = UDim2.new(0, 10, 0, top),
        BackgroundTransparency = 1,
    }, main)

    local searchBox = mk("Frame", {
        Size = UDim2.new(1, 0, 0, 32),
        BackgroundColor3 = FIELD,
        BorderSizePixel = 0,
    }, side)
    corner(searchBox, 10)
    local sStroke = mk("UIStroke", {Color = LINE, Thickness = 1}, searchBox)
    local sIc = ICON.make("search", searchBox, 14, DIM)
    sIc.frame.Position = UDim2.new(0, 10, 0.5, -7)
    search = mk("TextBox", {
        Size = UDim2.new(1, -36, 1, 0),
        Position = UDim2.new(0, 30, 0, 0),
        BackgroundTransparency = 1,
        Text = "",
        PlaceholderText = "Search",
        PlaceholderColor3 = DIM,
        TextColor3 = TEXT,
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left,
        BorderSizePixel = 0,
    }, searchBox)
    search.Focused:Connect(function() sStroke.Color = ACCENT; sIc.set(ACCENT) end)
    search.FocusLost:Connect(function() sStroke.Color = LINE; sIc.set(DIM) end)

    local nav = mk("ScrollingFrame", {
        Size = UDim2.new(1, 0, 1, -42),
        Position = UDim2.new(0, 0, 0, 42),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = ACCENT,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, side)
    mk("UIListLayout", {Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder}, nav)

    local content = mk("Frame", {
        Size = UDim2.new(1, -180, 1, -(top + 8)),
        Position = UDim2.new(0, 170, 0, top),
        BackgroundTransparency = 1,
    }, main)

    local statusBar = mk("Frame", {Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1}, content)
    statusDot = mk("Frame", {
        Size = UDim2.new(0, 6, 0, 6),
        Position = UDim2.new(0, 4, 0.5, -3),
        BackgroundColor3 = GREEN,
        BorderSizePixel = 0,
    }, statusBar)
    corner(statusDot, 3)
    statusLabel = mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -20, 1, 0),
        Position = UDim2.new(0, 18, 0, 0),
        Text = "Sẵn sàng",
        TextColor3 = DIM,
        TextSize = 10,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, statusBar)

    scroller = mk("ScrollingFrame", {
        Size = UDim2.new(1, 0, 1, -24),
        Position = UDim2.new(0, 0, 0, 24),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = ACCENT,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, content)
    mk("UIListLayout", {Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder}, scroller)
    mk("UIPadding", {PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 8)}, scroller)

    --------------------------------------------------------------- navigation
    local NAV = {
        {"RAGE",  {{"FARM", "Farm", "sprout"}, {"STACK", "Stack Farm · Raid", "target"}, {"UTIL", "Banana Utils", "sliders"}, {"BOUNTY", "Bounty Hunting", "target"}, {"HAKI", "Haki", "sparkle"},
                   {"PLAYERS", "Players", "users"}, {"PROFILE", "Profile", "user"}}},
        {"LEGIT", {{"INFO", "Information", "info"}, {"GENERAL", "General", "sliders"}, {"AIMBOT", "Combat", "crosshair"},
                   {"ESP", "ESP", "eye"}, {"MACRO", "Macro", "list"}, {"KEYBIND", "Key Bind", "keyboard"}}},
    }

    function UI.refresh()
        local q = string.lower(UI.query or "")
        local pageHas = {}
        for i = 1, #UI.rows do
            local r = UI.rows[i]
            local show
            if q == "" then
                show = true
            elseif r.kind == "section" then
                show = false
            else
                show = string.find(r.text, q, 1, true) ~= nil
            end
            r.row.Visible = show
            if show and q ~= "" then pageHas[r.page] = true end
        end
        for name, pf in pairs(UI.pages) do
            if q == "" then
                pf.Visible = (name == UI.current)
            else
                pf.Visible = pageHas[pf] == true
            end
        end
    end

    -- shared dropdown popup (one at a time), drawn in the ScreenGui so the window cannot clip it
    local popBg = mk("TextButton", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        Visible = false,
        ZIndex = 60,
    }, gui)
    local popFrame = mk("ScrollingFrame", {
        BackgroundColor3 = CARD2,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 61,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = ACCENT,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, gui)
    corner(popFrame, 11)
    mk("UIStroke", {Color = HOVER, Thickness = 1}, popFrame)
    local popScale = mk("UIScale", {Scale = 1}, popFrame)
    mk("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2)}, popFrame)
    mk("UIPadding", {PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5), PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5)}, popFrame)

    function UI.closePopup()
        popBg.Visible = false
        popFrame.Visible = false
        local kids = popFrame:GetChildren()
        for i = 1, #kids do
            if kids[i]:IsA("TextButton") then kids[i]:Destroy() end
        end
    end
    popBg.MouseButton1Click:Connect(UI.closePopup)

    function UI.openPopup(anchor, options, current, onPick)
        UI.closePopup()
        local sc = UI.scale.Scale
        popScale.Scale = sc
        local w = math.max(anchor.AbsoluteSize.X / sc, 120)
        local itemH = 30
        for i = 1, #options do
            local opt = options[i]
            local on = (opt == current)
            local b = mk("TextButton", {
                Size = UDim2.new(1, 0, 0, itemH),
                BackgroundColor3 = ACCENT,
                BackgroundTransparency = on and 0.86 or 1,
                Text = tostring(opt),
                TextColor3 = on and ACCENT or TEXT,
                TextSize = 12,
                Font = Enum.Font.GothamMedium,
                TextXAlignment = Enum.TextXAlignment.Left,
                AutoButtonColor = false,
                BorderSizePixel = 0,
                LayoutOrder = i,
                ZIndex = 62,
            }, popFrame)
            corner(b, 8)
            mk("UIPadding", {PaddingLeft = UDim.new(0, 10)}, b)
            if on then
                local ic = ICON.make("check", b, 14, ACCENT)
                ic.frame.AnchorPoint = Vector2.new(1, 0.5)
                ic.frame.Position = UDim2.new(1, -4, 0.5, 0)
            end
            b.MouseButton1Click:Connect(function()
                UI.closePopup()
                if onPick then pcall(onPick, opt) end
            end)
        end
        local totalH = math.min((#options * (itemH + 2) + 8) * sc, (WS.CurrentCamera and WS.CurrentCamera.ViewportSize.Y or 720) * 0.6)
        local pos = anchor.AbsolutePosition
        local vp = (WS.CurrentCamera and WS.CurrentCamera.ViewportSize) or Vector2.new(1280, 720)
        local y = pos.Y + anchor.AbsoluteSize.Y + 4
        if y + totalH > vp.Y - 6 then y = math.max(pos.Y - totalH - 4, 6) end
        local px = math.clamp(pos.X + anchor.AbsoluteSize.X - w * sc, 4, math.max(vp.X - w * sc - 4, 4))
        local maxH = math.max(vp.Y * 0.6 / sc, 120)
        popFrame.Size = UDim2.new(0, w, 0, math.min(#options * (itemH + 2) + 8, maxH))
        popFrame.Position = UDim2.new(0, px, 0, y)
        popBg.Visible = true
        popFrame.Visible = true
    end

    selectTab = function(name)
        UI.closePopup()
        UI.current = name
        for n, fx in pairs(UI.tabFx) do fx(n == name) end
        scroller.CanvasPosition = Vector2.new(0, 0)
        UI.refresh()
        if name == "PROFILE" and PF.refresh then pcall(PF.refresh) end   -- refresh immediately
    end

    local order = 0
    for g = 1, #NAV do
        order = order + 1
        local group = {buttons = {}, collapsed = false}
        UI.groups[g] = group

        local head = mk("TextButton", {
            Size = UDim2.new(1, 0, 0, 24),
            BackgroundTransparency = 1,
            Text = NAV[g][1],
            TextColor3 = DIM,
            TextSize = 10,
            Font = Enum.Font.GothamBold,
            TextXAlignment = Enum.TextXAlignment.Left,
            AutoButtonColor = false,
            LayoutOrder = order,
        }, nav)
        mk("UIPadding", {PaddingLeft = UDim.new(0, 8)}, head)
        local up = ICON.make("chevup", head, 13, DIM)
        local down = ICON.make("chevdown", head, 13, DIM)
        for _, ic in ipairs({up, down}) do
            ic.frame.AnchorPoint = Vector2.new(1, 0.5)
            ic.frame.Position = UDim2.new(1, -4, 0.5, 0)
        end
        down.frame.Visible = false
        head.MouseButton1Click:Connect(function()
            group.collapsed = not group.collapsed
            up.frame.Visible = not group.collapsed
            down.frame.Visible = group.collapsed
            for i = 1, #group.buttons do group.buttons[i].Visible = not group.collapsed end
        end)

        local items = NAV[g][2]
        for i = 1, #items do
            order = order + 1
            local key, title, iconName = items[i][1], items[i][2], items[i][3]

            local b = mk("TextButton", {
                Size = UDim2.new(1, 0, 0, 34),
                BackgroundColor3 = ACCENT,
                BackgroundTransparency = 1,
                Text = "",
                AutoButtonColor = false,
                BorderSizePixel = 0,
                LayoutOrder = order,
            }, nav)
            corner(b, 10)
            local bar = mk("Frame", {
                Size = UDim2.new(0, 3, 0, 16),
                Position = UDim2.new(0, 0, 0.5, -8),
                BackgroundColor3 = ACCENT,
                BorderSizePixel = 0,
                Visible = false,
            }, b)
            corner(bar, 2)
            local ic = ICON.make(iconName, b, 17, DIM)
            ic.frame.Position = UDim2.new(0, 13, 0.5, -8)
            local lbl = mk("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, -44, 1, 0),
                Position = UDim2.new(0, 39, 0, 0),
                Text = title,
                TextColor3 = DIM,
                TextSize = 12,
                Font = Enum.Font.GothamMedium,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, b)
            UI.tabs[key] = b
            group.buttons[#group.buttons + 1] = b

            local active = false
            UI.tabFx[key] = function(on)
                active = on
                pcall(function()
                    TweenService:Create(b, TweenInfo.new(0.15), {BackgroundTransparency = on and 0.88 or 1}):Play()
                end)
                lbl.TextColor3 = on and TEXT or DIM
                ic.set(on and ACCENT or DIM)
                bar.Visible = on
            end
            b.MouseEnter:Connect(function()
                if not active then b.BackgroundTransparency = 0.94 end
            end)
            b.MouseLeave:Connect(function()
                if not active then b.BackgroundTransparency = 1 end
            end)

            UI.pages[key] = mk("Frame", {
                Size = UDim2.new(1, 0, 0, 0),
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                Visible = false,
                LayoutOrder = order,
            }, scroller)
            mk("UIListLayout", {Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder}, UI.pages[key])

            b.MouseButton1Click:Connect(function()
                search.Text = ""
                UI.query = ""
                selectTab(key)
            end)
        end
    end

    search:GetPropertyChangedSignal("Text"):Connect(function()
        UI.query = search.Text
        UI.refresh()
    end)
end

-- toast: short message at the top of the screen for important events
local toast = mk("TextLabel", {
    AutomaticSize = Enum.AutomaticSize.X,
    Size = UDim2.new(0, 0, 0, 32),
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 56),
    BackgroundColor3 = CARD,
    BackgroundTransparency = 0.04,
    TextColor3 = TEXT,
    TextSize = 12,
    Font = Enum.Font.GothamMedium,
    Text = "",
    Visible = false,
    ZIndex = 50,
}, gui)
corner(toast, 16)
mk("UIPadding", {PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18)}, toast)
local toastStroke = mk("UIStroke", {Color = ACCENT, Thickness = 1, Transparency = 0.3}, toast)

function UI.toast(text, color)
    UI.toastTok = (UI.toastTok or 0) + 1
    local tok = UI.toastTok
    toast.Text = tostring(text)
    toastStroke.Color = color or ACCENT
    toast.Visible = true
    task.delay(2.4, function()
        if UI.toastTok == tok then toast.Visible = false end
    end)
end

--==================== COMPONENTS ====================
--==================== BILINGUAL LABELS (v5.12) ====================
-- Mỗi dòng UI: tên tiếng Anh ở trên, ghi chú tiếng Việt bên dưới. Khoá = nhãn gốc của dòng.
-- Dòng không có trong bảng giữ nguyên nhãn cũ (ví dụ nút đổi chữ lúc chạy).
UI.BI = {
    [ [==[Farm quái]==] ] = {[==[Farming]==], [==[Đánh quái lấy tiền, kinh nghiệm]==]},
    [ [==[Auto Farm (đánh quái lấy tiền)]==] ] = {[==[Auto Farm Mobs]==], [==[Tự đánh quái quanh bạn để lấy tiền và EXP]==]},
    [ [==[Bán kính farm (studs)]==] ] = {[==[Farm Radius (studs)]==], [==[Quái trong bán kính này mới bị đánh]==]},
    [ [==[Tốc độ đánh (giây)]==] ] = {[==[Attack Delay (sec)]==], [==[Thời gian giữa 2 đòn, nhỏ hơn thì đánh nhanh hơn]==]},
    [ [==[Vũ khí cầm khi cày (Farm / Level / Kill Aura)]==] ] = {[==[Farm Weapon]==], [==[Loại vũ khí tự cầm khi cày: Melee, Sword, Gun, Fruit]==]},
    [ [==[Bay trên đầu quái để đánh]==] ] = {[==[Hover Above Mob]==], [==[Bay lơ lửng trên đầu quái để khỏi bị đánh trả]==]},
    [ [==[Bring Mob (gom quái cùng tên về một chỗ rồi đánh)]==] ] = {[==[Bring Mob]==], [==[Gom quái cùng tên về một chỗ rồi đánh một lượt]==]},
    [ [==[Độ cao trên đầu quái (studs)]==] ] = {[==[Hover Height (studs)]==], [==[Cao hơn đầu quái bao nhiêu, bị đánh thì tăng lên]==]},
    [ [==[Cầm trái: bấm cả phím chiêu]==] ] = {[==[Fruit: Use Skill Keys]==], [==[Khi cầm trái thì tự bấm Z X C V F]==]},
    [ [==[Xem quest hiện tại / tiến độ]==] ] = {[==[Show Current Quest]==], [==[In ra quest đang làm và tiến độ giết quái]==]},
    [ [==[Dạy: nhận quest (tự nhận 1 quest ở NPC)]==] ] = {[==[Teach: Take Quest]==], [==[Tự nhận tay 1 quest để script học cách gọi]==]},
    [ [==[Auto Farm Level (quest theo cấp)]==] ] = {[==[Auto Farm Level]==], [==[Tự nhận quest đúng cấp, giết quái, lên level]==]},
    [ [==[Auto Secret (40 quest Update 30 — Sea 1)]==] ] = {[==[Auto Secret Quests]==], [==[Làm 40 quest Update 30 ở Sea 1]==]},
    [ [==[Nhặt · Rương · Chỉ số]==] ] = {[==[Collect · Chest · Stats]==], [==[Nhặt đồ, mở rương, cộng điểm chỉ số]==]},
    [ [==[Auto Collect (nhặt tiền rơi)]==] ] = {[==[Auto Collect]==], [==[Tự nhặt tiền rơi dưới đất]==]},
    [ [==[Auto Chest (đi mở rương)]==] ] = {[==[Auto Chest]==], [==[Tự bay đi mở rương trên bản đồ]==]},
    [ [==[Auto Stats (tự cộng điểm)]==] ] = {[==[Auto Stats]==], [==[Tự cộng điểm vào chỉ số bạn chọn]==]},
    [ [==[Chỉ số: Melee / Sword / Gun / Defense / Blox Fruit]==] ] = {[==[Stat Targets]==], [==[Chọn chỉ số cần cộng: Melee, Sword, Gun, Defense, Fruit]==]},
    [ [==[Di chuyển · Hiệu năng]==] ] = {[==[Movement · Performance]==], [==[Cách bay, TP và giảm lag]==]},
    [ [==[Bay mượt khi TP xa (chống bị kéo về)]==] ] = {[==[Smooth Fly On Far TP]==], [==[Đi xa thì bay từng đoạn để server không kéo bạn về]==]},
    [ [==[Tốc độ bay (studs/giây)]==] ] = {[==[Fly Speed (studs/sec)]==], [==[Bay nhanh chậm thế nào, cao quá dễ bị kéo về]==]},
    [ [==[Độ cao khi bay (studs)]==] ] = {[==[Cruise Altitude (studs)]==], [==[Độ cao khi bay ngang, tránh đâm vào địa hình]==]},
    [ [==[TP thẳng khi gần hơn (studs)]==] ] = {[==[Direct TP Range (studs)]==], [==[Gần hơn mức này thì TP luôn, xa hơn thì bay]==]},
    [ [==[Khoảng cách giữ khi đánh (studs)]==] ] = {[==[Keep Distance (studs)]==], [==[Đứng cách quái bao xa khi đánh]==]},
    [ [==[Giới hạn TP/giây (chống lag)]==] ] = {[==[TP Rate Limit (per sec)]==], [==[Giới hạn số lần TP mỗi giây cho khỏi lag]==]},
    [ [==[Zero velocity khi TP (chống trượt)]==] ] = {[==[Zero Velocity On TP]==], [==[Xoá vận tốc sau khi TP để khỏi trượt]==]},
    [ [==[Săn bounty]==] ] = {[==[Bounty Hunt]==], [==[Săn người chơi để lấy bounty]==]},
    [ [==[Auto Bounty Hunt (săn đúng phe địch)]==] ] = {[==[Auto Bounty Hunt]==], [==[Tự tìm và đánh người chơi phe địch]==]},
    [ [==[Sticky Target (bám dai 5s)]==] ] = {[==[Sticky Target]==], [==[Đã chọn ai thì bám người đó thêm vài giây]==]},
    [ [==[Thời gian bám dai (giây)]==] ] = {[==[Sticky Time (sec)]==], [==[Bám mục tiêu bao nhiêu giây]==]},
    [ [==[Sống sót · Flee · Dodge]==] ] = {[==[Survival · Flee · Dodge]==], [==[Chạy và né khi yếu máu]==]},
    [ [==[Tự chạy khi yếu máu (Flee)]==] ] = {[==[Auto Flee]==], [==[Máu thấp thì tự chạy khỏi chỗ đánh nhau]==]},
    [ [==[Ngưỡng HP bỏ chạy (%)]==] ] = {[==[Flee HP Threshold (%)]==], [==[Máu dưới mức này thì bỏ chạy]==]},
    [ [==[Hồi máu để quay lại (%)]==] ] = {[==[Return HP (%)]==], [==[Máu lên tới mức này thì quay lại đánh]==]},
    [ [==[Thời gian chạy tối đa (giây)]==] ] = {[==[Max Flee Time (sec)]==], [==[Chạy tối đa bao nhiêu giây]==]},
    [ [==[Khoảng cách mỗi lần chạy (studs)]==] ] = {[==[Flee Distance (studs)]==], [==[Mỗi lần chạy xa bao nhiêu]==]},
    [ [==[Auto Dodge (né khi HP thấp)]==] ] = {[==[Auto Dodge]==], [==[Máu thấp thì tự né sang ngang]==]},
    [ [==[Né chiêu địch (thử nghiệm)]==] ] = {[==[Dodge Enemy Skills (Beta)]==], [==[Tự né khi địch tung chiêu, còn đang thử]==]},
    [ [==[Tầm theo dõi địch (studs)]==] ] = {[==[Threat Range (studs)]==], [==[Địch trong tầm này mới được theo dõi]==]},
    [ [==[Bước né ngang (studs)]==] ] = {[==[Dodge Step (studs)]==], [==[Mỗi lần né dịch sang bên bao xa]==]},
    [ [==[Nghỉ giữa 2 lần né (giây)]==] ] = {[==[Dodge Cooldown (sec)]==], [==[Nghỉ giữa 2 lần né]==]},
    [ [==[Ngưỡng HP để né (%)]==] ] = {[==[Dodge HP Threshold (%)]==], [==[Máu dưới mức này mới né]==]},
    [ [==[Thời gian né (giây)]==] ] = {[==[Dodge Duration (sec)]==], [==[Mỗi lần né kéo dài bao lâu]==]},
    [ [==[Giới hạn thời gian 1 target (giây · 0 = không giới hạn)]==] ] = {[==[Target Time Limit (sec)]==], [==[Đánh 1 người tối đa bao lâu, 0 là không giới hạn]==]},
    [ [==[Chọn mục tiêu]==] ] = {[==[Target Selection]==], [==[Cách chọn người để săn]==]},
    [ [==[Chỉ săn người có bounty > 0]==] ] = {[==[Only Bounty > 0]==], [==[Bỏ qua người không có bounty]==]},
    [ [==[Phát hiện phục kích (60 studs)]==] ] = {[==[Ambush Detection (60 studs)]==], [==[Phát hiện người lạ áp sát trong 60 studs]==]},
    [ [==[Anti Reset (chặn reset nhân vật)]==] ] = {[==[Anti Reset]==], [==[Chặn việc bị reset nhân vật]==]},
    [ [==[Chờ sau kill (giây)]==] ] = {[==[Wait After Kill (sec)]==], [==[Chờ bao lâu sau khi hạ người]==]},
    [ [==[Đứng yên trước khi quay về (giây)]==] ] = {[==[Idle Before Return (sec)]==], [==[Đứng yên bao lâu rồi mới quay về chỗ cũ]==]},
    [ [==[Chỉ săn người KHÁC phe]==] ] = {[==[Enemy Team Only]==], [==[Chỉ đánh người khác phe với bạn]==]},
    [ [==[Người chưa rõ phe = địch]==] ] = {[==[Unknown Team = Enemy]==], [==[Người chưa biết phe thì coi như địch]==]},
    [ [==[Phe của tôi: Auto  (bấm để đổi)]==] ] = {[==[My Team]==], [==[Bấm để đổi phe của bạn: Auto, Pirates, Marines]==]},
    [ [==[Bám theo mục tiêu (follow)]==] ] = {[==[Follow Target]==], [==[Đi theo mục tiêu đã chọn]==]},
    [ [==[Bounty tối thiểu (0 = mọi người)]==] ] = {[==[Min Bounty (0 = anyone)]==], [==[Chỉ săn người có bounty từ mức này]==]},
    [ [==[Lưu vị trí & CHỈ quay về sau kill + chờ]==] ] = {[==[Save Position · Return After Kill]==], [==[Lưu chỗ đứng và chỉ quay về sau khi hạ địch và hết thời gian chờ]==]},
    [ [==[Thao tác nhanh]==] ] = {[==[Quick Actions]==], [==[Các nút bấm nhanh]==]},
    [ [==[TP tới địch gần nhất]==] ] = {[==[TP To Nearest Enemy]==], [==[Dịch chuyển tới địch gần nhất]==]},
    [ [==[Bỏ khoá mục tiêu]==] ] = {[==[Clear Target Lock]==], [==[Bỏ mục tiêu đang khoá]==]},
    [ [==[Quay lại vị trí đã lưu]==] ] = {[==[Return To Saved Position]==], [==[Quay về chỗ đã lưu]==]},
    [ [==[Tự hop server khi hết mục tiêu (10s)]==] ] = {[==[Hop When No Target]==], [==[Hết mục tiêu 10 giây thì tự đổi server]==]},
    [ [==[Lock Camera & TP]==] ] = {[==[Lock Camera And TP]==], [==[Khoá camera vào địch và TP tới]==]},
    [ [==[Macro combo]==] ] = {[==[Macro Combo]==], [==[Tự bấm chuỗi chiêu]==]},
    [ [==[Macro Combo Auto (Z X C V F)]==] ] = {[==[Auto Macro Combo (Z X C V F)]==], [==[Tự bấm lần lượt các phím chiêu]==]},
    [ [==[Bay tới địch khi combo]==] ] = {[==[Fly To Enemy On Combo]==], [==[Combo thì tự bay tới địch]==]},
    [ [==[Delay macro combo (giây)]==] ] = {[==[Macro Delay (sec)]==], [==[Nghỉ giữa các chiêu]==]},
    [ [==[Tầm macro combo (studs)]==] ] = {[==[Macro Range (studs)]==], [==[Địch trong tầm này mới tung combo]==]},
    [ [==[Combo kèm đánh tay]==] ] = {[==[Combo With M1]==], [==[Xen đánh thường vào giữa các chiêu]==]},
    [ [==[Combo tất cả loại trái (Z X C V F + tất cả frame)]==] ] = {[==[Combo All Fruit Frames]==], [==[Bấm hết Z X C V F trên mọi ô vũ khí trái]==]},
    [ [==[Aimbot]==] ] = {[==[Aimbot]==], [==[Ngắm địch]==]},
    [ [==[Aimbot (Camera Lock)]==] ] = {[==[Aimbot (Camera Lock)]==], [==[Khoá camera vào địch]==]},
    [ [==[Silent Aim (skill, bắn súng)]==] ] = {[==[Silent Aim]==], [==[Chiêu và đạn tự trúng địch mà không xoay camera]==]},
    [ [==[Silent Aim phạm vi]==] ] = {[==[Silent Aim Scope]==], [==[Silent Aim áp dụng cho chiêu nào]==]},
    [ [==[Skill Aim Mode]==] ] = {[==[Skill Aim Mode]==], [==[Cách ngắm khi tung chiêu]==]},
    [ [==[Mouse.Hit override]==] ] = {[==[Mouse.Hit Override]==], [==[Ghi đè vị trí chuột để chiêu trúng địch]==]},
    [ [==[Quay người về địch khi bấm chiêu]==] ] = {[==[Face Target On Skill]==], [==[Bấm chiêu thì xoay người về phía địch]==]},
    [ [==[Chọn đích danh (tên người chơi)]==] ] = {[==[Pick Player By Name]==], [==[Gõ tên người chơi cần khoá]==]},
    [ [==[Aim Target]==] ] = {[==[Aim Target]==], [==[Ngắm người chơi, quái hay cả hai]==]},
    [ [==[Chọn mục tiêu theo]==] ] = {[==[Target Priority]==], [==[Chọn mục tiêu theo khoảng cách hoặc góc nhìn]==]},
    [ [==[FOV Circle]==] ] = {[==[FOV Circle]==], [==[Hiện vòng tròn giới hạn vùng ngắm]==]},
    [ [==[FOV Size (bán kính px)]==] ] = {[==[FOV Size (px)]==], [==[Bán kính vòng FOV tính bằng pixel]==]},
    [ [==[Giới hạn aim trong FOV]==] ] = {[==[Limit Aim To FOV]==], [==[Chỉ ngắm địch nằm trong vòng FOV]==]},
    [ [==[Skill Aim (bấm chiêu là khoá vào địch)]==] ] = {[==[Skill Aim]==], [==[Bấm chiêu là tự khoá vào địch]==]},
    [ [==[Chỉ aim người KHÁC phe]==] ] = {[==[Aim Enemy Team Only]==], [==[Chỉ ngắm người khác phe]==]},
    [ [==[Ưu tiên player hơn quái (chế độ Both)]==] ] = {[==[Prefer Players Over Mobs]==], [==[Ở chế độ Both thì ưu tiên người chơi]==]},
    [ [==[Tầm ngắm (studs)]==] ] = {[==[Aim Range (studs)]==], [==[Địch xa hơn mức này thì không ngắm]==]},
    [ [==[Độ mượt (0.1 mượt · 1 = bám cứng)]==] ] = {[==[Smoothness]==], [==[0.1 là mượt, 1 là bám cứng]==]},
    [ [==[Bộ phận: Head / HumanoidRootPart / UpperTorso]==] ] = {[==[Aim Part]==], [==[Ngắm vào bộ phận nào của địch]==]},
    [ [==[Giữ aim sau khi bấm chiêu (giây)]==] ] = {[==[Aim Hold Time (sec)]==], [==[Giữ ngắm thêm bao lâu sau khi bấm chiêu]==]},
    [ [==[Đoán hướng chạy (predict)]==] ] = {[==[Predict Movement]==], [==[Đón đầu hướng địch đang chạy]==]},
    [ [==[Độ đón đầu (giây · 0.12 mặc định)]==] ] = {[==[Prediction Time (sec)]==], [==[Đón đầu bao nhiêu giây, mặc định 0.12]==]},
    [ [==[Tốc độ đạn (studs/s · 0 = chỉ đón đầu cố định)]==] ] = {[==[Projectile Speed (studs/s)]==], [==[0 là đón đầu cố định, khác 0 thì tính theo tốc độ đạn]==]},
    [ [==[Chỉ aim khi giữ chuột phải]==] ] = {[==[Aim On Right Mouse Only]==], [==[Chỉ ngắm khi giữ chuột phải]==]},
    [ [==[Click chuột trái (cầm tool) cũng aim]==] ] = {[==[Aim On Left Click]==], [==[Click trái khi cầm tool cũng ngắm]==]},
    [ [==[Auto combo (phím Z X C V F)]==] ] = {[==[Auto Combo]==], [==[Tự bấm Z X C V F]==]},
    [ [==[Auto Combo]==] ] = {[==[Auto Combo]==], [==[Tự bấm chuỗi chiêu khi có địch]==]},
    [ [==[Delay chiêu (giây)]==] ] = {[==[Skill Delay (sec)]==], [==[Nghỉ giữa 2 chiêu]==]},
    [ [==[Tầm sài chiêu (studs)]==] ] = {[==[Skill Range (studs)]==], [==[Địch trong tầm này mới dùng chiêu]==]},
    [ [==[Tự cầm Blox Fruit khi sài chiêu]==] ] = {[==[Auto Equip Fruit]==], [==[Dùng chiêu thì tự cầm trái]==]},
    [ [==[Áp sát trước khi sài chiêu (> 12 studs)]==] ] = {[==[Close In Before Skill]==], [==[Xa hơn 12 studs thì áp sát rồi mới dùng chiêu]==]},
    [ [==[Skill Lock Check (báo chiêu không phát)]==] ] = {[==[Skill Lock Check]==], [==[Báo khi bấm chiêu mà chiêu không phát]==]},
    [ [==[Fast Attack / Fruit M1]==] ] = {[==[Fast Attack / Fruit M1]==], [==[Đánh nhanh và đánh thường bằng trái]==]},
    [ [==[Fast Attack]==] ] = {[==[Fast Attack]==], [==[Đánh thường với tốc độ cao]==]},
    [ [==[Vũ khí]==] ] = {[==[Weapon]==], [==[Loại vũ khí dùng để đánh]==]},
    [ [==[Tốc độ click (giây · nhỏ = nhanh)]==] ] = {[==[Click Delay (sec)]==], [==[Nhỏ hơn thì click nhanh hơn]==]},
    [ [==[Tầm đánh (studs)]==] ] = {[==[Attack Range (studs)]==], [==[Tầm với của mỗi đòn]==]},
    [ [==[Ngắm vào mục tiêu khi đánh]==] ] = {[==[Face Target While Attacking]==], [==[Xoay người vào mục tiêu khi đánh]==]},
    [ [==[Kill Aura]==] ] = {[==[Kill Aura]==], [==[Tự đánh mọi thứ trong bán kính quanh bạn]==]},
    [ [==[Bán kính Aura (studs)]==] ] = {[==[Aura Radius (studs)]==], [==[Bán kính quét của Kill Aura]==]},
    [ [==[Aura đánh]==] ] = {[==[Aura Targets]==], [==[Aura đánh người chơi, quái hay cả hai]==]},
    [ [==[Tốc độ Aura (giây giữa 2 đòn)]==] ] = {[==[Aura Delay (sec)]==], [==[Nghỉ giữa 2 đòn của Aura]==]},
    [ [==[Aura tự áp sát]==] ] = {[==[Aura Auto Approach]==], [==[Aura tự bay sát mục tiêu]==]},
    [ [==[Tầm với đòn đánh (studs)]==] ] = {[==[Hit Reach (studs)]==], [==[Khoảng cách tối đa để đòn đánh trúng]==]},
    [ [==[Fast Hit (thử nghiệm, học từ đòn thật)]==] ] = {[==[Fast Hit (Beta)]==], [==[Học mẫu đòn thật để gửi nhanh hơn, còn đang thử]==]},
    [ [==[Fast Hit Inf Range (xuyên bản đồ, quét R15)]==] ] = {[==[Fast Hit Inf Range]==], [==[Đánh xa xuyên bản đồ, quét các nhân vật R15]==]},
    [ [==[Nhịp quét Inf Range (giây)]==] ] = {[==[Inf Range Scan Interval (sec)]==], [==[Bao lâu quét mục tiêu một lần]==]},
    [ [==[Xem mẫu đòn đã học]==] ] = {[==[Show Learned Hits]==], [==[In ra các mẫu đòn đã học được]==]},
    [ [==[Tầm bắn của Aura khi cầm súng (studs)]==] ] = {[==[Aura Gun Range (studs)]==], [==[Tầm bắn của Aura khi cầm súng]==]},
    [ [==[Vũ khí Aura]==] ] = {[==[Aura Weapon]==], [==[Vũ khí Aura dùng để đánh]==]},
    [ [==[Tự cầm vũ khí cho Aura]==] ] = {[==[Auto Equip For Aura]==], [==[Aura tự cầm vũ khí đã chọn]==]},
    [ [==[Cách đánh]==] ] = {[==[Attack Method]==], [==[Cách gửi đòn đánh]==]},
    [ [==[Cho phép mouse1click (chỉ PC)]==] ] = {[==[Allow mouse1click (PC)]==], [==[Cho phép click chuột giả, chỉ dùng trên PC]==]},
    [ [==[Kiểm tra]==] ] = {[==[Diagnostics]==], [==[Các nút thử nghiệm]==]},
    [ [==[Test aim: chọn + khoá mục tiêu]==] ] = {[==[Test Aim]==], [==[Chọn và khoá một mục tiêu để thử ngắm]==]},
    [ [==[Bỏ khoá ngắm]==] ] = {[==[Release Aim Lock]==], [==[Bỏ khoá ngắm]==]},
    [ [==[Buso · Ken · Race]==] ] = {[==[Buso · Ken · Race]==], [==[Haki và chiêu chủng tộc]==]},
    [ [==[Auto Buso (Haki màu / Busoshoku)]==] ] = {[==[Auto Buso]==], [==[Tự bật Haki vũ trang]==]},
    [ [==[Bắn lại Buso mỗi (giây)]==] ] = {[==[Buso Recheck (sec)]==], [==[Bao lâu kiểm tra và bật lại Buso]==]},
    [ [==[Auto Ken (Haki Quan sát)]==] ] = {[==[Auto Ken]==], [==[Tự bật Haki quan sát]==]},
    [ [==[Bắn lại Ken mỗi (giây)]==] ] = {[==[Ken Recheck (sec)]==], [==[Bao lâu kiểm tra và bật lại Ken]==]},
    [ [==[Bật Buso ngay]==] ] = {[==[Enable Buso Now]==], [==[Bật Buso ngay lập tức]==]},
    [ [==[Bật Ken ngay]==] ] = {[==[Enable Ken Now]==], [==[Bật Ken ngay lập tức]==]},
    [ [==[Auto Race V3 (bấm T ngay khi hồi chiêu xong)]==] ] = {[==[Auto Race V3]==], [==[Hồi chiêu xong là tự bấm T]==]},
    [ [==[Thử bấm Race V3 mỗi (giây)]==] ] = {[==[Race V3 Retry (sec)]==], [==[Bao lâu thử bấm Race V3 một lần]==]},
    [ [==[Chỉ bấm T khi RaceEnergy đủ (thử nghiệm)]==] ] = {[==[Require Race Energy (Beta)]==], [==[Chỉ bấm T khi năng lượng chủng tộc đủ]==]},
    [ [==[Ngưỡng năng lượng Race]==] ] = {[==[Race Energy Threshold]==], [==[Mức năng lượng tối thiểu để bấm]==]},
    [ [==[Xem giá trị nhân vật (Rage / Race ...)]==] ] = {[==[Show Character Values]==], [==[In ra các giá trị như Rage, Race]==]},
    [ [==[Phím race (T / Y / H ...)]==] ] = {[==[Race Key]==], [==[Phím dùng chiêu chủng tộc]==]},
    [ [==[Race V4 · Rage]==] ] = {[==[Race V4 · Rage]==], [==[Thức tỉnh V4 và thanh nộ]==]},
    [ [==[Auto V4 (bấm Y khi thanh nộ đầy)]==] ] = {[==[Auto Race V4]==], [==[Thanh nộ đầy thì tự bấm Y]==]},
    [ [==[Ngưỡng Rage để bật V4 (0 = tự nhận)]==] ] = {[==[Rage Threshold]==], [==[0 là tự nhận mức nộ]==]},
    [ [==[Phím V4]==] ] = {[==[V4 Key]==], [==[Phím bật V4]==]},
    [ [==[Xem Rage ngay]==] ] = {[==[Show Rage Now]==], [==[In ra mức nộ hiện tại]==]},
    [ [==[Xem trạng thái Haki]==] ] = {[==[Show Haki Status]==], [==[In ra trạng thái các loại Haki]==]},
    [ [==[Trạng thái]==] ] = {[==[Status]==], [==[Thông tin hiện tại của script]==]},
    [ [==[Players gần nhất]==] ] = {[==[Nearest Players]==], [==[Người chơi ở gần bạn]==]},
    [ [==[Nhật ký]==] ] = {[==[Log]==], [==[Nhật ký hoạt động của script]==]},
    [ [==[Công cụ]==] ] = {[==[Tools]==], [==[Công cụ hỗ trợ]==]},
    [ [==[Remote Spy (ghi remote chiêu)]==] ] = {[==[Remote Spy]==], [==[Ghi lại remote khi bạn bấm chiêu]==]},
    [ [==[Copy danh sách remote đã thấy]==] ] = {[==[Copy Seen Remotes]==], [==[Sao chép danh sách remote đã ghi được]==]},
    [ [==[SELF-TEST tất cả chức năng]==] ] = {[==[Self-Test All]==], [==[Chạy thử mọi chức năng để kiểm tra lỗi]==]},
    [ [==[Tắt tất cả chức năng]==] ] = {[==[Disable All Features]==], [==[Tắt hết mọi chức năng đang bật]==]},
    [ [==[Di chuyển]==] ] = {[==[Movement]==], [==[Tốc độ, nhảy, xuyên vật, đi trên nước]==]},
    [ [==[Speed Boost]==] ] = {[==[Speed Boost]==], [==[Tăng tốc độ chạy]==]},
    [ [==[Kiểu tăng tốc]==] ] = {[==[Speed Mode]==], [==[Cách tăng tốc]==]},
    [ [==[Tốc độ]==] ] = {[==[Speed]==], [==[Giá trị tốc độ]==]},
    [ [==[Super Jump]==] ] = {[==[Super Jump]==], [==[Nhảy cao hơn bình thường]==]},
    [ [==[Lực nhảy]==] ] = {[==[Jump Power]==], [==[Nhảy cao bao nhiêu]==]},
    [ [==[No Clip (đi xuyên vật)]==] ] = {[==[No Clip]==], [==[Đi xuyên tường và vật cản]==]},
    [ [==[Đi trên nước]==] ] = {[==[Walk On Water]==], [==[Đứng và đi được trên mặt nước]==]},
    [ [==[Kiểu nước]==] ] = {[==[Water Mode]==], [==[Cách tạo mặt nước để đứng lên]==]},
    [ [==[Mực nước Y (0 = tự dò)]==] ] = {[==[Water Level Y]==], [==[0 là để script tự dò mực nước]==]},
    [ [==[Lấy mực nước từ chỗ đang bơi]==] ] = {[==[Read Water Level]==], [==[Lấy độ cao nước từ chỗ bạn đang bơi]==]},
    [ [==[Water Debug (ghi log để gửi mình)]==] ] = {[==[Water Debug]==], [==[Ghi log về nước để gửi cho người làm script]==]},
    [ [==[Hiệu năng (fix lag)]==] ] = {[==[Performance]==], [==[Giảm lag]==]},
    [ [==[FPS Boost]==] ] = {[==[FPS Boost]==], [==[Giảm đồ hoạ để tăng FPS]==]},
    [ [==[Tự giảm nhịp khi lag]==] ] = {[==[Adaptive Tick Rate]==], [==[Lag thì tự giảm tần suất vòng lặp]==]},
    [ [==[Nhịp farm (giây · 0.1 = 10Hz)]==] ] = {[==[Farm Tick (sec)]==], [==[Bao lâu chạy vòng farm một lần]==]},
    [ [==[Nhịp aim (giây · 0.15 = 6Hz)]==] ] = {[==[Aim Tick (sec)]==], [==[Bao lâu tính aim một lần]==]},
    [ [==[Nhịp ESP (giây · 0.1 = 10Hz)]==] ] = {[==[ESP Tick (sec)]==], [==[Bao lâu cập nhật ESP một lần]==]},
    [ [==[Khác]==] ] = {[==[Misc]==], [==[Các chức năng khác]==]},
    [ [==[Hiện nút nổi (Camera Lock / TP / Macro)]==] ] = {[==[Floating Buttons]==], [==[Hiện nút nổi cho Camera Lock, TP, Macro]==]},
    [ [==[Anti AFK]==] ] = {[==[Anti AFK]==], [==[Chống bị kick vì đứng yên]==]},
    [ [==[Hop server ngay]==] ] = {[==[Hop Server Now]==], [==[Đổi sang server khác ngay]==]},
    [ [==[ESP người chơi (vẽ trên màn hình)]==] ] = {[==[Player ESP]==], [==[Vẽ thông tin người chơi lên màn hình]==]},
    [ [==[ESP Player]==] ] = {[==[ESP Player]==], [==[Bật ESP cho người chơi]==]},
    [ [==[Mũi tên chỉ hướng (ngoài màn hình)]==] ] = {[==[Off-Screen Arrows]==], [==[Mũi tên chỉ hướng người ngoài màn hình]==]},
    [ [==[Tracer (đường kẻ từ đáy màn hình)]==] ] = {[==[Tracers]==], [==[Đường kẻ từ đáy màn hình tới người chơi]==]},
    [ [==[Box]==] ] = {[==[Box]==], [==[Vẽ khung quanh người chơi]==]},
    [ [==[Tên + khoảng cách + phe]==] ] = {[==[Name · Distance · Team]==], [==[Hiện tên, khoảng cách và phe]==]},
    [ [==[Thanh máu]==] ] = {[==[Health Bar]==], [==[Hiện thanh máu]==]},
    [ [==[Nhớ vị trí cuối (khi nhân vật biến mất)]==] ] = {[==[Remember Last Position]==], [==[Giữ vị trí cuối khi nhân vật biến mất]==]},
    [ [==[Tầm ESP (studs)]==] ] = {[==[ESP Range (studs)]==], [==[Xa hơn mức này thì không vẽ]==]},
    [ [==[Chams (Highlight trong nhân vật)]==] ] = {[==[Chams]==], [==[Tô sáng nhân vật, nhìn xuyên tường được]==]},
    [ [==[ESP quái]==] ] = {[==[Mob ESP]==], [==[Vẽ thông tin quái]==]},
    [ [==[ESP Quái (NPC)]==] ] = {[==[ESP Mobs (NPC)]==], [==[Bật ESP cho quái và NPC]==]},
    [ [==[Test ESP (đếm người thấy)]==] ] = {[==[Test ESP]==], [==[Đếm số người ESP đang thấy]==]},
    [ [==[MACRO (auto combo tất cả)]==] ] = {[==[MACRO]==], [==[Tự bấm combo với mọi loại vũ khí]==]},
    [ [==[Đánh thường (M1) giữa các chiêu]==] ] = {[==[M1 Between Skills]==], [==[Xen đánh thường giữa các chiêu]==]},
    [ [==[Thứ tự combo]==] ] = {[==[Combo Order]==], [==[Thứ tự các loại vũ khí trong combo]==]},
    [ [==[Phím chiêu Melee]==] ] = {[==[Melee Keys]==], [==[Các phím chiêu cho Melee]==]},
    [ [==[Phím chiêu Fruit]==] ] = {[==[Fruit Keys]==], [==[Các phím chiêu cho Blox Fruit]==]},
    [ [==[Phím chiêu Sword]==] ] = {[==[Sword Keys]==], [==[Các phím chiêu cho Sword]==]},
    [ [==[Phím chiêu Gun]==] ] = {[==[Gun Keys]==], [==[Các phím chiêu cho Gun]==]},
    [ [==[Súng: giữ chuột bắn liên tục]==] ] = {[==[Gun: Hold To Fire]==], [==[Giữ chuột để súng bắn liên tục]==]},
    [ [==[Thời gian giữ bắn mỗi lượt (giây)]==] ] = {[==[Hold Fire Time (sec)]==], [==[Mỗi lượt giữ bắn bao lâu]==]},
    [ [==[Tầm áp sát khi dùng Melee / Sword (studs)]==] ] = {[==[Melee / Sword Close-In (studs)]==], [==[Phải áp sát gần mức này mới dùng chiêu]==]},
    [ [==[Đổi chiêu ngay khi chiêu chưa sẵn]==] ] = {[==[Skip Unready Skills]==], [==[Chiêu chưa sẵn thì chuyển sang chiêu khác]==]},
    [ [==[Chờ xác nhận chiêu phát (giây)]==] ] = {[==[Skill Confirm Wait (sec)]==], [==[Chờ bao lâu để biết chiêu đã phát chưa]==]},
    [ [==[Delay mỗi bước (giây)]==] ] = {[==[Step Delay (sec)]==], [==[Nghỉ giữa mỗi bước của combo]==]},
    [ [==[TP To Target tự bật MACRO]==] ] = {[==[TP To Target Starts MACRO]==], [==[Bấm TP To Target thì tự bật MACRO]==]},
    [ [==[Bay tới địch khi macro]==] ] = {[==[Fly To Enemy On Macro]==], [==[Chạy macro thì tự bay tới địch]==]},
    [ [==[Phím tắt (bàn phím · Esc để xoá)]==] ] = {[==[Hotkeys]==], [==[Gán phím tắt, bấm Esc để xoá phím]==]},
    [ [==[Ẩn / hiện menu]==] ] = {[==[Toggle Menu]==], [==[Phím ẩn hoặc hiện menu]==]},
    [ [==[Camera Lock]==] ] = {[==[Camera Lock]==], [==[Phím khoá camera vào địch]==]},
    [ [==[TP To Target]==] ] = {[==[TP To Target]==], [==[Phím dịch chuyển tới mục tiêu]==]},
    [ [==[MACRO]==] ] = {[==[MACRO]==], [==[Phím bật hoặc tắt MACRO]==]},
    [ [==[LÀM MỚI PROFILE]==] ] = {[==[Refresh Profile]==], [==[Đọc lại dữ liệu nhân vật]==]},
    [ [==[DUMP DATA (copy mọi đường dẫn value)]==] ] = {[==[Dump Data]==], [==[Sao chép mọi đường dẫn value của nhân vật]==]},
    [ [==[COPY]==] ] = {[==[Copy]==], [==[Sao chép vào clipboard]==]},
    [ [==[Bật Profile viewer (refresh 1Hz)]==] ] = {[==[Profile Viewer]==], [==[Xem dữ liệu nhân vật, làm mới mỗi giây]==]},
    [ [==[Làm mới danh sách + nhận diện phe]==] ] = {[==[Refresh Players And Teams]==], [==[Làm mới danh sách người chơi và nhận diện phe]==]},
    [ [==[Auto Weapon Hunt (võ + kiếm, theo wiki)]==] ] = {[==[Auto Weapon Hunt]==], [==[Tự đi lấy võ và kiếm, theo bảng wiki]==]},
    [ [==[Nhóm vũ khí]==] ] = {[==[Weapon Group]==], [==[Chọn nhóm vũ khí]==]},
    [ [==[Chọn vũ khí mục tiêu]==] ] = {[==[Target Weapon]==], [==[Chọn món vũ khí muốn lấy]==]},
    [ [==[Auto Weapon (đi làm nhiệm vụ lấy vũ khí đã chọn)]==] ] = {[==[Auto Weapon]==], [==[Tự làm nhiệm vụ để lấy vũ khí đã chọn]==]},
    [ [==[Xem yêu cầu & lộ trình của món đã chọn]==] ] = {[==[Show Requirements]==], [==[Xem điều kiện và lộ trình lấy món đã chọn]==]},
    [ [==[Xem tool & mastery đang có]==] ] = {[==[Show Tools And Mastery]==], [==[Xem tool và mastery bạn đang có]==]},
    [ [==[Random Fruit · Nhặt · Cất trái]==] ] = {[==[Random Fruit · Pickup · Store]==], [==[Quay trái, nhặt trái, cất trái]==]},
    [ [==[Auto Random Fruit (NPC Blox Fruit Gacha / Zioles)]==] ] = {[==[Auto Random Fruit]==], [==[Tự quay trái ở NPC Blox Fruit Gacha]==]},
    [ [==[Auto nhặt trái rơi ngoài map]==] ] = {[==[Auto Pickup Fruit]==], [==[Tự nhặt trái rơi ngoài bản đồ]==]},
    [ [==[Auto cất trái vào kho]==] ] = {[==[Auto Store Fruit]==], [==[Tự cất trái vào kho]==]},
    [ [==[Dạy: Random Fruit (tự quay 1 lần ở Zioles)]==] ] = {[==[Teach: Random Fruit]==], [==[Tự quay 1 lần để script học cách gọi]==]},
    [ [==[Dạy: cất trái (tự cất 1 trái trong kho)]==] ] = {[==[Teach: Store Fruit]==], [==[Tự cất 1 trái để script học cách gọi]==]},
    [ [==[Auto Raid (Sea 2 / Sea 3, level 1100+)]==] ] = {[==[Auto Raid]==], [==[Raid ở Sea 2 và Sea 3, cần level 1100 trở lên]==]},
    [ [==[Loại raid]==] ] = {[==[Raid Type]==], [==[Chọn loại raid]==]},
    [ [==[Auto Raid]==] ] = {[==[Auto Raid]==], [==[Tự làm raid]==]},
    [ [==[Lặp lại raid]==] ] = {[==[Repeat Raid]==], [==[Xong raid thì làm tiếp]==]},
    [ [==[Lưu vị trí ống raid (đứng TRONG ống / trên bục)]==] ] = {[==[Save Raid Tube Position]==], [==[Đứng trong ống hoặc trên bục rồi bấm để lưu]==]},
    [ [==[Raid Scan (chip, Scientist, nút gần bạn)]==] ] = {[==[Raid Scan]==], [==[Quét chip, Scientist và nút raid gần bạn]==]},
    [ [==[Dạy: mua chip (tự mua 1 chip ở Scientist)]==] ] = {[==[Teach: Buy Chip]==], [==[Tự mua 1 chip để script học cách gọi]==]},
    [ [==[Server]==] ] = {[==[Server]==], [==[Công cụ đổi server]==]},
    [ [==[Job Id]==] ] = {[==[Job Id]==], [==[Nhập Job Id của server muốn vào]==]},
    [ [==[Join Job Id]==] ] = {[==[Join Job Id]==], [==[Vào server có Job Id đã nhập]==]},
    [ [==[Spam Join (thử vào lại mỗi 2 giây)]==] ] = {[==[Spam Join]==], [==[Thử vào lại mỗi 2 giây cho tới khi vào được]==]},
    [ [==[Copy JobId của server này]==] ] = {[==[Copy Current JobId]==], [==[Sao chép Job Id của server hiện tại]==]},
    [ [==[Rejoin server này]==] ] = {[==[Rejoin Server]==], [==[Vào lại đúng server này]==]},
    [ [==[Auto Rejoin On Kick]==] ] = {[==[Auto Rejoin On Kick]==], [==[Bị kick thì tự vào lại]==]},
    [ [==[Teleport đảo]==] ] = {[==[Island Teleport]==], [==[Bay tới đảo và chuyển Sea]==]},
    [ [==[Bay tới đảo đã chọn]==] ] = {[==[Fly To Island]==], [==[Bay tới đảo đã chọn]==]},
    [ [==[Dừng bay]==] ] = {[==[Stop Flying]==], [==[Dừng chuyến bay đang chạy]==]},
    [ [==[Chuyển Sea]==] ] = {[==[Select Sea]==], [==[Chọn Sea muốn tới]==]},
    [ [==[Chuyển tới Sea đã chọn]==] ] = {[==[Travel To Sea]==], [==[Chuyển sang Sea đã chọn]==]},
    [ [==[Shop (CommF_)]==] ] = {[==[Shop]==], [==[Mua đồ qua CommF_]==]},
    [ [==[Chọn món để mua]==] ] = {[==[Select Item]==], [==[Chọn món muốn mua]==]},
    [ [==[Mua món đã chọn]==] ] = {[==[Buy Selected]==], [==[Mua món đã chọn]==]},
    [ [==[Redeem Code (danh sách trong BananaHub, nhiều code đã hết hạn)]==] ] = {[==[Redeem Codes]==], [==[Nhập thử các code lấy từ BananaHub, nhiều code đã hết hạn]==]},
    [ [==[Nhân vật · Màn hình]==] ] = {[==[Character · Screen]==], [==[Đổi phe, bảng Title, hiển thị]==]},
    [ [==[Đổi phe: Pirates]==] ] = {[==[Join Pirates]==], [==[Đổi sang phe Pirates]==]},
    [ [==[Đổi phe: Marines]==] ] = {[==[Join Marines]==], [==[Đổi sang phe Marines]==]},
    [ [==[Mở bảng Title]==] ] = {[==[Open Titles]==], [==[Mở bảng chọn Title]==]},
    [ [==[Auto Summon Cake Prince (đủ 500 quái thì gọi boss)]==] ] = {[==[Auto Summon Cake Prince]==], [==[Đủ 500 quái thì tự gọi boss Cake Prince]==]},
    [ [==[Black Screen]==] ] = {[==[Black Screen]==], [==[Phủ màn hình đen để đỡ nặng máy]==]},
    [ [==[White Screen (tắt render 3D)]==] ] = {[==[White Screen]==], [==[Tắt render 3D để giảm tải]==]},
    [ [==[Hide Mob (ẩn quái, chỉ phía bạn)]==] ] = {[==[Hide Mob]==], [==[Ẩn quái trên máy bạn cho đỡ lag]==]},
    [ [==[Remove Damage Text]==] ] = {[==[Remove Damage Text]==], [==[Xoá số sát thương bay lên]==]},
    [ [==[Remove Notification]==] ] = {[==[Remove Notification]==], [==[Xoá thông báo trong game]==]},
    [ [==[ESP]==] ] = {[==[ESP]==], [==[Vẽ thông tin trên màn hình]==]},
    [ [==[ESP Fruit (trái rơi ngoài map)]==] ] = {[==[ESP Fruit]==], [==[Hiện vị trí trái rơi ngoài bản đồ]==]},
    [ [==[ESP Island (tên đảo + khoảng cách)]==] ] = {[==[ESP Island]==], [==[Hiện tên đảo và khoảng cách]==]},
    [ [==[Farm Bone · Katakuri (Sea 3)]==] ] = {[==[Farm Bone · Katakuri]==], [==[Farm Bone và Katakuri ở Sea 3]==]},
    [ [==[Farm Bone (Reborn Skeleton, Living Zombie, Demonic Soul, Posessed Mummy)]==] ] = {[==[Farm Bone]==], [==[Đánh quái Haunted Castle để lấy Bone]==]},
    [ [==[Farm Katakuri (Cake Prince + quái Cake Land)]==] ] = {[==[Farm Katakuri]==], [==[Đánh Cake Prince và quái Cake Land]==]},
    [ [==[Raid (Sea 2 / Sea 3)]==] ] = {[==[Raid]==], [==[Các chức năng raid]==]},
    [ [==[Chọn Raid (chip)]==] ] = {[==[Select Raid Chip]==], [==[Chọn chip raid]==]},
    [ [==[Auto Raid (chọn chip, bấm nút, đánh quái, bay tới đảo)]==] ] = {[==[Auto Raid Full]==], [==[Chọn chip, bấm nút, đánh quái và bay đảo]==]},
    [ [==[Auto Awaken Fruit]==] ] = {[==[Auto Awaken Fruit]==], [==[Tự thức tỉnh trái]==]},
    [ [==[Teleport tới Lab (Sea 2 / Sea 3)]==] ] = {[==[Teleport To Lab]==], [==[Bay tới phòng Lab để raid]==]},
    [ [==[Stack Farm]==] ] = {[==[Stack Farm]==], [==[Các nhiệm vụ lớn chạy nối nhau]==]},
    [ [==[Auto Pirate Raid (Sea 3)]==] ] = {[==[Auto Pirate Raid]==], [==[Đánh raid hải tặc ở Sea 3]==]},
    [ [==[Auto Factory (Sea 2, boss Core)]==] ] = {[==[Auto Factory]==], [==[Đánh boss Core ở Factory Sea 2]==]},
    [ [==[Auto New World (Sea 1, level 700)]==] ] = {[==[Auto New World]==], [==[Làm nhiệm vụ qua Sea 2, cần level 700]==]},
    [ [==[Auto Third World (Sea 2, level 1500)]==] ] = {[==[Auto Third World]==], [==[Làm nhiệm vụ qua Sea 3, cần level 1500]==]},
    [ [==[Boss · Item (Sea 3 trừ khi ghi khác)]==] ] = {[==[Boss · Items]==], [==[Boss và vật phẩm, mặc định ở Sea 3]==]},
    [ [==[Auto Elite Hunter (Sea 3)]==] ] = {[==[Auto Elite Hunter]==], [==[Tự nhận quest và đánh Elite]==]},
    [ [==[Hop Server Elite Hunter (đổi server khi không có Elite)]==] ] = {[==[Hop For Elite Hunter]==], [==[Không có Elite thì đổi server]==]},
    [ [==[Auto Touch Pad Haki]==] ] = {[==[Auto Touch Pad Haki]==], [==[Tự đứng lên bục để mở khoá Haki]==]},
    [ [==[Auto Rip Indra (God's Chalice)]==] ] = {[==[Auto Rip Indra]==], [==[Đánh Rip Indra để lấy God's Chalice]==]},
    [ [==[Auto Soul Reaper (Hallow Essence)]==] ] = {[==[Auto Soul Reaper]==], [==[Đánh Soul Reaper để lấy Hallow Essence]==]},
    [ [==[Auto Pray (bia mộ)]==] ] = {[==[Auto Pray]==], [==[Tự cầu nguyện ở bia mộ]==]},
    [ [==[Auto Try Luck (bia mộ)]==] ] = {[==[Auto Try Luck]==], [==[Tự thử vận may ở bia mộ]==]},
    [ [==[Auto Dough King (cả chuỗi: Elite, Chalice, Cake Prince, Dough King)]==] ] = {[==[Auto Dough King]==], [==[Làm cả chuỗi Elite, Chalice, Cake Prince, Dough King]==]},
    [ [==[Auto Darkbeard (Sea 2, Fist of Darkness)]==] ] = {[==[Auto Darkbeard]==], [==[Đánh Darkbeard ở Sea 2 bằng Fist of Darkness]==]},
    [ [==[Trái ác quỷ]==] ] = {[==[Devil Fruits]==], [==[Tìm và nhặt trái ác quỷ]==]},
    [ [==[Teleport To Fruit (bay tới trái rơi ngoài map)]==] ] = {[==[Teleport To Fruit]==], [==[Bay tới trái đang rơi ngoài bản đồ]==]},
    [ [==[Teleport To Fruit [Hop Server] (hết trái thì đổi server)]==] ] = {[==[Teleport To Fruit [Hop]]==], [==[Hết trái thì tự đổi server]==]},
    [ [==[Auto Get Melee · Farm Mastery (Banana)]==] ] = {[==[Get Melee · Farm Mastery]==], [==[Lấy võ mới và cày mastery]==]},
    [ [==[Chọn melee muốn lấy (tự làm chuỗi)]==] ] = {[==[Select Melee]==], [==[Chọn võ muốn lấy, script tự làm chuỗi]==]},
    [ [==[Auto Get Melee (lấy đúng melee đã chọn)]==] ] = {[==[Auto Get Melee]==], [==[Tự lấy đúng võ đã chọn]==]},
    [ [==[Tự cày mastery thiếu (cho chuỗi melee)]==] ] = {[==[Auto Farm Missing Mastery]==], [==[Thiếu mastery thì tự cày]==]},
    [ [==[Kiểm tra melee đã chọn]==] ] = {[==[Check Selected Melee]==], [==[Kiểm tra điều kiện của võ đã chọn]==]},
    [ [==[Farm Mastery]==] ] = {[==[Farm Mastery]==], [==[Cày mastery cho vũ khí]==]},
    [ [==[Vũ khí cày mastery]==] ] = {[==[Mastery Weapon]==], [==[Vũ khí dùng để cày mastery]==]},
    [ [==[Sea Event · Volcanic (Banana)]==] ] = {[==[Sea Event · Volcanic]==], [==[Sự kiện biển và núi lửa]==]},
    [ [==[Auto Sea Event]==] ] = {[==[Auto Sea Event]==], [==[Tự làm sự kiện biển]==]},
    [ [==[Destroy Lava (Prehistoric Island)]==] ] = {[==[Destroy Lava]==], [==[Phá dung nham ở đảo Prehistoric]==]},
    [ [==[Craft Volcanic Magnet]==] ] = {[==[Craft Volcanic Magnet]==], [==[Chế Volcanic Magnet]==]},
    [ [==[Auto Volcanic Event]==] ] = {[==[Auto Volcanic Event]==], [==[Tự làm sự kiện núi lửa]==]},
    [ [==[Race V2 / V3 / V4]==] ] = {[==[Race V2 / V3 / V4]==], [==[Nâng cấp chủng tộc]==]},
    [ [==[Auto Race V2 (Alchemist)]==] ] = {[==[Auto Race V2]==], [==[Làm nhiệm vụ Alchemist để lên V2]==]},
    [ [==[Auto Race V3]==] ] = {[==[Auto Race V3]==], [==[Tự làm nhiệm vụ lên V3]==]},
    [ [==[Auto Race V4 (Temple)]==] ] = {[==[Auto Race V4]==], [==[Làm thử thách ở Temple để lên V4]==]},
    [ [==[Vũ khí: CDK · Yama · Tushita · Saber · Skull Guitar]==] ] = {[==[Weapons · CDK · Yama · Tushita · Saber · Skull Guitar]==], [==[Lấy các vũ khí đặc biệt]==]},
    [ [==[Auto Skull Guitar]==] ] = {[==[Auto Skull Guitar]==], [==[Tự làm nhiệm vụ lấy Skull Guitar]==]},
    [ [==[Auto Tushita (gravestone Sea 3)]==] ] = {[==[Auto Tushita]==], [==[Làm nhiệm vụ Tushita ở Sea 3]==]},
    [ [==[Tới chỗ Yama]==] ] = {[==[Go To Yama]==], [==[Bay tới chỗ lấy Yama]==]},
    [ [==[Tới chỗ Saber (Thunder God)]==] ] = {[==[Go To Saber]==], [==[Bay tới chỗ Thunder God để lấy Saber]==]},
    [ [==[Kiểm tra điều kiện CDK]==] ] = {[==[Check CDK Requirements]==], [==[Kiểm tra điều kiện lấy Cursed Dual Katana]==]},
    [ [==[Touch Pad Haki · Pray · Try Luck]==] ] = {[==[Touch Pad Haki · Pray · Try Luck]==], [==[Các nhiệm vụ Haki và bia mộ]==]},
    [ [==[Auto Pray (Sea 3)]==] ] = {[==[Auto Pray]==], [==[Tự cầu nguyện ở Sea 3]==]},
    [ [==[Auto Try Luck]==] ] = {[==[Auto Try Luck]==], [==[Tự thử vận may]==]},
    [ [==[Boss: Elite Hunter · Rip Indra · Soul Reaper · Dough King · Darkbeard]==] ] = {[==[Bosses]==], [==[Các boss lớn]==]},
    [ [==[Hop server khi không có boss (Elite Hunter)]==] ] = {[==[Hop When No Boss]==], [==[Không có boss thì tự đổi server]==]},
    [ [==[Teleport tới vật phẩm · Teleport Island]==] ] = {[==[Teleport To Item · Island]==], [==[Bay tới vật phẩm hoặc đảo]==]},
    [ [==[Tới quả đang rơi gần nhất]==] ] = {[==[Go To Nearest Fruit]==], [==[Bay tới trái đang rơi gần nhất]==]},
}

local function richEsc(t)
    return (tostring(t):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

-- trả về: tiêu đề hiển thị, ghi chú hiển thị, nhãn gốc (để tìm kiếm / sắp xếp trang)
function UI.bi(label, desc)
    local e = UI.BI[label]
    if not e then return label, desc, nil end
    local note = e[2]
    if desc and desc ~= "" and #note + #desc < 110 then note = note .. " · " .. desc end
    return e[1], note, label
end

local function register(row, parent, label, desc, kind, alt)
    UI.rows[#UI.rows + 1] = {
        row = row,
        page = parent,
        kind = kind or "row",
        text = string.lower(tostring(label) .. " " .. tostring(desc or "") .. " " .. tostring(alt or "")),
    }
end

-- card with a title and an optional description; ctrlW = width reserved for the control on the right
UI.tapOK = setmetatable({}, {__mode = "k"})
function UI.tapGuard(row)          -- a click that ends after the page scrolled is not a click
    local info = {y = 0}
    row.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            local sf = row:FindFirstAncestorOfClass("ScrollingFrame")
            info.y = sf and sf.CanvasPosition.Y or 0
        end
    end)
    return function()
        local sf = row:FindFirstAncestorOfClass("ScrollingFrame")
        return math.abs((sf and sf.CanvasPosition.Y or 0) - info.y) < 8
    end
end

local function rowBase(parent, label, desc, ctrlW, clickable)
    local alt
    label, desc, alt = UI.bi(label, desc)
    local hasDesc = desc ~= nil and desc ~= ""
    local row = mk(clickable and "TextButton" or "Frame", {
        Size = UDim2.new(1, 0, 0, hasDesc and 60 or 46),
        BackgroundColor3 = CARD,
        BorderSizePixel = 0,
    }, parent)
    if clickable then
        row.Text = ""
        row.AutoButtonColor = false
        UI.tapOK[row] = UI.tapGuard(row)
    end
    corner(row, 12)
    local stroke = mk("UIStroke", {Color = LINE, Thickness = 1}, row)
    if clickable then
        row.MouseEnter:Connect(function() stroke.Color = HOVER end)
        row.MouseLeave:Connect(function() stroke.Color = LINE end)
    end
    mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -(ctrlW + 30), 0, hasDesc and 20 or 46),
        Position = UDim2.new(0, 14, 0, hasDesc and 9 or 0),
        Text = label,
        TextColor3 = TEXT,
        TextSize = 13,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = not hasDesc,
        TextTruncate = hasDesc and Enum.TextTruncate.AtEnd or Enum.TextTruncate.None,
    }, row)
    if hasDesc then
        mk("TextLabel", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -(ctrlW + 30), 0, 26),
            Position = UDim2.new(0, 14, 0, 29),
            Text = desc,
            TextColor3 = DIM,
            TextSize = 10,
            Font = Enum.Font.Gotham,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Top,
            TextWrapped = true,
        }, row)
    end
    register(row, parent, label, desc, nil, alt)
    return row
end

local function addSection(parent, title)
    local note, alt
    title, note, alt = UI.bi(title, "")
    local row = mk("Frame", {Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1}, parent)
    local tick = mk("Frame", {
        Size = UDim2.new(0, 3, 0, 11),
        Position = UDim2.new(0, 4, 0.5, -1),
        BackgroundColor3 = ACCENT,
        BorderSizePixel = 0,
    }, row)
    corner(tick, 2)
    mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -20, 1, 0),
        Position = UDim2.new(0, 14, 0, 4),
        RichText = true,
        Text = string.upper(richEsc(title)) .. ((note and note ~= "") and ('  <font transparency="0.35">· ' .. richEsc(note) .. "</font>") or ""),
        TextColor3 = DIM,
        TextSize = 10,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    register(row, parent, title, note, "section", alt)
    return row
end

-- text field used by number / text / key-bind rows (outlined, accent ring while focused)
local function fieldBox(parent, w, text, font)
    local box = mk("TextBox", {
        Size = UDim2.new(0, w, 0, 28),
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -14, 0.5, 0),
        BackgroundColor3 = FIELD,
        Text = tostring(text),
        TextColor3 = TEXT,
        TextSize = 12,
        Font = font or Enum.Font.GothamMedium,
        ClearTextOnFocus = false,
        BorderSizePixel = 0,
    }, parent)
    corner(box, 9)
    local st = mk("UIStroke", {Color = LINE, Thickness = 1}, box)
    box.Focused:Connect(function() st.Color = ACCENT end)
    box.FocusLost:Connect(function() st.Color = LINE end)
    return box
end

-- switch on the right; the whole row is clickable
local function addToggle(parent, label, default, onChange, desc)
    local row = rowBase(parent, label, desc, 44, true)

    local track = mk("Frame", {
        Size = UDim2.new(0, 40, 0, 22),
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -14, 0.5, 0),
        BackgroundColor3 = FIELD,
        BorderSizePixel = 0,
    }, row)
    corner(track, 11)
    local trackStroke = mk("UIStroke", {Color = LINE, Thickness = 1}, track)
    local knob = mk("Frame", {
        Size = UDim2.new(0, 16, 0, 16),
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 3, 0.5, 0),
        BackgroundColor3 = DIM,
        BorderSizePixel = 0,
    }, track)
    corner(knob, 8)

    local value = default and true or false

    local function render()
        local posOn, posOff = UDim2.new(1, -19, 0.5, 0), UDim2.new(0, 3, 0.5, 0)
        local info = TweenInfo.new(0.14, Enum.EasingStyle.Quad)
        local okT = pcall(function()
            TweenService:Create(knob, info, {
                Position = value and posOn or posOff,
                BackgroundColor3 = value and Color3.fromRGB(255, 255, 255) or DIM,
            }):Play()
            TweenService:Create(track, info, {BackgroundColor3 = value and ACCENT or FIELD}):Play()
            TweenService:Create(trackStroke, info, {Color = value and ACCENT or LINE}):Play()
        end)
        if not okT then
            knob.Position = value and posOn or posOff
            knob.BackgroundColor3 = value and Color3.fromRGB(255, 255, 255) or DIM
            track.BackgroundColor3 = value and ACCENT or FIELD
            trackStroke.Color = value and ACCENT or LINE
        end
    end
    render()

    row.MouseButton1Click:Connect(function()
        if UI.tapOK[row] and not UI.tapOK[row]() then return end
        value = not value
        render()
        if onChange then pcall(onChange, value) end
    end)

    return {
        -- Set also fires onChange, so state changes made by key binds / floating buttons stay consistent
        Set = function(v)
            value = v and true or false
            render()
            if onChange then pcall(onChange, value) end
        end,
        -- SetSilent only refreshes the switch (no onChange)
        SetSilent = function(v)
            value = v and true or false
            render()
        end,
        Get = function() return value end,
    }
end

local function addNumber(parent, label, default, onEnter, desc)
    local row = rowBase(parent, label, desc, 90, false)
    local box = fieldBox(row, 82, default)
    box.FocusLost:Connect(function()
        local n = tonumber(box.Text)
        if n then
            if onEnter then pcall(onEnter, n) end
        else
            box.Text = tostring(default)
        end
    end)
    return box
end

local function addText(parent, label, default, onEnter, desc)
    local row = rowBase(parent, label, desc, 122, false)
    local box = fieldBox(row, 116, default, Enum.Font.Gotham)
    box.FocusLost:Connect(function()
        if box.Text ~= "" and onEnter then pcall(onEnter, box.Text) end
    end)
    return box
end

local function addButton(parent, label, onClick, color, desc)
    local alt
    label, desc, alt = UI.bi(label, desc)
    local hasNote = desc ~= nil and desc ~= ""
    local base = color or CARD2
    local row = mk("TextButton", {
        Size = UDim2.new(1, 0, 0, hasNote and 52 or 38),
        BackgroundColor3 = base,
        RichText = hasNote,
        TextWrapped = true,
        Text = hasNote and (richEsc(label) .. string.format('\n<font size="10" color="rgb(%d,%d,%d)">', DIM.R * 255, DIM.G * 255, DIM.B * 255) .. richEsc(desc) .. "</font>") or label,
        TextColor3 = TEXT,
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        AutoButtonColor = false,
        BorderSizePixel = 0,
    }, parent)
    corner(row, 11)
    UI.tapOK[row] = UI.tapGuard(row)
    local white = Color3.fromRGB(255, 255, 255)
    local stroke = mk("UIStroke", {Color = base:Lerp(white, 0.16), Thickness = 1}, row)
    local hover = base:Lerp(white, 0.07)
    row.MouseEnter:Connect(function()
        pcall(function()
            TweenService:Create(row, TweenInfo.new(0.12), {BackgroundColor3 = hover}):Play()
            stroke.Color = base:Lerp(white, 0.28)
        end)
    end)
    row.MouseLeave:Connect(function()
        pcall(function()
            TweenService:Create(row, TweenInfo.new(0.12), {BackgroundColor3 = base}):Play()
            stroke.Color = base:Lerp(white, 0.16)
        end)
    end)
    row.MouseButton1Click:Connect(function()
        if UI.tapOK[row] and not UI.tapOK[row]() then return end
        if onClick then pcall(onClick) end
    end)
    register(row, parent, label, desc, nil, alt)
    return row
end

-- real dropdown: opens a list under the control
local function addDropdown(parent, label, options, default, onChange, desc)
    local row = rowBase(parent, label, desc, 126, false)
    local current = options[1]
    for i = 1, #options do
        if options[i] == default then current = options[i] end
    end
    local btn = mk("TextButton", {
        Size = UDim2.new(0, 118, 0, 28),
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -14, 0.5, 0),
        BackgroundColor3 = FIELD,
        Text = "",
        AutoButtonColor = false,
        BorderSizePixel = 0,
    }, row)
    corner(btn, 9)
    local st = mk("UIStroke", {Color = LINE, Thickness = 1}, btn)
    btn.MouseEnter:Connect(function() st.Color = HOVER end)
    btn.MouseLeave:Connect(function() st.Color = LINE end)
    local valueLabel = mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -30, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        Text = tostring(current),
        TextColor3 = TEXT,
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, btn)
    local chev = ICON.make("chevdown", btn, 13, DIM)
    chev.frame.AnchorPoint = Vector2.new(1, 0.5)
    chev.frame.Position = UDim2.new(1, -8, 0.5, 0)
    btn.MouseButton1Click:Connect(function()
        UI.openPopup(btn, options, current, function(opt)
            current = opt
            valueLabel.Text = tostring(opt)
            if onChange then pcall(onChange, opt) end
        end)
    end)
    return {
        Get = function() return current end,
        Set = function(v)
            for i = 1, #options do
                if options[i] == v then
                    current = v
                    valueLabel.Text = tostring(v)
                end
            end
        end,
    }
end

-- click, then press a key: stores KeyCode.Name in S[setting] (Escape clears it)
local function addKeyBind(parent, label, setting, desc)
    local row = rowBase(parent, label, desc, 112, false)
    local btn = mk("TextButton", {
        Size = UDim2.new(0, 104, 0, 28),
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -14, 0.5, 0),
        BackgroundColor3 = FIELD,
        Text = (S[setting] and S[setting] ~= "") and S[setting] or "None",
        TextColor3 = TEXT,
        TextSize = 12,
        Font = Enum.Font.GothamMedium,
        AutoButtonColor = false,
        BorderSizePixel = 0,
    }, row)
    corner(btn, 9)
    local st = mk("UIStroke", {Color = LINE, Thickness = 1}, btn)
    btn.MouseButton1Click:Connect(function()
        UI.capturing = {setting = setting, btn = btn}
        btn.Text = "Nhấn phím..."
        st.Color = ACCENT
    end)
    btn:GetPropertyChangedSignal("Text"):Connect(function()
        if btn.Text ~= "Nhấn phím..." then st.Color = LINE end
    end)
    return btn
end

--==================== PAGE: FARM ====================
addSection(UI.pages.FARM, "Farm quái")
addToggle(UI.pages.FARM, "Auto Farm (đánh quái lấy tiền)", false, function(v)
    S.AutoFarm = v
    T.farmTarget = nil
end)
addNumber(UI.pages.FARM, "Bán kính farm (studs)", S.FarmRange, function(n)
    S.FarmRange = math.clamp(n, 10, 3000)
end)
addNumber(UI.pages.FARM, "Tốc độ đánh (giây)", S.AttackDelay, function(n)
    S.AttackDelay = math.clamp(n, 0.05, 2)
end)
addDropdown(UI.pages.FARM, "Vũ khí cầm khi cày (Farm / Level / Kill Aura)", {"Melee", "Blox Fruit", "Sword", "Gun"}, S.FarmWeapon, function(opt)
    S.FarmWeapon = opt
    U.log("[FARM] vũ khí cày: " .. tostring(opt))
end, "Script tự cầm đúng loại. Blox Fruit bấm thêm phím chiêu, Gun giữ nút bắn")
addToggle(UI.pages.FARM, "Bay trên đầu quái để đánh", S.FarmOverhead, function(v) S.FarmOverhead = v end,
    "Lơ lửng phía trên quái, quái không với tới. Tắt thì đứng cạnh quái như cũ")
addToggle(UI.pages.FARM, "Bring Mob (gom quái cùng tên về một chỗ rồi đánh)", S.BringMob, function(v) S.BringMob = v end,
    "Kiểu BananaHub: quái cùng tên trong 350 studs bị kéo về chỗ con đang đánh")
addNumber(UI.pages.FARM, "Độ cao trên đầu quái (studs)", S.FarmHeight, function(n) S.FarmHeight = math.clamp(n, 2, 40) end,
    "Melee đánh ngắn: nếu không trúng thì hạ thấp xuống")
addToggle(UI.pages.FARM, "Cầm trái: bấm cả phím chiêu", S.FarmUseSkills, function(v) S.FarmUseSkills = v end)
addButton(UI.pages.FARM, "Xem quest hiện tại / tiến độ", function() if T.lvlStatus then T.lvlStatus() end end)
addButton(UI.pages.FARM, "Dạy: nhận quest (tự nhận 1 quest ở NPC)", function() T.teachStart("quest", "nhận một quest ở NPC") end)
addToggle(UI.pages.FARM, "Auto Farm Level (quest theo cấp)", S.AutoLevel, function(v)
    S.AutoLevel = v
    if v then U.log("[LVL] BẬT Auto Farm Level — sẽ nhận quest theo cấp hiện tại") end
end, "Tự nhận quest đúng cấp, bay tới NPC nhận quest rồi đánh quái tương ứng. Đủ 3 biển")

addToggle(UI.pages.FARM, "Auto Secret (40 quest Update 30 — Sea 1)", S.AutoSecret, function(v)
    S.AutoSecret = v
    if v then U.log("[SEC] BẬT Auto Secret — quét 40 Island Secret Sea 1") end
end, "Bay tới từng đảo làm secret quest: TASK tự bấm prompt, BOSS tự đánh, WAIT cần thao tác tay")


addSection(UI.pages.FARM, "Nhặt · Rương · Chỉ số")
addToggle(UI.pages.FARM, "Auto Collect (nhặt tiền rơi)", false, function(v)
    S.AutoCollect = v
end)
addToggle(UI.pages.FARM, "Auto Chest (đi mở rương)", false, function(v)
    S.AutoChest = v
    if not v then CO.chestList = {} end
end)
addToggle(UI.pages.FARM, "Auto Stats (tự cộng điểm)", false, function(v)
    S.AutoStats = v
end)
addText(UI.pages.FARM, "Chỉ số: Melee / Sword / Gun / Defense / Blox Fruit", S.StatName, function(txt)
    S.StatName = txt
end)
addSection(UI.pages.FARM, "Di chuyển · Hiệu năng")
addToggle(UI.pages.FARM, "Bay mượt khi TP xa (chống bị kéo về)", S.SmoothFly, function(v)
    S.SmoothFly = v
end, "Xa hơn mức bên dưới thì bay tới thay vì dịch chuyển tức thì")
addNumber(UI.pages.FARM, "Tốc độ bay (studs/giây)", S.FlySpeed, function(n)
    S.FlySpeed = math.clamp(n, 40, 600)
end, "Chưa hiệu chỉnh cho game. Bị kéo về thì giảm xuống 120-150")
addNumber(UI.pages.FARM, "Độ cao khi bay (studs)", S.FlyAltitude, function(n)
    S.FlyAltitude = math.clamp(n, 0, 200)
end)
addNumber(UI.pages.FARM, "TP thẳng khi gần hơn (studs)", S.SnapMax, function(n)
    S.SnapMax = math.clamp(n, 10, 500)
end)
addNumber(UI.pages.FARM, "Khoảng cách giữ khi đánh (studs)", S.HoldDistance, function(n)
    S.HoldDistance = math.clamp(n, 4, 60)
end)
addNumber(UI.pages.FARM, "Giới hạn TP/giây (chống lag)", S.TPRate, function(n)
    S.TPRate = math.clamp(math.floor(n), 2, 30)
end)
addToggle(UI.pages.FARM, "Zero velocity khi TP (chống trượt)", true, function(v)
    S.StopVelocity = v
end)

--==================== PAGE: BOUNTY ====================
-- Player or NPC Model -> (target, root part). Bounty target first, then farm target, then aim target.
local function currentTarget()
    local cands = {T.bountyTarget, T.farmTarget, AIM.target}
    for i = 1, 3 do
        local t = cands[i]
        local r = T.targetRoot(t)
        if r and r.Parent then return t, r end
    end
    return nil, nil
end

addSection(UI.pages.BOUNTY, "Săn bounty")
addToggle(UI.pages.BOUNTY, "Auto Bounty Hunt (săn đúng phe địch)", false, function(v)
    S.BountyHunt = v
    T.bountyTarget = nil
end)

-- [FIX v2.4] nhóm điều khiển lifecycle
addToggle(UI.pages.BOUNTY, "Sticky Target (bám dai 5s)", true, function(v)
    S.StickyTarget = v
    if not v then T.sticky = nil end
    U.log("Sticky Target: " .. (v and "BẬT" or "TẮT"))
end)
addNumber(UI.pages.BOUNTY, "Thời gian bám dai (giây)", S.StickyTime, function(n)
    S.StickyTime = math.clamp(n, 1, 60)
end)
addSection(UI.pages.BOUNTY, "Sống sót · Flee · Dodge")
addToggle(UI.pages.BOUNTY, "Tự chạy khi yếu máu (Flee)", true, function(v)
    S.AutoFlee = v
    if not v then T.fleeing = false end
    U.log("Flee: " .. (v and "BẬT" or "TẮT"))
end)
addNumber(UI.pages.BOUNTY, "Ngưỡng HP bỏ chạy (%)", S.FleeHp, function(n)
    S.FleeHp = math.clamp(n, 5, 90)
    if S.FleeExit <= S.FleeHp then S.FleeExit = math.min(100, S.FleeHp + 10) end
end)
addNumber(UI.pages.BOUNTY, "Hồi máu để quay lại (%)", S.FleeExit, function(n)
    S.FleeExit = math.clamp(math.max(n, S.FleeHp + 1), 10, 100)
end)
addNumber(UI.pages.BOUNTY, "Thời gian chạy tối đa (giây)", S.FleeTime, function(n)
    S.FleeTime = math.clamp(n, 1, 30)
end)
addNumber(UI.pages.BOUNTY, "Khoảng cách mỗi lần chạy (studs)", S.FleeDist, function(n)
    S.FleeDist = math.clamp(n, 10, 200)
end)
addToggle(UI.pages.BOUNTY, "Auto Dodge (né khi HP thấp)", true, function(v)
    S.AutoDodge = v
    U.log("Auto Dodge: " .. (v and "BẬT" or "TẮT"))
end)
addToggle(UI.pages.BOUNTY, "Né chiêu địch (thử nghiệm)", S.DodgeSkills, function(v)
    S.DodgeSkills = v
    U.log("Né chiêu địch: " .. (v and "BẬT" or "TẮT"))
end, "Địch quay mặt về bạn và bắt đầu animation đòn thì bước ngang. Có thể kích cả khi đánh thường")
addNumber(UI.pages.BOUNTY, "Tầm theo dõi địch (studs)", S.DodgeSkillRange, function(n)
    S.DodgeSkillRange = math.clamp(n, 10, 150)
end)
addNumber(UI.pages.BOUNTY, "Bước né ngang (studs)", S.DodgeStep, function(n)
    S.DodgeStep = math.clamp(n, 4, 40)
end)
addNumber(UI.pages.BOUNTY, "Nghỉ giữa 2 lần né (giây)", S.DodgeSkillCD, function(n)
    S.DodgeSkillCD = math.clamp(n, 0.3, 10)
end)
addNumber(UI.pages.BOUNTY, "Ngưỡng HP để né (%)", S.DodgeHp, function(n)
    S.DodgeHp = math.clamp(n, 5, 90)
end)
addNumber(UI.pages.BOUNTY, "Thời gian né (giây)", S.DodgeTime, function(n)
    S.DodgeTime = math.clamp(n, 0.3, 10)
end)
addNumber(UI.pages.BOUNTY, "Giới hạn thời gian 1 target (giây · 0 = không giới hạn)", S.MaxTargetTime, function(n)
    S.MaxTargetTime = math.max(0, math.floor(n))
end)
addSection(UI.pages.BOUNTY, "Chọn mục tiêu")
addToggle(UI.pages.BOUNTY, "Chỉ săn người có bounty > 0", false, function(v)
    S.OnlyBountyGt0 = v
end)
addToggle(UI.pages.BOUNTY, "Phát hiện phục kích (60 studs)", true, function(v)
    S.AmbushRange = v and 60 or 0
    U.log("Chống phục kích: " .. (v and "BẬT" or "TẮT"))
end)
addToggle(UI.pages.BOUNTY, "Anti Reset (chặn reset nhân vật)", true, function(v)
    S.AntiReset = v
    U.log("Anti Reset: " .. (v and "BẬT" or "TẮT"))
end)
addNumber(UI.pages.BOUNTY, "Chờ sau kill (giây)", S.KillWait, function(n)
    S.KillWait = math.clamp(n, 0, 5)
end)
addNumber(UI.pages.BOUNTY, "Đứng yên trước khi quay về (giây)", S.ReturnDelay, function(n)
    S.ReturnDelay = math.clamp(n, 0, 20)
end)
addToggle(UI.pages.BOUNTY, "Chỉ săn người KHÁC phe", true, function(v)
    S.OnlyOtherFaction = v
    T.bountyTarget = nil
    U.log("Lọc phe: " .. (v and "BẬT" or "TẮT"))
end)
addToggle(UI.pages.BOUNTY, "Người chưa rõ phe = địch", true, function(v)
    S.UnknownIsEnemy = v
end)
addButton(UI.pages.BOUNTY, "Phe của tôi: Auto  (bấm để đổi)", function()
    if S.FactionMode == "Auto" then
        S.FactionMode = "Marine"
    elseif S.FactionMode == "Marine" then
        S.FactionMode = "Pirate"
    else
        S.FactionMode = "Auto"
    end
    FR.mine(true)
    U.log("Phe = " .. S.FactionMode .. " (nhận diện: " .. FR.label(FR.MY) .. ")")
end, Color3.fromRGB(30, 48, 34))

addToggle(UI.pages.BOUNTY, "Bám theo mục tiêu (follow)", true, function(v)
    S.BountyFollow = v
end)
addNumber(UI.pages.BOUNTY, "Bounty tối thiểu (0 = mọi người)", S.MinBounty, function(n)
    S.MinBounty = math.max(0, math.floor(n))
end)
addToggle(UI.pages.BOUNTY, "Lưu vị trí & CHỈ quay về sau kill + chờ", false, function(v)
    S.ReturnAfter = v
    if v then
        local root = U.hrp()
        if root then T.savedCF = root.CFrame end
    end
end)
addSection(UI.pages.BOUNTY, "Thao tác nhanh")
addButton(UI.pages.BOUNTY, "TP tới địch gần nhất", function()
    local p = BQ.pick()
    if p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
        CMB.setPos(p.Character.HumanoidRootPart.Position, true)
    end
end, Color3.fromRGB(46, 28, 33))
addButton(UI.pages.BOUNTY, "Bỏ khoá mục tiêu", function()
    S.LockName = nil
    T.returnAt = nil
    T.clearTarget("người dùng bấm")
    AIM.target = nil
    U.log("đã bỏ khoá mục tiêu")
end)
addButton(UI.pages.BOUNTY, "Quay lại vị trí đã lưu", function()
    if T.savedCF then CMB.setCF(T.savedCF, true) end
end)
addToggle(UI.pages.BOUNTY, "Tự hop server khi hết mục tiêu (10s)", false, function(v)
    S.HopNoTarget = v
    T.noTarget = 0
end)
addButton(UI.pages.BOUNTY, "Lock Camera & TP", function()
    local t, r = currentTarget()
    if not r then
        U.log("Không có target để khóa camera")
        return
    end
    CMB.engage(r, true)
    AIM.aimAt(r, 1.5, true)
    U.log("Đã khóa camera + TP tới: " .. tostring(t.Name))
end, Color3.fromRGB(255, 165, 0))

-- [FIX v2.5] nút Macro Combo đầy đủ (Z X C V F) kèm camera lock + TP target
addSection(UI.pages.BOUNTY, "Macro combo")
addToggle(UI.pages.BOUNTY, "Macro Combo Auto (Z X C V F)", false, function(v)
    S.AutoSkill = v
    AIM.skillIdx = 0
    AIM.lastSkill = 0
end)
addToggle(UI.pages.BOUNTY, "Bay tới địch khi combo", true, function(v)
    S.SkillChase = v
end)
addNumber(UI.pages.BOUNTY, "Delay macro combo (giây)", S.SkillDelay, function(n)
    S.SkillDelay = math.clamp(n, 0.1, 3)
end)
addNumber(UI.pages.BOUNTY, "Tầm macro combo (studs)", S.SkillRange, function(n)
    S.SkillRange = math.clamp(n, 10, 2000)
end)
addToggle(UI.pages.BOUNTY, "Combo kèm đánh tay", true, function(v)
    S.SkillWithMelee = v
end)
addButton(UI.pages.BOUNTY, "Combo tất cả loại trái (Z X C V F + tất cả frame)", function()
    if not S.AutoSkill then U.log("Hãy bật Macro Combo Auto trước") end
    local t, r = currentTarget()
    if r then
        AIM.aimAt(r, 1.5, true)
        U.log("Đã khóa camera vào: " .. tostring(t.Name))
    else
        U.log("Không có target")
    end
end, Color3.fromRGB(255, 140, 0))

--==================== PAGE: AIMBOT (Combat) ====================
do
    local P = UI.pages.AIMBOT
    addSection(P, "Aimbot")
    UI.ctl.AimBot = addToggle(P, "Aimbot (Camera Lock)", S.AimBot, function(v)
        S.AimBot = v
        if not v and not S.SkillAim and not S.AutoSkill then AIM.target = nil end
        UI.syncFloats()
    end, "Khoá camera vào mục tiêu (cũng có nút nổi Camera Lock)")
    addToggle(P, "Silent Aim (skill, bắn súng)", S.MagicBullet, function(v)
        S.MagicBullet = v
        if v then
            pcall(AIM.installMagic)
            if S.MouseHook then pcall(AIM.installMouse) end
        end
    end, "Bẻ điểm ngắm của remote chiêu / súng về mục tiêu gần nhất, không xoay camera")
    addDropdown(P, "Silent Aim phạm vi", {"Tool+BF", "Any"}, S.MagicScope, function(v)
        S.MagicScope = v
    end, "Tool+BF = remote trong Tool / Remotes / CommE · Any = mọi remote có toạ độ gần bạn (mạnh tay)")
    addDropdown(P, "Skill Aim Mode", {"Silent", "Camera", "Both"}, S.SkillMode, function(v)
        S.SkillMode = v
        U.log("Skill Aim Mode = " .. v)
    end, "Silent = chiêu bay vào địch, KHÔNG xoay camera của bạn · Camera = khoá camera · Both = cả hai")
    addToggle(P, "Mouse.Hit override", S.MouseHook, function(v)
        S.MouseHook = v
        if v then pcall(AIM.installMouse) end
    end, "Game đọc vị trí chuột / chạm sẽ nhận vị trí địch khi bấm chiêu. Tắt nếu thấy giật")
    addToggle(P, "Quay người về địch khi bấm chiêu", S.SkillFace, function(v)
        S.SkillFace = v
    end, "Chỉ xoay nhân vật, không xoay camera")
    addText(P, "Chọn đích danh (tên người chơi)", S.LockName or "", function(txt)
        local q = string.lower(tostring(txt))
        S.LockName = nil
        if q ~= "" then
            local list = Players:GetPlayers()
            for i = 1, #list do
                local p = list[i]
                if p ~= LP and (string.find(string.lower(p.Name), q, 1, true)
                    or string.find(string.lower(p.DisplayName), q, 1, true)) then
                    S.LockName = p.Name
                    break
                end
            end
        end
        AIM.target = nil
        U.log(S.LockName and ("Khoá đích danh: " .. S.LockName) or "Bỏ khoá đích danh / không tìm thấy")
    end, "Gõ một phần tên. Để trống = tự chọn theo 'Chọn mục tiêu theo'")
    addDropdown(P, "Aim Target", {"Player", "Mob", "Both"}, S.AimTarget, function(v)
        S.AimTarget = v
        AIM.target = nil
    end, "Ngắm người chơi, quái hay cả hai")
    addDropdown(P, "Chọn mục tiêu theo", {"Distance", "FOV", "Low HP"}, S.AimSelect, function(v)
        S.AimSelect = v
    end, "Distance = gần nhất · FOV = gần tâm màn hình · Low HP = máu thấp nhất")
    addToggle(P, "FOV Circle", S.FovCircle, function(v)
        S.FovCircle = v
        UI.updateFov()
    end, "Hiện vòng tròn FOV giữa màn hình (bán kính tính bằng pixel)")
    addNumber(P, "FOV Size (bán kính px)", S.FovSize, function(n)
        S.FovSize = math.clamp(n, 20, 1500)
        UI.updateFov()
    end, "Nên 120-300")
    addToggle(P, "Giới hạn aim trong FOV", S.FovLimit, function(v)
        S.FovLimit = v
        UI.updateFov()
        AIM.target = nil
    end, "Chỉ chọn mục tiêu nằm trong vòng tròn. Tắt = Silent Aim 360°")
    addToggle(P, "Skill Aim (bấm chiêu là khoá vào địch)", S.SkillAim, function(v)
        S.SkillAim = v
    end, "Phím Z X C V F và nút chiêu trên điện thoại: chiêu bay vào địch gần nhất dù bạn nhìn chỗ khác")
    addToggle(P, "Skill luôn ngắm PLAYER (mọi tầm, mọi góc)", S.SkillForcePlayer, function(v)
        S.SkillForcePlayer = v
        AIM.target = nil
    end, "Bật: chiêu luôn nhắm người chơi, bỏ qua tầm ngắm và vòng FOV. Tự tắt khi Auto Farm / Auto Level chạy hoặc Aim Target = Mob")
    addToggle(P, "Hết địch khác phe thì ngắm player gần nhất", S.SkillAnyPlayerFallback, function(v)
        S.SkillAnyPlayerFallback = v
    end, "Chỉ có tác dụng khi 'Chỉ aim người KHÁC phe' đang bật")
    addToggle(P, "Chỉ aim người KHÁC phe", S.AimOnlyEnemy, function(v)
        S.AimOnlyEnemy = v
    end)
    addToggle(P, "Ưu tiên player hơn quái (chế độ Both)", S.AimPreferPlayer, function(v)
        S.AimPreferPlayer = v
    end)
    addNumber(P, "Tầm ngắm (studs)", S.AimRange, function(n)
        S.AimRange = math.clamp(n, 10, 2000)
    end)
    addNumber(P, "Độ mượt (0.1 mượt · 1 = bám cứng)", S.AimSmooth, function(n)
        S.AimSmooth = math.clamp(n, 0.05, 1)
    end)
    addText(P, "Bộ phận: Head / HumanoidRootPart / UpperTorso", S.AimPart, function(txt)
        local t = tostring(txt)
        if t == "Head" or t == "HumanoidRootPart" or t == "UpperTorso" or t == "Torso" then
            S.AimPart = t
        end
    end)
    addNumber(P, "Giữ aim sau khi bấm chiêu (giây)", S.AimWindow, function(n)
        S.AimWindow = math.clamp(n, 0.05, 3)
    end)
    addToggle(P, "Đoán hướng chạy (predict)", S.AimPred, function(v)
        S.AimPred = v
    end)
    addNumber(P, "Độ đón đầu (giây · 0.12 mặc định)", S.AimLead, function(n)
        S.AimLead = math.clamp(n, 0, 0.5)
    end)
    addNumber(P, "Tốc độ đạn (studs/s · 0 = chỉ đón đầu cố định)", S.ProjSpeed, function(n)
        S.ProjSpeed = math.clamp(n, 0, 5000)
    end)
    addToggle(P, "Chỉ aim khi giữ chuột phải", S.AimHold, function(v)
        S.AimHold = v
    end)
    addToggle(P, "Click chuột trái (cầm tool) cũng aim", S.AimOnClick, function(v)
        S.AimOnClick = v
    end)

    addSection(P, "Auto combo (phím Z X C V F)")
    addToggle(P, "Auto Combo", S.AutoSkill, function(v)
        S.AutoSkill = v
        AIM.skillIdx = 0
        AIM.lastSkill = 0
    end, "Tự bay tới địch rồi dùng chiêu bằng tool đang cầm")
    addToggle(P, "Bay tới địch khi combo", S.SkillChase, function(v)
        S.SkillChase = v
    end, "TP (có giới hạn tần suất) tới gần mục tiêu rồi mới bắn")
    addToggle(P, "Combo kèm đánh tay", S.SkillWithMelee, function(v)
        S.SkillWithMelee = v
    end)
    addNumber(P, "Delay chiêu (giây)", S.SkillDelay, function(n)
        S.SkillDelay = math.clamp(n, 0.1, 3)
    end)
    addNumber(P, "Tầm sài chiêu (studs)", S.SkillRange, function(n)
        S.SkillRange = math.clamp(n, 5, 200)
    end)
    addToggle(P, "Tự cầm Blox Fruit khi sài chiêu", S.AutoEquipFruit, function(v)
        S.AutoEquipFruit = v
    end)
    addToggle(P, "Áp sát trước khi sài chiêu (> 12 studs)", S.SkillTPBefore, function(v)
        S.SkillTPBefore = v
        S.SkillTP = v
    end)
    addToggle(P, "Skill Lock Check (báo chiêu không phát)", S.SkillLockCheck, function(v)
        S.SkillLockCheck = v
    end)

    addSection(P, "Fast Attack / Fruit M1")
    addToggle(P, "Fast Attack", S.FastAttack, function(v)
        S.FastAttack = v
        FAST.nextAt = 0
        U.log("Fast Attack: " .. (v and "BẬT" or "TẮT"))
    end, "Cầm vũ khí đã chọn, ngắm mục tiêu và click liên tục. Giới hạn bởi cooldown của game")
    addDropdown(P, "Vũ khí", {"Blox Fruit", "Melee", "Sword", "Gun"}, S.FastWeapon, function(v)
        S.FastWeapon = v
    end, "Blox Fruit = M1 bằng trái ác quỷ")
    addNumber(P, "Tốc độ click (giây · nhỏ = nhanh)", S.FastRate, function(n)
        S.FastRate = math.clamp(n, 0.03, 1)
    end)
    addNumber(P, "Tầm đánh (studs)", S.FastRange, function(n)
        S.FastRange = math.clamp(n, 5, 400)
    end)
    addToggle(P, "Ngắm vào mục tiêu khi đánh", S.FastAim, function(v)
        S.FastAim = v
    end)

    addSection(P, "Kill Aura")
    addToggle(P, "Kill Aura", S.KillAura, function(v)
        S.KillAura = v
        U.log("Kill Aura: " .. (v and "BẬT" or "TẮT"))
    end, "Đánh mục tiêu trong bán kính, không TP. Log hiện tên mục tiêu + tool đang cầm")
    addNumber(P, "Bán kính Aura (studs)", S.AuraRange, function(n)
        S.AuraRange = math.clamp(n, 5, 200)
    end)
    addDropdown(P, "Aura đánh", {"Mob", "Player", "Both"}, S.AuraTarget, function(v)
        S.AuraTarget = v
    end, "Both = quái và người chơi (địch khác phe nếu bật chỉ-aim-người-khác-phe)")
    addNumber(P, "Tốc độ Aura (giây giữa 2 đòn)", S.AuraRate, function(n)
        S.AuraRate = math.clamp(n, 0.02, 1)
    end, "Càng nhỏ càng nhanh, nhưng đòn thật vẫn bị cooldown đánh thường của game giới hạn")
    addToggle(P, "Aura tự áp sát", S.AuraChase, function(v)
        S.AuraChase = v
    end, "Mục tiêu xa hơn tầm với thì bay sát lại để đòn tới")
    addNumber(P, "Tầm với đòn đánh (studs)", S.AuraReach, function(n)
        S.AuraReach = math.clamp(n, 3, 25)
    end, "Chưa hiệu chỉnh cho game")
    addToggle(P, "Fast Hit (thử nghiệm, học từ đòn thật)", S.FastHit, function(v)
        S.FastHit = v
        U.log("Fast Hit: " .. (v and "BẬT · đánh trúng địch 1 lần bằng tay để script học mẫu" or "TẮT"))
    end, "Replay lại gói RegisterHit bạn vừa đánh thật. Cần Silent Aim bật; chưa kiểm chứng server có nhận")
    addToggle(P, "Fast Hit Inf Range (xuyên bản đồ, quét R15)", S.FastHitInf, function(v)
        S.FastHitInf = v
        if v then pcall(AIM.installMagic) end
        U.log("Inf Range Hit: " .. (v and "BẬT · mỗi nhịp quét TẤT CẢ khung R15, không giới hạn tầm" or "TẮT"))
    end, "[v4.3.1] Replay RegisterHit vào Head/Torso/Arms/Legs — server nhận nhiều hit/bnịp, đánh xa vô hạn. Cần Fast Hit đã học mẫu")
    addNumber(P, "Nhịp quét Inf Range (giây)", S.InfRate, function(n)
        S.InfRate = math.clamp(n, 0.02, 1)
    end, "Càng nhỏ càng nhiều hit server nhận; quá thấp có thể bị server nghi ngờ")
    addButton(P, "Xem mẫu đòn đã học", function()
        AIM.hitSummary()
    end)
    addNumber(P, "Tầm bắn của Aura khi cầm súng (studs)", S.AuraGunRange, function(n)
        S.AuraGunRange = math.clamp(n, 10, 300)
    end, "Cầm súng: Aura giữ nút bắn khi có địch trong tầm này")
    addDropdown(P, "Vũ khí Aura", {"Held", "Any", "Melee", "Sword", "Gun", "Blox Fruit"}, S.AuraWeapon, function(v)
        S.AuraWeapon = v
    end, "Held = cầm Melee/Sword là tự đánh (không đổi vũ khí) · Any = cầm gì cũng đánh · còn lại tự cầm đúng loại (khớp Tool.ToolTip, chưa kiểm chứng)")
    addToggle(P, "Tự cầm vũ khí cho Aura", S.AuraAutoEquip, function(v)
        S.AuraAutoEquip = v
    end)
    addDropdown(P, "Cách đánh", {"Tool", "VirtualUser", "Both"}, S.AttackMethod, function(v)
        S.AttackMethod = v
    end, "Tool = Tool:Activate() · VirtualUser = click ảo · Both = cả hai")
    addToggle(P, "Cho phép mouse1click (chỉ PC)", S.MouseClickFallback, function(v)
        S.MouseClickFallback = v
    end, "Trên điện thoại sẽ hiện con trỏ chuột, nên mặc định tắt")

    addSection(P, "Kiểm tra")
    addButton(P, "Test aim: chọn + khoá mục tiêu", function()
        AIM.pick()
        local m = AIM.modelOf(AIM.target)
        local part = m and AIM.partOf(m) or nil
        if part then
            AIM.aimAt(part, 1.5, true)
            local nm = AIM.target and AIM.target.Name or "?"
            local f = "?"
            local ok, isPlr = pcall(function() return AIM.target:IsA("Player") end)
            if ok and isPlr then f = FR.label(FR.of(AIM.target)) end
            U.log("Aim -> " .. nm .. " [" .. f .. "]")
        else
            U.log("Aim: không thấy mục tiêu trong tầm/FOV")
        end
    end)
    addButton(P, "Bỏ khoá ngắm", function()
        S.LockName = nil
        AIM.target = nil
    end)
end

--==================== PAGE: HAKI ====================
addSection(UI.pages.HAKI, "Buso · Ken · Race")
addToggle(UI.pages.HAKI, "Auto Buso (Haki màu / Busoshoku)", true, function(v)
    S.AutoBuso = v
    HK.busoTries = 0
    U.log("Auto Buso: " .. (v and "BẬT" or "TẮT"))
end)
addNumber(UI.pages.HAKI, "Bắn lại Buso mỗi (giây)", S.BusoDelay, function(n)
    S.BusoDelay = math.clamp(n, 0.3, 30)
end)
addToggle(UI.pages.HAKI, "Auto Ken (Haki Quan sát)", true, function(v)
    S.AutoKen = v
    HK.kenTries = 0
    U.log("Auto Ken: " .. (v and "BẬT" or "TẮT"))
end)
addNumber(UI.pages.HAKI, "Bắn lại Ken mỗi (giây)", S.KenDelay, function(n)
    S.KenDelay = math.clamp(n, 0.3, 30)
end)
addButton(UI.pages.HAKI, "Bật Buso ngay", function()
    Hitch.buso = 0
    if HK.fireBuso() then U.log("Buso -> đã gửi") else U.log("Buso -> remote không phản hồi") end
end, Color3.fromRGB(44, 30, 30))
addButton(UI.pages.HAKI, "Bật Ken ngay", function()
    Hitch.ken = 0
    if HK.fireKen() then U.log("Ken -> đã gửi") else U.log("Ken -> remote không phản hồi") end
end, Color3.fromRGB(30, 40, 52))
addToggle(UI.pages.HAKI, "Auto Race V3 (bấm T ngay khi hồi chiêu xong)", S.AutoRace, function(v)
    S.AutoRace = v
    U.log("Auto Race: " .. (v and "BẬT" or "TẮT"))
end)
addNumber(UI.pages.HAKI, "Thử bấm Race V3 mỗi (giây)", S.RaceDelay, function(n)
    S.RaceDelay = math.clamp(n, 1, 60)
end)
addToggle(UI.pages.HAKI, "Chỉ bấm T khi RaceEnergy đủ (thử nghiệm)", S.RaceUseEnergy, function(v)
    S.RaceUseEnergy = v
end, "Tên RaceEnergy là tên cộng đồng, chưa kiểm chứng. Mặc định tắt: chỉ dựa vào nhịp hồi chiêu")
addNumber(UI.pages.HAKI, "Ngưỡng năng lượng Race", S.RaceEnergyAt, function(n)
    S.RaceEnergyAt = n
end, "Chưa biết thang đo: xem dòng [RACE] energy = ... trong Nhật ký")
addButton(UI.pages.HAKI, "Xem giá trị nhân vật (Rage / Race ...)", function()
    HK.dumpValues()
end)
addText(UI.pages.HAKI, "Phím race (T / Y / H ...)", S.RaceKey, function(txt)
    S.RaceKey = tostring(txt):upper()
end)
addSection(UI.pages.HAKI, "Race V4 · Rage")
addToggle(UI.pages.HAKI, "Auto V4 (bấm Y khi thanh nộ đầy)", S.AutoV4, function(v)
    S.AutoV4 = v
    U.log("Auto V4: " .. (v and "BẬT" or "TẮT"))
end, "Theo wiki: thanh dưới thanh năng lượng, đầy thì bấm Y. Đọc giá trị Rage nếu có, không thì bấm theo nhịp")
addNumber(UI.pages.HAKI, "Ngưỡng Rage để bật V4 (0 = tự nhận)", S.V4RageAt, function(n)
    S.V4RageAt = n
end, "0: coi là đầy khi giá trị ngừng tăng ở mức cao nhất đã thấy. Xem dòng [V4] Rage = ... trong Nhật ký")
addText(UI.pages.HAKI, "Phím V4", S.V4Key, function(txt)
    S.V4Key = tostring(txt):upper()
end, "Mặc định Y (chưa kiểm chứng)")
addButton(UI.pages.HAKI, "Xem Rage ngay", function()
    local v = HK.rageValue()
    U.log("[V4] Rage = " .. tostring(v) .. " · ngưỡng " .. tostring(S.V4RageAt))
end)
addButton(UI.pages.HAKI, "Xem trạng thái Haki", function()
    U.log("Buso=" .. (HK.busoOn() and "ON" or "OFF") ..
        " · Ken=" .. (HK.kenOn() and "ON" or "OFF") ..
        " · Phe=" .. tostring(FR.MY) ..
        " · CommE=" .. tostring(CommE ~= nil) ..
        " · CommF=" .. tostring(CommF ~= nil))
end)

--==================== PAGE: INFO / GENERAL / ESP / MACRO / KEYBIND ====================
do  -- INFO
    local P = UI.pages.INFO
    addSection(P, "Trạng thái")
    local card = mk("Frame", {Size = UDim2.new(1, 0, 0, 84), BackgroundColor3 = CARD, BorderSizePixel = 0}, P)
    corner(card, 12)
    mk("UIStroke", {Color = LINE, Thickness = 1}, card)
    infoLabel = mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -24, 1, -16),
        Position = UDim2.new(0, 12, 0, 8),
        Text = "",
        TextColor3 = TEXT,
        TextSize = 11,
        Font = Enum.Font.Code,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, card)

    addSection(P, "Players gần nhất")
    local nearCard = mk("Frame", {Size = UDim2.new(1, 0, 0, 96), BackgroundColor3 = CARD, BorderSizePixel = 0}, P)
    corner(nearCard, 12)
    mk("UIStroke", {Color = LINE, Thickness = 1}, nearCard)
    nearLabel = mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -24, 1, -12),
        Position = UDim2.new(0, 12, 0, 6),
        Text = "",
        TextColor3 = TEXT,
        TextSize = 10,
        Font = Enum.Font.Code,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, nearCard)

    addSection(P, "Nhật ký")
    local logCard = mk("Frame", {Size = UDim2.new(1, 0, 0, 84), BackgroundColor3 = CARD, BorderSizePixel = 0}, P)
    corner(logCard, 12)
    mk("UIStroke", {Color = LINE, Thickness = 1}, logCard)
    logLabel = mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -24, 1, -12),
        Position = UDim2.new(0, 12, 0, 6),
        Text = "",
        TextColor3 = DIM,
        TextSize = 10,
        Font = Enum.Font.Code,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        TextWrapped = true,
    }, logCard)

    addSection(P, "Công cụ")
    addToggle(P, "Remote Spy (ghi remote chiêu)", S.RemoteSpy, function(v)
        S.RemoteSpy = v
        if v then pcall(AIM.installMagic) end
        U.log("Remote Spy: " .. (v and "BẬT · dùng chiêu bằng tay 1-2 lần" or "TẮT"))
    end, "Ghi tên remote + kiểu tham số khi bạn dùng chiêu. Dán kết quả cho mình để chỉnh Silent Aim")
    addButton(P, "Copy danh sách remote đã thấy", function()
        local lines = {}
        for k, e in pairs(AIM.spy) do
            lines[#lines + 1] = k .. "  x" .. tostring(e.n) .. "  (" .. e.sig .. ")"
        end
        table.sort(lines)
        local text = table.concat(lines, "\n")
        local copied = false
        if setclipboard then
            copied = pcall(setclipboard, text)
        elseif toclipboard then
            copied = pcall(toclipboard, text)
        end
        U.log("[SPY] " .. tostring(#lines) .. " remote · " .. (copied and "đã copy" or "không copy được"))
    end, Color3.fromRGB(34, 40, 58))
    addButton(P, "SELF-TEST tất cả chức năng", function()
        local list = {
            {"Players", function() return #Players:GetPlayers() end},
            {"Nhan vat", function() return U.hum() ~= nil end},
            {"Phe", function() FR.mine(true); return FR.MY end},
            {"Bounty", function() return tostring(BQ.of(LP)) end},
            {"Danh sach quai", function() EN.refresh(); return #EN.list end},
            {"Aim pick", function() AIM.pick(); return tostring(AIM.target and AIM.target.Name) end},
            {"Camera lock", function() AIM.lockCam(true); AIM.lockCam(false); return true end},
            {"Magic hook", function() return AIM.installMagic() end},
            {"Skill press", function() return AIM.skillReady(Enum.KeyCode.Z) end},
            {"Buso", function() return HK.fireBuso() end},
            {"Ken", function() return HK.fireKen() end},
            {"TP (tại chỗ)", function() local r = U.hrp(); return r ~= nil and CMB.setCF(r.CFrame, true) end},
            {"Farm step", function() T.farmStep(); return true end},
            {"Bounty step", function() T.bountyStep(); return true end},
            {"Aura step", function() T.auraStep(); return true end},
            {"Tool Melee", function() return CMB.findTool("Melee") ~= nil end},
            {"Tool Sword", function() return CMB.findTool("Sword") ~= nil end},
            {"Tool Gun", function() return CMB.findTool("Gun") ~= nil end},
            {"Tool Fruit", function() return CMB.findTool("Blox Fruit") ~= nil end},
            {"Macro build", function() MACRO.build(); return #MACRO.seq end},
            {"Collect", function() CO.collectStep(); return true end},
            {"Chest scan", function() CO.startChestScan(); return true end},
            {"ESP player", function() MISC.espStep(); local n = 0; for _ in pairs(MISC.esp) do n = n + 1 end; return n end},
            {"ESP NPC", function() MISC.espNpcStep(); local n = 0; for _ in pairs(MISC.npcEsp) do n = n + 1 end; return n end},
            {"Move", function() MOVE.step(0.016); return true end},
            {"Stats", function() MISC.statsStep(); return true end},
            {"Profile", function() PF.refresh(); return PF.na .. "/" .. PF.total end},
            {"UI status", function() updateStatus(); return lastStatus end},
        }
        local okN, failN, fails = 0, 0, {}
        for i = 1, #list do
            local name, fn = list[i][1], list[i][2]
            local ok, res = pcall(fn)
            if ok and res ~= false and res ~= nil then
                okN = okN + 1
            else
                failN = failN + 1
                fails[#fails + 1] = name .. (ok and " (false/nil)" or " (error)")
            end
        end
        U.log("SELF-TEST: " .. tostring(okN) .. " OK / " .. tostring(failN) .. " FAIL")
        if failN > 0 then U.log("FAIL: " .. table.concat(fails, ", ")) end
    end, Color3.fromRGB(40, 34, 52), "Chạy thử từng chức năng (không dịch chuyển bạn)")
    addButton(P, "Tắt tất cả chức năng", function()
        S.AutoSecret = false
        S.AutoFarm = false
        S.BountyHunt = false
        S.KillAura = false
        S.AutoCollect = false
        S.AutoChest = false
        S.AutoStats = false
        S.AimBot = false
        S.AutoSkill = false
        S.MacroOn = false
        MOVE.setSpeed(false)
        MOVE.setWater(false)
        MOVE.setNoClip(false)
        S.FastAttack = false
        S.SuperJump = false
        S.FpsBoost = false
        FPSB.disable()
        T.farmTarget = nil
        T.bountyTarget = nil
        AIM.target = nil
        CO.chestList = {}
        for _, c in pairs(UI.ctl) do pcall(c.SetSilent, false) end
        UI.syncFloats()
        U.log("Đã tắt tất cả")
    end, Color3.fromRGB(58, 28, 30))
end

do  -- GENERAL
    local P = UI.pages.GENERAL
    addSection(P, "Di chuyển")
    UI.ctl.SpeedOn = addToggle(P, "Speed Boost", S.SpeedOn, function(v)
        MOVE.setSpeed(v)
        U.log("Speed Boost: " .. (v and "BẬT" or "TẮT") .. " (" .. tostring(S.Speed) .. " · " .. tostring(S.SpeedMode) .. ")")
    end, "Ghi tốc độ TRƯỚC bước vật lý (Stepped + render cuối) để thắng game ghi đè mỗi frame")
    addDropdown(P, "Kiểu tăng tốc", {"Auto", "WalkSpeed", "CFrame"}, S.SpeedMode, function(v)
        S.SpeedMode = v
    end, "Auto = WalkSpeed + bù CFrame nếu tốc độ đo được thấp hơn · CFrame = chỉ dịch chuyển thêm")
    addNumber(P, "Tốc độ", S.Speed, function(n)
        S.Speed = math.clamp(n, 8, 300)
    end, "16 = bình thường")
    UI.ctl.SuperJump = addToggle(P, "Super Jump", S.SuperJump, function(v)
        S.SuperJump = v
        if not v then
            local h = U.hum()
            if h and MOVE.origJP then pcall(function() h.JumpPower = MOVE.origJP end) end
            MOVE.origJP = nil
        end
    end, "Nghe JumpRequest + Humanoid.Jump + trạng thái Jumping, đẩy vận tốc lên và đặt JumpPower")
    addNumber(P, "Lực nhảy", S.JumpPower, function(n)
        S.JumpPower = math.clamp(n, 30, 400)
    end, "Càng cao nhảy càng cao")
    UI.ctl.NoClip = addToggle(P, "No Clip (đi xuyên vật)", S.NoClip, function(v)
        MOVE.setNoClip(v)
        U.log("No Clip: " .. (v and "BẬT" or "TẮT"))
    end, "Tắt va chạm của nhân vật mỗi bước. Tắt đi sẽ khôi phục")
    UI.ctl.WaterWalk = addToggle(P, "Đi trên nước", S.WaterWalk, function(v)
        MOVE.setWater(v)
    end, "Nền vô hình dưới chân đúng mực nước. Nếu không ăn: bấm Water Debug rồi gửi log")
    addDropdown(P, "Kiểu nước", {"Auto", "Part"}, S.WaterMode, function(v)
        S.WaterMode = v
        if S.WaterWalk then
            WATER.disable()
            WATER.enable()
        end
    end, "Auto = Y thủ công > lúc bơi > Terrain · Part = bật va chạm part tên 'water' trong Map")
    addNumber(P, "Mực nước Y (0 = tự dò)", S.WaterY, function(n)
        S.WaterY = n
    end, "Đặt tay nếu tự dò sai. Bấm nút dưới khi đang bơi để lấy giá trị")
    addButton(P, "Lấy mực nước từ chỗ đang bơi", function()
        local r = U.hrp()
        if r then
            S.WaterY = math.floor((r.Position.Y + 1) * 10) / 10
            U.log("WaterY = " .. tostring(S.WaterY) .. " (nhập lại vào ô trên nếu muốn chỉnh)")
        end
    end, Color3.fromRGB(34, 40, 58))
    addButton(P, "Water Debug (ghi log để gửi mình)", function()
        WATER.debug()
    end, Color3.fromRGB(34, 40, 58))

    addSection(P, "Hiệu năng (fix lag)")
    UI.ctl.FpsBoost = addToggle(P, "FPS Boost", S.FpsBoost, function(v)
        S.FpsBoost = v
        if v then FPSB.enable() else FPSB.disable() end
    end, "Tắt bóng, giảm chất lượng, tắt particle/trail/beam/hậu kỳ. Tắt đi là khôi phục")
    addToggle(P, "Tự giảm nhịp khi lag", S.PerfAuto, function(v)
        S.PerfAuto = v
    end, "FPS tụt thì các vòng lặp phụ chạy thưa hơn (farm/aim vẫn chạy)")
    addNumber(P, "Nhịp farm (giây · 0.1 = 10Hz)", S.TickFast, function(n)
        S.TickFast = math.clamp(n, 0.05, 1)
    end)
    addNumber(P, "Nhịp aim (giây · 0.15 = 6Hz)", S.TickAim, function(n)
        S.TickAim = math.clamp(n, 0.05, 1)
    end)
    addNumber(P, "Nhịp ESP (giây · 0.1 = 10Hz)", S.TickEsp, function(n)
        S.TickEsp = math.clamp(n, 0.05, 1)
    end)

    addSection(P, "Khác")
    addToggle(P, "Hiện nút nổi (Camera Lock / TP / Macro)", S.FloatButtons, function(v)
        S.FloatButtons = v
        UI.syncFloats()
    end)
    addToggle(P, "Anti AFK", S.AntiAfk, function(v)
        S.AntiAfk = v
    end)
    addButton(P, "Hop server ngay", function()
        task.spawn(MISC.hop)
    end, Color3.fromRGB(34, 40, 58))
end

do  -- ESP
    local P = UI.pages.ESP
    addSection(P, "ESP người chơi (vẽ trên màn hình)")
    addToggle(P, "ESP Player", S.EspPlayers, function(v)
        S.EspPlayers = v
        if not v then ESPX.clear() end
        U.log("ESP Player: " .. (v and "BẬT" or "TẮT"))
    end, "Box + tên + khoảng cách + máu. Đỏ = khác phe, xanh = cùng phe, xám = vị trí cuối")
    addToggle(P, "Mũi tên chỉ hướng (ngoài màn hình)", S.EspOffscreen, function(v)
        S.EspOffscreen = v
    end, "Người ở sau lưng / ngoài màn hình hiện mũi tên ở rìa kèm khoảng cách")
    addToggle(P, "Tracer (đường kẻ từ đáy màn hình)", S.EspTracers, function(v)
        S.EspTracers = v
    end)
    addToggle(P, "Box", S.EspBox, function(v)
        S.EspBox = v
    end)
    addToggle(P, "Tên + khoảng cách + phe", S.EspNames, function(v)
        S.EspNames = v
    end)
    addToggle(P, "Thanh máu", S.EspHpBar, function(v)
        S.EspHpBar = v
    end)
    addToggle(P, "Nhớ vị trí cuối (khi nhân vật biến mất)", S.EspLastSeen, function(v)
        S.EspLastSeen = v
    end, "Nhân vật chưa tải / vừa chết vẫn hiện chấm xám tại chỗ thấy lần cuối (10 phút)")
    addNumber(P, "Tầm ESP (studs)", S.EspRange, function(n)
        S.EspRange = math.clamp(n, 100, 10000)
    end)
    addToggle(P, "Chams (Highlight trong nhân vật)", S.EspChams, function(v)
        S.EspChams = v
        if not v then
            local keys = {}
            for p in pairs(MISC.esp) do keys[#keys + 1] = p end
            for i = 1, #keys do MISC.dropEsp(keys[i]) end
        end
    end, "Tô màu xuyên tường. Nặng hơn, tối đa 31 Highlight")

    addSection(P, "ESP quái")
    addToggle(P, "ESP Quái (NPC)", S.EspNpc, function(v)
        S.EspNpc = v
        if not v then
            for m, rec in pairs(MISC.npcEsp) do
                if rec.hl then pcall(function() rec.hl:Destroy() end) end
                if rec.gui then pcall(function() rec.gui:Destroy() end) end
                MISC.npcEsp[m] = nil
            end
        end
        U.log("ESP NPC: " .. (v and "BẬT" or "TẮT"))
    end, "Tối đa 15 quái gần nhất (Roblox chỉ vẽ 31 Highlight)")
    addButton(P, "Test ESP (đếm người thấy)", function()
        S.EspPlayers = true
        local n = 0
        for _ in pairs(ESPX.recs) do n = n + 1 end
        U.log("ESP: " .. tostring(n) .. " người trong danh sách · " .. tostring(#Players:GetPlayers() - 1) .. " trong server")
    end, Color3.fromRGB(30, 44, 40))
end

do  -- MACRO
    local P = UI.pages.MACRO
    addSection(P, "Macro combo")
    UI.ctl.MacroOn = addToggle(P, "MACRO (auto combo tất cả)", S.MacroOn, function(v)
        S.MacroOn = v
        MACRO.idx = 0
        MACRO.sig = ""
        U.log("MACRO: " .. (v and "BẬT" or "TẮT"))
        UI.syncFloats()
    end, "Luân phiên Melee > Blox Fruit > Sword > Gun: cầm vũ khí, Z X C V F, rồi đánh thường")
    addToggle(P, "Melee", S.MacroMelee, function(v) S.MacroMelee = v end)
    addToggle(P, "Blox Fruit", S.MacroFruit, function(v) S.MacroFruit = v end)
    addToggle(P, "Sword", S.MacroSword, function(v) S.MacroSword = v end)
    addToggle(P, "Gun", S.MacroGun, function(v) S.MacroGun = v end, "Súng: bấm các phím chiêu (nếu súng có) rồi click")
    addToggle(P, "Đánh thường (M1) giữa các chiêu", S.MacroM1, function(v) S.MacroM1 = v end)
    addText(P, "Thứ tự combo", S.MacroOrder, function(txt)
        S.MacroOrder = txt
    end, "Viết các nhóm cách nhau dấu phẩy: Melee, Fruit, Sword, Gun. Ví dụ Fruit,Melee,Sword")
    addText(P, "Phím chiêu Melee", S.MacroKeysMelee, function(txt) S.MacroKeysMelee = string.upper(txt) end, "Các phím bấm lần lượt, ví dụ ZXC")
    addText(P, "Phím chiêu Fruit", S.MacroKeysFruit, function(txt) S.MacroKeysFruit = string.upper(txt) end)
    addText(P, "Phím chiêu Sword", S.MacroKeysSword, function(txt) S.MacroKeysSword = string.upper(txt) end)
    addText(P, "Phím chiêu Gun", S.MacroKeysGun, function(txt) S.MacroKeysGun = string.upper(txt) end, "Súng không có chiêu sẽ tự bị bỏ qua sau 3 lần không phát")
    addToggle(P, "Súng: giữ chuột bắn liên tục", S.GunHold, function(v)
        S.GunHold = v
    end, "Súng kiểu giữ-để-bắn (như Long Bão): macro giữ nút bắn thay vì chạm từng phát")
    addNumber(P, "Thời gian giữ bắn mỗi lượt (giây)", S.GunHoldTime, function(n)
        S.GunHoldTime = math.clamp(n, 0.3, 4)
    end)
    addNumber(P, "Tầm áp sát khi dùng Melee / Sword (studs)", S.MacroMeleeDist, function(n)
        S.MacroMeleeDist = math.clamp(n, 3, 20)
    end, "Macro bay sát lại gần mức này khi đang dùng Melee hoặc Sword. Chưa hiệu chỉnh")
    addToggle(P, "Đổi chiêu ngay khi chiêu chưa sẵn", S.MacroAdaptive, function(v)
        S.MacroAdaptive = v
    end, "Bấm phím mà remote chiêu không phát (cooldown) thì sang chiêu / vũ khí khác liền, không chờ. Cần Silent Aim bật")
    addNumber(P, "Chờ xác nhận chiêu phát (giây)", S.MacroCheck, function(n)
        S.MacroCheck = math.clamp(n, 0.08, 0.6)
    end, "Quá ngắn có thể coi nhầm chiêu chậm là hết cooldown")
    addNumber(P, "Delay mỗi bước (giây)", S.MacroDelay, function(n)
        S.MacroDelay = math.clamp(n, 0.1, 3)
    end)
    addToggle(P, "TP To Target tự bật MACRO", S.TPCombo, function(v)
        S.TPCombo = v
    end, "Bấm nút TP To Target: bay tới người gần nhất, khoá họ rồi combo luôn")
    addToggle(P, "TP To Target: hết địch thì TP người gần nhất", S.TPAnyFallback, function(v)
        S.TPAnyFallback = v
    end, "Không có ai khác phe thì vẫn TP tới người chơi gần nhất thay vì báo lỗi")
    addNumber(P, "TP tức thì tới (studs)", S.TPInstantMax, function(n)
        S.TPInstantMax = math.clamp(n, 0, 2000)
    end, "Gần hơn mức này: TP ngay 1 lần (như Banana, 300). Xa hơn: bay. Bị kéo lại thì tự chuyển sang bay")
    addNumber(P, "Tốc độ bay TP (studs/giây)", S.TPSpeed, function(n)
        S.TPSpeed = math.clamp(n, 40, 600)
    end, "Banana dùng 350. Chưa hiệu chỉnh trên bản của bạn: bị kéo lại thì hạ xuống")
    addToggle(P, "Bay tới địch khi macro", S.SkillChase, function(v)
        S.SkillChase = v
    end)
    addDropdown(P, "Aim Target", {"Player", "Mob", "Both"}, S.AimTarget, function(v)
        S.AimTarget = v
        AIM.target = nil
    end, "Macro đánh người chơi, quái hay cả hai")
end

do  -- KEYBIND
    local P = UI.pages.KEYBIND
    addSection(P, "Phím tắt (bàn phím · Esc để xoá)")
    addKeyBind(P, "Ẩn / hiện menu", "KeyMenu", "Mặc định RightShift")
    addKeyBind(P, "Camera Lock", "KeyCamLock", "Bật / tắt khoá camera")
    addKeyBind(P, "TP To Target", "KeyTP", "Dịch chuyển tới mục tiêu")
    addKeyBind(P, "MACRO", "KeyMacro", "Bật / tắt macro")
end

--==================== PAGE: PROFILE (tab thứ 7) ====================
-- [FIX v2.4] mọi field đọc qua pcall -> lỗi thì "N/A", không crash

-- định dạng số kiểu 1.234.567
local function fmtNum(n)
    if type(n) ~= "number" then return "N/A" end
    local neg = false
    local v = math.floor(n)
    if v < 0 then neg = true; v = -v end
    local str = tostring(v)
    local out, c = "", 0
    for i = #str, 1, -1 do
        out = str:sub(i, i) .. out
        c = c + 1
        if c % 3 == 0 and i > 1 then out = "." .. out end
    end
    if neg then out = "-" .. out end
    return out
end

local function pfRow(label, color)
    local row = mk("Frame", {
        Size = UDim2.new(1, -6, 0, 22),
        BackgroundColor3 = CARD,
        BorderSizePixel = 0,
    }, UI.pages.PROFILE)
    mk("UICorner", {CornerRadius = UDim.new(0, 6)}, row)
    mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(0.4, -10, 1, 0),
        Position = UDim2.new(0, 10, 0, 0),
        Text = label,
        TextColor3 = DIM,
        TextSize = 11,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)
    local val = mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(0.6, -14, 1, 0),
        Position = UDim2.new(0.4, 4, 0, 0),
        Text = "N/A",
        TextColor3 = color or TEXT,
        TextSize = 11,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Right,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)
    return val
end

-- khối avatar + tên + phe
local pfHead = mk("Frame", {
    Size = UDim2.new(1, -6, 0, 60),
    BackgroundColor3 = CARD,
    BorderSizePixel = 0,
}, UI.pages.PROFILE)
mk("UICorner", {CornerRadius = UDim.new(0, 7)}, pfHead)

PF.avatar = mk("ImageLabel", {
    Size = UDim2.new(0, 48, 0, 48),
    Position = UDim2.new(0, 6, 0, 6),
    BackgroundColor3 = CARD2,
    BorderSizePixel = 0,
    Image = "",
}, pfHead)
mk("UICorner", {CornerRadius = UDim.new(0, 6)}, PF.avatar)

PF.name = mk("TextLabel", {
    BackgroundTransparency = 1,
    Size = UDim2.new(0.6, 0, 0, 18),
    Position = UDim2.new(0, 60, 0, 8),
    Text = "N/A",
    TextColor3 = TEXT,
    TextSize = 13,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, pfHead)

PF.factionLbl = mk("TextLabel", {
    BackgroundTransparency = 1,
    Size = UDim2.new(0.6, 0, 0, 16),
    Position = UDim2.new(0, 60, 0, 28),
    Text = "Phe: ?",
    TextColor3 = DIM,
    TextSize = 11,
    Font = Enum.Font.GothamMedium,
    TextXAlignment = Enum.TextXAlignment.Left,
}, pfHead)

-- thanh HP
local hpBox = mk("Frame", {
    Size = UDim2.new(1, -6, 0, 44),
    BackgroundColor3 = CARD,
    BorderSizePixel = 0,
}, UI.pages.PROFILE)
mk("UICorner", {CornerRadius = UDim.new(0, 7)}, hpBox)
mk("TextLabel", {
    BackgroundTransparency = 1,
    Size = UDim2.new(1, -20, 0, 14),
    Position = UDim2.new(0, 10, 0, 2),
    Text = "HP",
    TextColor3 = DIM,
    TextSize = 10,
    Font = Enum.Font.GothamMedium,
    TextXAlignment = Enum.TextXAlignment.Left,
}, hpBox)
local hpBg = mk("Frame", {
    Size = UDim2.new(1, -20, 0, 14),
    Position = UDim2.new(0, 10, 0, 20),
    BackgroundColor3 = Color3.fromRGB(60, 60, 70),
    BorderSizePixel = 0,
}, hpBox)
mk("UICorner", {CornerRadius = UDim.new(0, 7)}, hpBg)
PF.hpFill = mk("Frame", {
    Size = UDim2.new(0, 0, 1, 0),
    BackgroundColor3 = Color3.fromRGB(60, 200, 100),
    BorderSizePixel = 0,
}, hpBg)
mk("UICorner", {CornerRadius = UDim.new(0, 7)}, PF.hpFill)
PF.hpText = mk("TextLabel", {
    BackgroundTransparency = 1,
    Size = UDim2.new(1, -20, 0, 14),
    Position = UDim2.new(0, 10, 0, 20),
    Text = "HP: N/A",
    TextColor3 = TEXT,
    TextSize = 9,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Center,
}, hpBox)

-- các hàng dữ liệu
PF.rows = {
    name     = pfRow("Tên", TEXT),
    uid      = pfRow("UserId", TEXT),
    sea      = pfRow("Biển", GREEN),
    server   = pfRow("Server", TEXT),
    level    = pfRow("Level", TEXT),
    beli     = pfRow("Beli", Color3.fromRGB(80, 220, 120)),
    bounty   = pfRow("Bounty", Color3.fromRGB(255, 200, 80)),
    frags    = pfRow("Fragments", Color3.fromRGB(180, 120, 255)),
    faction  = pfRow("Phe", DIM),
    race     = pfRow("Race", TEXT),
    fruit    = pfRow("Fruit", TEXT),
    buso     = pfRow("Buso", TEXT),
    ken      = pfRow("Ken", TEXT),
    sword    = pfRow("Sword", TEXT),
    gun      = pfRow("Gun", TEXT),
    melee    = pfRow("Melee", TEXT),
    defense  = pfRow("Defense", TEXT),
    hp       = pfRow("HP", TEXT),
    kills    = pfRow("Kill (phiên)", GREEN),
    target   = pfRow("Mục tiêu", TEXT),
}

-- The player's data folders are scanned once per 3s and values are matched by NAME, so a
-- different folder layout (leaderstats / Data / Stats ...) no longer breaks a row.
-- Names are lower-cased with non-alphanumerics removed ("Bounty/Honor" -> "bountyhonor").
-- Alias lists below are guesses: press DUMP DATA to see the real names in your build.
local PF_SKIP = {Backpack = true, PlayerGui = true, PlayerScripts = true, StarterGear = true}
PF.idx, PF.list, PF.indexAt = {}, {}, -999

local function pfNorm(s)
    return (string.lower(tostring(s)):gsub("[^%w]", ""))
end

function PF.buildIndex(force)
    local now = os.clock()
    if not force and now - PF.indexAt < 3 then return end
    PF.indexAt = now
    local idx, list, count = {}, {}, 0

    local function add(key, parentName, depth, path, getter)
        local k = pfNorm(key)
        if k == "" then return end
        local e = {parent = pfNorm(parentName), depth = depth, path = path, get = getter}
        local bucket = idx[k]
        if not bucket then
            bucket = {}
            idx[k] = bucket
        end
        bucket[#bucket + 1] = e
        list[#list + 1] = e
    end

    local function visit(inst, depth, path)
        if depth > 4 then return end
        local kids = inst:GetChildren()
        for i = 1, #kids do
            local k = kids[i]
            if not PF_SKIP[k.Name] then
                count = count + 1
                if count > 700 then return end
                local p = path .. "." .. k.Name
                if k:IsA("ValueBase") then
                    add(k.Name, inst.Name, depth, p, function()
                        local ok, v = pcall(function() return k.Value end)
                        if ok then return v end
                        return nil
                    end)
                end
                visit(k, depth + 1, p)
            end
        end
    end

    pcall(function()
        visit(LP, 1, "Player")
        for name in pairs(LP:GetAttributes()) do
            add(name, "attr", 1, "Player@" .. name, function() return LP:GetAttribute(name) end)
        end
    end)
    PF.idx, PF.list = idx, list
end

-- best value for the first matching alias (exact name, then prefix); shallower folders win ties.
-- parentKey restricts to values whose folder has that name (e.g. Stats.Melee.Level -> "melee").
function PF.find(aliases, parentKey)
    PF.buildIndex()
    local idx = PF.idx
    local best, bestScore

    local function consider(e, rank)
        if parentKey and e.parent ~= parentKey then return end
        local v = e.get()
        if v == nil or v == "" then return end
        local score = rank * 100 + e.depth
        if not bestScore or score < bestScore then best, bestScore = v, score end
    end

    for i = 1, #aliases do
        local bucket = idx[pfNorm(aliases[i])]
        if bucket then
            for j = 1, #bucket do consider(bucket[j], i) end
        end
    end
    if best ~= nil then return best end

    for i = 1, #aliases do
        local a = pfNorm(aliases[i])
        if #a >= 4 then
            for key, bucket in pairs(idx) do
                if string.sub(key, 1, #a) == a then
                    for j = 1, #bucket do consider(bucket[j], 50 + i) end
                end
            end
        end
    end
    return best
end

-- copy "path = value" for every value the scan found (lets you check the real names)
function PF.dump()
    PF.buildIndex(true)
    local lines = {}
    for i = 1, math.min(#PF.list, 400) do
        local e = PF.list[i]
        lines[#lines + 1] = e.path .. " = " .. tostring(e.get())
    end
    local text = table.concat(lines, "\n")
    local copied = false
    if setclipboard then
        copied = pcall(setclipboard, text)
    elseif toclipboard then
        copied = pcall(toclipboard, text)
    end
    U.log("[PROFILE] " .. tostring(#PF.list) .. " value · "
        .. (copied and "đã copy vào clipboard" or "không copy được (thiếu setclipboard)"))
end

function PF.avatarFetch()
    if not PF.avatar or PF.avatar.Image ~= "" then return end
    pcall(function()
        local url = Players:GetUserThumbnailAsync(
            LP.UserId,
            Enum.ThumbnailType.HeadShot,
            Enum.ThumbnailSize.Size100x100
        )
        if url then PF.avatar.Image = url end
    end)
end

function PF.refresh()
    if not PF.enabled then return end
    PF.na, PF.total = 0, 0
    local snap = {}

    local function put(key, row, value, color, numeric)
        PF.total = PF.total + 1
        if value == nil or value == "" then
            PF.na = PF.na + 1
            if row then row.Text = "N/A"; row.TextColor3 = DIM end
            snap[key] = "N/A"
            return
        end
        local txt = numeric and fmtNum(value) or tostring(value)
        if row then row.Text = txt; row.TextColor3 = color or TEXT end
        snap[key] = txt
    end

    PF.buildIndex()
    local level  = PF.find({"level", "lv", "lvl"})
    local beli   = PF.find({"beli", "money", "cash"})
    local bounty = PF.find({"bountyhonor", "bounty", "honor"})
    local frags  = PF.find({"fragments", "fragment"})
    local race   = PF.find({"race", "racename"})
    local raceLv = PF.find({"racelevel", "raceversion", "racev", "racetier"})
    local fruit  = PF.find({"devilfruit", "fruitname", "fruit", "bloxfruit"})
    local sword  = PF.find({"level"}, "sword") or PF.find({"sword"})
    local gun    = PF.find({"level"}, "gun") or PF.find({"gun"})
    local melee  = PF.find({"level"}, "melee") or PF.find({"melee"})
    local def    = PF.find({"level"}, "defense") or PF.find({"defense"})
    local buso   = HK.busoOn() and "ON" or "OFF"
    local ken    = HK.kenOn() and "ON" or "OFF"

    -- tên / uid / server
    -- [FIX v2.5] tên hiển thị dạng "DisplayName (@Name)"
    local nameTxt = tostring(LP.Name)
    pcall(function()
        local dn = LP.DisplayName
        if dn and dn ~= "" and dn ~= LP.Name then
            nameTxt = tostring(dn) .. " (@" .. tostring(LP.Name) .. ")"
        end
    end)
    put("name", PF.rows.name, nameTxt, TEXT)
    put("uid", PF.rows.uid, LP.UserId, TEXT)
    put("sea", PF.rows.sea, SeaName .. "  (" .. tostring(game.PlaceId) .. ")", GREEN)

    local cnt, maxp = 0, 0
    pcall(function()
        cnt = #Players:GetPlayers()
        maxp = Players.MaxPlayers
    end)
    put("server", PF.rows.server, tostring(cnt) .. "/" .. tostring(maxp) .. " người", TEXT)

    put("level", PF.rows.level, level, TEXT, true)
    put("beli", PF.rows.beli, beli, Color3.fromRGB(80, 220, 120), true)
    put("bounty", PF.rows.bounty, bounty, Color3.fromRGB(255, 200, 80), true)
    put("frags", PF.rows.frags, frags, Color3.fromRGB(180, 120, 255), true)

    -- phe
    pcall(FR.mine, true)
    local fac = FR.MY
    local facTxt, facColor = "?", DIM
    if fac == "Marine" then
        facTxt, facColor = "Hải Quân", Color3.fromRGB(70, 140, 255)
    elseif fac == "Pirate" then
        facTxt, facColor = "Hải Tặc", Color3.fromRGB(255, 80, 80)
    end
    put("faction", PF.rows.faction, facTxt, facColor)
    PF.factionLbl.Text = "Phe: " .. facTxt
    PF.factionLbl.TextColor3 = facColor

    -- race + version
    local raceTxt = nil
    if race ~= nil then
        raceTxt = tostring(race)
        if raceLv ~= nil then raceTxt = raceTxt .. " V" .. tostring(raceLv) end
    end
    put("race", PF.rows.race, raceTxt, TEXT)

    -- fruit (fallback: tool đang cầm)
    if fruit == nil then
        pcall(function()
            local c = LP.Character
            local t = c and c:FindFirstChildOfClass("Tool")
            if t then fruit = tostring(t.Name) end
        end)
    end
    put("fruit", PF.rows.fruit, fruit, TEXT)

    put("buso", PF.rows.buso, buso, buso == "ON" and GREEN or DIM)
    put("ken", PF.rows.ken, ken, ken == "ON" and GREEN or DIM)
    put("sword", PF.rows.sword, sword, TEXT, true)
    put("gun", PF.rows.gun, gun, TEXT, true)
    put("melee", PF.rows.melee, melee, TEXT, true)
    put("defense", PF.rows.defense, def, TEXT, true)

    -- HP bar
    local hp, maxhp = nil, nil
    pcall(function()
        local h = U.hum()
        if h then hp, maxhp = h.Health, h.MaxHealth end
    end)
    if hp and maxhp and maxhp > 0 then
        local pct = math.clamp(hp / maxhp, 0, 1)
        PF.hpFill.Size = UDim2.new(pct, 0, 1, 0)
        PF.hpFill.BackgroundColor3 = (pct < 0.3) and Color3.fromRGB(255, 80, 80) or Color3.fromRGB(60, 200, 100)
        PF.hpText.Text = ("HP: %s / %s (%d%%)"):format(fmtNum(math.floor(hp)), fmtNum(math.floor(maxhp)), math.floor(pct * 100))
        snap.hp = PF.hpText.Text
    else
        PF.hpFill.Size = UDim2.new(0, 0, 1, 0)
        PF.hpText.Text = "HP: N/A"
        snap.hp = "N/A"
    end
    PF.total = PF.total + 1
    if snap.hp == "N/A" then PF.na = PF.na + 1 end
    if PF.rows.hp then PF.rows.hp.Text = snap.hp end

    put("kills", PF.rows.kills, T.killed or 0, GREEN, true)
    local tgt = T.bountyTarget or AIM.target
    put("target", PF.rows.target, tgt and tostring(tgt.Name) or "-", TEXT)

    PF.avatarFetch()
    PF.snap = snap

    -- [FIX v2.4] data chưa load -> log (max 1 lần / 5s) + tự thử lại sau 2s
    if PF.total > 0 and PF.na >= (PF.total * 0.5) then
        local now = os.clock()
        if now - PF.lastLog > 5 then
            PF.lastLog = now
            U.log("[PROFILE] data chưa load, thử lại sau 2s")
        end
        PF.indexAt = -999   -- force a fresh scan of the data folders on the retry
        if not PF.retryQueued then
            PF.retryQueued = true
            task.delay(2, function()
                PF.retryQueued = false
                if PF.enabled then pcall(PF.refresh) end
            end)
        end
    end
end

-- [FIX v2.4] COPY toàn bộ profile ra clipboard
function PF.copy()
    local snap = PF.snap or {}
    local function g(k) return snap[k] or "N/A" end
    local job = "?"
    pcall(function() job = tostring(game.JobId):sub(1, 8) end)

    local lines = {
        "=== PROFILE HQ HUB ===",
        "Tên: " .. g("name"),
        "UserId: " .. g("uid"),
        "Biển: " .. g("sea") .. " (JobId: " .. job .. ")",
        "Server: " .. g("server"),
        "Level: " .. g("level"),
        "Beli: " .. g("beli"),
        "Bounty: " .. g("bounty"),
        "Fragments: " .. g("frags"),
        "Phe: " .. g("faction"),
        "Race: " .. g("race"),
        "Fruit: " .. g("fruit"),
        "Buso: " .. g("buso") .. " / Ken: " .. g("ken"),
        "Sword: " .. g("sword") .. " / Gun: " .. g("gun")
            .. " / Melee: " .. g("melee") .. " / Defense: " .. g("defense"),
        "HP: " .. g("hp"),
        "Thời gian copy: " .. tostring(os.date("%Y-%m-%d %H:%M:%S")),
    }
    local str = table.concat(lines, "\n")

    local ok = false
    if setclipboard then ok = pcall(setclipboard, str) end
    if not ok and toclipboard then ok = pcall(toclipboard, str) end

    if ok then
        U.log("Đã copy profile")
        if PF.copyBtn then
            PF.copyBtn.Text = "ĐÃ COPY"
            task.delay(1.5, function()
                if PF.copyBtn and PF.copyBtn.Parent then PF.copyBtn.Text = "COPY" end
            end)
        end
    else
        U.log("copy thất bại (executor không hỗ trợ clipboard)")
    end
end

addButton(UI.pages.PROFILE, "LÀM MỚI PROFILE", function()
    PF.refresh()
    U.log("[PROFILE] refresh tay")
end, Color3.fromRGB(30, 40, 52))

addButton(UI.pages.PROFILE, "DUMP DATA (copy mọi đường dẫn value)", function() PF.dump() end, Color3.fromRGB(34, 40, 58))
PF.copyBtn = addButton(UI.pages.PROFILE, "COPY", function()
    PF.copy()
end, Color3.fromRGB(34, 46, 40))

addToggle(UI.pages.PROFILE, "Bật Profile viewer (refresh 1Hz)", true, function(v)
    PF.enabled = v
    if v then PF.refresh() end
end)

--==================== PAGE: PLAYERS ====================
local playerHolder = mk("Frame", {
    Size = UDim2.new(1, -6, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
}, UI.pages.PLAYERS)
mk("UIListLayout", {
    Padding = UDim.new(0, 5),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, playerHolder)

local function rebuildPlayers()
    for _, c in ipairs(playerHolder:GetChildren()) do
        if c:IsA("GuiObject") then c:Destroy() end
    end
    local order = 0
    local list = Players:GetPlayers()
    for i = 1, #list do
        local p = list[i]
        if p ~= LP then
            order = order + 1
            local b = BQ.of(p)
            local f = FR.of(p, true)
            local isEnemy = FR.enemy(p)

            local row = mk("Frame", {
                Size = UDim2.new(1, 0, 0, 30),
                BackgroundColor3 = CARD,
                BorderSizePixel = 0,
                LayoutOrder = order,
            }, playerHolder)
            mk("UICorner", {CornerRadius = UDim.new(0, 7)}, row)

            local txt = p.Name
            if b then txt = txt .. "  ·  " .. tostring(b) end
            txt = txt .. "  ·  " .. FR.label(f)

            mk("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(0.5, 0, 1, 0),
                Position = UDim2.new(0, 10, 0, 0),
                Text = txt,
                TextColor3 = isEnemy and Color3.fromRGB(255, 120, 120) or BLUE,
                TextSize = 10,
                Font = Enum.Font.GothamMedium,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
            }, row)

            local tpB = mk("TextButton", {
                Size = UDim2.new(0, 48, 0, 22),
                Position = UDim2.new(1, -116, 0.5, -11),
                BackgroundColor3 = Color3.fromRGB(38, 60, 86),
                Text = "TP",
                TextColor3 = TEXT,
                TextSize = 10,
                Font = Enum.Font.GothamBold,
                AutoButtonColor = false,
            }, row)
            mk("UICorner", {CornerRadius = UDim.new(0, 5)}, tpB)

            local huntB = mk("TextButton", {
                Size = UDim2.new(0, 58, 0, 22),
                Position = UDim2.new(1, -62, 0.5, -11),
                BackgroundColor3 = isEnemy and ACCENT or CARD2,
                Text = "HUNT",
                TextColor3 = Color3.fromRGB(255, 255, 255),
                TextSize = 10,
                Font = Enum.Font.GothamBold,
                AutoButtonColor = false,
            }, row)
            mk("UICorner", {CornerRadius = UDim.new(0, 5)}, huntB)

            tpB.MouseButton1Click:Connect(function()
                local ch = p.Character
                local r = ch and ch:FindFirstChild("HumanoidRootPart")
                if r then CMB.setPos(r.Position, true) end
            end)

            huntB.MouseButton1Click:Connect(function()
                S.LockName = p.Name
                T.bountyTarget = p
                S.BountyHunt = true
                AIM.target = p
                U.log("Khoá mục tiêu: " .. p.Name .. " [" .. FR.label(f) .. "]")
            end)
        end
    end
end

addButton(UI.pages.PLAYERS, "Làm mới danh sách + nhận diện phe", function()
    FR.cache = {}
    FR.mine(true)
    rebuildPlayers()
    U.log("Phe của tôi: " .. FR.label(FR.MY) .. " (" .. tostring(S.FactionMode) .. ")")
end)

--==================== UI LOGIC ====================
selectTab("FARM")
T.noTarget = 0

local minimized = false

minBtn.MouseButton1Click:Connect(function()
    main.Visible = false          -- minimize = hide the whole window; the round HQ button (or the menu key) brings it back
end)

lastStatus = ""

updateStatus = function()
    local parts = {}
    if S.AutoFarm then parts[#parts + 1] = "FARM" end
    if S.BountyHunt then
        if T.bountyTarget then
            parts[#parts + 1] = "HUNT:" .. tostring(T.bountyTarget.Name)
        else
            parts[#parts + 1] = "HUNT"
        end
    end
    if S.KillAura then parts[#parts + 1] = "AURA" end
    if S.MacroOn then parts[#parts + 1] = "MACRO" end
    if S.AimBot or S.SkillAim then
        if AIM.target then
            parts[#parts + 1] = "AIM:" .. tostring(AIM.target.Name)
        else
            parts[#parts + 1] = "AIM"
        end
    end
    if #parts == 0 then parts[1] = "Sẵn sàng" end
    parts[#parts + 1] = "quái:" .. tostring(#EN.list)
    parts[#parts + 1] = "phe:" .. FR.label(FR.MY)
    parts[#parts + 1] = "buso:" .. (HK.busoOn() and "ON" or "OFF")
    parts[#parts + 1] = "ken:" .. (HK.kenOn() and "ON" or "OFF")

    local txt = table.concat(parts, "  |  ")
    if txt ~= lastStatus then
        lastStatus = txt
        statusLabel.Text = txt
        statusDot.BackgroundColor3 = (S.AutoFarm or S.BountyHunt) and ACCENT or GREEN
    end
    if UI.setInfo then UI.setInfo() end
end

function UI.setInfo()
    if not infoLabel then return end
    local fps = (PERF.ema > 0) and math.floor(1 / PERF.ema + 0.5) or 0
    infoLabel.Text = table.concat({
        "Sea: " .. tostring(SeaName) .. "   (PlaceId " .. tostring(game.PlaceId) .. ")",
        "Phe: " .. FR.label(FR.MY) .. "   ·   quái trong cache: " .. tostring(#EN.list),
        "FPS ~" .. tostring(fps) .. "   ·   Perf level " .. tostring(PERF.level) .. " (x" .. tostring(PERF.mul) .. ")",
        "Aim: " .. (AIM.target and tostring(AIM.target.Name) or "-") .. "   ·   Macro: " .. (S.MacroOn and "ON" or "OFF"),
    }, "\n")

    if nearLabel then
        local myRoot = U.hrp()
        local list = Players:GetPlayers()
        local arr = {}
        if myRoot then
            for i = 1, #list do
                local p = list[i]
                if p ~= LP then
                    local ch = p.Character
                    local r = ch and U.rootOf(ch)
                    if r then
                        local h = ch:FindFirstChildOfClass("Humanoid")
                        local pct = (h and h.MaxHealth > 0) and math.floor(h.Health / h.MaxHealth * 100) or 0
                        arr[#arr + 1] = {p = p, d = (myRoot.Position - r.Position).Magnitude, hp = pct}
                    end
                end
            end
            table.sort(arr, function(a, b) return a.d < b.d end)
        end
        local rows = {
            "Trong server: " .. tostring(math.max(#list - 1, 0)) .. " người · thấy vị trí: " .. tostring(#arr),
        }
        for i = 1, math.min(5, #arr) do
            local e = arr[i]
            rows[#rows + 1] = tostring(e.p.Name) .. "  " .. tostring(math.floor(e.d)) .. "m  " .. tostring(e.hp)
                .. "%  " .. FR.label(FR.of(e.p))
        end
        nearLabel.Text = table.concat(rows, "\n")
    end
end

local TOAST_KEYS = {"Kill", "[FLEE]", "[DODGE]", "target mới", "phục kích", "lỗi", "LỖI"}
local function flushLog()
    if logLabel then
        logLabel.Text = table.concat(U.logs, "\n", 1, math.min(#U.logs, 5))
    end
    local newest = U.logs[1]
    if newest and newest ~= UI.lastToast then
        UI.lastToast = newest
        for i = 1, #TOAST_KEYS do
            if string.find(newest, TOAST_KEYS[i], 1, true) then
                pcall(UI.toast, string.sub(newest, 12))
                break
            end
        end
    end
end

U.onLog = flushLog
UI.rebuildPlayers = rebuildPlayers
UI.updateStatus = updateStatus

U.addConn(Players.PlayerAdded:Connect(function()
    task.delay(1, function() UI.refreshDirty = true end)
end))
U.addConn(Players.PlayerRemoving:Connect(function(p)
    MISC.dropEsp(p)
    ESPX.drop(p)
    task.delay(0.5, function() UI.refreshDirty = true end)
end))
U.addConn(LP.CharacterAdded:Connect(function()
    MISC.lastSpeed = -1
    MISC.lastJump = -1
    pcall(function() AIM.lockCam(false) end)
    AIM.holdUntil = 0
    FR.MY = nil
    Hitch.buso = -999
    Hitch.ken = -999
    T.fleeing = false
    T.dodgeUntil = 0
    MOVE.origWS = nil
    HK.busoTries = 0
    HK.kenTries = 0
    task.delay(1, function()
        FR.mine(true)
        pcall(PF.refresh)
        U.log("Nhân vật mới · phe: " .. FR.label(FR.MY))
    end)
end))

--==================== DRAG ====================
do
    local dragging, dragInput, dragStart, startPos
    header.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = main.Position
        end
    end)
    header.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)
    U.addConn(UIS.InputChanged:Connect(function(input)
        if dragging and input == dragInput then
            local delta = input.Position - dragStart
            main.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end
    end))
    U.addConn(UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
end

--==================== FLOAT BUTTONS + ACTIONS ====================
-- drag = move, tap = click (8px threshold so a drag never fires the action)
local function makeDraggable(btn, onClick)
    -- follows ONLY the finger / mouse press that started on this button
    local drag = {input = nil, moved = false, t = 0}

    btn.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
        if drag.input and os.clock() - drag.t < 1.5 then return end   -- a stale drag (lost its End event) expires
        drag.input, drag.moved, drag.t = input, false, os.clock()
        drag.start, drag.origin = input.Position, btn.Position
    end)

    local function finish(fire)
        local was = drag.input ~= nil
        drag.input = nil
        if fire and was and not drag.moved and onClick then pcall(onClick) end
    end

    U.addConn(UIS.InputChanged:Connect(function(input)
        local d0 = drag.input
        if not d0 then return end
        local isTouch = d0.UserInputType == Enum.UserInputType.Touch
        if isTouch then
            if input ~= d0 then return end
            if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
                finish(true)
                return
            end
        elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then
            return
        end
        drag.t = os.clock()
        local d = input.Position - drag.start
        if drag.moved or d.Magnitude > 8 then
            drag.moved = true
            btn.Position = UDim2.new(drag.origin.X.Scale, drag.origin.X.Offset + d.X, drag.origin.Y.Scale, drag.origin.Y.Offset + d.Y)
        end
    end))

    U.addConn(UIS.InputEnded:Connect(function(input)
        local d0 = drag.input
        if not d0 then return end
        if d0.UserInputType == Enum.UserInputType.Touch then
            if input == d0 then finish(true) end
        elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
            finish(true)
        end
    end))
end

local floatBtn = mk("TextButton", {
    Size = UDim2.new(0, 46, 0, 46),
    Position = UDim2.new(0, 12, 0.5, -23),
    BackgroundColor3 = BG,
    BackgroundTransparency = 0.04,
    Text = "HQ",
    TextColor3 = ACCENT,
    TextSize = 13,
    Font = Enum.Font.GothamBold,
    AutoButtonColor = false,
    BorderSizePixel = 0,
}, gui)
corner(floatBtn, 23)
mk("UIStroke", {Color = ACCENT, Thickness = 1.5}, floatBtn)
makeDraggable(floatBtn, function() main.Visible = not main.Visible end)

local ACT = {}

function ACT.toggleCamLock()
    local v = not S.AimBot
    if UI.ctl.AimBot then UI.ctl.AimBot.Set(v) else S.AimBot = v end
    UI.toast("Camera Lock: " .. (v and "BẬT" or "TẮT"), v and GREEN or ACCENT)
    UI.syncFloats()
end

function ACT.toggleMacro()
    local v = not S.MacroOn
    if UI.ctl.MacroOn then UI.ctl.MacroOn.Set(v) else S.MacroOn = v end
    UI.toast("MACRO: " .. (v and "BẬT" or "TẮT"), v and GREEN or ACCENT)
    UI.syncFloats()
end

-- nearest valid target at ANY distance (locked player first)
function ACT.pickAny()
    local root = U.hrp()
    if not root then return nil, nil end
    local p = root.Position
    local mode = S.AimTarget or "Player"

    if S.LockName then
        local lp = Players:FindFirstChild(S.LockName)
        local lr = lp and AIM.modelOf(lp) and T.targetRoot(lp) or nil
        if lr then return lp, lr end
    end

    local best, bestPart, bestD
    if mode ~= "Mob" then
        local list = Players:GetPlayers()
        for i = 1, #list do
            local plr = list[i]
            if plr ~= LP and (not S.AimOnlyEnemy or FR.enemy(plr)) then
                local ch = AIM.modelOf(plr)
                local r = ch and U.rootOf(ch)
                if r then
                    local d = (p - r.Position).Magnitude
                    if not bestD or d < bestD then best, bestPart, bestD = plr, r, d end
                end
            end
        end
    end
    if mode ~= "Player" then
        for i = 1, #EN.list do
            local m = EN.list[i]
            local r = m and m:FindFirstChild("HumanoidRootPart")
            if r then
                local d = (p - r.Position).Magnitude
                if not bestD or d < bestD then best, bestPart, bestD = m, r, d end
            end
        end
    end
    return best, bestPart
end

function ACT.pickAnyPlayer()
    local root = U.hrp()
    if not root then return nil, nil end
    local best, bestPart, bestD
    local list = Players:GetPlayers()
    for i = 1, #list do
        local plr = list[i]
        if plr ~= LP then
            local ch = AIM.modelOf(plr)
            local r = ch and U.rootOf(ch)
            if r then
                local d = (root.Position - r.Position).Magnitude
                if not bestD or d < bestD then best, bestPart, bestD = plr, r, d end
            end
        end
    end
    return best, bestPart
end

function ACT.tpToTarget()
    local root, hum = U.hrp(), U.hum()
    if not root or not hum or hum.Health <= 0 then
        UI.toast("TP: nhân vật chưa sẵn sàng")
        return
    end
    local t, r = ACT.pickAny()
    if not r then t, r = currentTarget() end
    local fallback = false
    if not r and S.TPAnyFallback and (S.AimTarget or "Player") ~= "Mob" then
        t, r = ACT.pickAnyPlayer()
        fallback = r ~= nil
    end
    if not r then
        UI.toast("TP: không có mục tiêu (Aim Target=" .. tostring(S.AimTarget) .. ", chỉ khác phe=" .. tostring(S.AimOnlyEnemy) .. ")")
        return
    end
    AIM.target = t
    if typeof(t) == "Instance" and t:IsA("Player") and FR.enemy(t) then S.LockName = t.Name end   -- keep aiming at this player (enemies only)
    local mode, why = CMB.tpNear(r)
    if not mode then
        UI.toast("TP lỗi: " .. tostring(why))
        return
    end
    local name = tostring(t.Name)
    local msg = "TP: " .. name .. (fallback and " (cùng phe)" or "") .. (mode == "fly" and " · đang bay" or "")
    if S.TPCombo and not S.MacroOn then
        if UI.ctl.MacroOn then UI.ctl.MacroOn.Set(true) else S.MacroOn = true end
        msg = msg .. " · MACRO"
        UI.syncFloats()
    end
    UI.toast(msg, GREEN)
    if mode == "fly" then
        local t0 = CMB.vt
        task.spawn(function()
            while Running and CMB.fly and CMB.fly.force and CMB.vt - t0 < 50 do task.wait(0.1) end
            if not Running then return end
            if CMB.flyDone and CMB.flyDone >= t0 then
                UI.toast("Đã tới: " .. name, GREEN)
            else
                UI.toast("Bay bị huỷ (chết / mất mục tiêu / quá 45s)")
            end
        end)
    end
end

local function makeQuick(name, text, y, iconName, isOn, onClick)
    local b = mk("TextButton", {
        Size = UDim2.new(0, 140, 0, 40),
        Position = UDim2.new(0, 12, 0.3, y),
        BackgroundColor3 = BG,
        BackgroundTransparency = 0.05,
        Text = "",
        AutoButtonColor = false,
        BorderSizePixel = 0,
        ZIndex = 20,
    }, gui)
    corner(b, 20)
    local st = mk("UIStroke", {Color = LINE, Thickness = 1.2}, b)
    local ic = ICON.make(iconName, b, 18, DIM)
    ic.frame.Position = UDim2.new(0, 14, 0.5, -9)
    local lbl = mk("TextLabel", {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, -44, 1, 0),
        Position = UDim2.new(0, 40, 0, 0),
        Text = text,
        TextColor3 = TEXT,
        TextSize = 13,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, b)
    UI.floats[name] = {
        btn = b,
        refresh = function()
            b.Visible = S.FloatButtons and true or false
            local on = isOn and isOn() or false
            ic.set(isOn and (on and GREEN or DIM) or ACCENT)
            lbl.TextColor3 = on and GREEN or TEXT
            st.Color = on and GREEN or LINE
        end,
    }
    makeDraggable(b, onClick)
    UI.floats[name].refresh()
end

makeQuick("CamLock", "Camera Lock", 0, "scan", function() return S.AimBot end, ACT.toggleCamLock)
makeQuick("TP", "TP To Target", 48, "nav", nil, ACT.tpToTarget)
makeQuick("Macro", "MACRO", 96, "bolt", function() return S.MacroOn end, ACT.toggleMacro)

UI.syncFloats = function()
    for _, f in pairs(UI.floats) do f.refresh() end
end

-- keyboard: capture for the Key Bind page, then the bound actions
U.addConn(UIS.InputBegan:Connect(function(input, gpe)
    if UI.capturing and input.UserInputType == Enum.UserInputType.Keyboard then
        local cap = UI.capturing
        UI.capturing = nil
        S[cap.setting] = (input.KeyCode == Enum.KeyCode.Escape) and "" or input.KeyCode.Name
        cap.btn.Text = (S[cap.setting] ~= "") and S[cap.setting] or "None"
        return
    end
    if gpe or input.UserInputType ~= Enum.UserInputType.Keyboard then return end
    local kc = input.KeyCode
    local k = U.keyCode(S.KeyMenu)
    if k and kc == k then
        main.Visible = not main.Visible
        return
    end
    k = U.keyCode(S.KeyCamLock)
    if k and kc == k then ACT.toggleCamLock() return end
    k = U.keyCode(S.KeyTP)
    if k and kc == k then ACT.tpToTarget() return end
    k = U.keyCode(S.KeyMacro)
    if k and kc == k then ACT.toggleMacro() return end
end))

--==================== MAIN LOOP ====================
local accFast, accMid, accSlow, accAim, accEsp = 0, 0, 0, 0, 0

-- [FIX v2.5] mỗi chức năng 1 wrapper riêng -> lỗi ở đâu log đúng tên đó
local stepFarm    = U.safe("farm", function() T.farmStep() end)
local stepBounty  = U.safe("bounty", function() T.bountyStep() end)
local stepAura    = U.safe("aura", function() T.auraStep() end)
local stepMacro   = U.safe("macro", function() MACRO.step() end)
local stepSkill   = U.safe("skill", function() AIM.skillStep() end)
local stepEsp     = U.safe("esp", function() MISC.espStep() end)
local stepEspNpc  = U.safe("espnpc", function() MISC.espNpcStep() end)
local stepAimPick = U.safe("aimpick", function() AIM.pick() end)
local stepAimChk  = U.safe("aimcheck", function() AIM.checkSkill() end)
local stepEnemy   = U.safe("enemy", function() EN.refresh() end)
local stepCollect = U.safe("collect", function() CO.collectStep() end)
local stepChest   = U.safe("chest", function()
    if #CO.chestList > 0 then
        CO.chestStep()
    elseif CMB.vt >= (CO.nextScan or 0) and not CO.scanning then
        CO.startChestScan()
    end
end)
local stepBuso    = U.safe("buso", function() HK.stepBuso() end)
local stepKen     = U.safe("ken", function() HK.stepKen() end)
local stepRace    = U.safe("race", function() HK.stepRace() end)
local stepV4      = U.safe("v4", function() HK.stepV4() end)
local stepDodge   = U.safe("dodge", function() HK.stepDodgeSkills() end)
local stepMove    = U.safe("move", function() MISC.moveStep() end)
local stepStats   = U.safe("stats", function() MISC.statsStep() end)
local stepProfile = U.safe("profile", function()
    if PF.enabled and UI.pages.PROFILE and UI.pages.PROFILE.Visible then
        PF.refresh()
    end
end)
local stepRebuild = U.safe("players", function() rebuildPlayers() end)
local stepUI      = U.safe("ui", function() updateStatus(); flushLog(); UI.updateFov() end)

U.addConn(RunService.Heartbeat:Connect(function(dt)
    if not Running then return end

    CMB.pump(dt)
    local okFly, errFly = pcall(CMB.flyStep, dt)
    if not okFly then
        CMB.fly = nil                                   -- never loop on a broken flight
        U.logEvery("flyerr", 2, "flyStep lỗi: " .. tostring(errFly))
    end
    pcall(CMB.tpVerifyStep)
    pcall(CMB.hoverStep)
    pcall(CMB.holdWatch)
    PERF.sample(dt)
    accFast = accFast + dt
    accMid = accMid + dt
    accSlow = accSlow + dt
    accAim = accAim + dt
    accEsp = accEsp + dt

    if S.MacroOn then stepMacro() end        -- v3.6: every frame, the step gates itself with nextAt
    if S.KillAura then stepAura() end        -- v3.7: every frame, gated by AuraRate

    -- farm / bounty / aura / combo
    if accFast >= (tonumber(S.TickFast) or 0.10) * PERF.mul then
        accFast = 0
        if S.AutoFarm then stepFarm() end
        if S.BountyHunt then stepBounty() end
        if not S.MacroOn and S.AutoSkill then stepSkill() end
        if S.AutoV4 then stepV4() end
        if S.AutoRace then stepRace() end
        if S.DodgeSkills then stepDodge() end
    end

    -- [FIX v2.4] ESP chạy nhịp riêng 15Hz (bật là thấy ngay, respawn vẫn còn)
    if accEsp >= (tonumber(S.TickEsp) or (1 / 10)) * PERF.mul then
        accEsp = 0
        if S.EspPlayers and S.EspChams then stepEsp() end
        if S.EspNpc then stepEspNpc() end
    end

    -- chọn mục tiêu aim
    if accAim >= (tonumber(S.TickAim) or 0.15) * PERF.mul then
        accAim = 0
        if S.AimBot or S.SkillAim or S.AutoSkill or S.MagicBullet or S.MacroOn or S.FastAttack then
            stepAimPick()
        elseif not S.LockName then
            AIM.target = nil
        end
        -- [FIX v2.4] Skill Lock Check
        stepAimChk()
    end

    -- cache quái + tiền + rương
    if accMid >= (tonumber(S.TickMid) or 0.30) * PERF.mul then
        accMid = 0
        stepEnemy()
        if S.AutoCollect then stepCollect() end
        if S.AutoChest then stepChest() end
    end

    -- 1Hz: haki, esp, stats, UI
    if accSlow >= (tonumber(S.TickSlow) or 1) * PERF.mul then
        accSlow = 0
        stepBuso()
        stepKen()
        stepStats()
        stepProfile()
        if S.BountyHunt and S.HopNoTarget and not BQ.valid(T.bountyTarget) then
            T.noTarget = (T.noTarget or 0) + 1
            if T.noTarget >= 10 then
                T.noTarget = 0
                MISC.hop()
            end
        else
            T.noTarget = 0
        end
        if UI.refreshDirty then
            UI.refreshDirty = false
            stepRebuild()
        end
        stepUI()
    end
end))

--==================== UNLOAD ====================
local function unload()
    Running = false
    pcall(function() AIM.lockCam(false) end)
    pcall(function()
        if RunService.UnbindFromRenderStep then
            RunService:UnbindFromRenderStep("HQ_AIM")
        end
    end)
    for _, c in ipairs(U.Conn) do
        pcall(function() c:Disconnect() end)
    end
    U.Conn = {}
    if AIM.magicShared then AIM.magicShared.handler = nil end   -- hook stays installed, becomes a pass-through
    if AIM.mouseShared then AIM.mouseShared.state = nil end
    pcall(MISC.clearEsp)
    pcall(FPSB.disable)
    pcall(MOVE.cleanup)
    pcall(ESPX.clear)
    pcall(function() gui:Destroy() end)
end

closeBtn.MouseButton1Click:Connect(unload)

if getgenv then
    getgenv().HQ_UNLOAD = unload
end

--==================== INIT ====================
FR.mine(true)
AIM.pick()
U.log("Phe: " .. FR.label(FR.MY) ..
    " · Buso=" .. (HK.busoOn() and "ON" or "OFF") ..
    " · Ken=" .. (HK.kenOn() and "ON" or "OFF"))
updateStatus()
flushLog()

print("[HQ HUB v5.13.8] loaded | PlaceId " .. tostring(game.PlaceId) .. " | " .. SeaName .. " | phe: " .. FR.label(FR.MY) ..
    " | qua: " .. tostring(#EN.list) ..
    " | CommE: " .. tostring(CommE ~= nil) .. " | CommF: " .. tostring(CommF ~= nil))
--==================== [v4.2] AUTO FARM LEVEL — QUEST THEO TỪNG CẤP ====================
-- Dữ liệu quest lấy từ wiki Blox Fruits: 116 quest, Lv 0 -> 2725, đủ 3 biển.
-- Bật/tắt: S.AutoLevel = true/false (chạy nền 4Hz, không đụng FARM thường).
S.AutoLevel = false
S.AutoSecret = false
S.WeaponHunt = false
S.LVLLog    = true

-- [fix] FR.CH was used by the Level / Secret / Weapon modules but never defined: it is the local player
FR.CH = FR.CH or LP
-- every humanoid model in the world, rescanned at most every 3 s (shared by the Level / Secret modules)
-- v5.12: quét NỀN, chia nhỏ qua nhiều frame (bản cũ quét hết map trong 1 frame mỗi 3 giây -> khựng từng nhịp).
-- Trả về danh sách của lần quét xong gần nhất (lần gọi đầu tiên có thể rỗng, vòng lặp sau 0.25s sẽ có).
local _hmAt, _hmList, _hmBusy = -999, {}, false
function T.hmodels()
    if not _hmBusy and os.clock() - _hmAt > 3 then
        _hmBusy = true
        task.spawn(function()
            local list, n = {}, 0
            local ok = pcall(function()
                for _, d in ipairs(workspace:GetDescendants()) do
                    if not Running then return end
                    n = n + 1
                    if n % 400 == 0 then task.wait() end
                    if d:IsA("Humanoid") and d.Parent and d.Parent:IsA("Model") then list[#list + 1] = d.Parent end
                end
                _hmList = list
            end)
            _hmAt = os.clock()
            _hmBusy = false
        end)
    end
    return _hmList
end
local LVL = {}
T.levelStep = nil

local function cleanW(s)
    s = tostring(s or "")
    s = s:gsub("%s*%[.*%]$", "")
    local p = s:find("|")
    if p then s = s:sub(p + 1) end
    return s
end

LVL.DB = {
    {sea=1, lv=0, q="Trainee", giver="Marine Leader", isl="Marine Starter"},
    {sea=1, lv=0, q="Bandit", giver="Bandit Quest Giver", isl="Pirate Starter"},
    {sea=1, lv=10, q="Monkey", giver="Adventurer", isl="Jungle"},
    {sea=1, lv=15, q="Gorilla", giver="Adventurer", isl="Jungle"},
    {sea=1, lv=20, q="Gorilla King", giver="Adventurer", isl="Jungle"},
    {sea=1, lv=30, q="Pirate", giver="Pirate Adventurer", isl="Pirate Village"},
    {sea=1, lv=40, q="Brute", giver="Pirate Adventurer", isl="Pirate Village"},
    {sea=1, lv=55, q="Chef", giver="Pirate Adventurer", isl="Pirate Village"},
    {sea=1, lv=60, q="Desert Bandit", giver="Desert Adventurer", isl="Desert"},
    {sea=1, lv=75, q="Desert Officer", giver="Desert Adventurer", isl="Desert"},
    {sea=1, lv=90, q="Snow Bandit", giver="Villager", isl="Frozen Village"},
    {sea=1, lv=100, q="Snowman", giver="Villager", isl="Frozen Village"},
    {sea=1, lv=105, q="Yeti (Boss)|Yeti", giver="Villager", isl="Frozen Village"},
    {sea=1, lv=120, q="Chief Petty Officer", giver="Marine", isl="Marine Fortress"},
    {sea=1, lv=130, q="Vice Admiral", giver="Marine", isl="Marine Fortress"},
    {sea=1, lv=150, q="Sky Bandit", giver="Sky Adventurer", isl="Skylands"},
    {sea=1, lv=175, q="Dark Master", giver="Sky Adventurer", isl="Skylands"},
    {sea=1, lv=190, q="Prisoner", giver="Jail Keeper", isl="Prison"},
    {sea=1, lv=210, q="Dangerous Prisoner", giver="Jail Keeper", isl="Prison"},
    {sea=1, lv=225, q="Ruthless Prisoner", giver="Head Jailer", isl="Prison"},
    {sea=1, lv=230, q="Warden", giver="Head Jailer", isl="Prison"},
    {sea=1, lv=250, q="Toga Warrior", giver="Colosseum Quest Giver", isl="Colosseum (First Sea)|Colosseum"},
    {sea=1, lv=275, q="Gladiator", giver="Colosseum Quest Giver", isl="Colosseum (First Sea)|Colosseum"},
    {sea=1, lv=300, q="Military Soldier", giver="The Mayor", isl="Magma Village"},
    {sea=1, lv=325, q="Military Spy", giver="The Mayor", isl="Magma Village"},
    {sea=1, lv=350, q="Magma General", giver="The Mayor", isl="Magma Village"},
    {sea=1, lv=375, q="Fishman Warrior", giver="King Neptune", isl="Underwater City"},
    {sea=1, lv=400, q="Fishman Commando", giver="King Neptune", isl="Underwater City"},
    {sea=1, lv=425, q="Fishman Lord", giver="King Neptune", isl="Underwater City"},
    {sea=1, lv=450, q="God's Guard", giver="Mole", isl="Upper Skylands"},
    {sea=1, lv=475, q="Shanda", giver="Mole", isl="Upper Skylands"},
    {sea=1, lv=500, q="Sky Warlord", giver="Mole", isl="Upper Skylands"},
    {sea=1, lv=525, q="Royal Squad", giver="Sky Quest Giver 2", isl="Upper Skylands"},
    {sea=1, lv=550, q="Royal Soldier", giver="Sky Quest Giver 2", isl="Upper Skylands"},
    {sea=1, lv=575, q="Lightning God", giver="Sky Quest Giver 2", isl="Upper Skylands"},
    {sea=1, lv=625, q="Galley Pirate", giver="Freezeburg Quest Giver", isl="Fountain City"},
    {sea=1, lv=650, q="Galley Captain", giver="Freezeburg Quest Giver", isl="Fountain City"},
    {sea=1, lv=675, q="Cyborg (Boss)|Cyborg", giver="Freezeburg Quest Giver", isl="Fountain City"},
    {sea=2, lv=700, q="Raider", giver="Area 1 Quest Giver", isl="Kingdom of Rose"},
    {sea=2, lv=725, q="Mercenary", giver="Area 1 Quest Giver", isl="Kingdom of Rose"},
    {sea=2, lv=750, q="Diamond (Boss)|Diamond", giver="Area 1 Quest Giver", isl="Kingdom of Rose"},
    {sea=2, lv=775, q="Swan Pirate", giver="Area 2 Quest Giver", isl="Kingdom of Rose"},
    {sea=2, lv=800, q="Factory Staff", giver="Area 2 Quest Giver", isl="Kingdom of Rose"},
    {sea=2, lv=850, q="Jeremy", giver="Area 2 Quest Giver", isl="Kingdom of Rose"},
    {sea=2, lv=875, q="Marine Lieutenant", giver="Marine Quest Giver", isl="Green Zone"},
    {sea=2, lv=900, q="Marine Captain", giver="Marine Quest Giver", isl="Green Zone"},
    {sea=2, lv=925, q="Orbitus", giver="Marine Quest Giver", isl="Green Zone"},
    {sea=2, lv=950, q="Zombie", giver="Graveyard Quest Giver", isl="Graveyard Island"},
    {sea=2, lv=975, q="Vampire", giver="Graveyard Quest Giver", isl="Graveyard Island"},
    {sea=2, lv=1000, q="Snow Trooper", giver="Snow Quest Giver", isl="Snow Mountain"},
    {sea=2, lv=1050, q="Winter Warrior", giver="Snow Quest Giver", isl="Snow Mountain"},
    {sea=2, lv=1100, q="Lab Subordinate", giver="Ice Quest Giver", isl="Hot and Cold"},
    {sea=2, lv=1125, q="Horned Warrior", giver="Ice Quest Giver", isl="Hot and Cold"},
    {sea=2, lv=1150, q="Smoke Admiral", giver="Ice Quest Giver", isl="Hot and Cold"},
    {sea=2, lv=1175, q="Magma Ninja", giver="Fire Quest Giver", isl="Hot and Cold"},
    {sea=2, lv=1200, q="Lava Pirate", giver="Fire Quest Giver", isl="Hot and Cold"},
    {sea=2, lv=1250, q="Ship Deckhand", giver="Rear Crew Quest Giver", isl="Cursed Ship"},
    {sea=2, lv=1275, q="Ship Engineer", giver="Rear Crew Quest Giver", isl="Cursed Ship"},
    {sea=2, lv=1300, q="Ship Steward", giver="Front Crew Quest Giver", isl="Cursed Ship"},
    {sea=2, lv=1325, q="Ship Officer", giver="Front Crew Quest Giver", isl="Cursed Ship"},
    {sea=2, lv=1350, q="Arctic Warrior", giver="Frost Quest Giver", isl="Ice Castle"},
    {sea=2, lv=1375, q="Snow Lurker", giver="Frost Quest Giver", isl="Ice Castle"},
    {sea=2, lv=1400, q="Awakened Ice Admiral", giver="Frost Quest Giver", isl="Ice Castle"},
    {sea=2, lv=1425, q="Sea Soldier", giver="Forgotten Quest Giver", isl="Forgotten Island"},
    {sea=2, lv=1450, q="Water Fighter", giver="Forgotten Quest Giver", isl="Forgotten Island"},
    {sea=2, lv=1475, q="Tide Keeper", giver="Forgotten Quest Giver", isl="Forgotten Island"},
    {sea=3, lv=1500, q="Pirate Millionaire", giver="Pirate Port Quest Giver", isl="Port Town"},
    {sea=3, lv=1525, q="Pistol Billionaire", giver="Pirate Port Quest Giver", isl="Port Town"},
    {sea=3, lv=1550, q="Stone", giver="Pirate Port Quest Giver", isl="Port Town"},
    {sea=3, lv=1575, q="Dragon Crew Warrior", giver="Dragon Crew Quest Giver", isl="Hydra Island"},
    {sea=3, lv=1600, q="Dragon Crew Archer", giver="Dragon Crew Quest Giver", isl="Hydra Island"},
    {sea=3, lv=1625, q="Hydra Enforcer", giver="Hydra Town Quest Giver", isl="Hydra Island"},
    {sea=3, lv=1650, q="Venomous Assailant", giver="Hydra Town Quest Giver", isl="Hydra Island"},
    {sea=3, lv=1675, q="Hydra Leader", giver="Hydra Town Quest Giver", isl="Hydra Island"},
    {sea=3, lv=1700, q="Marine Commodore", giver="Marine Tree Quest Giver", isl="Great Tree"},
    {sea=3, lv=1725, q="Marine Rear Admiral", giver="Marine Tree Quest Giver", isl="Great Tree"},
    {sea=3, lv=1750, q="Kilo Admiral", giver="Marine Tree Quest Giver", isl="Great Tree"},
    {sea=3, lv=1775, q="Fishman Raider", giver="Turtle Adventure Quest Giver", isl="Floating Turtle"},
    {sea=3, lv=1800, q="Fishman Captain", giver="Turtle Adventure Quest Giver", isl="Floating Turtle"},
    {sea=3, lv=1825, q="Forest Pirate", giver="Deep Forest Quest Giver", isl="Floating Turtle"},
    {sea=3, lv=1850, q="Mythological Pirate", giver="Deep Forest Quest Giver", isl="Floating Turtle"},
    {sea=3, lv=1875, q="Captain Elephant", giver="Deep Forest Quest Giver", isl="Floating Turtle"},
    {sea=3, lv=1900, q="Jungle Pirate", giver="Deep Forest Area 2 Quest Giver", isl="Floating Turtle"},
    {sea=3, lv=1925, q="Musketeer Pirate", giver="Deep Forest Area 2 Quest Giver", isl="Floating Turtle"},
    {sea=3, lv=1950, q="Beautiful Pirate", giver="Deep Forest Area 2 Quest Giver", isl="Floating Turtle"},
    {sea=3, lv=1975, q="Reborn Skeleton", giver="Haunted Castle Quest Giver 1", isl="Haunted Castle"},
    {sea=3, lv=2000, q="Living Zombie", giver="Haunted Castle Quest Giver 1", isl="Haunted Castle"},
    {sea=3, lv=2025, q="Demonic Soul", giver="Haunted Castle Quest Giver 2", isl="Haunted Castle"},
    {sea=3, lv=2050, q="Possessed Mummy", giver="Haunted Castle Quest Giver 2", isl="Haunted Castle"},
    {sea=3, lv=2075, q="Peanut Scout", giver="Peanut Quest Giver", isl="Sea of Treats"},
    {sea=3, lv=2100, q="Peanut President", giver="Peanut Quest Giver", isl="Sea of Treats"},
    {sea=3, lv=2125, q="Ice Cream Chef", giver="Ice Cream Quest Giver", isl="Sea of Treats"},
    {sea=3, lv=2150, q="Ice Cream Commander", giver="Ice Cream Quest Giver", isl="Sea of Treats"},
    {sea=3, lv=2175, q="Cake Queen", giver="Ice Cream Quest Giver", isl="Sea of Treats"},
    {sea=3, lv=2200, q="Cookie Crafter", giver="Cake Quest Giver 1", isl="Sea of Treats"},
    {sea=3, lv=2225, q="Cake Guard", giver="Cake Quest Giver 1", isl="Sea of Treats"},
    {sea=3, lv=2250, q="Baking Staff", giver="Cake Quest Giver 2", isl="Sea of Treats"},
    {sea=3, lv=2275, q="Head Baker", giver="Cake Quest Giver 2", isl="Sea of Treats"},
    {sea=3, lv=2300, q="Cocoa Warrior", giver="Chocolate Quest Giver 1", isl="Sea of Treats"},
    {sea=3, lv=2325, q="Chocolate Bar Battler", giver="Chocolate Quest Giver 1", isl="Sea of Treats"},
    {sea=3, lv=2350, q="Sweet Thief", giver="Chocolate Quest Giver 2", isl="Sea of Treats"},
    {sea=3, lv=2375, q="Candy Rebel", giver="Chocolate Quest Giver 2", isl="Sea of Treats"},
    {sea=3, lv=2400, q="Candy Pirate", giver="Candy Cane Quest Giver", isl="Sea of Treats"},
    {sea=3, lv=2425, q="Snow Demon", giver="Candy Cane Quest Giver", isl="Sea of Treats"},
    {sea=3, lv=2450, q="Isle Outlaw", giver="Tiki Quest Giver 1", isl="Tiki Outpost"},
    {sea=3, lv=2475, q="Island Boy", giver="Tiki Quest Giver 1", isl="Tiki Outpost"},
    {sea=3, lv=2500, q="Sun-kissed Warrior", giver="Tiki Quest Giver 2", isl="Tiki Outpost"},
    {sea=3, lv=2525, q="Isle Champion", giver="Tiki Quest Giver 2", isl="Tiki Outpost"},
    {sea=3, lv=2550, q="Serpent Hunter", giver="Tiki Quest Giver 3", isl="Tiki Outpost"},
    {sea=3, lv=2575, q="Skull Slayer", giver="Tiki Quest Giver 3", isl="Tiki Outpost"},
    {sea=3, lv=2600, q="Reef Bandit", giver="Submerged Quest Giver 1", isl="Submerged Island"},
    {sea=3, lv=2625, q="Coral Pirate", giver="Submerged Quest Giver 1", isl="Submerged Island"},
    {sea=3, lv=2650, q="Sea Chanter", giver="Submerged Quest Giver 2", isl="Submerged Island"},
    {sea=3, lv=2675, q="Ocean Prophet", giver="Submerged Quest Giver 2", isl="Submerged Island"},
    {sea=3, lv=2700, q="High Disciple", giver="Submerged Quest Giver 3", isl="Submerged Island"},
    {sea=3, lv=2725, q="Grand Devotee", giver="Submerged Quest Giver 3", isl="Submerged Island"},}

local function myLevel() -- helper nội bộ, cần public cho Auto Secret: exports
    local ok, v = pcall(function()
        local ls = LP:FindFirstChild("leaderstats")
        if ls then
            local l = ls:FindFirstChild("Level")
            if l then return tonumber(l.Value) end
        end
        local d = LP:FindFirstChild("Data")
        if d then
            local dl = d:FindFirstChild("Level")
            if dl then return tonumber(dl.Value) end
        end
        return nil
    end)
    if ok then return v end
    return nil
end
LVL.myLevel = myLevel -- export cho Auto Secret dùng chung

local function pickQuest(lvl)
    -- detectSea() tra ve chuoi "Sea 1/2/3" -> boc so bien ra de so voi q.sea
    local sea = 1
    if type(detectSea) == "function" then
        local okS, s = pcall(detectSea)
        if okS and type(s) == "string" then
            local n = tonumber(s:match("(%d+)"))
            if n then sea = n end
        end
    end
    local best
    for i = 1, #LVL.DB do
        local q = LVL.DB[i]
        if q.sea == sea and lvl >= q.lv then best = q end
    end
    if not best then
        for i = 1, #LVL.DB do
            local q = LVL.DB[i]
            if q.sea == sea and (not best or q.lv < best.lv) then best = q end
        end
    end
    return best
end

local function findNpc(name, isl)
    local me = U.hrp()
    if not me then return nil end
    local want = string.lower(tostring(name or ""))
    if want == "" then return nil end
    local islModel = isl and LVL.islandModel and LVL.islandModel(isl)
    local center = islModel and (islModel.PrimaryPart or islModel:FindFirstChildWhichIsA("BasePart", true))
    local enemies = workspace:FindFirstChild("Enemies")
    local best, bscore
    for _, m in ipairs(T.hmodels()) do
        -- NPC only: no monsters (they live in workspace.Enemies), no player characters
        if m ~= LP.Character and m.Name ~= "" and not (enemies and m:IsDescendantOf(enemies)) and not Players:GetPlayerFromCharacter(m) then
            local nm = string.lower(m.Name)
            local rank
            if nm == want then rank = 0
            elseif string.sub(nm, 1, #want) == want then rank = 1
            elseif string.find(nm, want, 1, true) then rank = 2
            elseif #nm >= 5 and string.find(want, nm, 1, true) then rank = 3 end
            if rank then
                local r = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart
                if r then
                    local ref = center and center.Position or me.Position
                    local score = rank * 100000 + (r.Position - ref).Magnitude      -- name quality first, then nearest to the island
                    if not bscore or score < bscore then best, bscore = m, score end
                end
            end
        end
    end
    return best     -- nil when the giver is not loaded: the caller flies to the island first
end

local function firePrompt(npc)
    local pr = npc and npc:FindFirstChildWhichIsA("ProximityPrompt", true)
    if not pr then return end
    local ok = pcall(function() fireproximityprompt(pr) end)
    if not ok then
        pcall(function()
            pr:InputHoldBegin()
            task.wait(0.1)
            pr:InputHoldEnd()
        end)
    end
end

local function startQuestRemote(q)
    if not CommF then return end
    -- the DB holds MONSTER names; the remote wants the game's internal quest name + index, which the wiki does not
    -- list. When you accept a quest by hand once, the hook learns its exact StartQuest arguments (see AIM.onQuest).
    LVL.learned = LVL.learned or {}
    local L = LVL.learned[q.q]
    if L then
        pcall(function() CommF:InvokeServer("StartQuest", L.name, L.idx) end)
        return
    end
    pcall(function() CommF:InvokeServer("StartQuest", q.q, 1) end)   -- unlearned: guess, usually ignored by the server
end

AIM.onQuest = function(args)
    if T.teach and T.teach.mode == "quest" then T.teach.mode = nil end
    local lvl = myLevel()
    local q = lvl and pickQuest(lvl)
    if not q then return end
    LVL.learned = LVL.learned or {}
    LVL.learned[q.q] = {name = args[2], idx = args[3]}
    task.defer(U.log, "[LVL] đã học quest remote cho '" .. tostring(q.q) .. "': " .. tostring(args[2]) .. ", " .. tostring(args[3]))
end

LVL.nextStart = 0
LVL.warnAt = 0
LVL.missAt = 0

-- the quest you are on, read from the game's own quest panel ("Defeat 8 Bandits (3/8)")  [text format NOT verified]
LVL.aq, LVL.aqAt, LVL.acceptTries, LVL.noQuestUntil = nil, -999, 0, 0
function LVL.activeQuest()
    local now = os.clock()
    if now - LVL.aqAt < 1.5 then return LVL.aq end
    LVL.aqAt = now
    LVL.aq = nil
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    if not pg then return nil end
    local okD, list = pcall(function() return pg:GetDescendants() end)
    if not okD then return nil end
    for i = 1, #list do
        local o = list[i]
        if o:IsA("TextLabel") and o.Visible and not (T.ownGui and o:IsDescendantOf(T.ownGui)) then
            local okT, txt = pcall(function() return o.Text end)
            if okT and type(txt) == "string" and #txt < 140 then
                local mob, have, need = string.match(txt, "[Dd]efeat%s+%d+%s+(.-)%s*%((%d+)%s*/%s*(%d+)%)")
                if not mob then mob, have, need = string.match(txt, "[Dd]efeat%s+(.-)%s*%((%d+)%s*/%s*(%d+)%)") end
                if mob then
                    LVL.aq = {mob = string.lower(mob), have = tonumber(have), need = tonumber(need), text = txt}
                    return LVL.aq
                end
            end
        end
    end
    return nil
end

local function lvlAlts(entryQ)
    local alts = {}
    local nm = string.lower(cleanW(entryQ))
    nm = nm:gsub("%s*%(.-%)", "")
    for w in string.gmatch(nm, "[^|]+") do
        local x = w:gsub("^%s+", ""):gsub("%s+$", "")
        if x ~= "" then alts[#alts + 1] = x end
    end
    return alts
end

local function lvlMatches(alts, text)
    local low = string.lower(text)
    for _, a in ipairs(alts) do
        if string.find(low, a, 1, true) then return true end
        if string.sub(a, -1) == "s" and string.find(low, string.sub(a, 1, -2), 1, true) then return true end
    end
    return false
end

function LVL.status()
    local lvl = myLevel()
    local q = lvl and pickQuest(lvl)
    if not q then
        U.log("[LVL] chưa có thông tin level / quest")
        return
    end
    local sea, idx, total = tonumber(string.match(tostring(SeaName or ""), "(%d)")) or 1, 0, 0
    for _, e in ipairs(LVL.DB) do
        if e.sea == sea then
            total = total + 1
            if e == q then idx = total end
        end
    end
    local aq = LVL.activeQuest()
    U.log(string.format("[LVL] Lv %s · Sea %d · quest %d/%d: %s (%s)%s", tostring(lvl), sea, idx, total, cleanW(q.q), tostring(q.isl),
        aq and (" · đang làm: " .. aq.mob .. " " .. tostring(aq.have) .. "/" .. tostring(aq.need)) or " · chưa có quest đang làm"))
end

T.lvlStatus = LVL.status      -- the UI sits far above this module: it calls through T

-- fly to the giver, talk to him (prompt + click + dialog button + the StartQuest call)
function LVL.acceptQuest(q, root, now)
    local giver = findNpc(q.giver, q.isl)
    if not giver then
        local isl = LVL.islandModel and LVL.islandModel(q.isl)
        local part = isl and (isl.PrimaryPart or isl:FindFirstChildWhichIsA("BasePart", true))
        if part and not CMB.fly and (part.Position - root.Position).Magnitude > 120 then CMB.startFly(part) end
        U.logEvery("lvlnf", 8, "[LVL] tìm NPC quest '" .. cleanW(q.giver) .. "' ở " .. tostring(q.isl))
        return false
    end
    local r = giver:FindFirstChild("HumanoidRootPart") or giver.PrimaryPart
    if (root.Position - r.Position).Magnitude > 7 then
        CMB.engage(r)
        return false
    end
    if now < LVL.nextStart then return false end
    LVL.nextStart = now + 2.5
    LVL.acceptTries = LVL.acceptTries + 1
    firePrompt(giver)
    pcall(function()
        local cd = giver:FindFirstChildWhichIsA("ClickDetector", true)
        if cd and type(fireclickdetector) == "function" then fireclickdetector(cd) end
    end)
    T.evtClickDialog({"accept", "yes", "start", "ok"})
    startQuestRemote(q)
    U.log("[LVL] nhận quest '" .. cleanW(q.q) .. "' từ " .. tostring(giver.Name) .. " (lần " .. tostring(LVL.acceptTries) .. ")")
    return true
end

LVL.BQ = {   -- {sea, lvMin, lvMax, monster, questName, questIndex, titleText, giverXYZ, spawnXYZ}: copied from BananaHub CheckQuest()
    {1, 1, 9, "Bandit", "BanditQuest1", 1, "Bandit", 1059.37195, 15.4495068, 1550.4231, 1045.962646484375, 27.00250816345215, 1560.8203125},
    {1, 10, 14, "Monkey", "JungleQuest", 1, "Monkey", -1598.08911, 35.5501175, 153.377838, -1448.51806640625, 67.85301208496094, 11.46579647064209},
    {1, 15, 29, "Gorilla", "JungleQuest", 2, "Gorilla", -1598.08911, 35.5501175, 153.377838, -1129.8836669921875, 40.46354675292969, -525.4237060546875},
    {1, 30, 39, "Pirate", "BuggyQuest1", 1, "Pirate", -1141.07483, 4.10001802, 3831.5498, -1103.513427734375, 13.752052307128906, 3896.091064453125},
    {1, 40, 59, "Brute", "BuggyQuest1", 2, "Brute", -1141.07483, 4.10001802, 3831.5498, -1140.083740234375, 14.809885025024414, 4322.92138671875},
    {1, 60, 74, "Desert Bandit", "DesertQuest", 1, "Desert Bandit", 894.488647, 5.14000702, 4392.43359, 924.7998046875, 6.44867467880249, 4481.5859375},
    {1, 75, 89, "Desert Officer", "DesertQuest", 2, "Desert Officer", 894.488647, 5.14000702, 4392.43359, 1608.2822265625, 8.614224433898926, 4371.00732421875},
    {1, 90, 99, "Snow Bandit", "SnowQuest", 1, "Snow Bandit", 1389.74451, 88.1519318, -1298.90796, 1354.347900390625, 87.27277374267578, -1393.946533203125},
    {1, 100, 119, "Snowman", "SnowQuest", 2, "Snowman", 1389.74451, 88.1519318, -1298.90796, 1201.6412353515625, 144.57958984375, -1550.0670166015625},
    {1, 120, 149, "Chief Petty Officer", "MarineQuest2", 1, "Chief Petty Officer", -5039.58643, 27.3500385, 4324.68018, -4881.23095703125, 22.65204429626465, 4273.75244140625},
    {1, 150, 174, "Sky Bandit", "SkyQuest", 1, "Sky Bandit", -4839.53027, 716.368591, -2619.44165, -4953.20703125, 295.74420166015625, -2899.22900390625},
    {1, 175, 189, "Dark Master", "SkyQuest", 2, "Dark Master", -4839.53027, 716.368591, -2619.44165, -5259.8447265625, 391.3976745605469, -2229.035400390625},
    {1, 190, 209, "Prisoner", "PrisonerQuest", 1, "Prisoner", 5308.93115, 1.65517521, 475.120514, 5098.9736328125, -0.3204058110713959, 474.2373352050781},
    {1, 210, 249, "Dangerous Prisoner", "PrisonerQuest", 2, "Dangerous Prisoner", 5308.93115, 1.65517521, 475.120514, 5654.5634765625, 15.633401870727539, 866.2991943359375},
    {1, 250, 274, "Toga Warrior", "ColosseumQuest", 1, "Toga Warrior", -1580.04663, 6.35000277, -2986.47534, -1820.21484375, 51.68385696411133, -2740.6650390625},
    {1, 275, 299, "Gladiator", "ColosseumQuest", 2, "Gladiator", -1580.04663, 6.35000277, -2986.47534, -1292.838134765625, 56.380882263183594, -3339.031494140625},
    {1, 300, 324, "Military Soldier", "MagmaQuest", 1, "Military Soldier", -5313.37012, 10.9500084, 8515.29395, -5411.16455078125, 11.081554412841797, 8454.29296875},
    {1, 325, 374, "Military Spy", "MagmaQuest", 2, "Military Spy", -5313.37012, 10.9500084, 8515.29395, -5802.8681640625, 86.26241302490234, 8828.859375},
    {1, 375, 399, "Fishman Warrior", "FishmanQuest", 1, "Fishman Warrior", 61122.65234375, 18.497442245483, 1569.3997802734, 60878.30078125, 18.482830047607422, 1543.7574462890625},
    {1, 400, 449, "Fishman Commando", "FishmanQuest", 2, "Fishman Commando", 61122.65234375, 18.497442245483, 1569.3997802734, 61922.6328125, 18.482830047607422, 1493.934326171875},
    {1, 450, 474, "God's Guard", "SkyExp1Quest", 1, "God's Guard", -4721.88867, 843.874695, -1949.96643, -4710.04296875, 845.2769775390625, -1927.3079833984375},
    {1, 475, 524, "Shanda", "SkyExp1Quest", 2, "Shanda", -7859.09814, 5544.19043, -381.476196, -7678.48974609375, 5566.40380859375, -497.2156066894531},
    {1, 525, 549, "Royal Squad", "SkyExp2Quest", 1, "Royal Squad", -7906.81592, 5634.6626, -1411.99194, -7624.25244140625, 5658.13330078125, -1467.354248046875},
    {1, 550, 624, "Royal Soldier", "SkyExp2Quest", 2, "Royal Soldier", -7906.81592, 5634.6626, -1411.99194, -7836.75341796875, 5645.6640625, -1790.6236572265625},
    {1, 625, 649, "Galley Pirate", "FountainQuest", 1, "Galley Pirate", 5259.81982, 37.3500175, 4050.0293, 5551.02197265625, 78.90135192871094, 3930.412841796875},
    {1, 650, 99999, "Galley Captain", "FountainQuest", 2, "Galley Captain", 5259.81982, 37.3500175, 4050.0293, 5441.95166015625, 42.50205993652344, 4950.09375},
    {2, 700, 724, "Raider", "Area1Quest", 1, "Raider", -429.543518, 71.7699966, 1836.18188, -728.3267211914062, 52.779319763183594, 2345.7705078125},
    {2, 725, 774, "Mercenary", "Area1Quest", 2, "Mercenary", -429.543518, 71.7699966, 1836.18188, -1004.3244018554688, 80.15886688232422, 1424.619384765625},
    {2, 775, 799, "Swan Pirate", "Area2Quest", 1, "Swan Pirate", 638.43811, 71.769989, 918.282898, 1068.664306640625, 137.61428833007812, 1322.1060791015625},
    {2, 800, 874, "Factory Staff", "Area2Quest", 2, "Factory Staff", 632.698608, 73.1055908, 918.666321, 73.07867431640625, 81.86344146728516, -27.470672607421875},
    {2, 875, 899, "Marine Lieutenant", "MarineQuest3", 1, "Marine Lieutenant", -2440.79639, 71.7140732, -3216.06812, -2821.372314453125, 75.89727783203125, -3070.089111328125},
    {2, 900, 949, "Marine Captain", "MarineQuest3", 2, "Marine Captain", -2440.79639, 71.7140732, -3216.06812, -1861.2310791015625, 80.17658233642578, -3254.697509765625},
    {2, 950, 974, "Zombie", "ZombieQuest", 1, "Zombie", -5497.06152, 47.5923004, -795.237061, -5657.77685546875, 78.96973419189453, -928.68701171875},
    {2, 975, 999, "Vampire", "ZombieQuest", 2, "Vampire", -5497.06152, 47.5923004, -795.237061, -6037.66796875, 32.18463897705078, -1340.6597900390625},
    {2, 1000, 1049, "Snow Trooper", "SnowMountainQuest", 1, "Snow Trooper", 609.858826, 400.119904, -5372.25928, 549.1473388671875, 427.3870544433594, -5563.69873046875},
    {2, 1050, 1099, "Winter Warrior", "SnowMountainQuest", 2, "Winter Warrior", 609.858826, 400.119904, -5372.25928, 1142.7451171875, 475.6398010253906, -5199.41650390625},
    {2, 1100, 1124, "Lab Subordinate", "IceSideQuest", 1, "Lab Subordinate", -6064.06885, 15.2422857, -4902.97852, -5707.4716796875, 15.951709747314453, -4513.39208984375},
    {2, 1125, 1174, "Horned Warrior", "IceSideQuest", 2, "Horned Warrior", -6064.06885, 15.2422857, -4902.97852, -6341.36669921875, 15.951770782470703, -5723.162109375},
    {2, 1175, 1199, "Magma Ninja", "FireSideQuest", 1, "Magma Ninja", -5428.03174, 15.0622921, -5299.43457, -5449.6728515625, 76.65874481201172, -5808.20068359375},
    {2, 1200, 1249, "Lava Pirate", "FireSideQuest", 2, "Lava Pirate", -5428.03174, 15.0622921, -5299.43457, -5213.33154296875, 49.73788070678711, -4701.451171875},
    {2, 1250, 1274, "Ship Deckhand", "ShipQuest1", 1, "Ship Deckhand", 1037.80127, 125.092171, 32911.6016, 1212.0111083984375, 150.79205322265625, 33059.24609375},
    {2, 1275, 1299, "Ship Engineer", "ShipQuest1", 2, "Ship Engineer", 1037.80127, 125.092171, 32911.6016, 919.4786376953125, 43.54401397705078, 32779.96875},
    {2, 1300, 1324, "Ship Steward", "ShipQuest2", 1, "Ship Steward", 968.80957, 125.092171, 33244.125, 919.4385375976562, 129.55599975585938, 33436.03515625},
    {2, 1325, 1349, "Ship Officer", "ShipQuest2", 2, "Ship Officer", 968.80957, 125.092171, 33244.125, 1036.0179443359375, 181.4390411376953, 33315.7265625},
    {2, 1350, 1374, "Arctic Warrior", "FrostQuest", 1, "Arctic Warrior", 5667.6582, 26.7997818, -6486.08984, 5966.24609375, 62.97002029418945, -6179.3828125},
    {2, 1375, 1424, "Snow Lurker", "FrostQuest", 2, "Snow Lurker", 5667.6582, 26.7997818, -6486.08984, 5407.07373046875, 69.19437408447266, -6880.88037109375},
    {2, 1425, 1449, "Sea Soldier", "ForgottenQuest", 1, "Sea Soldier", -3054.44458, 235.544281, -10142.8193, -3028.2236328125, 64.67451477050781, -9775.4267578125},
    {2, 1450, 99999, "Water Fighter", "ForgottenQuest", 2, "Water Fighter", -3054, 240, -10146, -3291, 252, -10501},
    {3, 1500, 1524, "Pirate Millionaire", "PiratePortQuest", 1, "Pirate Millionaire", -290.074677, 42.9034653, 5581.58984, -245.9963836669922, 47.30615234375, 5584.1005859375},
    {3, 1525, 1574, "Pistol Billionaire", "PiratePortQuest", 2, "Pistol Billionaire", -290.074677, 42.9034653, 5581.58984, -187.3301544189453, 86.23987579345703, 6013.513671875},
    {3, 1575, 1599, "Dragon Crew Warrior", "DragonCrewQuest", 1, "Dragon Crew Warrior", 6738.96142578125, 127.81645965576172, -713.511474609375, 6920.71435546875, 56.15597152709961, -942.5044555664062},
    {3, 1600, 1624, "Dragon Crew Archer", "DragonCrewQuest", 2, "Dragon Crew Archer", 6738.96142578125, 127.81645965576172, -713.511474609375, 6817.91259765625, 484.804443359375, 513.4141235351562},
    {3, 1625, 1649, "Hydra Enforcer", "VenomCrewQuest", 1, "Hydra Enforcer", 5213.8740234375, 1004.5042724609375, 758.6944580078125, 4584.69287109375, 1002.6435546875, 705.7958984375},
    {3, 1650, 1699, "Venomous Assailant", "VenomCrewQuest", 2, "Venomous Assailant", 5213.8740234375, 1004.5042724609375, 758.6944580078125, 4638.78564453125, 1078.94091796875, 881.8002319335938},
    {3, 1700, 1724, "Marine Commodore", "MarineTreeIsland", 1, "Marine Commodore", 2180.54126, 27.8156815, -6741.5498, 2286.0078125, 73.13391876220703, -7159.80908203125},
    {3, 1725, 1774, "Marine Rear Admiral", "MarineTreeIsland", 2, "Marine Rear Admiral", 2179.98828125, 28.731239318848, -6740.0551757813, 3656.773681640625, 160.52406311035156, -7001.5986328125},
    {3, 1775, 1799, "Fishman Raider", "DeepForestIsland3", 1, "Fishman Raider", -10581.6563, 330.872955, -8761.18652, -10407.5263671875, 331.76263427734375, -8368.5166015625},
    {3, 1800, 1824, "Fishman Captain", "DeepForestIsland3", 2, "Fishman Captain", -10581.6563, 330.872955, -8761.18652, -10994.701171875, 352.38140869140625, -9002.1103515625},
    {3, 1825, 1849, "Forest Pirate", "DeepForestIsland", 1, "Forest Pirate", -13234.04, 331.488495, -7625.40137, -13274.478515625, 332.3781433105469, -7769.58056640625},
    {3, 1850, 1899, "Mythological Pirate", "DeepForestIsland", 2, "Mythological Pirate", -13234.04, 331.488495, -7625.40137, -13680.607421875, 501.08154296875, -6991.189453125},
    {3, 1900, 1924, "Jungle Pirate", "DeepForestIsland2", 1, "Jungle Pirate", -12680.3818, 389.971039, -9902.01953, -12256.16015625, 331.73828125, -10485.8369140625},
    {3, 1925, 1974, "Musketeer Pirate", "DeepForestIsland2", 2, "Musketeer Pirate", -12680.3818, 389.971039, -9902.01953, -13457.904296875, 391.545654296875, -9859.177734375},
    {3, 1975, 1999, "Reborn Skeleton", "HauntedQuest1", 1, "Reborn Skeleton", -9479.2168, 141.215088, 5566.09277, -8763.7236328125, 165.72299194335938, 6159.86181640625},
    {3, 2000, 2024, "Living Zombie", "HauntedQuest1", 2, "Living Zombie", -9479.2168, 141.215088, 5566.09277, -10144.1318359375, 138.62667846679688, 5838.0888671875},
    {3, 2025, 2049, "Demonic Soul", "HauntedQuest2", 1, "Demonic Soul", -9516.99316, 172.017181, 6078.46533, -9505.8720703125, 172.10482788085938, 6158.9931640625},
    {3, 2050, 2074, "Posessed Mummy", "HauntedQuest2", 2, "Posessed Mummy", -9516.99316, 172.017181, 6078.46533, -9582.0224609375, 6.251527309417725, 6205.478515625},
    {3, 2075, 2099, "Peanut Scout", "NutsIslandQuest", 1, "Peanut Scout", -2104.3908691406, 38.104167938232, -10194.21875, -2143.241943359375, 47.72198486328125, -10029.9951171875},
    {3, 2100, 2124, "Peanut President", "NutsIslandQuest", 2, "Peanut President", -2104.3908691406, 38.104167938232, -10194.21875, -1859.35400390625, 38.10316848754883, -10422.4296875},
    {3, 2125, 2149, "Ice Cream Chef", "IceCreamIslandQuest", 1, "Ice Cream Chef", -820.64825439453, 65.819526672363, -10965.795898438, -872.24658203125, 65.81957244873047, -10919.95703125},
    {3, 2150, 2199, "Ice Cream Commander", "IceCreamIslandQuest", 2, "Ice Cream Commander", -820.64825439453, 65.819526672363, -10965.795898438, -558.06103515625, 112.04895782470703, -11290.7744140625},
    {3, 2200, 2224, "Cookie Crafter", "CakeQuest1", 1, "Cookie Crafter", -2021.32007, 37.7982254, -12028.7295, -2374.13671875, 37.79826354980469, -12125.30859375},
    {3, 2225, 2249, "Cake Guard", "CakeQuest1", 2, "Cake Guard", -2021.32007, 37.7982254, -12028.7295, -1598.3070068359375, 43.773197174072266, -12244.5810546875},
    {3, 2250, 2274, "Baking Staff", "CakeQuest2", 1, "Baking Staff", -1927.91602, 37.7981339, -12842.5391, -1887.8099365234375, 77.6185073852539, -12998.3505859375},
    {3, 2275, 2299, "Head Baker", "CakeQuest2", 2, "Head Baker", -1927.91602, 37.7981339, -12842.5391, -2216.188232421875, 82.884521484375, -12869.2939453125},
    {3, 2300, 2324, "Cocoa Warrior", "ChocQuest1", 1, "Cocoa Warrior", 233.22836303710938, 29.876001358032227, -12201.2333984375, -21.55328369140625, 80.57499694824219, -12352.3876953125},
    {3, 2325, 2349, "Chocolate Bar Battler", "ChocQuest1", 2, "Chocolate Bar Battler", 233.22836303710938, 29.876001358032227, -12201.2333984375, 582.590576171875, 77.18809509277344, -12463.162109375},
    {3, 2350, 2374, "Sweet Thief", "ChocQuest2", 1, "Sweet Thief", 150.5066375732422, 30.693693161010742, -12774.5029296875, 165.1884765625, 76.05885314941406, -12600.8369140625},
    {3, 2375, 2399, "Candy Rebel", "ChocQuest2", 2, "Candy Rebel", 150.5066375732422, 30.693693161010742, -12774.5029296875, 134.86563110351562, 77.2476806640625, -12876.5478515625},
    {3, 2400, 2424, "Candy Pirate", "CandyQuest1", 1, "Candy Pirate", -1150.0400390625, 20.378934860229492, -14446.3349609375, -1310.5003662109375, 26.016523361206055, -14562.404296875},
    {3, 2425, 2449, "Snow Demon", "CandyQuest1", 2, "Snow Demon", -1150.0400390625, 20.378934860229492, -14446.3349609375, -880.2006225585938, 71.24776458740234, -14538.609375},
    {3, 2450, 2474, "Isle Outlaw", "TikiQuest1", 1, "Isle Outlaw", -16547.748046875, 61.13533401489258, -173.41360473632812, -16442.814453125, 116.13899993896484, -264.4637756347656},
    {3, 2475, 2524, "Island Boy", "TikiQuest1", 2, "Island Boy", -16547.748046875, 61.13533401489258, -173.41360473632812, -16901.26171875, 84.06756591796875, -192.88906860351562},
    {3, 2525, 2550, "Isle Champion", "TikiQuest2", 2, "Isle Champion", -16539.078125, 55.68632888793945, 1051.5738525390625, -16641.6796875, 235.7825469970703, 1031.282958984375},
    {3, 2550, 2574, "Serpent Hunter", "TikiQuest3", 1, "Serpent Hunter", -16665.1914, 104.596405, 1579.69434, -16521.0625, 106.09285, 1488.78467},
    {3, 2575, 99999, "Skull Slayer", "TikiQuest3", 2, "Skull Slayer", -16665.1914, 104.596405, 1579.69434, -16855.043, 122.457253, 1478.15308},
}

function LVL.bqPick(sea, lvl)
    for _, e in ipairs(LVL.BQ) do          -- first match wins, exactly like the if / elseif chain in BananaHub
        if e[1] == sea and lvl >= e[2] and lvl <= e[3] then return e end
    end
    return nil
end

--=== [v5.9.3] chống kẹt trong lòng đất — học từ topos()/requestEntrance của BananaHub ===
local _floorParams = nil

-- Y mặt đất thật tại (x,z); nil nếu bên dưới không có gì (đang ở trên không / trên biển)
function T.floorY(x, z, fromY)
    local ok, y = pcall(function()
        if not _floorParams then
            _floorParams = RaycastParams.new()
            _floorParams.FilterType = Enum.RaycastFilterType.Exclude
            _floorParams.IgnoreWater = true
        end
        local ex = {}
        if LP.Character then ex[#ex + 1] = LP.Character end
        if T.goAnchor then ex[#ex + 1] = T.goAnchor end
        _floorParams.FilterDescendantsInstances = ex
        local res = WS:Raycast(Vector3.new(x, (fromY or 0) + 200, z), Vector3.new(0, -1400, 0), _floorParams)
        if res then return res.Position.Y end
        return nil
    end)
    if ok then return y end
    return nil
end

-- Y hạ cánh an toàn: không bao giờ thấp hơn mặt đất tại chính chỗ đó
function T.safeLandY(pos, up)
    local landY = pos.Y + (up or 3)
    local fl = T.floorY(pos.X, pos.Z, pos.Y)
    if fl and fl + 4 > landY and fl < pos.Y + 90 then
        landY = fl + 4
    end
    return landY
end

-- đang nằm dưới mặt đất -> đưa ngược lên (gọi mỗi 2s trong levelStep)
function T.unstick(root)
    root = root or U.hrp()
    if not root then return false end
    local p = root.Position
    local fl = T.floorY(p.X, p.Z, p.Y)
    if fl and fl > p.Y + 3 and fl < p.Y + 90 then
        CMB.setCF(CFrame.new(p.X, fl + 5, p.Z), true)
        U.logEvery("unstuck", 5, string.format("[LVL+] kẹt dưới mặt đất (Y=%.1f · mặt đất=%.1f): đã đưa lên lại", p.Y, fl))
        return true
    end
    return false
end

-- BananaHub CheckNearestTeleporter + requestEntrance: nhảy cổng dịch chuyển đảo nếu gần điểm đích hơn đi bộ/bay
local ENTRANCES = {
    [1] = {
        Vector3.new(-4652, 873, -1754),     -- Sky Island 1
        Vector3.new(-7895, 5547, -380),     -- Sky Island 2
        Vector3.new(61164, 5, 1820),        -- Under Water Island
        Vector3.new(3865, 5, -1926),        -- Under Water Island Entrance
    },
    [2] = {
        Vector3.new(-317, 331, 597),        -- Flamingo Mansion
        Vector3.new(2283, 15, 867),         -- Flamingo Room
        Vector3.new(923, 125, 32853),       -- Cursed Ship
        Vector3.new(-6509, 83, -133),       -- Zombie Island
    },
    [3] = {
        Vector3.new(-12471, 374, -7551),    -- Mansion
        Vector3.new(5659, 1013, -341),      -- Hydra
        Vector3.new(-5092, 315, -3130),     -- Castle On The Sea
        Vector3.new(-12001, 332, -8861),    -- Floating Turtle
        Vector3.new(5319, 23, -93),         -- Beautiful Pirate
        Vector3.new(28286, 14897, 103),     -- Temple Of Time
    },
}

function T.tryEntrance(targetPos)
    if not CommF then return false end
    local root = U.hrp()
    if not root then return false end
    local now = os.clock()
    if now - (T.entAt or -999) < 3.0 then return false end
    local curDist = (targetPos - root.Position).Magnitude
    if curDist < 2200 then return false end
    local sea = tonumber(string.match(tostring(SeaName or ""), "(%d)")) or 1
    local list = ENTRANCES[sea]
    if not list then return false end
    local bestPos, bestDist = nil, curDist
    for _, ep in ipairs(list) do
        local d = (ep - targetPos).Magnitude
        if d < bestDist then bestPos, bestDist = ep, d end
    end
    if bestPos and bestDist + 600 < curDist then
        T.entAt = now
        CMB.fly = nil
        pcall(function() CommF:InvokeServer("requestEntrance", bestPos) end)
        return true
    end
    return false
end

-- fly (outdoors) to a world position; true once we are there. Uses one hidden anchor Part as the flight target.
-- v5.9.3: Y hạ cánh được kẹp theo mặt đất thật -> không chui xuống đất.
function T.goPos(pos, up)
    T.nocAt = os.clock()
    local root = U.hrp()
    if not root then return false end
    local land = Vector3.new(pos.X, T.safeLandY(pos, up), pos.Z)
    local rp = root.Position
    local hd = math.sqrt((rp.X - land.X) ^ 2 + (rp.Z - land.Z) ^ 2)
    local vd = rp.Y - land.Y
    if hd <= 10 and vd >= -3 and vd <= 16 then
        CMB.fly = nil
        CMB.freezeVel(root)
        return true
    end
    if not CMB.fly and T.unstick(root) then return false end
    if T.tryEntrance(land) then return false end
    local a = T.goAnchor
    if not (a and a.Parent) then
        a = Instance.new("Part")
        a.Anchored, a.CanCollide, a.CanTouch, a.CanQuery = true, false, false, false
        a.Transparency = 1
        a.Size = Vector3.new(1, 1, 1)
        a.Parent = WS
        T.goAnchor = a
    end
    a.Position = land
    if not CMB.fly or CMB.fly.target ~= a then CMB.startFly(a, 0.2) end
    return false
end

function T.levelStep()
    if not S.AutoLevel or T.stackActive then return end
    local root = U.hrp()
    if not root then return end
    local now = CMB.vt
    if T.fleeCheck(now) then return end
    -- v5.9.3 watchdog: 2s/lần kiểm tra xem nhân vật có bị nằm dưới mặt đất không (chỉ khi không đang bay)
    if not CMB.fly and now - (LVL.unsAt or -999) > 2 then
        LVL.unsAt = now
        T.unstick(root)
    end
    local lvl = myLevel()
    if not lvl then return end
    local sea = tonumber(string.match(tostring(SeaName or ""), "(%d)")) or 1
    local q = LVL.bqPick(sea, lvl)
    if not q or S.LevelOld then return T.levelStepOld() end

    local pg = LP:FindFirstChildOfClass("PlayerGui")
    local main = pg and pg:FindFirstChild("Main")
    local qf = main and main:FindFirstChild("Quest")
    local visible = qf and qf.Visible or false
    local title = ""
    pcall(function() title = tostring(qf.Container.QuestTitle.Title.Text) end)

    -- wrong quest on screen (e.g. after a level up): abandon it first
    if visible and title ~= "" and not string.find(title, q[7], 1, true) and not LVL.titleUnreliable then
        if LVL.startedAt and now - LVL.startedAt < 8 then
            LVL.titleUnreliable = true
            U.log("[LVL] chữ tiêu đề quest không khớp tên quái ngay sau khi nhận đúng quest (" .. string.sub(title, 1, 40) .. "): bỏ qua kiểm tra tiêu đề")
            return
        end
        if now - (LVL.abandonAt or -999) > 2 then
            LVL.abandonAt = now
            pcall(function() CommF:InvokeServer("AbandonQuest") end)
            U.log("[LVL] bỏ quest sai (đang hiện: " .. string.sub(title, 1, 40) .. ") · cần: " .. q[7])
        end
        return
    end

    -- no quest active: fly to Quest NPC and StartQuest
    if not visible then
        if not T.goPos(Vector3.new(q[8], q[9], q[10])) then
            U.logEvery("lvlbq0", 8, "[LVL] bay tới NPC quest " .. q[5] .. " (Lv " .. tostring(lvl) .. " · " .. q[4] .. ")")
            return
        end
        if now - (LVL.startAt or -999) > 1.5 then
            LVL.startAt, LVL.startedAt = now, now
            pcall(function() CommF:InvokeServer("StartQuest", q[5], q[6]) end)
            U.log("[LVL] StartQuest " .. q[5] .. " #" .. tostring(q[6]) .. " · giết " .. q[4])
        end
        return
    end

    -- quest active: fight the quest monster, nearest first
    local en = WS:FindFirstChild("Enemies")
    local best, bd
    if en then
        for _, m in ipairs(en:GetChildren()) do
            if m.Name == q[4] or string.sub(m.Name, 1, #q[4]) == q[4] then
                local hum, r = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
                if hum and r and hum.Health > 0 then
                    local d = (r.Position - root.Position).Magnitude
                    if not bd or d < bd then best, bd = m, d end
                end
            end
        end
    end

    if not best then
        local spPos = Vector3.new(q[11], q[12], q[13])
        if (root.Position - spPos).Magnitude <= 35 then
            local wo = WS:FindFirstChild("_WorldOrigin")
            local es = wo and wo:FindFirstChild("EnemySpawns")
            if es then
                local nearSp, nearD
                for _, sp in ipairs(es:GetChildren()) do
                    if sp:IsA("BasePart") and string.find(sp.Name, q[4], 1, true) then
                        local d = (sp.Position - root.Position).Magnitude
                        if d > 35 and (not nearD or d < nearD) then nearSp, nearD = sp, d end
                    end
                end
                if nearSp then spPos = nearSp.Position end
            end
        end
        T.goPos(spPos)
        U.logEvery("lvlbq1", 10, "[LVL] bay tới bãi / chờ " .. q[4] .. " hồi sinh")
        return
    end

    if CMB.fly and CMB.fly.target == T.goAnchor then CMB.fly = nil end
    local tr = best:FindFirstChild("HumanoidRootPart")
    if tr then
        if (tr.Position - root.Position).Magnitude > 2200 then T.tryEntrance(tr.Position) end
        T.farmAttack(best, tr, root)
    end
end

function T.levelStepOld()
    if not S.AutoLevel then return end
    local now = CMB.vt
    local root = U.hrp()
    if not root then return end
    if T.fleeCheck(now) then return end

    local lvl = myLevel()
    if not lvl then
        if now - LVL.warnAt > 5 then
            LVL.warnAt = now
            U.log("[LVL] không đọc được Level (leaderstats/Data)")
        end
        return
    end

    local q = pickQuest(lvl)
    if not q then return end
    local aq = LVL.activeQuest()

    -- which quest are we really on? the one in the quest panel wins (finish it), otherwise the one for your level
    local cur, alts = q, lvlAlts(q.q)
    if aq then
        local found
        for _, e in ipairs(LVL.DB) do
            if lvlMatches(lvlAlts(e.q), aq.mob) then found = e break end
        end
        cur = found or q
        alts = found and lvlAlts(found.q) or {aq.mob}
    end
    if now - (LVL.statAt or -999) > 20 and S.LVLLog then
        LVL.statAt = now
        LVL.status()
    end

    -- no quest in the panel: go and take it (after 4 failed tries farm without a quest for 90 s)
    if not aq and now > LVL.noQuestUntil then
        if LVL.acceptTries >= 4 then
            LVL.acceptTries = 0
            LVL.noQuestUntil = now + 90
            U.log("[LVL] nhận quest 4 lần không thấy bảng quest: farm quái không quest 90 giây. Bấm 'Dạy: nhận quest' rồi tự nhận 1 quest để học lời gọi")
        else
            LVL.acceptQuest(q, root, now)
            return
        end
    elseif aq then
        LVL.acceptTries = 0
    end

    -- farm the monsters of the quest, from above
    local best, bd
    for i = 1, #EN.list do
        local m = EN.list[i]
        if m.Parent and U.alive(m) and lvlMatches(alts, m.Name) then
            local r = m:FindFirstChild("HumanoidRootPart")
            if r then
                local d = (root.Position - r.Position).Magnitude
                if not bd or d < bd then best, bd = m, d end
            end
        end
    end
    if best then
        local tr = best:FindFirstChild("HumanoidRootPart")
        if tr then T.farmAttack(best, tr, root) end
        return
    end
    -- the monsters are not spawned / not loaded: go to their island
    local isl = LVL.islandModel and LVL.islandModel(cur.isl)
    local part = isl and (isl.PrimaryPart or isl:FindFirstChildWhichIsA("BasePart", true))
    if part and not CMB.fly and (part.Position - root.Position).Magnitude > 150 then
        CMB.startFly(part)
        U.logEvery("lvlisl", 8, "[LVL] bay tới đảo " .. tostring(cur.isl) .. " tìm " .. cleanW(cur.q))
    else
        U.logEvery("lvlwait", 10, "[LVL] chưa thấy quái '" .. cleanW(cur.q) .. "' quanh bạn, đang chờ chúng xuất hiện")
    end
end

task.spawn(function()
    while Running do
        local okL, errL = pcall(T.levelStep)
        if not okL then
            U.logEvery("lvlerr", 5, "[LVL] lỗi vòng chạy: " .. tostring(errL))
        end
        task.wait(0.1)
    end
end)

U.log("[v4.2] AutoFarm Level nap xong — 116 quest / 3 bien. Bat: S.AutoLevel = true")

--==================== AUTO SECRET (Update 30 — Island Secrets Sea 1) ====================
-- 40 secret quest x 5 cấp secret = +200 cấp, cap 2800 -> 3000 (Update 30, 05/09/2026)
-- 3 loại: TASK (tương tác NPC/vật), WAIT (chờ sự kiện/minigame), BOSS (đánh boss awakened)
LVL.SEC = {
    {isl="Middle Town", q="Early Access", typ="TASK", hint="Đập cửa sổ cạnh Experienced Captain, đợi Janus ra rồi nhận quest lấy Sea Animation System"},
    {isl="Middle Town", q="Lookout Duty", typ="WAIT", hint="Nói chuyện Experienced Captain, chọn Keep Lookout — minigame 4 wave đếm tàu"},
    {isl="Middle Town", q="X Marks the Spot", typ="TASK", hint="Đấm M1 cây/thùng/đèn quanh Middle Town tìm mảnh bản đồ, rồi đào kho báu (2-4 skeleton spawn)"},
    {isl="Middle Town", q="The Finale", typ="TASK", hint="Vào teleporter Middle Town, chọn từng đảo theo thứ tự KHÔNG dịch chuyển, sau đó cutscene"},
    {isl="Jungle", q="Zipline Repair", typ="TASK", hint="Sửa zipline ở Jungle"},
    {isl="Jungle", q="The Thieving Monkey", typ="WAIT", hint="Bắt khỉ ăn trộm — chờ nó xuất hiện rồi đuổi theo"},
    {isl="Jungle", q="Awakened Gorilla King", typ="BOSS", hint="Đánh bại Gorilla King awakened (bản secret của boss thường)"},
    {isl="Pirate Village", q="Free the Windmill", typ="TASK", hint="Giải phóng cối xay gió ở Pirate Village"},
    {isl="Pirate Village", q="Tavern Brawl", typ="WAIT", hint="Bảo vệ/đánh nhau ở quán rượu (Tavern) — chờ wave kẻ địch"},
    {isl="Pirate Village", q="Awakened Chef", typ="BOSS", hint="Đánh bại Chef awakened"},
    {isl="Desert", q="Save Hasan", typ="TASK", hint="Cứu Hasan ở Desert"},
    {isl="Desert", q="Rune Cleanup", typ="TASK", hint="Dọn các rune cổ ở Desert"},
    {isl="Desert", q="Prickly Harvest", typ="WAIT", hint="Thu hoạch xương rồng — chờ chúng chín rồi hái"},
    {isl="Frozen Village", q="Breaking the Ice", typ="TASK", hint="Đá băng ở Frozen Village"},
    {isl="Frozen Village", q="Build A Snowman", typ="WAIT", hint="Dựng người tuyết — chờ đủ phụ kiện"},
    {isl="Frozen Village", q="Awakened Yeti", typ="BOSS", hint="Đánh bại Yeti awakened"},
    {isl="Marine Fortress", q="Raise the Flag", typ="TASK", hint="Trải cờ ở Marine Fortress"},
    {isl="Marine Fortress", q="Pirate Raid", typ="WAIT", hint="Chặn sóng pirate — chờ wave tấn công"},
    {isl="Marine Fortress", q="Awakened Vice Admiral", typ="BOSS", hint="Đánh bại Vice Admiral awakened"},
    {isl="Lower Skylands", q="Missing", typ="TASK", hint="Tìm vật bị mất ở Lower Skylands"},
    {isl="Lower Skylands", q="Feather Collection", typ="TASK", hint="Thu thập lông ở Lower Skylands"},
    {isl="Lower Skylands", q="Awakened Sweet Queen", typ="BOSS", hint="Đánh bại Sweet Queen awakened"},
    {isl="Prison", q="The Great Escape", typ="TASK", hint="Giúp tù nhân vượt ngục ở Prison"},
    {isl="Prison", q="Guard Recruitment", typ="TASK", hint="Tuyển lính gác ở Prison"},
    {isl="Prison", q="Awakened Warden", typ="BOSS", hint="Đánh bại Warden awakened"},
    {isl="Colosseum", q="The Champion", typ="TASK", hint="Thắng giải đấu ở Colosseum"},
    {isl="Colosseum", q="Crowd Control", typ="WAIT", hint="Chỉ huy đám đông — chờ khán giả kích động"},
    {isl="Colosseum", q="Awakened Warrior King", typ="BOSS", hint="Đánh bại Warrior King awakened"},
    {isl="Magma Village", q="Core Breach", typ="TASK", hint="Phá lõi magma ở Magma Village"},
    {isl="Magma Village", q="Lava Bridge", typ="TASK", hint="Dựng cầu qua dung nham"},
    {isl="Magma Village", q="Awakened Magma General", typ="BOSS", hint="Đánh bại Magma General awakened"},
    {isl="Underwater City", q="Ride the Bubble", typ="TASK", hint="Lái bong bóng dưới nước ở Underwater City"},
    {isl="Underwater City", q="Scattered Light", typ="TASK", hint="Tìm mảnh sáng phân tán Underwater City"},
    {isl="Underwater City", q="Awakened Fishman Lord", typ="BOSS", hint="Đánh bại Fishman Lord awakened"},
    {isl="Upper Skylands", q="The Old Temple", typ="TASK", hint="Khám phá đền cổ Upper Skylands"},
    {isl="Upper Skylands", q="Awakened Sky Warlord", typ="BOSS", hint="Đánh bại Sky Warlord awakened"},
    {isl="Upper Skylands", q="Awakened Lightning God", typ="BOSS", hint="Đánh bại Lightning God awakened"},
    {isl="Fountain City", q="Pipe Repairs", typ="TASK", hint="Sửa ống nước Fountain City"},
    {isl="Fountain City", q="Sewer Gang", typ="WAIT", hint="Đánh băng nhóm Sewer — chờ wave"},
    {isl="Fountain City", q="Awakened Cyborg", typ="BOSS", hint="Đánh bại Cyborg awakened"},
}

-- Helper: tìm model đảo theo tên (so khớp gần đúng, dùng chung cho secret)
function LVL.islandModel(islName)
    if not islName then return nil end
    local key = cleanW(islName)
    -- v5.12: nhớ kết quả 8 giây (bản cũ quét cả map mỗi lần gọi -> khựng)
    LVL.islCache = LVL.islCache or {}
    local c = LVL.islCache[key]
    if c and os.clock() - c.t < 8 and (c.m == nil or c.m.Parent) then return c.m end
    local best, bd
    for _, d in ipairs(game.Workspace:GetDescendants()) do
        if d:IsA("Model") and d.Name:lower():find(key:lower(), 1, true) then
            local pos = d:GetPivot().Position
            if not bd or pos.Magnitude < bd then
                best, bd = d, pos.Magnitude
            end
        end
    end
    LVL.islCache[key] = {t = os.clock(), m = best}
    return best
end

-- Trạng thái secret: file save per-slot
LVL.secState = LVL.secState or {}

-- Helper: đảo hiện tại của player (so khớp gần nhất với bảng SEC)
function LVL.currentIsland()
    local pp = FR.CH and FR.CH.Character
    local hrp = pp and pp:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end
    local best, bd = nil, 1e9
    for _, e in ipairs(LVL.SEC) do
        local m = LVL.islandModel and LVL.islandModel(e.isl)
        if m then
            local d = (m:GetPivot().Position - hrp.Position).Magnitude
            if d < bd then best, bd = e.isl, d end
        end
    end
    return best
end

-- Bước chạy Auto Secret (gọi trong vòng 0.25s, độc lập với levelStep)
function LVL.secretStep()
    if not S.AutoSecret then return end
    if (FR.MY or 1) ~= 1 then return end -- chỉ Sea 1
    local lvl = LVL.myLevel()
    if not lvl then return end
    local done = 0
    for _, e in ipairs(LVL.SEC) do
        local key = "HQ_SEC_" .. e.q
        if not LVL.secState[key] then
            -- chưa làm: bay tới đảo nếu ở xa
            local pp = FR.CH and FR.CH.Character
            local hrp = pp and pp:FindFirstChild("HumanoidRootPart")
            if not hrp then return end
            local islModel = LVL.islandModel and LVL.islandModel(e.isl)
            if islModel then
                local dist = (islModel:GetPivot().Position - hrp.Position).Magnitude
                if dist > 400 then
                    CMB.setPos(islModel:GetPivot().Position)
                    return
                end
            end
            -- Đã tới đảo — xử lý theo loại
            if e.typ == "BOSS" then
                -- tìm boss awakened gần đó rồi engage
                local boss = LVL.findBossNear(e.isl, e.q)
                if boss then
                    local broot = boss:FindFirstChild("HumanoidRootPart") or boss:FindFirstChild("Head")
                    if broot then
                        CMB.engage(broot)
                        CMB.attack()
                        AIM.fastHit(boss, broot)
                    end
                end
            elseif e.typ == "WAIT" then
                -- loại chờ/sự kiện: đứng yên, chỉ log 1 lần
                if not LVL.secState[key .. "_WAITLOGGED"] then
                    LVL.secState[key .. "_WAITLOGGED"] = true
                    U.log("[SEC] Chờ sự kiện/minigame: " .. e.q .. " — cần thao tác tay tại " .. e.isl)
                end
                -- tâp trung đừng move lung tung
            else -- TASK
                -- thử tương tác prompt gần đó (firePrompt tái dùng)
                LVL.firePromptNear(e.isl)
            end
            return
        else
            done = done + 1
        end
    end
    if done == #LVL.SEC and not LVL.secDoneLogged then
        LVL.secDoneLogged = true
        U.log("[SEC] Hoàn thành đủ 40 secret quest! Cap toi da 3000 mo ra.")
    end
end

-- Dò NPC/boss có tên khớp trong bán kính quanh đảo
function LVL.findBossNear(islName, questName)
    -- so khớp theo tên q -> tìm model nhân vật có tên chứa từ khóa
    local key = questName:gsub("^Awakened ", ""):lower()
    local pp = FR.CH and FR.CH.Character
    local hrp = pp and pp:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end
    local best, bd
    for _, m in ipairs(game.Workspace:GetDescendants()) do
        if m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") then
            local nm = m.Name:lower()
            if nm:find(key, 1, true) then
                local root = m:FindFirstChild("HumanoidRootPart")
                if root then
                    local d = (root.Position - hrp.Position).Magnitude
                    if not bd or d < bd then best, bd = m, d end
                end
            end
        end
    end
    return best
end

-- Thử kích hoạt prompt trên bất kỳ NPC/đối tượng nào gần đó (tái dùng firePrompt logic)
function LVL.firePromptNear(islName)
    local pp = FR.CH and FR.CH.Character
    local hrp = pp and pp:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    for _, d in ipairs(game.Workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            local par = d.Parent
            if par and par:IsA("Model") and par.Name ~= FR.CH.Name then
                local root = par:FindFirstChild("HumanoidRootPart") or par:FindFirstChild("Torso")
                if root and (root.Position - hrp.Position).Magnitude < 30 then
                    pcall(function() fireproximityprompt(d) end)
                    return true
                end
            end
        end
    end
    return false
end

-- Vòng chạy riêng 4Hz cho secret (không đụng vòng levelStep)
task.spawn(function()
    while Running do
        pcall(LVL.secretStep)
        task.wait(0.25)
    end
end)

U.log("[v4.2] Auto Secret nap xong — 40 secret quest Sea 1 (Update 30). Bat: S.AutoSecret = true")

U.log("[v4.3] Auto Race V4 da duoc GO — script chi con AutoFarm Level + Auto Secret.")

--==================== [v4.3] AUTO WEAPON HUNT — TỰ ĐỘNG LẤY VŨ KHÍ ====================
-- Nguồn: wiki Blox Fruits — Fighting Styles / Swords / Guns (Update 2026).
-- Bật/tắt: S.WeaponHunt = true/false (chạy nền 4Hz, độc lập AutoLevel/AutoSecret).
S.WeaponHunt = false
S.WhLog      = true

local WEAP = {}
local WLog = {}
local function wlog(s)
    if not S.WhLog then return end
    table.insert(WLog, os.date("%H:%M:%S") .. " " .. s)
    if #WLog > 200 then table.remove(WLog, 1) end
end

WEAP.Log = WLog

-- ===== DB vũ khí (tên hiển thị + điều kiện lấy theo wiki) =====
WEAP.STYLES = {
    {id="Combat", disp="Combat", cat="Fighting Style", sea=1, lv=0, mode="manual", req="Combat: có sẵn lúc bắt đầu, bị thay khi học style mới. Chỉ lấy lại qua Advanced Combat"},
    {id="Advanced_Combat", disp="Advanced Combat", cat="Fighting Style", sea=1, lv=0, mode="manual", isl="Middle Town", tgt="Secrets Master", req="Secrets Master (Middle Town): miễn phí nhưng phải xong các secret của Sea 1 (Update 30)"},
    {id="Dark_Step", disp="Dark Step", alias={"Black Leg"}, cat="Fighting Style", sea=1, lv=0, mode="buy", isl="Pirate Village", tgt="Dark Step Teacher", isl3="Castle on the Sea", money=150000, remote={"BuyBlackLeg"}, req="Dark Step Teacher (Pirate Village): 150,000 Beli"},
    {id="Electric", disp="Electric", alias={"Electro"}, cat="Fighting Style", sea=1, lv=0, mode="buy", isl="Skylands", tgt="Mad Scientist", isl3="Castle on the Sea", money=500000, remote={"BuyElectro"}, req="Mad Scientist (Skylands): 500,000 Beli"},
    {id="Water_Kung_Fu", disp="Water Kung Fu", alias={"Fishman Karate"}, cat="Fighting Style", sea=1, lv=0, mode="buy", isl="Underwater City", tgt="Water Kung Fu Teacher|Water Kung-fu Teacher", isl3="Castle on the Sea", money=750000, remote={"BuyFishmanKarate"}, req="Water Kung Fu Teacher (Underwater City): 750,000 Beli"},
    {id="Dragon_Breath", disp="Dragon Breath", alias={"Dragon Claw"}, cat="Fighting Style", sea=2, lv=0, mode="buy", isl="Kingdom of Rose", tgt="Sabi", isl3="Castle on the Sea", frag=1500, remote={"BuyDragonClaw"}, req="Sabi (Kingdom of Rose): 1,500 Fragment (style duy nhất chỉ mua bằng Fragment)"},
    {id="Superhuman", disp="Superhuman", cat="Fighting Style", sea=2, lv=0, mode="buy", isl="Snow Mountain", tgt="Martial Arts Master", isl3="Castle on the Sea", money=3000000, remote={"BuySuperhuman"},
        needs={{style="Dark Step", mastery=300}, {style="Electric", mastery=300}, {style="Water Kung Fu", mastery=300}, {style="Dragon Breath", mastery=300}},
        req="Martial Arts Master (Snow Mountain): 3,000,000 Beli + 300 mastery Dark Step, Electric, Water Kung Fu, Dragon Breath (một nguồn ghi 250 cho 3 style sau)"},
    {id="Death_Step", disp="Death Step", cat="Fighting Style", sea=2, lv=0, mode="buy", isl="Ice Castle", tgt="Phoeyu", isl3="Castle on the Sea", money=2500000, frag=5000, remote={"BuyDeathStep"},
        needs={{style="Dark Step", mastery=400}}, items="Library Key", req="Phoeyu the Reformed (Ice Castle): 2,500,000 Beli + 5,000 Fragment + Dark Step 400 mastery + Library Key"},
    {id="Sharkman_Karate", disp="Sharkman Karate", cat="Fighting Style", sea=2, lv=0, mode="buy", isl="Forgotten Island", tgt="Sharkman Teacher|Daigrock", isl3="Castle on the Sea", money=2500000, frag=5000, remote={"BuySharkmanKarate"},
        needs={{style="Water Kung Fu", mastery=400}}, items="Water Key (Tide Keeper)", req="Sharkman Teacher (Forgotten Island): 2,500,000 Beli + 5,000 Fragment + Water Kung Fu 400 mastery + Water Key từ Tide Keeper"},
    {id="Electric_Claw", disp="Electric Claw", cat="Fighting Style", sea=3, lv=0, mode="buy", isl="Floating Turtle", tgt="Previous Hero", money=3000000, frag=5000, remote={"BuyElectricClaw"},
        needs={{style="Electric", mastery=400}}, req="Previous Hero (Floating Turtle): 3,000,000 Beli + 5,000 Fragment + Electric 400 mastery"},
    {id="Dragon_Talon", disp="Dragon Talon", cat="Fighting Style", sea=3, lv=0, mode="buy", isl="Dragon Dojo", tgt="Uzoth", money=3000000, frag=5000, remote={"BuyDragonTalon"},
        needs={{style="Dragon Breath", mastery=400}}, items="Fire Essence (rơi từ Death King)", req="Uzoth (Dragon Dojo): 3,000,000 Beli + 5,000 Fragment + Dragon Breath 400 mastery + Fire Essence"},
    {id="Godhuman", disp="Godhuman", cat="Fighting Style", sea=3, lv=1500, mode="buy", isl="Floating Turtle", tgt="Ancient Monk", money=5000000, frag=5000, remote={"BuyGodhuman"},
        needs={{style="Superhuman", mastery=400}, {style="Death Step", mastery=400}, {style="Sharkman Karate", mastery=400}, {style="Electric Claw", mastery=400}, {style="Dragon Talon", mastery=400}},
        items="10 Dragon Scale, 20 Fish Tail, 10 Mystic Droplet, 20 Magma Ore", req="Ancient Monk (Floating Turtle): 5,000,000 Beli + 5,000 Fragment + 400 mastery ở Superhuman, Death Step, Sharkman Karate, Electric Claw, Dragon Talon + 10 Dragon Scale, 20 Fish Tail, 10 Mystic Droplet, 20 Magma Ore"},
    {id="Sanguine_Art", disp="Sanguine Art", cat="Fighting Style", sea=3, lv=0, mode="buy", isl="Tiki Outpost", tgt="Shafi", money=5000000, frag=5000, remote={"BuySanguineArt"},
        items="2 Dark Fragment, 20 Demonic Wisp, 20 Vampire Fang (một vài nguồn còn ghi Leviathan Heart)", req="Shafi (Tiki Outpost): 5,000,000 Beli + 5,000 Fragment + 2 Dark Fragment, 20 Demonic Wisp, 20 Vampire Fang; không cần mastery"},
}

WEAP.SWORDS = {
    -- First Sea: bought from sword dealers
    {id="Katana", disp="Katana", cat="Sword", sea=1, lv=0, mode="buy", isl="Pirate Starter", tgt="Sword Dealer", money=1000, req="Sword Dealer (Pirate Starter): 1,000 Beli"},
    {id="Cutlass", disp="Cutlass", cat="Sword", sea=1, lv=0, mode="buy", isl="Pirate Starter", tgt="Sword Dealer", money=1000, req="Sword Dealer (Pirate Starter): 1,000 Beli"},
    {id="Dual_Katana", disp="Dual Katana", cat="Sword", sea=1, lv=0, mode="buy", isl="Pirate Village", tgt="Sword Dealer of the West", money=12000, req="Sword Dealer of the West (Pirate Village): 12,000 Beli"},
    {id="Iron_Mace", disp="Iron Mace", cat="Sword", sea=1, lv=0, mode="buy", isl="Pirate Village", tgt="Sword Dealer of the West", money=25000, req="Sword Dealer of the West (Pirate Village): 25,000 Beli"},
    {id="Triple_Katana", disp="Triple Katana", cat="Sword", sea=1, lv=0, mode="buy", isl="Frozen Village", tgt="Sword Dealer of the East", money=60000, req="Sword Dealer of the East (Frozen Village): 60,000 Beli"},
    {id="Pipe", disp="Pipe", cat="Sword", sea=1, lv=0, mode="buy", isl="Frozen Village", tgt="Sword Dealer of the East", money=100000, req="Sword Dealer of the East (Frozen Village): 100,000 Beli"},
    {id="Dual_Headed_Blade", disp="Dual-Headed Blade", cat="Sword", sea=1, lv=0, mode="buy", isl="Skylands", tgt="Master Sword Dealer", money=400000, req="Master Sword Dealer (Skylands): 400,000 Beli"},
    {id="Bisento", disp="Bisento", cat="Sword", sea=1, lv=0, mode="buy", isl="Skylands", tgt="Master Sword Dealer", money=1000000, req="Master Sword Dealer (Skylands): 1,000,000 Beli"},
    -- First Sea: boss drops (random chance, the wiki gives no percentage for most)
    {id="Soul_Cane", disp="Soul Cane", cat="Sword", sea=1, lv=0, mode="boss", isl="Magma Village", tgt="Living Skeleton", req="Boss Living Skeleton (Magma Village): rơi ngẫu nhiên"},
    {id="Trident", disp="Trident", cat="Sword", sea=1, lv=0, mode="boss", isl="Underwater City", tgt="Fishman Lord", req="Boss Fishman Lord (Underwater City): rơi ngẫu nhiên"},
    {id="Wardens_Sword", disp="Wardens Sword", cat="Sword", sea=1, lv=0, mode="boss", isl="Prison", tgt="Warden", req="Boss Warden (Prison): rơi ngẫu nhiên"},
    {id="Shark_Saw", disp="Shark Saw", cat="Sword", sea=1, lv=0, mode="boss", isl="Middle Town", tgt="The Saw", req="Boss The Saw (Middle Town): rơi ngẫu nhiên"},
    {id="Pole_1st", disp="Pole (1st Form)", cat="Sword", sea=1, lv=0, mode="boss", isl="Upper Skylands", tgt="Lightning God|Thunder God", req="Boss Lightning God (Upper Skylands): rơi ngẫu nhiên"},
    {id="Saber", disp="Saber", cat="Sword", sea=1, lv=0, mode="manual", req="Saber: bảng wiki đã đọc không ghi nguồn. Cần tự làm theo hướng dẫn trong game"},
    -- Second Sea
    {id="Oroshi", disp="Oroshi", cat="Sword", sea=2, lv=0, mode="buy", tgt="Legendary Sword Dealer", money=2000000, req="Legendary Sword Dealer (xuất hiện ngẫu nhiên ở Sea 2; Manager ở Café cho biết có hàng không; tên cũ của 3 kiếm: Shisui, Saddi, Wando): 2,000,000 Beli"},
    {id="Saishi", disp="Saishi", cat="Sword", sea=2, lv=0, mode="buy", tgt="Legendary Sword Dealer", money=2000000, req="Legendary Sword Dealer (xuất hiện ngẫu nhiên ở Sea 2; Manager ở Café cho biết có hàng không; tên cũ của 3 kiếm: Shisui, Saddi, Wando): 2,000,000 Beli"},
    {id="Shizu", disp="Shizu", cat="Sword", sea=2, lv=0, mode="buy", tgt="Legendary Sword Dealer", money=2000000, req="Legendary Sword Dealer (xuất hiện ngẫu nhiên ở Sea 2; Manager ở Café cho biết có hàng không; tên cũ của 3 kiếm: Shisui, Saddi, Wando): 2,000,000 Beli"},
    {id="True_Triple_Katana", disp="True Triple Katana", cat="Sword", sea=2, lv=0, mode="buy", isl="Green Zone", tgt="Mysterious Man", money=2000000, req="Mysterious Man (Green Zone): 2,000,000 Beli; điều kiện thêm xem trong hội thoại của NPC (wiki đã đọc không ghi)"},
    {id="Koko", disp="Koko", cat="Sword", sea=2, lv=0, mode="boss", isl="Hot and Cold", tgt="Order", req="Boss Order (Hot and Cold): rơi ngẫu nhiên"},
    {id="Midnight_Blade", disp="Midnight Blade", cat="Sword", sea=2, lv=0, mode="boss", isl="Cursed Ship", tgt="El Admin", req="Boss El Admin (Cursed Ship): rơi ngẫu nhiên"},
    {id="Flail", disp="Flail", cat="Sword", sea=2, lv=0, mode="boss", isl="Hot and Cold", tgt="Smoke Admiral", req="Boss Smoke Admiral (Hot and Cold): rơi 20%"},
    {id="Gravity_Blade", disp="Gravity Blade", cat="Sword", sea=2, lv=0, mode="boss", isl="Green Zone", tgt="Orbitus", req="Boss Orbitus (Green Zone): rơi ngẫu nhiên"},
    {id="Longsword", disp="Longsword", cat="Sword", sea=2, lv=0, mode="boss", isl="Kingdom of Rose", tgt="Diamond", req="Boss Diamond (Kingdom of Rose): rơi ngẫu nhiên"},
    {id="Dragon_Trident", disp="Dragon Trident", cat="Sword", sea=2, lv=0, mode="boss", isl="Forgotten Island", tgt="Tide Keeper", req="Boss Tide Keeper (Forgotten Island): rơi ngẫu nhiên"},
    {id="Rengoku", disp="Rengoku", cat="Sword", sea=2, lv=0, mode="manual", isl="Ice Castle", req="Rengoku (Ice Castle): wiki đã đọc không ghi nguồn, cần làm quest trong game"},
    -- Third Sea
    {id="Buddy_Sword", disp="Buddy Sword", cat="Sword", sea=3, lv=0, mode="boss", isl="Sea of Treats", tgt="Cake Queen", req="Boss Cake Queen (Sea of Treats): rơi ngẫu nhiên"},
    {id="Canvander", disp="Canvander", cat="Sword", sea=3, lv=0, mode="boss", isl="Floating Turtle", tgt="Beautiful Pirate", req="Boss Beautiful Pirate (Floating Turtle): rơi ngẫu nhiên"},
    {id="Dark_Dagger", disp="Dark Dagger", cat="Sword", sea=3, lv=0, mode="boss", isl="Castle on the Sea", tgt="rip_indra", req="Boss rip_indra True Form (Castle on the Sea): rơi ngẫu nhiên"},
    {id="Dragonheart", disp="Dragonheart", cat="Sword", sea=3, lv=0, mode="boss", isl="Dragon Dojo", tgt="Dragon Hunter", req="Dragon Hunter (Dragon Dojo): rơi ngẫu nhiên"},
    {id="Hallow_Scythe", disp="Hallow Scythe", cat="Sword", sea=3, lv=0, mode="boss", isl="Haunted Castle", tgt="Soul Reaper", req="Boss Soul Reaper (Haunted Castle): rơi ngẫu nhiên"},
    {id="Spikey_Trident", disp="Spikey Trident", cat="Sword", sea=3, lv=0, mode="boss", isl="Sea of Treats", tgt="Cake Prince|Dough King", req="Boss Cake Prince hoặc Dough King (Sea of Treats): rơi ngẫu nhiên"},
    {id="Tushita", disp="Tushita", cat="Sword", sea=3, lv=0, mode="boss", isl="Floating Turtle", tgt="Longma", req="Boss Longma (Floating Turtle): rơi ngẫu nhiên"},
    {id="Twin_Hooks", disp="Twin Hooks", cat="Sword", sea=3, lv=0, mode="boss", isl="Floating Turtle", tgt="Captain Elephant", req="Boss Captain Elephant (Floating Turtle): rơi ngẫu nhiên"},
    {id="Yama", disp="Yama", cat="Sword", sea=3, lv=0, mode="manual", isl="Hydra Island", req="Yama: nguồn ghi 'Secret Temple' (Hydra Island), nhiều bước, cần làm tay"},
    {id="Fox_Lamp", disp="Fox Lamp", cat="Sword", sea=3, lv=0, mode="manual", isl="Kitsune Island", req="Fox Lamp: Kitsune Shrine (Kitsune Island), cần làm tay"},
    {id="Cursed_Dual_Katana", disp="Cursed Dual Katana", cat="Sword", sea=3, lv=0, mode="manual", isl="Floating Turtle", req="Cursed Dual Katana: boss Cursed Skeleton + puzzle (nhiều bước), cần làm tay"},
    {id="Shark_Anchor", disp="Shark Anchor", cat="Sword", sea=3, lv=0, mode="manual", req="Shark Anchor: wiki đã đọc không ghi nguồn"},
    -- no single sea / not farmable
    {id="Pole_2nd", disp="Pole (2nd Form)", cat="Sword", sea=0, lv=0, mode="manual", req="Pole (2nd Form): wiki đã đọc không ghi nguồn"},
    {id="Dark_Blade", disp="Dark Blade", cat="Sword", sea=0, lv=0, mode="manual", req="Dark Blade: Game Pass 1,200 Robux"},
    {id="Dog_Blade", disp="Dog Blade", cat="Sword", sea=0, lv=0, mode="manual", req="Dog Blade: sự kiện Dog House"},
    {id="Fishing_Trophy", disp="Fishing Trophy", cat="Sword", sea=0, lv=0, mode="manual", req="Fishing Trophy: từ câu cá"},
    {id="Triple_Dark_Blade", disp="Triple Dark Blade", cat="Sword", sea=0, lv=0, mode="manual", req="Triple Dark Blade: chỉ admin có"},
}

WEAP.GUNS = {
    {id="Slingshot",        disp="Slingshot",        sea=1, lv=0, money=5000,   frag=0, req="Weapon Dealer (Middle Town) — $5,000", tgt="Weapon Dealer"},
    {id="Flintlock",        disp="Flintlock",        sea=1, lv=0, money=10500,  frag=0, req="Weapon Dealer — $10,500", tgt="Weapon Dealer"},
    {id="Musket",           disp="Musket",           sea=1, lv=0, money=8000,   frag=0, req="Weapon Dealer (Middle Town) — $8,000", tgt="Weapon Dealer"},
    {id="Refined_Flintlock",disp="Refined Flintlock",sea=1, lv=0, money=65000,  frag=0, req="Advanced Weapon Dealer — $65,000", tgt="Advanced Weapon Dealer"},
    {id="Refined_Slingshot",disp="Refined Slingshot",sea=1, lv=0, money=30000,  frag=0, req="Advanced Weapon Dealer (Marine Fortress) — $30,000", tgt="Advanced Weapon Dealer"},
    {id="Cannon",           disp="Cannon",           sea=1, lv=0, money=100000, frag=0, req="Advanced Weapon Dealer (Marine Fortress) — $100,000", tgt="Advanced Weapon Dealer"},
    {id="Refined_Musket",   disp="Refined Musket",   sea=1, lv=0, money=0,      frag=0, req="Drop thấp từ Magma Admiral (Magma Village) — farm boss", tgt="Magma Admiral"},
    {id="Kabucha",          disp="Kabucha",          sea=2, lv=1100, money=0, frag=1500, req="The Strongest God (Remote Island) — 1,500 Fragment", tgt="The Strongest God"},
    {id="Bizarre_Revolver", disp="Bizarre Revolver", sea=2, lv=1100, money=0, frag=0, req="El Rodolfo — 25 Ectoplasm", tgt="El Rodolfo"},
    {id="Acidum_Rifle",     disp="Acidum Rifle",     sea=2, lv=1100, money=0, frag=0, req="Phá Core trong Factory Raid — sự kiện Factory", tgt="Core"},
    {id="Magma_Blaster",    disp="Magma Blaster",    sea=2, lv=1100, money=0, frag=0, req="Drop 2% từ Magma General — farm boss", tgt="Magma General"},
}

-- Gom tất cả cho tìm kiếm
WEAP.ALL = {}
for _, e in ipairs(WEAP.STYLES) do table.insert(WEAP.ALL, e) end
for _, e in ipairs(WEAP.SWORDS) do e.cat="Sword" table.insert(WEAP.ALL, e) end
for _, e in ipairs(WEAP.GUNS) do e.cat="Gun" table.insert(WEAP.ALL, e) end
for _, e in ipairs(WEAP.STYLES) do e.cat="Fighting Style" end
for _, e in ipairs(WEAP.GUNS) do e.mode = e.mode or (((e.money or 0) > 0 or (e.frag or 0) > 0) and "buy" or "boss") end

-- ===== Lọc theo điều kiện (cấp, biển, tiền) =====
local function detectSea()
    -- [fix] was game:GetAttribute("Sea") / FR.MY (the FACTION), so the sea never matched and nothing was ever selected
    return tonumber(string.match(tostring(SeaName or ""), "(%d)")) or 1
end

-- API the Farm-page UI needs
WEAP.catKey = "Fighting Style"   -- "Fighting Style" / "Sword" / "Gun"
WEAP.catSea = 0                  -- 0 = every sea
WEAP.sel = nil                   -- selected entry (table) or nil = automatic
function WEAP.setCat(label)
    label = tostring(label)
    if string.find(label, "Gun", 1, true) then
        WEAP.catKey, WEAP.catSea = "Gun", 0
    elseif string.find(label, "Sword", 1, true) then
        WEAP.catKey, WEAP.catSea = "Sword", tonumber(string.match(label, "(%d)")) or 0
    else
        WEAP.catKey, WEAP.catSea = "Fighting Style", 0
    end
    WEAP.sel = nil
end
function WEAP.list()
    local out = {}
    for _, e in ipairs(WEAP.ALL) do
        if e.cat == WEAP.catKey and (WEAP.catSea == 0 or e.sea == WEAP.catSea or e.sea == 0) then out[#out + 1] = e end
    end
    return out
end
function WEAP.names()
    local out = {}
    for _, e in ipairs(WEAP.list()) do out[#out + 1] = e.disp end
    if #out == 0 then out[1] = "(trống)" end
    return out
end
function WEAP.cur() return WEAP.sel end
function WEAP.byName(n)
    for _, e in ipairs(WEAP.ALL) do
        if e.disp == n then return e end
    end
    return nil
end

-- every humanoid model in the world, rescanned at most every 3 s (a full GetDescendants per call froze the game)
local _humCache, _humAt, _humBusy = {}, -999, false
local function humanoidModels()           -- v5.12: quét nền chia nhỏ, không giật 1 frame
    if not _humBusy and os.clock() - _humAt > 3 then
        _humBusy = true
        task.spawn(function()
            local list, n = {}, 0
            pcall(function()
                for _, d in ipairs(workspace:GetDescendants()) do
                    if not Running then return end
                    n = n + 1
                    if n % 400 == 0 then task.wait() end
                    if d:IsA("Humanoid") and d.Parent and d.Parent:IsA("Model") then list[#list + 1] = d.Parent end
                end
                _humCache = list
            end)
            _humAt = os.clock()
            _humBusy = false
        end)
    end
    return _humCache
end

local function findNpc(name)
    name = tostring(name or ""):lower()
    local best, bd = nil, 5e5
    local pp = FR.CH and FR.CH.Character
    local hrp = pp and pp:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end
    for _, npc in ipairs(humanoidModels()) do
        if npc:IsA("Model") and npc:FindFirstChild("Humanoid") and npc:FindFirstChild("HumanoidRootPart") then
            local nm = npc.Name:lower()
            if nm:find(name, 1, true) or name:find(nm, 1, true) then
                local d = (npc.HumanoidRootPart.Position - hrp.Position).Magnitude
                if d < bd then best, bd = npc, d end
            end
        end
    end
    return best
end

-- ===== Tìm boss theo tên =====
local function findBoss(name)
    name = tostring(name or ""):lower()
    local best, bd = nil, 5e5
    local pp = FR.CH and FR.CH.Character
    local hrp = pp and pp:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end
    for _, npc in ipairs(humanoidModels()) do
        if npc:IsA("Model") and npc:FindFirstChild("Humanoid") and npc:FindFirstChild("HumanoidRootPart") and npc:FindFirstChild("Humanoid")
            and npc:FindFirstChild("Humanoid").Health > 0 and npc:GetAttribute("Boss") == true then
            local nm = npc.Name:lower()
            if nm:find(name, 1, true) or name:find(nm, 1, true) then
                local d = (npc.HumanoidRootPart.Position - hrp.Position).Magnitude
                if d < bd then best, bd = npc, d end
            end
        end
    end
    return best
end

-- ===== Kích hoạt ProximityPrompt =====
local function firePrompt(part)
    if not part then return false end
    if type(fireproximityprompt) ~= "function" then return false end
    local pr = part:FindFirstChildOfClass("ProximityPrompt")
    if pr then
        fireproximityprompt(pr)
        return true
    end
    -- quét cha/con
    for _, d in ipairs(part:GetDescendants()) do
        if d:IsA("ProximityPrompt") then fireproximityprompt(d) return true end
    end
    return false
end

-- ===== Bước chạy nền WEAP =====
local wq = nil      -- mục tiêu hiện tại
local wqT = 0       -- thời điểm bắt đầu tiến tới
local wqPhase = nil -- "fly" / "act"

-- ===== engine =====
function WEAP.norm(x) return (string.lower(tostring(x)):gsub("[^%w]", "")) end

-- owned = a Tool with the weapon's name (or alias) is in the Backpack or in your hands
function WEAP.findTool(e)
    local want = {[WEAP.norm(e.disp)] = true, [WEAP.norm(e.id)] = true}
    if e.alias then
        for _, a in ipairs(e.alias) do want[WEAP.norm(a)] = true end
    end
    for _, c in ipairs({LP:FindFirstChild("Backpack"), LP.Character}) do
        if c then
            for _, t in ipairs(c:GetChildren()) do
                if t:IsA("Tool") and want[WEAP.norm(t.Name)] then return t end
            end
        end
    end
    return nil
end

-- mastery of a style: Tool > Level (NumberValue) is what community scripts read; NOT verified on your build.
-- "Xem tool & mastery" prints what your tools really contain.
function WEAP.mastery(styleName)
    local e = WEAP.byName(styleName)
    local tool = e and WEAP.findTool(e)
    if not tool then return nil end
    for _, key in ipairs({"Level", "Mastery"}) do
        local v = tool:FindFirstChild(key)
        if v then
            local ok, val = pcall(function() return v.Value end)
            if ok and type(val) == "number" then return val end
        end
    end
    local okA, a = pcall(function() return tool:GetAttribute("Level") end)
    if okA and type(a) == "number" then return a end
    return nil
end

-- "a|b" = any of the alternatives; matches a part of the model name (empty names never match)
function WEAP.findModel(names, needAlive)
    local pp = FR.CH and FR.CH.Character
    local hrp = pp and pp:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end
    local alts = {}
    for w in string.gmatch(string.lower(tostring(names or "")), "[^|]+") do alts[#alts + 1] = w end
    if #alts == 0 then return nil end
    local best, bd
    for _, m in ipairs(humanoidModels()) do
        local h = m:FindFirstChildOfClass("Humanoid")
        local r = m:FindFirstChild("HumanoidRootPart")
        local enemies = workspace:FindFirstChild("Enemies")
        if h and r and m ~= LP.Character and m.Name ~= "" and (not needAlive or h.Health > 0)
            and not Players:GetPlayerFromCharacter(m) and not (not needAlive and enemies and m:IsDescendantOf(enemies)) then
            local nm = string.lower(m.Name)
            for _, a in ipairs(alts) do
                if string.find(nm, a, 1, true) then
                    local d = (r.Position - hrp.Position).Magnitude
                    if not bd or d < bd then best, bd = m, d end
                    break
                end
            end
        end
    end
    return best
end

-- what to do next for `e`: owned / a prerequisite style that is missing or below its mastery / buy / boss / manual
function WEAP.plan(e, depth)
    depth = depth or 0
    if depth > 8 then return {kind = "manual", e = e} end
    if WEAP.findTool(e) then return {kind = "owned", e = e} end
    if e.needs then
        for _, n in ipairs(e.needs) do
            local pe = WEAP.byName(n.style)
            if pe then
                if not WEAP.findTool(pe) then return WEAP.plan(pe, depth + 1) end
                local m = WEAP.mastery(n.style)
                if m ~= nil and m < n.mastery then
                    return {kind = "mastery", e = pe, need = n.mastery, have = m, forE = e}
                end
                if m == nil then
                    U.logEvery("weapm" .. n.style, 20, "[WEAP] không đọc được mastery của " .. n.style .. " (cần " .. tostring(n.mastery)
                        .. "): bấm 'Xem tool & mastery'. Vẫn thử mua, server sẽ từ chối nếu thiếu")
                end
            end
        end
    end
    if e.mode == "buy" then return {kind = "buy", e = e} end
    if e.mode == "boss" then return {kind = "boss", e = e} end
    return {kind = "manual", e = e}
end

function WEAP.autoPick()
    local sea = detectSea()
    for _, e in ipairs(WEAP.list()) do
        if (e.sea == 0 or e.sea == sea) and e.mode ~= "manual" and not WEAP.findTool(e) then return e end
    end
    return nil
end

function WEAP.describe(e)
    wlog("[WEAP] " .. e.disp .. " · " .. tostring(e.req))
    if e.items then wlog("[WEAP]   vật phẩm cần (script không tự kiếm): " .. tostring(e.items)) end
    if e.needs then
        for _, n in ipairs(e.needs) do
            local pe = WEAP.byName(n.style)
            local own = pe and WEAP.findTool(pe)
            local m = own and WEAP.mastery(n.style)
            wlog("[WEAP]   cần " .. n.style .. " " .. tostring(n.mastery) .. " mastery · "
                .. (own and ("đang có, mastery " .. tostring(m or "?")) or "CHƯA có"))
        end
    end
    local plan = WEAP.plan(e, 0)
    wlog("[WEAP]   bước tiếp theo: " .. plan.kind .. (plan.e and plan.e ~= e and (" (" .. plan.e.disp .. ")") or ""))
end

function WEAP.dumpTools()
    local parts = {}
    for _, c in ipairs({LP:FindFirstChild("Backpack"), LP.Character}) do
        if c then
            for _, t in ipairs(c:GetChildren()) do
                if t:IsA("Tool") then
                    local vals = {}
                    for _, k in ipairs(t:GetChildren()) do
                        if k:IsA("ValueBase") then
                            local ok, v = pcall(function() return k.Value end)
                            vals[#vals + 1] = k.Name .. "=" .. tostring(ok and v or "?")
                        end
                    end
                    local okT, tip = pcall(function() return t.ToolTip end)
                    parts[#parts + 1] = t.Name .. " [" .. tostring(okT and tip or "") .. "] " .. table.concat(vals, ",")
                end
            end
        end
    end
    if #parts == 0 then wlog("[WEAP] không thấy tool nào trong Backpack / tay") return end
    for i = 1, #parts, 3 do
        wlog("[WEAP] tool: " .. table.concat(parts, " | ", i, math.min(i + 2, #parts)))
    end
end

function WEAP.grind(plan, hum)
    local pe = plan.e
    local tool = WEAP.findTool(pe)
    if tool and tool.Parent ~= LP.Character then pcall(function() hum:EquipTool(tool) end) end
    U.logEvery("weapg", 10, "[WEAP] cày mastery " .. pe.disp .. ": " .. tostring(plan.have) .. "/" .. tostring(plan.need)
        .. " (để lấy " .. plan.forE.disp .. ")")
    if T.farmStep then T.farmStep() end
end

function WEAP.doBuy(e, hrp, now)
    local npc = WEAP.findModel(e.tgt, false)
    if not npc then
        local islName = (detectSea() == 3 and e.isl3) or e.isl
        local isl = islName and LVL.islandModel and LVL.islandModel(islName)
        local part = isl and (isl.PrimaryPart or isl:FindFirstChildWhichIsA("BasePart", true))
        if part then
            if not CMB.fly and (part.Position - hrp.Position).Magnitude > 120 then CMB.startFly(part) end
            U.logEvery("weapfly", 8, "[WEAP] bay tới đảo " .. tostring(islName) .. " để tìm NPC " .. tostring(e.tgt))
        else
            U.logEvery("weapnf", 10, "[WEAP] không thấy NPC '" .. tostring(e.tgt) .. "'" .. (e.isl and (" hay đảo '" .. e.isl .. "'") or "")
                .. ": có thể bạn đang ở sai biển. " .. tostring(e.req))
        end
        return
    end
    local r = npc:FindFirstChild("HumanoidRootPart") or npc.PrimaryPart
    if (r.Position - hrp.Position).Magnitude > 8 then
        CMB.engage(r)
        return
    end
    if now - (WEAP.buyAt or -999) < 2.5 then return end
    WEAP.buyAt = now
    WEAP.buyTries = (WEAP.buyTries or 0) + 1
    firePrompt(npc)
    pcall(function()
        local cd = npc:FindFirstChildWhichIsA("ClickDetector", true)
        if cd and type(fireclickdetector) == "function" then fireclickdetector(cd) end
    end)
    T.evtClickDialog({"buy", "purchase", "learn", "confirm", "accept"})
    if S.WeaponTryRemote ~= false and e.remote and CommF then
        -- remote names are community names (e.g. "BuyElectro"), NOT verified on your build
        pcall(function() CommF:InvokeServer(table.unpack(e.remote)) end)
    end
    wlog("[WEAP] mua " .. e.disp .. " lần " .. tostring(WEAP.buyTries) .. " tại " .. tostring(npc.Name))
    if WEAP.buyTries >= 4 then
        wlog("[WEAP] mua 4 lần không được: thiếu Beli/Fragment/mastery/vật phẩm? " .. tostring(e.req))
        S.WeaponHunt = false
    end
end

function WEAP.doBoss(e, hrp, now)
    local boss = WEAP.findModel(e.tgt, true)
    if not boss then
        local isl = e.isl and LVL.islandModel and LVL.islandModel(e.isl)
        local part = isl and (isl.PrimaryPart or isl:FindFirstChildWhichIsA("BasePart", true))
        if part and not CMB.fly and (part.Position - hrp.Position).Magnitude > 250 then CMB.startFly(part) end
        U.logEvery("weapbw", 10, "[WEAP] boss '" .. tostring(e.tgt) .. "' chưa xuất hiện, chờ ở " .. tostring(e.isl or "?") .. " · " .. tostring(e.req))
        return
    end
    local broot = boss:FindFirstChild("HumanoidRootPart")
    if (broot.Position - hrp.Position).Magnitude > 8 then
        CMB.engage(broot)
        return
    end
    AIM.faceSilent(broot)
    CMB.attack(0.1)
    if S.FastHit then AIM.fastHit(boss, broot) end
    U.logEvery("weapbk", 6, "[WEAP] đang đánh boss " .. tostring(boss.Name))
end

function WEAP.step()
    if not S.WeaponHunt then return end
    local ch = LP.Character
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum or hum.Health <= 0 then return end
    if T.fleeCheck(CMB.vt) then return end
    local now = os.clock()

    local target = WEAP.sel or WEAP.autoPick()
    if not target then
        U.logEvery("weapn", 10, "[WEAP] không còn mục tiêu tự động trong nhóm này (đã có hết, hoặc phải làm tay)")
        return
    end
    local plan = WEAP.plan(target, 0)
    local sig = plan.kind .. "|" .. tostring(plan.e and plan.e.id)
    if sig ~= WEAP.lastSig then
        WEAP.lastSig = sig
        WEAP.buyTries = 0
        wlog("[WEAP] mục tiêu " .. target.disp .. " -> bước: " .. plan.kind .. (plan.e and (" " .. plan.e.disp) or ""))
    end

    if plan.kind == "owned" then
        wlog("[WEAP] ĐÃ CÓ " .. target.disp .. ": xong")
        S.WeaponHunt = false
    elseif plan.kind == "manual" then
        wlog("[WEAP] " .. plan.e.disp .. " phải làm tay: " .. tostring(plan.e.req))
        S.WeaponHunt = false
    elseif plan.kind == "mastery" then
        WEAP.grind(plan, hum)
    elseif plan.kind == "buy" then
        WEAP.doBuy(plan.e, hrp, now)
    elseif plan.kind == "boss" then
        WEAP.doBoss(plan.e, hrp, now)
    end
end

-- Vòng chạy riêng 4Hz cho WEAP (không đụng AutoLevel/AutoSecret)
task.spawn(function()
    while Running do
        pcall(WEAP.step)
        task.wait(0.25)
    end
end)

-- [fix] this UI block used to sit in the Farm page, before WEAP / wlog existed: that crashed the whole script at load
addSection(UI.pages.FARM, "Auto Weapon Hunt (võ + kiếm, theo wiki)")
local weapOpts = {"(tự động)"}
local function weapRefill()
    for i = #weapOpts, 1, -1 do weapOpts[i] = nil end
    weapOpts[1] = "(tự động)"
    for _, e in ipairs(WEAP.list()) do weapOpts[#weapOpts + 1] = e.disp end
end
weapRefill()
local weapDD
addDropdown(UI.pages.FARM, "Nhóm vũ khí", {"Melee (Fighting Style)", "Sword · Sea 1", "Sword · Sea 2", "Sword · Sea 3", "Gun"}, "Melee (Fighting Style)", function(opt)
    WEAP.setCat(opt)
    weapRefill()
    if weapDD then weapDD.Set("(tự động)") end
    wlog("[WEAP] nhóm: " .. tostring(opt) .. " · " .. tostring(#weapOpts - 1) .. " mục")
end)
weapDD = addDropdown(UI.pages.FARM, "Chọn vũ khí mục tiêu", weapOpts, "(tự động)", function(opt)
    WEAP.sel = nil
    for _, e in ipairs(WEAP.ALL) do
        if e.disp == opt and e.cat == WEAP.catKey then WEAP.sel = e end
    end
    WEAP.lastSig = nil
    if WEAP.sel then WEAP.describe(WEAP.sel) else wlog("[WEAP] chế độ tự động: lấy món đầu tiên chưa có của biển hiện tại") end
end, "Chọn món muốn lấy. Với võ cấp cao, script tự đi mua các võ điều kiện và cày mastery trước")
addToggle(UI.pages.FARM, "Auto Weapon (đi làm nhiệm vụ lấy vũ khí đã chọn)", S.WeaponHunt, function(v)
    S.WeaponHunt = v
    WEAP.lastSig = nil
    if v then
        local w = WEAP.cur() or WEAP.autoPick()
        wlog("[WEAP] BẬT · mục tiêu: " .. (w and w.disp or "không có"))
        if w then WEAP.describe(w) end
    end
end, "Mua từ NPC, đánh boss lấy drop, hoặc cày mastery võ điều kiện. Việc nhiều bước (Saber, Yama, Cursed Dual Katana...) phải làm tay")
addButton(UI.pages.FARM, "Xem yêu cầu & lộ trình của món đã chọn", function()
    local w = WEAP.cur() or WEAP.autoPick()
    if w then WEAP.describe(w) else wlog("[WEAP] chưa có mục tiêu") end
end)
addButton(UI.pages.FARM, "Xem tool & mastery đang có", function()
    WEAP.dumpTools()
end)

-- =====================================================================================================
-- TEACH: learn the exact CommF_ call from one manual action, replay it later
-- =====================================================================================================
T.teach = {mode = nil, rec = {}}
AIM.onCommF = function(inst, rl, args)
    local tc = T.teach
    if not tc.mode or type(args[1]) ~= "string" then return end
    local copy = {n = args.n}
    local toolName
    for i = 1, args.n do
        copy[i] = AIM.copyArg(args[i], 0)
        if typeof(args[i]) == "Instance" and args[i].ClassName == "Tool" then toolName = args[i].Name end
    end
    tc.rec[tc.mode] = {inst = inst, args = copy, toolName = toolName, at = os.clock()}
    task.defer(U.log, "[DẠY] đã học '" .. tostring(tc.mode) .. "': " .. tostring(args[1]) .. (type(args[2]) == "string" and (", " .. args[2]) or "")
        .. " (" .. tostring(args.n) .. " tham số)")
    tc.mode = nil
end

function T.teachStart(mode, hint)
    T.teach.mode = mode
    U.log("[DẠY] '" .. mode .. "': bây giờ bạn " .. hint .. " MỘT LẦN bằng tay, script sẽ ghi lại lời gọi")
end

-- send a recorded call; `sub(i, v)` may replace arguments
function T.teachReplay(mode, sub)
    local rec = T.teach.rec[mode]
    if not rec or not rec.inst or not rec.inst.Parent then return false end
    local a = {n = rec.args.n}
    for i = 1, rec.args.n do
        local v = rec.args[i]
        local nv = sub and sub(i, v)
        if nv ~= nil then a[i] = nv else a[i] = v end
    end
    local ok = pcall(function()
        if rec.inst.ClassName == "RemoteFunction" then
            rec.inst:InvokeServer(table.unpack(a, 1, a.n))
        else
            rec.inst:FireServer(table.unpack(a, 1, a.n))
        end
    end)
    return ok
end

-- =====================================================================================================
-- FRU: Random Fruit (Zioles) + pick up fallen fruits + store them
-- =====================================================================================================
local FRU = {tries = {}, lastGacha = -1e9, gachaTries = 0, gachaAt = -999, before = nil}

function FRU.isFruitTool(t)
    if not t:IsA("Tool") then return false end
    local okT, tip = pcall(function() return t.ToolTip end)
    if okT and tostring(tip) == "Blox Fruit" then return true end
    return string.find(string.lower(t.Name), "fruit", 1, true) ~= nil
end

function FRU.held()
    local out = {}
    for _, c in ipairs({LP:FindFirstChild("Backpack"), LP.Character}) do
        if c then
            for _, t in ipairs(c:GetChildren()) do
                if FRU.isFruitTool(t) then out[#out + 1] = t end
            end
        end
    end
    return out
end

-- loose fruits: a Tool (or a model / part named like the pattern) that has a Handle and sits in the world
function FRU.ground()
    local res = {}
    local root = U.hrp()
    if not root then return res end
    local pat = T.evtPatterns(S.FruitPatterns)
    local function consider(c)
        if c == LP.Character or c:FindFirstChildOfClass("Humanoid") then return end
        if c:IsA("Tool") or T.evtMatch(c.Name, pat) then
            local h = c:FindFirstChild("Handle")
            if h and h:IsA("BasePart") then
                res[#res + 1] = {inst = c, part = h, d = (h.Position - root.Position).Magnitude}
            end
        end
    end
    for _, c in ipairs(WS:GetChildren()) do
        if c:IsA("Folder") and T.evtMatch(c.Name, pat) then
            for _, k in ipairs(c:GetChildren()) do consider(k) end
        else
            consider(c)
        end
    end
    table.sort(res, function(a, b) return a.d < b.d end)
    return res
end

function FRU.pick(f)
    local root = U.hrp()
    if (root.Position - f.part.Position).Magnitude > 6 then
        CMB.engage(f.part)
        return
    end
    if type(firetouchinterest) == "function" then
        pcall(function()
            firetouchinterest(root, f.part, 0)
            firetouchinterest(root, f.part, 1)
        end)
    end
    CMB.setCF(CFrame.new(f.part.Position + Vector3.new(0, 2, 0)), true)    -- standing on the handle touches it too
end

-- store one held fruit: the learned call if there is one, otherwise the community call (UNVERIFIED)
function FRU.store(tool)
    local rec = T.teach.rec.store
    local ok
    if rec then
        local nm = tool.Name
        local short = nm:gsub("%s*[Ff]ruit$", "")
        ok = T.teachReplay("store", function(i, v)
            if typeof(v) == "Instance" and v.ClassName == "Tool" then return tool end
            if type(v) == "string" and rec.toolName then
                local base = (rec.toolName:gsub("%s*[Ff]ruit$", ""))
                if v == rec.toolName then return nm end
                if v == base then return short end
                -- internal fruit names look like "Rocket-Rocket" (the same word twice)
                local w = v:match("^(.+)%-%1$")
                if w and w == base then return short .. "-" .. short end
            end
            return nil
        end)
    elseif CommF then
        local short2 = (tool.Name:gsub("%s*[Ff]ruit$", ""))
        ok = pcall(function() CommF:InvokeServer("StoreFruit", short2 .. "-" .. short2, tool) end)   -- community call, UNVERIFIED
    end
    return ok
end

function FRU.storeStep(now)
    if not S.AutoFruitStore then return end
    for _, t in ipairs(FRU.held()) do
        local key = t.Name
        local tr = FRU.tries[key] or {n = 0, at = -999}
        if tr.n < 3 and now - tr.at > 3 then
            tr.n, tr.at = tr.n + 1, now
            FRU.tries[key] = tr
            FRU.store(t)
            U.logEvery("frus" .. key, 3, "[TRÁI] cất " .. key .. " (lần " .. tostring(tr.n) .. (T.teach.rec.store and ", theo lời gọi đã học" or ", lời gọi cộng đồng chưa kiểm chứng") .. ")")
            return
        elseif tr.n >= 3 then
            U.logEvery("frusf" .. key, 60, "[TRÁI] không cất được " .. key .. ": bấm 'Dạy: cất trái' rồi tự cất một trái trong kho. (Mỗi loại chỉ cất 1 trái, trừ khi có +1 Fruit Storage)")
        end
    end
    -- a fruit that is gone from the backpack was stored (or eaten): allow the same name again
    local have = {}
    for _, t in ipairs(FRU.held()) do have[t.Name] = true end
    for k in pairs(FRU.tries) do
        if not have[k] then FRU.tries[k] = nil end
    end
end

function FRU.pickStep(now)
    if not S.AutoFruitPick then return end
    local list = FRU.ground()
    if #list == 0 then
        U.logEvery("frup0", 30, "[TRÁI] không thấy trái nào rơi ngoài map (trái xuất hiện mỗi 60 phút, 45 phút cuối tuần, biến mất sau 20 phút)")
        return
    end
    local f = list[1]
    U.logEvery("frup1", 6, "[TRÁI] nhặt " .. tostring(f.inst.Name) .. " cách " .. string.format("%.0f", f.d) .. " studs")
    FRU.pick(f)
end

function FRU.gachaStep(now)
    if not S.AutoGacha then return end
    local lvl = LVL.myLevel and LVL.myLevel() or nil
    if lvl and lvl < 50 then
        U.logEvery("gl", 60, "[GACHA] cần level 50 (hiện " .. tostring(lvl) .. ")")
        return
    end
    if os.time() - FRU.lastGacha < 7230 then return end          -- one roll per 2 hours
    local root = U.hrp()
    if not root then return end

    -- success check from the previous attempt: a new fruit in the backpack
    if FRU.before and #FRU.held() > FRU.before then
        FRU.lastGacha, FRU.gachaTries, FRU.before = os.time(), 0, nil
        U.log("[GACHA] đã quay được trái mới. Lần sau sau 2 giờ")
        return
    end

    local npc = WEAP.findModel("Blox Fruit Gacha|Zioles", false)
    if not npc then
        local sea = tonumber(string.match(tostring(SeaName or ""), "(%d)")) or 1
        local islands = ({{"Middle Town", "Jungle"}, {"Cafe", "Café"}, {"Mansion"}})[sea] or {}
        for _, nm in ipairs(islands) do
            local isl = LVL.islandModel and LVL.islandModel(nm)
            local part = isl and (isl.PrimaryPart or isl:FindFirstChildWhichIsA("BasePart", true))
            if part then
                if not CMB.fly and (part.Position - root.Position).Magnitude > 120 then CMB.startFly(part) end
                U.logEvery("gf", 10, "[GACHA] bay tới " .. nm .. " tìm Zioles")
                return
            end
        end
        U.logEvery("gnf", 20, "[GACHA] không thấy NPC Zioles / đảo trong Sea này (Sea 1: Middle Town/Jungle, Sea 2: Café, Sea 3: Mansion)")
        return
    end
    local r = npc:FindFirstChild("HumanoidRootPart") or npc.PrimaryPart
    if (r.Position - root.Position).Magnitude > 8 then
        CMB.engage(r)
        return
    end
    if now - FRU.gachaAt < 3.5 then return end
    FRU.gachaAt = now
    FRU.gachaTries = FRU.gachaTries + 1
    FRU.before = FRU.before or #FRU.held()
    firePrompt(npc)
    T.evtClickDialog({"yes", "roll", "spin", "random", "buy", "confirm", "ok"})
    if T.teach.rec.gacha then
        T.teachReplay("gacha")
    elseif CommF then
        pcall(function() CommF:InvokeServer("Cousin", "Buy") end)            -- community call, UNVERIFIED
    end
    U.log("[GACHA] thử quay lần " .. tostring(FRU.gachaTries) .. (T.teach.rec.gacha and " (lời gọi đã học)" or " (lời gọi cộng đồng)"))
    if FRU.gachaTries >= 4 then
        FRU.gachaTries, FRU.before = 0, nil
        FRU.lastGacha = os.time() - 7230 + 600                              -- try again in 10 minutes
        U.log("[GACHA] 4 lần không ra trái: còn hồi 2 giờ, thiếu Beli (25,000 + 150 mỗi level) hoặc lời gọi sai. Dùng 'Dạy: Random Fruit'")
    end
end

-- =====================================================================================================
-- RAID
-- =====================================================================================================
local RAID = {state = "idle", tube = {}, tries = 0, at = -999, seenEnemy = -999, lastRun = -1e9}
RAID.NORMAL = {"Flame", "Sand", "Ice", "Light", "Dark", "Magma", "Quake", "Spider", "Buddha"}
RAID.ADV = {"Dough", "Phoenix"}

function RAID.sea()
    return tonumber(string.match(tostring(SeaName or ""), "(%d)")) or 1
end

function RAID.hasChip()
    for _, c in ipairs({LP:FindFirstChild("Backpack"), LP.Character}) do
        if c then
            for _, t in ipairs(c:GetChildren()) do
                if t:IsA("Tool") and string.find(string.lower(t.Name), "microchip", 1, true) then return t end
            end
        end
    end
    return nil
end

function RAID.saveTube()
    local root = U.hrp()
    if not root then return end
    RAID.tube[RAID.sea()] = root.Position
    U.log("[RAID] đã lưu vị trí ống của Sea " .. tostring(RAID.sea()) .. ": " .. string.format("%.0f, %.0f, %.0f", root.Position.X, root.Position.Y, root.Position.Z))
end

function RAID.scan()
    local root = U.hrp()
    if not root then return end
    local sci = WEAP.findModel("Mysterious Scientist|Scientist", false)
    U.log("[RAID] Mysterious Scientist: " .. (sci and (sci.Name .. " cách " .. string.format("%.0f", (sci:FindFirstChild("HumanoidRootPart").Position - root.Position).Magnitude) .. " studs") or "không thấy"))
    U.log("[RAID] chip trong túi: " .. (RAID.hasChip() and RAID.hasChip().Name or "không có") .. " · level " .. tostring(LVL.myLevel and LVL.myLevel() or "?"))
    local parts = T.evtParts(root.Position, 80)
    local cds = {}
    for _, p in ipairs(parts) do
        if p:FindFirstChildOfClass("ClickDetector") then
            cds[#cds + 1] = tostring(p.Name) .. "<" .. tostring(p.Parent and p.Parent.Name or "") .. ">@" .. string.format("%.0f", (p.Position - root.Position).Magnitude)
        end
    end
    for i = 1, math.max(#cds, 1), 4 do
        U.log("[RAID] ClickDetector gần bạn: " .. (#cds > 0 and table.concat(cds, " · ", i, math.min(i + 3, #cds)) or "(không có)"))
    end
end

function RAID.step(now)
    if not S.AutoRaid then
        RAID.state = "idle"
        return
    end
    local lvl = LVL.myLevel and LVL.myLevel() or nil
    if lvl and lvl < 1100 then
        U.logEvery("rl", 60, "[RAID] cần level 1100 để mua chip (hiện " .. tostring(lvl) .. ")")
        return
    end
    local sea = RAID.sea()
    if sea < 2 then
        U.logEvery("rs", 60, "[RAID] Raid chỉ có ở Sea 2 (Hot and Cold) và Sea 3 (Castle on the Sea)")
        return
    end
    local root = U.hrp()
    local hum = U.hum()
    if not root or not hum or hum.Health <= 0 or T.fleeCheck(now) then return end

    if RAID.state == "idle" then
        if now - RAID.lastRun < 5 then return end
        RAID.state, RAID.tries = RAID.hasChip() and "go" or "chip", 0
        U.log("[RAID] bắt đầu: raid " .. tostring(S.RaidType) .. " · bước " .. RAID.state)
    end

    if RAID.state == "chip" then
        if RAID.hasChip() then
            RAID.state, RAID.tries = "go", 0
            return
        end
        local sci = WEAP.findModel("Mysterious Scientist|Scientist", false)
        if not sci then
            local isl = LVL.islandModel and LVL.islandModel(sea == 3 and "Castle on the Sea" or "Hot and Cold")
            local part = isl and (isl.PrimaryPart or isl:FindFirstChildWhichIsA("BasePart", true))
            if part and not CMB.fly and (part.Position - root.Position).Magnitude > 120 then CMB.startFly(part) end
            U.logEvery("rsci", 10, "[RAID] tìm Mysterious Scientist (Sea 2: Hot and Cold, phòng mở bằng mã Red, Blue, Green, Blue · Sea 3: Castle on the Sea)")
            return
        end
        local r = sci:FindFirstChild("HumanoidRootPart") or sci.PrimaryPart
        if (r.Position - root.Position).Magnitude > 8 then
            CMB.engage(r)
            return
        end
        if now - RAID.at < 3 then return end
        RAID.at = now
        RAID.tries = RAID.tries + 1
        firePrompt(sci)
        local want = string.lower(tostring(S.RaidType))
        T.evtClickDialog({want, "special microchip", "microchip", "buy", "yes"})
        if T.teach.rec.chip then
            local rec = T.teach.rec.chip
            T.teachReplay("chip", function(i, v)
                if type(v) == "string" then
                    for _, n in ipairs(RAID.NORMAL) do if v == n then return tostring(S.RaidType) end end
                    for _, n in ipairs(RAID.ADV) do if v == n then return tostring(S.RaidType) end end
                end
                return nil
            end)
        elseif CommF then
            pcall(function() CommF:InvokeServer("RaidsNpc", "Select", tostring(S.RaidType)) end)       -- community call, UNVERIFIED
        end
        U.log("[RAID] mua chip " .. tostring(S.RaidType) .. " lần " .. tostring(RAID.tries))
        if RAID.tries >= 4 then
            U.log("[RAID] không mua được chip: chip chỉ mua 1 lần mỗi 2 giờ (100,000 Beli hoặc 1 trái vật lý), hoặc lời gọi sai. Dùng 'Dạy: mua chip'")
            S.AutoRaid, RAID.state = false, "idle"
        end

    elseif RAID.state == "go" then
        local tube = RAID.tube[sea]
        if not tube then
            U.log("[RAID] chưa có vị trí ống của Sea " .. tostring(sea) .. ": đứng trong ống xanh đậm (Sea 2) / trên bục vàng (Sea 3) rồi bấm 'Lưu vị trí ống'")
            S.AutoRaid, RAID.state = false, "idle"
            return
        end
        if (root.Position - tube).Magnitude > 6 then
            if (root.Position - tube).Magnitude > 60 then
                if not CMB.fly then CMB.startFly({Position = tube, Parent = true}) end
            else
                CMB.fly = nil
                CMB.setCF(CFrame.new(tube), true)
            end
            return
        end
        if now - RAID.at < 2.5 then return end
        RAID.at = now
        RAID.tries = RAID.tries + 1
        -- the green button: the nearest ClickDetector around the tube (names are unknown)
        local best, bd
        for _, p in ipairs(T.evtParts(tube, 40)) do
            local cd = p:FindFirstChildOfClass("ClickDetector")
            if cd then
                local d = (p.Position - tube).Magnitude
                if not bd or d < bd then best, bd = cd, d end
            end
        end
        if best and type(fireclickdetector) == "function" then
            pcall(fireclickdetector, best)
            U.log("[RAID] bấm nút bắt đầu (lần " .. tostring(RAID.tries) .. ")")
        else
            U.logEvery("rnb", 10, "[RAID] không thấy nút (ClickDetector) gần ống: tự bấm nút xanh trên bảng điều khiển")
        end
        RAID.state, RAID.startAt = "started", now

    elseif RAID.state == "started" then
        local tube = RAID.tube[sea]
        if tube and (root.Position - tube).Magnitude > 150 then
            RAID.state, RAID.seenEnemy = "fight", now
            U.log("[RAID] đã vào raid: đánh sạch từng đảo (nhớ cầm trái đúng hệ " .. tostring(S.RaidType) .. ")")
        elseif now - (RAID.startAt or now) > 10 then
            RAID.state = (RAID.tries >= 3) and "idle" or "go"
            if RAID.tries >= 3 then
                U.log("[RAID] bấm 3 lần mà không vào được raid: kiểm tra có chip và đang đứng trong ống")
                S.AutoRaid = false
            end
        end

    elseif RAID.state == "fight" then
        local t = EN.nearest(nil)
        if t then RAID.seenEnemy = now end
        T.farmStep()                                  -- flies to the nearest enemy anywhere, attacks it
        if now - RAID.seenEnemy > 25 then
            U.log("[RAID] không còn quái trong 25 giây: raid kết thúc")
            RAID.lastRun = now
            RAID.state = S.RaidLoop and "idle" or "idle"
            if not S.RaidLoop then S.AutoRaid = false end
        end
    end
end

task.spawn(function()
    while Running do
        task.wait(0.25)
        local now = CMB.vt
        pcall(FRU.storeStep, now)
        pcall(FRU.pickStep, now)
        pcall(FRU.gachaStep, now)
        pcall(RAID.step, now)
    end
end)

-- ===== UI =====
addSection(UI.pages.FARM, "Random Fruit · Nhặt · Cất trái")
addToggle(UI.pages.FARM, "Auto Random Fruit (NPC Blox Fruit Gacha / Zioles)", S.AutoGacha, function(v)
    S.AutoGacha = v
    U.log("Auto Random Fruit: " .. (v and "BẬT · cần level 50, mỗi 2 giờ 1 lần, giá 25,000 + 150 mỗi level" or "TẮT"))
end, "Bay tới Zioles (Sea 1: Middle Town, Sea 2: Café, Sea 3: Mansion) và quay. Lời gọi mua là đoán, có thể dạy bằng nút bên dưới")
addToggle(UI.pages.FARM, "Auto nhặt trái rơi ngoài map", S.AutoFruitPick, function(v)
    S.AutoFruitPick = v
end, "Trái xuất hiện mỗi 60 phút (45 phút cuối tuần), mất sau 20 phút. Bay tới và chạm vào Handle")
addToggle(UI.pages.FARM, "Auto cất trái vào kho", S.AutoFruitStore, function(v)
    S.AutoFruitStore = v
end, "Mỗi loại chỉ cất được 1 trái (cần +1 Fruit Storage để cất bản thứ hai). Chết khi còn cầm trái là mất")
addButton(UI.pages.FARM, "Dạy: Random Fruit (tự quay 1 lần ở Zioles)", function() T.teachStart("gacha", "quay một lần ở Zioles") end)
addButton(UI.pages.FARM, "Dạy: cất trái (tự cất 1 trái trong kho)", function() T.teachStart("store", "cất một trái vào kho") end)

addSection(UI.pages.FARM, "Auto Raid (Sea 2 / Sea 3, level 1100+)")
local raidOpts = {}
for _, n in ipairs(RAID.NORMAL) do raidOpts[#raidOpts + 1] = n end
for _, n in ipairs(RAID.ADV) do raidOpts[#raidOpts + 1] = n .. " (Advanced)" end
addDropdown(UI.pages.FARM, "Loại raid", raidOpts, S.RaidType, function(opt)
    S.RaidType = (tostring(opt):gsub(" %(Advanced%)", ""))
    U.log("[RAID] loại: " .. S.RaidType .. " · cầm trái đúng hệ để thức tỉnh")
end, "Normal: chip 100,000 Beli hoặc 1 trái vật lý. Advanced (Dough, Phoenix): 1,000 Fragment hoặc trái giá 1,000,000+")
addToggle(UI.pages.FARM, "Auto Raid", S.AutoRaid, function(v)
    S.AutoRaid = v
    RAID.state = "idle"
    RAID.lastRun = -1e9
    U.log("Auto Raid: " .. (v and "BẬT" or "TẮT"))
end, "Mua chip, về ống đã lưu, bấm nút, đánh sạch 5 đảo. Phải lưu vị trí ống trước")
addToggle(UI.pages.FARM, "Lặp lại raid", S.RaidLoop, function(v)
    S.RaidLoop = v
end)
addButton(UI.pages.FARM, "Lưu vị trí ống raid (đứng TRONG ống / trên bục)", function() RAID.saveTube() end)
addButton(UI.pages.FARM, "Raid Scan (chip, Scientist, nút gần bạn)", function() RAID.scan() end)
addButton(UI.pages.FARM, "Dạy: mua chip (tự mua 1 chip ở Scientist)", function() T.teachStart("chip", "mua một chip ở Mysterious Scientist") end)


-- ===== BANANA UTILITIES (v5.3) =====
-- Ported from the BananaHub file you uploaded (BananaHub_Plain_Fixed_v1.txt): Shop, Server, Local Player, Teleport Island,
-- ESP Fruit / Island. Remote argument lists and island coordinates are copied from that file, NOT verified on the current game build.
do (function()
    local ok, err = pcall(function()
    local BN = {flyId = 0, teamAt = -999, joinAt = -999, rejoinConn = nil}
    BN.ISL = {
        ["Sea 1"] = {
            {"WindMill", "tp", 979.79895019531, 16.516613006592, 1429.0466308594},
            {"Marine", "tp", -2566.4296875, 6.8556680679321, 2045.2561035156},
            {"Middle Town", "tp", -690.33081054688, 15.09425163269, 1582.2380371094},
            {"Jungle", "tp", -1612.7957763672, 36.852081298828, 149.12843322754},
            {"Pirate Village", "tp", -1181.3093261719, 4.7514905929565, 3803.5456542969},
            {"Desert", "tp", 944.15789794922, 20.919729232788, 4373.3002929688},
            {"Snow Island", "tp", 1347.8067626953, 104.66806030273, -1319.7370605469},
            {"MarineFord", "tp", -4914.8212890625, 50.963626861572, 4281.0278320313},
            {"Colosseum", "tp", -1427.6203613281, 7.2881078720093, -2792.7722167969},
            {"Sky Island 1", "tp", -4869.1025390625, 733.46051025391, -2667.0180664063},
            {"Sky Island 2", "entr", -4607.82275, 872.54248, -1667.55688},
            {"Sky Island 3", "entr", -7894.6176757813, 5547.1416015625, -380.29119873047},
            {"Prison", "tp", 4875.330078125, 5.6519818305969, 734.85021972656},
            {"Magma Village", "tp", -5247.7163085938, 12.883934020996, 8504.96875},
            {"Under Water Island", "entr", 61163.8515625, 11.6796875, 1819.7841796875},
            {"Fountain City", "tp", 5127.1284179688, 59.501365661621, 4105.4458007813},
            {"Shank Room", "tp", -1442.16553, 29.8788261, -28.3547478},
            {"Mob Island", "tp", -2850.20068, 7.39224768, 5354.99268},
        },
        ["Sea 2"] = {
            {"The Cafe", "tp", -380.47927856445, 77.220390319824, 255.82550048828},
            {"Frist Spot", "tp", -11.311455726624, 29.276733398438, 2771.5224609375},
            {"Dark Area", "tp", 3780.0302734375, 22.652164459229, -3498.5859375},
            {"Flamingo Mansion", "tp", -483.73370361328, 332.0383605957, 595.32708740234},
            {"Flamingo Room", "tp", 2284.4140625, 15.152037620544, 875.72534179688},
            {"Green Zone", "tp", -2448.5300292969, 73.016105651855, -3210.6306152344},
            {"Factory", "tp", 424.12698364258, 211.16171264648, -427.54049682617},
            {"Colossuim", "tp", -1503.6224365234, 219.7956237793, 1369.3101806641},
            {"Zombie Island", "tp", -5622.033203125, 492.19604492188, -781.78552246094},
            {"Two Snow Mountain", "tp", 753.14288330078, 408.23559570313, -5274.6147460938},
            {"Punk Hazard", "tp", -6127.654296875, 15.951762199402, -5040.2861328125},
            {"Cursed Ship", "tp", 923.40197753906, 125.05712890625, 32885.875},
            {"Ice Castle", "tp", 6148.4116210938, 294.38687133789, -6741.1166992188},
            {"Forgotten Island", "tp", -3032.7641601563, 317.89672851563, -10075.373046875},
            {"Ussop Island", "tp", 4816.8618164063, 8.4599885940552, 2863.8195800781},
            {"Mini Sky Island", "tp", -288.74060058594, 49326.31640625, -35248.59375},
        },
        ["Sea 3"] = {
            {"Mansion", "tp", -12551, 337, -7476},
            {"Port Town", "tp", -95, 11, 5455},
            {"Great Tree", "tp", 2681.2736816406, 1682.8092041016, -7190.9853515625},
            {"Castle On The Sea", "tp", -5074.45556640625, 314.5155334472656, -2991.054443359375},
            {"MiniSky", "tp", -260.65557861328, 49325.8046875, -35253.5703125},
            {"Hydra Island", "tp", 5433, 1062, 290},
            {"Floating Turtle", "tp", -13274.528320313, 531.82073974609, -7579.22265625},
            {"Haunted Castle", "tp", -9516, 142, 5537},
            {"Ice Cream Island", "tp", -874, 66, -10915},
            {"Peanut Island", "tp", -2062.7475585938, 50.473892211914, -10232.568359375},
            {"Cake Island", "tp", -1884.7747802734375, 19.327526092529297, -11666.8974609375},
            {"Cocoa Island", "tp", 87.94276428222656, 73.55451202392578, -12319.46484375},
            {"Candy Island", "tp", -1014.4241943359375, 149.11068725585938, -14555.962890625},
            {"Tiki Outpost", "tp", -16101.1885, 12.8422165, 380.942291},
        },
    }
    BN.CODES = {"WildDares", "BossBuild", "GetPranked", "Sub2OfficialNoobie", "Sub2Daigrock", "Sub2NoobMaster123", "Bluxxy", "JCWK", "Enyu_is_Pro", "Sub2Fer999", "kittgaming", "TheGreatAce", "StrawHatMaine", "TantaiGaming", "Axiore", "SUB2GAMERROBOT_EXP1", "MagicBus", "StarcodeHEO", "Sub2CaptainMaui", "FIGHT4FRUIT", "EARN_FRUITS"}

    -- name, steps (each step = argument list for CommF_:InvokeServer), all from BananaHub
    BN.BUY = {
        {"Black Leg", {{"BuyBlackLeg"}}},
        {"Fishman Karate", {{"BuyFishmanKarate"}}},
        {"Electro", {{"BuyElectro"}}},
        {"Dragon Claw (Banana: Dragon Breath)", {{"BlackbeardReward", "DragonClaw", "1"}, {"BlackbeardReward", "DragonClaw", "2"}}},
        {"Superhuman", {{"BuySuperhuman"}}},
        {"Death Step", {{"BuyDeathStep"}}},
        {"Sharkman Karate", {{"BuySharkmanKarate", true}, {"BuySharkmanKarate"}}},
        {"Electric Claw", {{"BuyElectricClaw"}}},
        {"Dragon Talon", {{"BuyDragonTalon"}}},
        {"God Human", {{"BuyGodhuman"}}},
        {"Sanguine Art", {{"BuySanguineArt", true}, {"BuySanguineArt"}}},
        {"Skyjump (10,000 Beli)", {{"BuyHaki", "Geppo"}}},
        {"Buso Haki (25,000 Beli)", {{"BuyHaki", "Buso"}}},
        {"Observation Haki (750,000 Beli)", {{"KenTalk", "Buy"}}},
        {"Soru (100,000 Beli)", {{"BuyHaki", "Soru"}}},
        {"Refund Stat (2500 Fragments)", {{"BlackbeardReward", "Refund", "1"}, {"BlackbeardReward", "Refund", "2"}}},
        {"Reroll Race (3000 Fragments)", {{"BlackbeardReward", "Reroll", "1"}, {"BlackbeardReward", "Reroll", "2"}}},
        {"Ghoul Race", {{"Ectoplasm", "BuyCheck", 4}, {"Ectoplasm", "Change", 4}}},
        {"Cyborg Race (2500 Fragments)", {{"CyborgTrainer", "Buy"}}},
    }
    BN.TRAVEL = {
        {"Sea 1 (Old World)", "TravelMain"},
        {"Sea 2 (New World)", "TravelDressrosa"},
        {"Sea 3 (Third Sea)", "TravelZou"},
    }

    local function comm(...)
        if not CommF then
            U.log("[BANANA] không thấy remote CommF_: chức năng này cần nó")
            return false, nil
        end
        local args = {...}
        return pcall(function() return CommF:InvokeServer(table.unpack(args)) end)
    end

    local function run_steps(label, steps)
        task.spawn(function()
            U.log("[BANANA] " .. label)
            for i, a in ipairs(steps) do
                local ok, res = comm(table.unpack(a))
                if not ok then
                    U.log("[BANANA] lỗi remote ở bước " .. tostring(i) .. ": " .. tostring(res))
                    return
                end
                if i < #steps then task.wait(0.5) end
            end
        end)
    end

    local function find_by_name(list, name)
        for _, e in ipairs(list) do
            if e[1] == name then return e end
        end
        return nil
    end

    local function copy_text(txt)
        local f = setclipboard or toclipboard
        if type(f) == "function" then return pcall(f, txt) end
        return false
    end

    -- ---- flying to a point (HQ fly is cut after 20 s, so a long trip is re-issued until we arrive) ----
    local function fly_to(pos, label)
        local root = U.hrp()
        if not root then return end
        BN.flyId = BN.flyId + 1
        local id = BN.flyId
        local anchor = Instance.new("Part")
        anchor.Anchored, anchor.CanCollide, anchor.CanTouch, anchor.CanQuery = true, false, false, false
        anchor.Transparency = 1
        anchor.Size = Vector3.new(1, 1, 1)
        anchor.Position = pos
        anchor.Parent = WS
        U.log("[BANANA] bay tới " .. tostring(label) .. " (" .. string.format("%.0f", (root.Position - pos).Magnitude) .. " studs)")
        task.spawn(function()
            local t0 = os.clock()
            while Running and id == BN.flyId and os.clock() - t0 < 600 do
                local r, hum = U.hrp(), U.hum()
                if not r or not hum or hum.Health <= 0 then break end
                if (r.Position - pos).Magnitude < 8 then
                    U.log("[BANANA] đã tới " .. tostring(label))
                    break
                end
                if S.FlyCancelOnMove and hum.MoveDirection.Magnitude > 0.1 and os.clock() - t0 > 1 then
                    U.log("[BANANA] bạn tự di chuyển: dừng chuyến bay")
                    break
                end
                if not CMB.fly then CMB.startFly(anchor, 3) end
                task.wait(0.3)
            end
            if id == BN.flyId then CMB.fly = nil end
            anchor:Destroy()
        end)
    end

    -- ---- server ----
    local function join_job()
        local job = tostring(BN.job or "")
        if job == "" then U.log("[BANANA] chưa nhập JobId") return end
        if os.clock() - BN.joinAt < 5 then return end
        BN.joinAt = os.clock()
        pcall(function() game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, job, LP) end)
    end

    local function set_auto_rejoin(on)
        if BN.rejoinConn then
            pcall(function() BN.rejoinConn:Disconnect() end)
            BN.rejoinConn = nil
        end
        if not on then return end
        local ok, err = pcall(function()
            local overlay = game:GetService("CoreGui"):WaitForChild("RobloxPromptGui", 5):WaitForChild("promptOverlay", 5)
            BN.rejoinConn = overlay.ChildAdded:Connect(function(child)
                if child.Name == "ErrorPrompt" then
                    task.wait(1)
                    pcall(function() game:GetService("TeleportService"):Teleport(game.PlaceId) end)
                end
            end)
        end)
        if not ok then U.log("[BANANA] Auto Rejoin On Kick lỗi (executor chặn CoreGui?): " .. tostring(err)) end
    end

    -- ---- visuals ----
    local function make_bill(parent, adornee, name, color)
        local bill = Instance.new("BillboardGui")
        bill.Name = name
        bill.ExtentsOffset = Vector3.new(0, 1, 0)
        bill.Size = UDim2.new(1, 200, 1, 30)
        bill.Adornee = adornee
        bill.AlwaysOnTop = true
        bill.Parent = parent
        local lab = Instance.new("TextLabel")
        lab.Font = Enum.Font.GothamBold
        lab.TextSize = 14
        lab.TextWrapped = true
        lab.Size = UDim2.new(1, 0, 1, 0)
        lab.TextYAlignment = Enum.TextYAlignment.Top
        lab.BackgroundTransparency = 1
        lab.TextStrokeTransparency = 0.5
        lab.TextColor3 = color
        lab.Parent = bill
        return bill, lab
    end

    local ESP_TAG = "HQBananaEsp"
    local function esp_clear_fruit()
        for _, v in ipairs(WS:GetChildren()) do
            local h = v:IsA("Model") and v:FindFirstChild("Handle")
            local b = h and h:FindFirstChild(ESP_TAG)
            if b then b:Destroy() end
        end
    end
    local function esp_clear_island()
        local loc = WS:FindFirstChild("_WorldOrigin") and WS._WorldOrigin:FindFirstChild("Locations")
        if loc then
            for _, v in ipairs(loc:GetChildren()) do
                local b = v:FindFirstChild(ESP_TAG)
                if b then b:Destroy() end
            end
        end
    end

    local function esp_step()
        local root = U.hrp()
        if not root then return end
        local me = root.Position
        if BN.espFruit then
            for _, v in ipairs(WS:GetChildren()) do          -- fruits lying around are direct children of Workspace
                if v:IsA("Model") and string.find(v.Name, "Fruit", 1, true) then
                    local h = v:FindFirstChild("Handle")
                    if h then
                        local bill = h:FindFirstChild(ESP_TAG)
                        local lab = bill and bill:FindFirstChildOfClass("TextLabel")
                        if not bill then bill, lab = make_bill(h, h, ESP_TAG, Color3.fromRGB(255, 220, 90)) end
                        lab.Text = string.format("%s\n%d m", v.Name, math.floor((me - h.Position).Magnitude / 3 + 0.5))
                    end
                end
            end
        end
        if BN.espIsland then
            local wo = WS:FindFirstChild("_WorldOrigin")
            local loc = wo and wo:FindFirstChild("Locations")
            if loc then
                for _, v in ipairs(loc:GetChildren()) do
                    if v.Name ~= "Sea" and v:IsA("BasePart") then
                        local bill = v:FindFirstChild(ESP_TAG)
                        local lab = bill and bill:FindFirstChildOfClass("TextLabel")
                        if not bill then bill, lab = make_bill(v, v, ESP_TAG, Color3.fromRGB(255, 255, 255)) end
                        lab.Text = string.format("%s\n%d m", v.Name, math.floor((me - v.Position).Magnitude / 3 + 0.5))
                    end
                end
            end
        end
    end

    local function hide_mobs()
        local en = WS:FindFirstChild("Enemies")
        if not en then return end
        for _, v in ipairs(en:GetDescendants()) do          -- one pass (BananaHub did four passes every frame)
            if v:IsA("MeshPart") or v:IsA("Decal") or (v:IsA("BasePart") and v.Name == "Head") then
                pcall(function() v.Transparency = 1 end)
            elseif v:IsA("Accessory") then
                local h = v:FindFirstChild("Handle")
                if h then pcall(function() h.Transparency = 1 end) end
            end
        end
    end

    -- ---- background loop: slow, only does work for the toggles that are on ----
    task.spawn(function()
        local lastEsp, lastHide, lastCake, lastBlack = 0, 0, 0, 0
        while Running do
            task.wait(0.5)
            local t = os.clock()
            pcall(function()
                if (BN.espFruit or BN.espIsland) and t - lastEsp >= 0.5 then lastEsp = t esp_step() end
                if BN.hideMob and t - lastHide >= 1.5 then lastHide = t hide_mobs() end
                if BN.cake and t - lastCake >= 2 then lastCake = t comm("CakePrinceSpawner", true) end
                if BN.black and t - lastBlack >= 2 then
                    lastBlack = t
                    LP.PlayerGui.Main.Blackscreen.Size = UDim2.new(500, 0, 500, 500)
                end
            end)
        end
        pcall(esp_clear_fruit)
        pcall(esp_clear_island)
    end)

    -- ================= UI =================
    local P = UI.pages.UTIL
    addSection(P, "Server")
    addText(P, "Job Id", "", function(txt) BN.job = txt end, "Dán JobId rồi bấm Join Job Id")
    addButton(P, "Join Job Id", join_job)
    addToggle(P, "Spam Join (thử vào lại mỗi 2 giây)", false, function(v)
        BN.spam = v
        if v then
            task.spawn(function()
                while Running and BN.spam do
                    local job = tostring(BN.job or "")
                    if job ~= "" then
                        pcall(function() game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, job, LP) end)
                    end
                    task.wait(2)
                end
            end)
        end
    end)
    addButton(P, "Copy JobId của server này", function()
        if copy_text(tostring(game.JobId)) then U.log("[BANANA] đã copy JobId") else U.log("[BANANA] executor không có setclipboard") end
    end)
    addButton(P, "Rejoin server này", function()
        pcall(function() game:GetService("TeleportService"):Teleport(game.PlaceId, LP) end)
    end)
    addToggle(P, "Auto Rejoin On Kick", false, set_auto_rejoin)

    addSection(P, "Teleport đảo")
    local seaIslands = BN.ISL[SeaName] or {}
    local names = {}
    for _, e in ipairs(seaIslands) do names[#names + 1] = e[1] end
    if #names == 0 then
        names[1] = "(không rõ Sea hiện tại)"
    end
    BN.island = names[1]
    addDropdown(P, "Chọn đảo (" .. tostring(SeaName) .. ")", names, names[1], function(v) BN.island = v end)
    addButton(P, "Bay tới đảo đã chọn", function()
        local e = find_by_name(seaIslands, BN.island)
        if not e then U.log("[BANANA] chưa chọn đảo hợp lệ") return end
        if e[2] == "entr" then
            task.spawn(function() comm("requestEntrance", Vector3.new(e[3], e[4], e[5])) end)   -- Sky Island 2/3, Under Water: game's own entrance remote
            U.log("[BANANA] requestEntrance " .. e[1])
        else
            fly_to(Vector3.new(e[3], e[4], e[5]), e[1])
        end
    end)
    addButton(P, "Dừng bay", function()
        BN.flyId = BN.flyId + 1
        CMB.fly = nil
    end)
    local seaNames = {}
    for _, e in ipairs(BN.TRAVEL) do seaNames[#seaNames + 1] = e[1] end
    BN.travel = seaNames[1]
    addDropdown(P, "Chuyển Sea", seaNames, seaNames[1], function(v) BN.travel = v end)
    addButton(P, "Chuyển tới Sea đã chọn", function()
        local e = find_by_name(BN.TRAVEL, BN.travel)
        if e then run_steps("chuyển Sea: " .. e[1], {{e[2]}}) end
    end)

    addSection(P, "Shop (CommF_)")
    local buyNames = {}
    for _, e in ipairs(BN.BUY) do buyNames[#buyNames + 1] = e[1] end
    BN.buy = buyNames[1]
    addDropdown(P, "Chọn món để mua", buyNames, buyNames[1], function(v) BN.buy = v end)
    addButton(P, "Mua món đã chọn", function()
        local e = find_by_name(BN.BUY, BN.buy)
        if e then run_steps("mua " .. e[1], e[2]) end
    end)
    addButton(P, "Redeem Code (danh sách trong BananaHub, nhiều code đã hết hạn)", function()
        local remotes = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
        local redeem = remotes and remotes:FindFirstChild("Redeem")
        if not redeem then U.log("[BANANA] không thấy Remotes.Redeem") return end
        task.spawn(function()
            for _, c in ipairs(BN.CODES) do
                pcall(function() redeem:InvokeServer(c) end)
                task.wait(0.5)
            end
            U.log("[BANANA] đã thử " .. tostring(#BN.CODES) .. " code")
        end)
    end)

    addSection(P, "Nhân vật · Màn hình")
    addButton(P, "Đổi phe: Pirates", function()
        if os.clock() - BN.teamAt < 2 then return end
        BN.teamAt = os.clock()
        task.spawn(function() comm("SetTeam", "Pirates") end)
    end)
    addButton(P, "Đổi phe: Marines", function()
        if os.clock() - BN.teamAt < 2 then return end
        BN.teamAt = os.clock()
        task.spawn(function() comm("SetTeam", "Marines") end)
    end)
    addButton(P, "Mở bảng Title", function()
        task.spawn(function()
            local ok = comm("getTitles")
            if ok then pcall(function() LP.PlayerGui.Main.Titles.Visible = true end) end
        end)
    end)
    addToggle(P, "Auto Summon Cake Prince (đủ 500 quái thì gọi boss)", false, function(v) BN.cake = v end)
    addToggle(P, "Black Screen", false, function(v)
        BN.black = v
        if not v then pcall(function() LP.PlayerGui.Main.Blackscreen.Size = UDim2.new(1, 0, 500, 500) end) end
    end)
    addToggle(P, "White Screen (tắt render 3D)", false, function(v)
        pcall(function() game:GetService("RunService"):Set3dRenderingEnabled(not v) end)
    end)
    addToggle(P, "Hide Mob (ẩn quái, chỉ phía bạn)", false, function(v) BN.hideMob = v end)
    addToggle(P, "Remove Damage Text", false, function(v)
        pcall(function() game:GetService("ReplicatedStorage").Assets.GUI.DamageCounter.Enabled = not v end)
    end)
    addToggle(P, "Remove Notification", false, function(v)
        pcall(function() LP.PlayerGui.Notifications.Enabled = not v end)
    end)

    addSection(P, "ESP")
    addToggle(P, "ESP Fruit (trái rơi ngoài map)", false, function(v)
        BN.espFruit = v
        if not v then pcall(esp_clear_fruit) end
    end)
    addToggle(P, "ESP Island (tên đảo + khoảng cách)", false, function(v)
        BN.espIsland = v
        if not v then pcall(esp_clear_island) end
    end)
    end)
    if not ok then U.log("[BANANA] module lỗi: " .. tostring(err)) end
end)() end


-- ===== STACK FARM · RAID (v5.7, ported from BananaHub) =====
do (function()
    local ok, err = pcall(function()
    local SK = {on = {}, cur = nil, chip = "Dark"}
    local sea = tonumber(string.match(tostring(SeaName or ""), "(%d)")) or 1
    local function V(x, y, z) return Vector3.new(x, y, z) end
    local function comm(...)
        if not CommF then return false, nil end
        local a = {...}
        return pcall(function() return CommF:InvokeServer(table.unpack(a)) end)
    end
    local function alive(m)
        local h, r = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
        return h ~= nil and r ~= nil and h.Health > 0
    end
    local function nearest(pred)
        local en, root = WS:FindFirstChild("Enemies"), U.hrp()
        if not en or not root then return nil end
        local best, bd
        for _, m in ipairs(en:GetChildren()) do
            if alive(m) and pred(m) then
                local d = (m.HumanoidRootPart.Position - root.Position).Magnitude
                if not bd or d < bd then best, bd = m, d end
            end
        end
        return best
    end
    local function fight(m)
        local root = U.hrp()
        if root then T.farmAttack(m, m.HumanoidRootPart, root) end
    end
    local function equip(name)
        local hum, bp = U.hum(), LP.Backpack:FindFirstChild(name)
        if hum and bp then pcall(function() hum:EquipTool(bp) end) end
    end
    local function level()
        local okL, v = pcall(function() return LP.Data.Level.Value end)
        return okL and tonumber(v) or 0
    end
    function SK.wrong(title, need)
        U.logEvery("skw" .. title, 10, "[STACK] " .. title .. " chỉ chạy ở Sea " .. tostring(need) .. " (đang ở Sea " .. tostring(sea) .. ")")
    end

    -- ---- Farm Bone (Haunted Castle, Sea 3) ----
    local BONE = {["Reborn Skeleton"] = true, ["Living Zombie"] = true, ["Demonic Soul"] = true, ["Posessed Mummy"] = true}
    function SK.bone()
        if sea ~= 3 then return SK.wrong("Farm Bone", 3) end
        local m = nearest(function(x) return BONE[x.Name] end)
        if m then fight(m) return end
        T.goPos((os.clock() % 12 < 6) and V(-9506.234, 172.131, 6117.077) or V(-9515, 164, 5786))   -- wait at the spawn area
    end

    -- ---- Farm Katakuri (Cake Prince, Sea 3) ----
    local CAKE = {["Cookie Crafter"] = true, ["Cake Guard"] = true, ["Baking Staff"] = true, ["Head Baker"] = true}
    function SK.kata()
        if sea ~= 3 then return SK.wrong("Farm Katakuri", 3) end
        if os.clock() - (SK.cakeAt or -999) > 1 then
            SK.cakeAt = os.clock()
            comm("CakePrinceSpawner")
        end
        local prince = nearest(function(x) return x.Name == "Cake Prince" end)
        if prince then
            pcall(function() prince.HumanoidRootPart.Size = V(60, 60, 60) end)
            fight(prince)
            return
        end
        if game:GetService("ReplicatedStorage"):FindFirstChild("Cake Prince") then
            local okT, tr = pcall(function() return WS.Map.CakeLoaf.BigMirror.Other.Transparency end)
            local root = U.hrp()
            if root and okT and tr == 0 and (V(-1990.673, 4532.9995, -14973.675) - root.Position).Magnitude >= 2000 then
                T.goPos(V(-2151.822, 149.316, -12404.905))
            end
            return
        end
        local m = nearest(function(x) return CAKE[x.Name] end)
        if m then fight(m) return end
        T.goPos(V(-2077, 252, -12373))
    end

    -- ---- Auto Raid ----
    local function guiVisible(path)
        local okV, v = pcall(function() return path().Visible end)
        return okV and v == true
    end
    function SK.raid()
        if sea == 1 then return SK.wrong("Auto Raid", 2) end
        if guiVisible(function() return LP.PlayerGui.Main.TopHUDList.RaidTimer end) then
            local m = nearest(function() return true end)       -- every enemy of the raid
            if m then fight(m) return end
            local wo = WS:FindFirstChild("_WorldOrigin")
            local loc = wo and wo:FindFirstChild("Locations")
            if loc then
                for _, n in ipairs({"Island 5", "Island 4", "Island 3", "Island 2", "Island 1"}) do
                    local isl = loc:FindFirstChild(n)
                    if isl then T.goPos(isl.Position + V(0, 70, 100)) return end
                end
            end
            return
        end
        -- not inside a raid: pick the chip, then press the summon button when the pre-raid timer is not running
        if os.clock() - (SK.chipAt or -999) > 3 then
            SK.chipAt = os.clock()
            comm("RaidsNpc", "Select", SK.chip)
        end
        if not guiVisible(function() return LP.PlayerGui.Main.Timer end) and os.clock() - (SK.startAt or -999) > 3 then
            local chip = LP.Backpack:FindFirstChild("Special Microchip") or (LP.Character and LP.Character:FindFirstChild("Special Microchip"))
            if chip then
                SK.startAt = os.clock()
                if type(fireclickdetector) ~= "function" then
                    U.logEvery("skr0", 15, "[STACK] executor không có fireclickdetector: không bấm được nút Raid")
                    return
                end
                local okC, e2 = pcall(function()
                    local btn = (sea == 2) and WS.Map.CircleIsland.RaidSummon2.Button.Main.ClickDetector
                        or WS.Map["Boat Castle"].RaidSummon2.Button.Main.ClickDetector
                    fireclickdetector(btn)
                end)
                U.log("[STACK] bấm nút Raid " .. (okC and "" or ("· lỗi: " .. tostring(e2))))
            else
                U.logEvery("skr1", 15, "[STACK] chưa có Special Microchip (chọn chip '" .. tostring(SK.chip) .. "' chưa mua được: thiếu Beli / fragments hoặc chưa có trái)")
            end
        end
    end

    -- ---- Auto Pirate Raid (Sea 3) ----
    function SK.pirate()
        if sea ~= 3 then return SK.wrong("Auto Pirate Raid", 3) end
        local root = U.hrp()
        if not root then return end
        if (V(-5539.311, 313.801, -2972.372) - root.Position).Magnitude <= 500 then
            local m = nearest(function(x) return (x.HumanoidRootPart.Position - root.Position).Magnitude < 2000 end)
            if m then fight(m) end
        else
            T.goPos(V(-5122, 315, -2963))
        end
    end

    -- ---- Auto Factory (Sea 2) ----
    function SK.factory()
        if sea ~= 2 then return SK.wrong("Auto Factory", 2) end
        local core = nearest(function(x) return x.Name == "Core" end)
        if core then fight(core) return end
        T.goPos(V(448.468, 199.357, -441.389))
    end

    -- ---- Auto New World (Sea 1, level 700: Ice Admiral / Detective key) ----
    function SK.newworld()
        if sea ~= 1 then return SK.wrong("Auto New World", 1) end
        if level() < 700 then
            U.logEvery("sknw", 15, "[STACK] Auto New World cần level 700")
            return
        end
        local okD, open = pcall(function() local d = WS.Map.Ice.Door return d.CanCollide == false and d.Transparency == 1 end)
        if okD and open then
            local p1, p2 = V(4849.299, 5.651, 719.612), V(1347.712, 37.375, -1325.649)
            if not SK.nwKey then
                if not T.goPos(p1) then return end
                if os.clock() - (SK.nwAt or -999) > 2 then
                    SK.nwAt = os.clock()
                    comm("DressrosaQuestProgress", "Detective")
                    SK.nwKey = true
                end
                return
            end
            equip("Key")
            T.goPos(p2)
            return
        end
        SK.nwKey = nil
        local boss = nearest(function(x) return x.Name == "Ice Admiral" end)
        if boss then fight(boss) return end
        local rsBoss = game:GetService("ReplicatedStorage"):FindFirstChild("Ice Admiral")
        local hrp = rsBoss and rsBoss:FindFirstChild("HumanoidRootPart")
        if hrp then
            T.goPos(hrp.Position + V(5, 10, 7))
        elseif os.clock() - (SK.nwTravel or -999) > 5 then
            SK.nwTravel = os.clock()
            comm("TravelDressrosa")
        end
    end

    -- ---- Auto Third World (Sea 2, level 1500: rip_indra) ----
    function SK.third()
        if sea ~= 2 then return SK.wrong("Auto Third World", 2) end
        if level() < 1500 then
            U.logEvery("sktw", 15, "[STACK] Auto Third World cần level 1500")
            return
        end
        local okP, prog = comm("ZQuestProgress", "General")
        if not okP or prog ~= 0 then return end
        local root = U.hrp()
        if not root then return end
        local boss = nearest(function(x) return string.find(x.Name, "rip_indra", 1, true) ~= nil end)
        if boss then
            fight(boss)
            if os.clock() - (SK.twTravel or -999) > 3 then
                SK.twTravel = os.clock()
                comm("TravelZou")
            end
            return
        end
        local q = V(-1926.322, 12.82, 1738.309)
        if (V(-26880.934, 22.849, 473.19) - root.Position).Magnitude <= 1000 then
            T.goPos(V(-26880.934, 22.849, 473.19))
        elseif T.goPos(q) and os.clock() - (SK.twBegin or -999) > 3 then
            SK.twBegin = os.clock()
            comm("ZQuestProgress", "Begin")
        end
    end

    -- ================= v5.8: boss cluster =================
    local function has_tool(name)
        return LP.Backpack:FindFirstChild(name) ~= nil or (LP.Character ~= nil and LP.Character:FindFirstChild(name) ~= nil)
    end
    local function stored(name)        -- a boss that is loaded in ReplicatedStorage but not spawned yet
        local m = game:GetService("ReplicatedStorage"):FindFirstChild(name)
        local r = m and m:FindFirstChild("HumanoidRootPart")
        return r
    end
    local function at(pos, radius)     -- fly there, then snap onto the exact spot; true once we stand on it
        if not T.goPos(pos) then return false end
        local root = U.hrp()
        if root and (root.Position - pos).Magnitude > (radius or 6) then CMB.setCF(CFrame.new(pos), true) end
        return true
    end
    local ELITE = {["Diablo"] = true, ["Deandre"] = true, ["Urban"] = true}
    local function quest_visible()
        local okQ, v = pcall(function() return LP.PlayerGui.Main.Quest.Visible end)
        return okQ and v == true
    end
    local function elite_step(allowHop)
        if quest_visible() then
            local m = nearest(function(x) return ELITE[x.Name] end)
            if m then fight(m) return end
            for name in pairs(ELITE) do
                local r = stored(name)
                if r then T.goPos(r.Position + V(2, 20, 2)) return end
            end
            return
        end
        if os.clock() - (SK.eliteAt or -999) > 1.5 then
            SK.eliteAt = os.clock()
            local okE, resp = comm("EliteHunter")
            if allowHop and okE and resp == "I don't have anything for you right now. Come back later."
                and os.clock() - (SK.hopAt or -999) > 25 then
                SK.hopAt = os.clock()
                U.log("[STACK] không có Elite Hunter nào: đổi server")
                MISC.hop()
            end
        end
    end

    function SK.elite()
        if sea ~= 3 then return SK.wrong("Auto Elite Hunter", 3) end
        elite_step(SK.eliteHop)
    end

    -- Touch Pad Haki: three colours at three pads, then two clicks
    local PADS = {
        {"Winter Sky", V(-5420.166, 1084.966, -2666.821)},
        {"Pure Red", V(-5414.414, 309.866, -2212.458)},
        {"Snow White", V(-4971.476, 331.566, -3720.030)},
    }
    function SK.pad()
        if sea ~= 3 then return SK.wrong("Auto Touch Pad Haki", 3) end
        SK.padStep = SK.padStep or 1
        if SK.padStep <= #PADS then
            local p = PADS[SK.padStep]
            if not SK.padSent then
                SK.padSent = true
                comm("activateColor", p[1])
                SK.padAt = os.clock()
            end
            if os.clock() - SK.padAt > 0.5 and at(p[2], 10) then
                SK.padStep, SK.padSent = SK.padStep + 1, false
                SK.padAt = os.clock()
            end
            return
        end
        if os.clock() - SK.padAt > 0.5 then
            pcall(function()
                local vu = game:GetService("VirtualUser")
                vu:Button1Down(Vector2.new(1280, 600))
                task.wait(1)
                vu:Button1Down(Vector2.new(1280, 600))
            end)
            SK.padStep, SK.padSent = 1, false
            SK.padAt = os.clock() + 5                 -- rest 5 s, then run the three pads again (BananaHub loops forever)
        end
    end

    -- Rip Indra (God's Chalice)
    function SK.indra()
        if sea ~= 3 then return SK.wrong("Auto Rip Indra", 3) end
        local m = nearest(function(x) return x.Name == "rip_indra True Form" or x.Name == "rip_indra" end)
        if m then fight(m) return end
        if has_tool("God's Chalice") then
            if at(V(-5563.750, 320.428, -2662.510), 8) then equip("God's Chalice") end
            return
        end
        local r = stored("rip_indra True Form")
        if r then T.goPos(r.Position + V(0, 15, 0)) end
    end

    -- Soul Reaper (Hallow Essence)
    function SK.soul()
        if sea ~= 3 then return SK.wrong("Auto Soul Reaper", 3) end
        local m = nearest(function(x) return string.find(x.Name, "Soul Reaper", 1, true) ~= nil end)
        if m then fight(m) return end
        if has_tool("Hallow Essence") then
            if at(V(-8932.322, 146.832, 6062.551), 8) then equip("Hallow Essence") end
            return
        end
        local r = stored("Soul Reaper")
        if r then T.goPos(r.Position + V(2, 20, 2)) end
    end

    -- Pray / Try Luck at the gravestone
    local function grave(kind)
        if sea ~= 3 then return SK.wrong(kind == 1 and "Auto Pray" or "Auto Try Luck", 3) end
        if not at(V(-8652.997, 143.450, 6170.509), 5) then return end
        if os.clock() - (SK.graveAt or -999) > 0.5 then
            SK.graveAt = os.clock()
            comm("gravestoneEvent", kind)
        end
    end
    function SK.pray() grave(1) end
    function SK.luck() grave(2) end

    -- Dough King: Elite -> God's Chalice -> Sweet Chalice -> Cake Prince portal -> Dough King
    function SK.dough()
        if sea ~= 3 then return SK.wrong("Auto Dough King", 3) end
        if has_tool("God's Chalice") then
            if os.clock() - (SK.dkAt or -999) > 2 then
                SK.dkAt = os.clock()
                local okR, r = comm("SweetChaliceNpc")
                if okR and type(r) == "string" and string.find(r, "Where", 1, true) then
                    U.log("[STACK] Dough King: chưa đủ nguyên liệu cho Sweet Chalice")
                elseif okR then
                    comm("SweetChaliceNpc")
                end
            end
            return
        end
        if has_tool("Sweet Chalice") then
            if os.clock() - (SK.dkAt or -999) > 1.5 then
                SK.dkAt = os.clock()
                local okR, r = comm("CakePrinceSpawner")
                if okR and type(r) == "string" and string.find(r, "Do you want to open the portal now?", 1, true) then
                    comm("CakePrinceSpawner")
                    return
                end
            end
            if game:GetService("ReplicatedStorage"):FindFirstChild("Cake Prince") then return end
            local m = nearest(function(x) return CAKE[x.Name] end)
            if m then fight(m) return end
            T.goPos(V(-1820.063, 210.748, -12297.496))
            return
        end
        local enDK = nearest(function(x) return x.Name == "Dough King" end)
        if enDK then fight(enDK) return end
        if game:GetService("ReplicatedStorage"):FindFirstChild("Dough King") then
            T.goPos(V(-2009.280, 4532.972, -14937.308))
            return
        end
        if has_tool("Red Key") then
            if os.clock() - (SK.dkAt or -999) > 2 then
                SK.dkAt = os.clock()
                comm("CakeScientist", "Check")
            end
            return
        end
        elite_step(false)       -- no Chalice yet: hunt an Elite (BananaHub relies on Auto Elite Hunter for this; the quest is started here too)
    end

    -- Darkbeard (Sea 2, Fist of Darkness)
    function SK.dark()
        if sea ~= 2 then return SK.wrong("Auto Darkbeard", 2) end
        local m = nearest(function(x) return x.Name == "Darkbeard" end)
        if m then fight(m) return end
        if has_tool("Fist of Darkness") then
            if at(V(3778.584, 15.791, -3499.404), 8) then equip("Fist of Darkness") end
            return
        end
        local r = stored("Darkbeard")
        if r then T.goPos(r.Position + V(0, 15, 0)) end
    end

    -- Teleport To Fruit (+ hop server when none lies around)
    function SK.fruit()
        for _, v in ipairs(WS:GetChildren()) do
            if v:IsA("Model") and string.find(v.Name, "Fruit", 1, true) then
                local h = v:FindFirstChild("Handle")
                if h then
                    at(h.Position, 3)                     -- touching the handle picks the fruit up
                    return
                end
            end
        end
        if SK.fruitHop and os.clock() - (SK.hopAt2 or -999) > 25 then
            SK.hopAt2 = os.clock()
            U.log("[STACK] không có trái nào ngoài map: đổi server")
            MISC.hop()
        end
    end

    -- ---- switch + scheduler: only the routine switched on LAST runs ----
    function SK.set(name, v)
        SK.on[name] = v or nil
        if v then
            SK.cur = name
            U.log("[STACK] chạy: " .. name .. " (các mục khác tạm dừng)")
        elseif SK.cur == name then
            SK.cur = nil
            for n in pairs(SK.on) do SK.cur = n end
        end
        T.stackActive = SK.cur ~= nil
        if not SK.cur then CMB.fly = nil end
    end
    task.spawn(function()
        while Running do
            task.wait(0.2)
            local name = SK.cur
            if name then
                local okR, e2 = pcall(SK[name])
                if not okR then U.logEvery("skerr" .. name, 10, "[STACK] lỗi " .. name .. ": " .. tostring(e2)) end
            end
        end
    end)
    task.spawn(function()
        while Running do
            task.wait(1)
            if SK.awaken then
                comm("Awakener", "Check")
                comm("Awakener", "Awaken")
            end
        end
    end)

    local function go_loop(pos, label)
        task.spawn(function()
            local t0 = os.clock()
            U.log("[STACK] bay tới " .. label)
            while Running and os.clock() - t0 < 300 and not T.goPos(pos) do task.wait(0.3) end
            CMB.fly = nil
        end)
    end

    -- ================= UI =================
    local P = UI.pages.STACK
    addSection(P, "Farm Bone · Katakuri (Sea 3)")
    addToggle(P, "Farm Bone (Reborn Skeleton, Living Zombie, Demonic Soul, Posessed Mummy)", false, function(v) SK.set("bone", v) end,
        "Đánh quái ở Haunted Castle, hết quái thì chờ ở điểm spawn")
    addToggle(P, "Farm Katakuri (Cake Prince + quái Cake Land)", false, function(v) SK.set("kata", v) end,
        "Gọi Cake Prince bằng CakePrinceSpawner, đánh quái Cake để đủ 500 con")
    addSection(P, "Raid (Sea 2 / Sea 3)")
    addDropdown(P, "Chọn Raid (chip)", {"Dark", "Sand", "Magma", "Rumble", "Flame", "Ice", "Light", "Quake", "Buddha", "Spider", "Phoenix", "Dough"},
        "Dark", function(v) SK.chip = v end)
    addToggle(P, "Auto Raid (chọn chip, bấm nút, đánh quái, bay tới đảo)", false, function(v) SK.set("raid", v) end,
        "Cần trái đủ điều kiện + Beli / fragments để mua chip")
    addToggle(P, "Auto Awaken Fruit", false, function(v) SK.awaken = v end)
    addButton(P, "Teleport tới Lab (Sea 2 / Sea 3)", function()
        if sea == 2 then go_loop(V(-6438.735, 250.645, -4501.507), "Lab Sea 2")
        elseif sea == 3 then go_loop(V(-5017.409, 314.844, -2823.013), "Lab Sea 3")
        else U.log("[STACK] Lab chỉ có ở Sea 2 / Sea 3") end
    end)
    addSection(P, "Stack Farm")
    addToggle(P, "Auto Pirate Raid (Sea 3)", false, function(v) SK.set("pirate", v) end)
    addToggle(P, "Auto Factory (Sea 2, boss Core)", false, function(v) SK.set("factory", v) end)
    addToggle(P, "Auto New World (Sea 1, level 700)", false, function(v) SK.set("newworld", v) end)
    addToggle(P, "Auto Third World (Sea 2, level 1500)", false, function(v) SK.set("third", v) end)
    addSection(P, "Boss · Item (Sea 3 trừ khi ghi khác)")
    addToggle(P, "Auto Elite Hunter (Sea 3)", false, function(v)
        comm("AbandonQuest")
        SK.set("elite", v)
    end)
    addToggle(P, "Hop Server Elite Hunter (đổi server khi không có Elite)", false, function(v) SK.eliteHop = v end)
    addToggle(P, "Auto Touch Pad Haki", false, function(v) SK.padStep, SK.padSent = 1, false SK.set("pad", v) end)
    addToggle(P, "Auto Rip Indra (God's Chalice)", false, function(v) SK.set("indra", v) end)
    addToggle(P, "Auto Soul Reaper (Hallow Essence)", false, function(v) SK.set("soul", v) end)
    addToggle(P, "Auto Pray (bia mộ)", false, function(v) SK.set("pray", v) end)
    addToggle(P, "Auto Try Luck (bia mộ)", false, function(v) SK.set("luck", v) end)
    addToggle(P, "Auto Dough King (cả chuỗi: Elite, Chalice, Cake Prince, Dough King)", false, function(v) SK.set("dough", v) end)
    addToggle(P, "Auto Darkbeard (Sea 2, Fist of Darkness)", false, function(v) SK.set("dark", v) end)
    addSection(P, "Trái ác quỷ")
    addToggle(P, "Teleport To Fruit (bay tới trái rơi ngoài map)", false, function(v) SK.fruitHop = false SK.set("fruit", v) end)
    addToggle(P, "Teleport To Fruit [Hop Server] (hết trái thì đổi server)", false, function(v) SK.fruitHop = v SK.set("fruit", v) end)
    end)
    if not ok then U.log("[STACK] module lỗi: " .. tostring(err)) end
end)() end


-- ===== v5.9: noclip hook =====
do (function()
    local ok, err = pcall(function()
        -- v5.12 (học từ "BodyClip" của BananaHub): noclip tắt va chạm nhưng KHÔNG giữ nhân vật lại, nên lúc
        -- đứng chờ ở NPC quest / điểm spawn quái (goPos trả true, không ai đặt CFrame mỗi frame) trọng lực
        -- kéo nhân vật rơi xuyên đất. Giữ bằng một BodyVelocity đứng yên trong suốt thời gian noclip bật.
        local conn
        conn = game:GetService("RunService").Stepped:Connect(function()
            local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
            local clip = root and root:FindFirstChild("HQClip")
            if not Running then
                if clip then pcall(function() clip:Destroy() end) end
                if conn then conn:Disconnect() end
                return
            end
            if os.clock() - (T.nocAt or -999) < 0.6 then
                local ch = LP.Character
                if ch then
                    for _, p in ipairs(ch:GetChildren()) do
                        if p:IsA("BasePart") then p.CanCollide = false end
                    end
                end
                if root then
                    if not clip then
                        clip = Instance.new("BodyVelocity")
                        clip.Name = "HQClip"
                        clip.MaxForce = Vector3.new(100000, 100000, 100000)
                        clip.Velocity = Vector3.zero
                        clip.Parent = root
                    end
                    local v = root.AssemblyLinearVelocity
                    if v.Y < -1 then root.AssemblyLinearVelocity = Vector3.new(v.X, 0, v.Z) end
                end
            elseif clip then
                pcall(function() clip:Destroy() end)
            end
        end)
    end)
    if not ok then U.log("[NOCLIP] module lỗi: " .. tostring(err)) end
end)() end


-- ===== v5.5: FARM page order (Farm first, like BananaHub) =====
do (function()
    local blocks = {"farm quái", "auto raid", "auto weapon hunt", "random fruit", "nhặt", "di chuyển"}
    local first = {"auto farm level", "auto farm (đánh quái", "vũ khí cầm khi cày", "bring mob", "bay trên đầu quái",
        "cao trên đầu quái", "cầm trái", "xem quest hiện tại", "dạy: nhận quest", "bán kính farm", "tốc độ đánh"}
    local page = UI.pages.FARM
    local bi, idx = 0, 0
    for _, r in ipairs(UI.rows) do
        if r.page == page then
            if r.kind == "section" then
                bi = #blocks + 1
                for i, key in ipairs(blocks) do
                    if string.find(r.text, key, 1, true) then bi = i break end
                end
                idx = 0
            end
            idx = idx + 1
            local pri = 500
            if bi == 1 then
                for i, key in ipairs(first) do
                    if string.find(r.text, key, 1, true) then pri = i break end
                end
            end
            pcall(function() r.row.LayoutOrder = bi * 10000 + (r.kind == "section" and 0 or pri * 10 + idx) end)
        end
    end
end)() end

U.log("[v4.3] Auto Weapon Hunt nap xong — " .. #WEAP.ALL .. " muc tieu (13 style / 4 sword / 11 gun). Bat: S.WeaponHunt = true")

-- ===== v5.10: cụm chức năng Banana (Melee / Mastery / Sea Event / Volcanic / Race / vũ khí + boss) =====
do
    local okM, errM = pcall(function()

        local VU      = game:GetService("VirtualUser")
        local REMOTES = RS:FindFirstChild("Remotes")
        local X       = { on = {} }

        local function comm(...)
            local f = REMOTES and (REMOTES:FindFirstChild("CommF_") or REMOTES:FindFirstChild("CommF"))
            if not f then return nil end
            local args = { ... }
            local unpack = table.unpack or unpack
            local ok, r = pcall(function() return f:InvokeServer(unpack(args)) end)
            if ok then return r end
            return nil
        end

        local function hrp()
            local c = LP.Character
            return c and c:FindFirstChild("HumanoidRootPart")
        end

        local function tp(pos, up)
            local r = hrp()
            if not r then return false end
            local target = Vector3.new(pos.X, pos.Y + (up or 6), pos.Z)
            local ok = pcall(function() CMB.setCF(CFrame.new(target)) end)
            if not ok then pcall(function() r.CFrame = CFrame.new(target) end) end
            task.wait(0.12)
            r = hrp()
            if r and (r.Position - target).Magnitude > 60 and T and T.goPos then
                pcall(T.goPos, target, 8)
            end
            return true
        end

        local function tpCF(cf, up)
            if not cf then return false end
            return tp(cf.Position, up)
        end

        local function swing()
            pcall(CMB.attack)
            pcall(function()
                VU:CaptureController()
                VU:Button1Down(Vector2.new(1280, 672))
            end)
        end

        local function scanTool(pred)
            local function scan(p)
                if not p then return nil end
                for _, t in ipairs(p:GetChildren()) do
                    if t:IsA("Tool") and pred(t) then return t end
                end
            end
            return scan(LP.Character) or scan(LP:FindFirstChild("Backpack"))
        end

        local function hasTool(name)
            if not name then return false end
            local q = string.lower(tostring(name))
            return scanTool(function(t) return string.find(string.lower(t.Name), q, 1, true) ~= nil end) ~= nil
        end

        local function equipTool(name)
            if not name then return false end
            local q = string.lower(tostring(name))
            local t = scanTool(function(x) return string.find(string.lower(x.Name), q, 1, true) ~= nil end)
            if t and LP.Character then
                pcall(function() t.Parent = LP.Character end)
                return true
            end
            return false
        end

        -- tìm model/part theo tên: quét WS.Enemies, WS.NPCs rồi tới WS.Map
        local function findNamed(names)
            names = names or {}
            local r = hrp()
            local function match(n)
                local s = string.lower(tostring(n))
                for _, q in ipairs(names) do
                    if string.find(s, string.lower(q), 1, true) then return true end
                end
                return false
            end
            local containers = { WS:FindFirstChild("Enemies"), WS:FindFirstChild("NPCs") }
            for _, c in ipairs(containers) do
                if c then
                    for _, m in ipairs(c:GetChildren()) do
                        if match(m.Name) then return m end
                    end
                end
            end
            local mapRoot = WS:FindFirstChild("Map") or WS
            for _, d in ipairs(mapRoot:GetDescendants()) do
                if match(d.Name) and (d:IsA("BasePart") or d:IsA("Model")) then return d end
            end
            return nil
        end

        local function findMob(names)
            names = names or {}
            local r = hrp()
            if not r then return nil end
            local best, bd = nil, math.huge
            for _, key in ipairs({ "Enemies", "NPCs" }) do
                local cont = WS:FindFirstChild(key)
                if cont then
                    for _, m in ipairs(cont:GetChildren()) do
                        local h = m:FindFirstChild("Humanoid")
                        local root = m:FindFirstChild("HumanoidRootPart")
                        if h and root and h.Health > 0 then
                            local match = (#names == 0)
                            if not match then
                                local s = string.lower(tostring(m.Name))
                                for _, q in ipairs(names) do
                                    if string.find(s, string.lower(q), 1, true) then match = true break end
                                end
                            end
                            if match then
                                local d = (root.Position - r.Position).Magnitude
                                if d < bd then best, bd = m, d end
                            end
                        end
                    end
                end
            end
            return best
        end

        -- đánh 1 mục tiêu: hạ xuống trên đầu quái + gom quái + swing
        local function hitMob(m)
            local r = hrp()
            if not r or not m then return false end
            local root = m:FindFirstChild("HumanoidRootPart")
            if not root then return false end
            local d = (root.Position - r.Position).Magnitude
            if d > 900 then tp(root.Position) end
            pcall(T.bringMobs, m, root)
            pcall(T.farmAttack, m, root, r)
            swing()
            return true
        end

        -- vòng cày chung: trả về true nếu có mục tiêu
        local function farmTick(names, radius)
            local m = findMob(names)
            if not m then return false end
            return hitMob(m)
        end

        local function deadOrGone(m)
            if not m or not m.Parent then return true end
            local h = m:FindFirstChild("Humanoid")
            return (not h) or h.Health <= 0
        end

        ---------------------------------------------------------------- UI helpers
        local PF = UI.pages.FARM
        local PS = UI.pages.STACK
        local PU = UI.pages.UTIL

        ------------------------------------------------------------ 1. AUTO GET MELEE
        -- Mỗi mục: buy = chuỗi lệnh CommF_; chain = style phải có trước; mast = mastery cần (để nhắc/cày); sea/islands = nơi mua
        local MELEE = {
            { name = "Black Leg", buy = { { "BuyBlackLeg" } }, price = 150000, sea = 1,
              islands = { "Pirate Village", "Baratie", "Middle Town" }, chain = {}, mast = {} },
            { name = "Electro", buy = { { "BuyElectro" } }, price = 500000, sea = 1,
              islands = { "Sky Island 1", "Sky Island 2", "Sky Island 3" }, chain = {}, mast = {} },
            { name = "Fishman Karate", buy = { { "BuyFishmanKarate" } }, price = 750000, sea = 2,
              islands = { "Under Water Island", "Cursed Ship", "Ice Castle" }, chain = {}, mast = {} },
            { name = "Dragon Claw", buy = { { "BlackbeardReward", "DragonClaw", "1" }, { "BlackbeardReward", "DragonClaw", "2" } },
              price = 1500, cur = "frag", sea = 1, islands = { "Pirate Village", "Dark Area" }, chain = {}, mast = {} },
            { name = "Superhuman", buy = { { "BuySuperhuman" } }, price = 3000000, sea = 2,
              islands = { "Green Zone", "Factory", "Colossuim" }, chain = { "Black Leg", "Electro", "Fishman Karate" },
              mast = { { "Black Leg", 300 }, { "Electro", 300 }, { "Fishman Karate", 300 } } },
            { name = "Death Step", buy = { { "BuyDeathStep" } }, price = 2500000, sea = 2,
              islands = { "Ice Castle", "Punk Hazard" }, chain = { "Black Leg" }, mast = {} },
            { name = "Sharkman Karate", buy = { { "BuySharkmanKarate", true }, { "BuySharkmanKarate" } }, price = 2500000, sea = 2,
              islands = { "Under Water Island", "Cursed Ship" }, chain = { "Fishman Karate" }, mast = {} },
            { name = "Electric Claw", buy = { { "BuyElectricClaw" } }, price = 3000000, sea = 3,
              islands = { "Floating Turtle", "Great Tree" }, chain = { "Electro" }, mast = { { "Electro", 500 } } },
            { name = "Dragon Talon", buy = { { "BuyDragonTalon" } }, price = 5000000, sea = 3,
              islands = { "Great Tree", "Floating Turtle" }, chain = { "Dragon Claw" }, mast = {} },
            { name = "Godhuman", buy = { { "BuyGodhuman" } }, price = 5000000, sea = 3,
              islands = { "Great Tree", "Floating Turtle" },
              chain = { "Superhuman", "Death Step", "Sharkman Karate", "Electric Claw", "Dragon Talon" },
              mast = { { "Superhuman", 400 }, { "Death Step", 400 }, { "Sharkman Karate", 400 }, { "Electric Claw", 400 }, { "Dragon Talon", 400 } } },
            { name = "Sanguine Art", buy = { { "BuySanguineArt", true }, { "BuySanguineArt" } }, price = 3500000, sea = 3,
              islands = { "Haunted Castle", "Haunted" }, chain = { "Godhuman" }, mast = { { "Godhuman", 400 } } },
        }
        local meleePick = MELEE[1]
        local MB = { lastBuy = {}, lastTp = 0, done = false }
        X.meleeGrind = true

        local function meleeByName(n)
            for _, m in ipairs(MELEE) do if m.name == n then return m end end
            return nil
        end

        local function beliValue()
            local ls = LP:FindFirstChild("leaderstats")
            if ls then
                for _, v in ipairs(ls:GetChildren()) do
                    if v.Name == "Beli" or v.Name == "Money" then
                        local ok, n = pcall(function() return v.Value end)
                        if ok and type(n) == "number" then return n end
                    end
                end
            end
            local d = LP:FindFirstChild("Data")
            local b = d and (d:FindFirstChild("Beli") or d:FindFirstChild("Money"))
            if b and type(b.Value) == "number" then return b.Value end
            return nil
        end

        local function fragValue()
            local d = LP:FindFirstChild("Data")
            for _, src in ipairs({ LP:FindFirstChild("leaderstats"), d, LP }) do
                local f = src and src:FindFirstChild("Fragments")
                if f and type(f.Value) == "number" then return f.Value end
            end
            return nil
        end

        local function masteryOf(styleName)
            local q = string.lower(tostring(styleName))
            local tool = scanTool(function(t) return string.find(string.lower(t.Name), q, 1, true) ~= nil end)
            if not tool then return nil end
            for _, d in ipairs(tool:GetDescendants()) do
                if (d:IsA("NumberValue") or d:IsA("IntValue")) and (d.Name == "Level" or d.Name == "Mastery") then
                    return d.Value
                end
            end
            return nil
        end

        local function curSea()
            local map = WS:FindFirstChild("Map") or WS
            local probes = { "Pirate Village", "WindMill", "Magma Village", "Frist Spot", "Green Zone", "Cursed Ship", "Port Town", "Great Tree", "Hydra Island", "Floating Turtle" }
            local s1 = { ["Pirate Village"] = true, ["WindMill"] = true, ["Magma Village"] = true }
            local s2 = { ["Frist Spot"] = true, ["Green Zone"] = true, ["Cursed Ship"] = true }
            for _, p in ipairs(probes) do
                local ok, f = pcall(function() return map:FindFirstChild(p, true) end)
                if ok and f then
                    if s1[p] then return 1 end
                    if s2[p] then return 2 end
                    return 3
                end
            end
            return nil
        end

        local function gotoSea(n, label)
            if curSea() == n then return true end
            local cmd = ({ [1] = "TravelMain", [2] = "TravelDressrosa", [3] = "TravelZou" })[n]
            if not cmd then return false end
            U.logEvery("meleeSea", 10, "[MELEE] " .. tostring(label) .. ": sang biển " .. tostring(n) .. " (" .. cmd .. ")")
            comm(cmd)
            return false
        end

        local function gotoIsland(e)
            if os.clock() - (MB.lastTp or 0) < 4 then return false end
            MB.lastTp = os.clock()
            for _, nm in ipairs(e.islands or {}) do
                local p = findNamed({ nm })
                if p and p:IsA("BasePart") then
                    tp(p.Position)
                    U.logEvery("meleeIsl", 10, "[MELEE] bay tới " .. nm .. " để mua " .. e.name)
                    return true
                end
            end
            U.logEvery("meleeIsl", 15, "[MELEE] không thấy đảo của " .. e.name .. " trong map — thử lại")
            return false
        end

        local function grindMastery(style)
            if not equipTool(style) then
                U.logEvery("meleeMast", 15, "[MELEE] không thấy tool " .. style .. " trong túi để cày mastery")
                return
            end
            local m = findMob(nil)
            if m then hitMob(m) end
        end

        local function buyEntry(e, depth)
            depth = depth or 1
            if depth > 6 then return end
            if hasTool(e.name) then return end
            for _, req in ipairs(e.chain or {}) do
                if not hasTool(req) then
                    local r = meleeByName(req)
                    if r then
                        U.logEvery("meleePre", 12, "[MELEE] cần " .. req .. " trước khi lấy " .. e.name .. " → tự lấy " .. req)
                        return buyEntry(r, depth + 1)
                    end
                end
            end
            for _, mq in ipairs(e.mast or {}) do
                local cur = masteryOf(mq[1])
                if cur and cur < mq[2] then
                    if X.meleeGrind then
                        U.logEvery("meleeMast", 12, "[MELEE] " .. mq[1] .. " mastery " .. tostring(cur) .. "/" .. tostring(mq[2]) .. " → cày mastery")
                        grindMastery(mq[1])
                    else
                        U.logEvery("meleeMast", 12, "[MELEE] " .. mq[1] .. " mastery " .. tostring(cur) .. "/" .. tostring(mq[2]) .. " (thiếu, bật 'Tự cày mastery thiếu')")
                    end
                    return
                end
            end
            local need = e.price or 0
            local have = (e.cur == "frag") and fragValue() or beliValue()
            if have and need > 0 and have < need then
                U.logEvery("meleeMoney", 12, "[MELEE] có thể thiếu " .. (e.cur == "frag" and "fragment" or "Beli") .. ": " .. tostring(have) .. "/" .. tostring(need) .. " — vẫn thử mua")
            end
            if e.sea and curSea() and curSea() ~= e.sea then
                gotoSea(e.sea, e.name)
                return
            end
            local now = os.clock()
            if now - (MB.lastBuy[e.name] or 0) < 3 then
                gotoIsland(e)
                return
            end
            MB.lastBuy[e.name] = now
            for _, args in ipairs(e.buy) do
                local res = comm(table.unpack(args))
                U.log("[MELEE] " .. e.name .. " ← CommF(" .. table.concat(args, ", ") .. ") → " .. tostring(res))
                task.wait(0.4)
                if hasTool(e.name) then break end
            end
            if hasTool(e.name) then
                U.log("[MELEE] XONG: đã có " .. e.name)
                MB.done = true
            else
                gotoIsland(e)
            end
        end

        addSection(PF, "Auto Get Melee · Farm Mastery (Banana)")
        local meleeNames = {}
        for _, m in ipairs(MELEE) do meleeNames[#meleeNames + 1] = m.name end

        addDropdown(PF, "Chọn melee muốn lấy (tự làm chuỗi)", meleeNames, MELEE[1].name, function(v)
            local m = meleeByName(v)
            if m then
                meleePick = m
                MB.done = false
                U.log("[MELEE] đã chọn: " .. m.name)
            end
        end, "Chọn xong bật toggle 'Auto Get Melee' — bot tự lấy style phải có trước, cày mastery thiếu, đổi biển rồi mua")

        addToggle(PF, "Auto Get Melee (lấy đúng melee đã chọn)", false, function(v)
            X.on.melee = v
            if v then
                if not meleePick then meleePick = MELEE[1] end
                MB.done = false
                U.log("[MELEE] bắt đầu: " .. meleePick.name)
            end
        end, "Tự làm chuỗi: style phải có trước → mastery → biển → đảo → CommF_ mua")

        addToggle(PF, "Tự cày mastery thiếu (cho chuỗi melee)", true, function(v) X.meleeGrind = v end,
            "Thiếu mastery của style phải có trước thì tự cầm style đó đi đánh quái")

        addButton(PF, "Kiểm tra melee đã chọn", function()
            local en = meleePick
            if not en then U.log("[MELEE] chưa chọn melee") return end
            U.log("[MELEE] mục tiêu: " .. en.name .. " · đã có: " .. tostring(hasTool(en.name)))
            for _, r in ipairs(en.chain or {}) do
                U.log("[MELEE]   cần trước: " .. r .. " → " .. (hasTool(r) and "đã có" or "CHƯA CÓ"))
            end
            for _, mq in ipairs(en.mast or {}) do
                U.log("[MELEE]   mastery " .. mq[1] .. ": " .. tostring(masteryOf(mq[1])) .. "/" .. tostring(mq[2]))
            end
            U.log("[MELEE]   Beli: " .. tostring(beliValue()) .. " · Fragment: " .. tostring(fragValue()) .. " · biển hiện tại: " .. tostring(curSea()))
        end, "In ra: cần những style nào trước, mastery còn thiếu, tiền, biển đang ở")

        addToggle(PF, "Farm Mastery", false, function(v) X.on.mastery = v end, "Đánh quái liên tục bằng vũ khí đang cầm để lên mastery")
        addDropdown(PF, "Vũ khí cày mastery", { "Đang cầm", "Melee", "Sword", "Gun", "Blox Fruit" }, "Đang cầm", function(v)
            X.masteryKind = v
        end)

        ------------------------------------------------------------ 2. SEA EVENT
        addSection(PS, "Sea Event · Volcanic (Banana)")
        addToggle(PS, "Auto Sea Event", false, function(v)
            X.on.sea = v
            if v and comm then pcall(function() comm("requestBoat") end) end
        end, "Đánh Sea Beast / tàu hải tặc, tự xin thuyền nếu chưa có")

        addToggle(PS, "Destroy Lava (Prehistoric Island)", false, function(v)
            X.on.lava = v
        end, "Bật: tự xoá Lava quanh đảo Prehistoric")
        addButton(PS, "Craft Volcanic Magnet", function()
            comm("CraftItem", "Craft", "Volcanic Magnet")
            U.log("[VOLCANIC] đã gửi CraftItem Volcanic Magnet")
        end)
        addToggle(PS, "Auto Volcanic Event", false, function(v)
            X.on.volc = v
            if v then
                local isl = findNamed({ "Prehistoric" })
                if isl and isl:IsA("BasePart") then tp(isl.Position) end
            end
        end, "Bay tới Prehistoric Island rồi đánh quái sự kiện")

        ------------------------------------------------------------ 3. RACE V2/V3/V4
        addSection(PS, "Race V2 / V3 / V4")
        addToggle(PS, "Auto Race V2 (Alchemist)", false, function(v)
            X.on.race2 = v
        end, "Tới NPC Alchemist, kiểm tra Evolved rồi nâng cấp")
        addToggle(PS, "Auto Race V3", false, function(v) X.on.race3 = v end, "Tới NPC nâng race V3 nếu có trong map")
        addToggle(PS, "Auto Race V4 (Temple)", false, function(v) X.on.race4 = v end, "Tới Temple of Time, tự bấm cổng trial")

        ------------------------------------------------------------ 4. VŨ KHÍ: CDK / YAMA / TUSHITA / SABER / SKULL GUITAR
        addSection(PS, "Vũ khí: CDK · Yama · Tushita · Saber · Skull Guitar")
        addToggle(PS, "Auto Skull Guitar", false, function(v) X.on.guitar = v end, "Tự làm puzzle Haunted Castle để lấy Skull Guitar")
        addToggle(PS, "Auto Tushita (gravestone Sea 3)", false, function(v) X.on.tushita = v end, "Tới mộ đá Sea 3, bấm gravestoneEvent")
        addButton(PS, "Tới chỗ Yama", function()
            local n = findNamed({ "Hydra", "Yama" })
            if n and n:IsA("BasePart") then tp(n.Position) else U.log("[YAMA] không thấy mốc trong map — dùng Teleport Island tới Hydra") end
        end)
        addButton(PS, "Tới chỗ Saber (Thunder God)", function()
            local n = findNamed({ "Thunder God", "Trial" })
            if n and n:IsA("BasePart") then tp(n.Position) else U.log("[SABER] không thấy mốc — dùng Teleport Island tới Jungle") end
        end)
        addButton(PS, "Kiểm tra điều kiện CDK", function()
            local a, b = hasTool("Tushita"), hasTool("Yama")
            U.log("[CDK] Tushita=" .. tostring(a) .. " Yama=" .. tostring(b) .. (a and b and " → đủ điều kiện, tới Hydra làm quest CDK" or " → còn thiếu"))
        end)

        ------------------------------------------------------------ 5. HAKI PAD + PRAY + TRY LUCK
        addSection(PS, "Touch Pad Haki · Pray · Try Luck")
        addToggle(PS, "Auto Touch Pad Haki", false, function(v) X.on.pad = v end, "Tự chạm các Haki Pad trong map")
        addToggle(PS, "Auto Pray (Sea 3)", false, function(v) X.on.pray = v end, "Tới mộ đá Sea 3 và bấm Pray")
        addToggle(PS, "Auto Try Luck", false, function(v) X.on.luck = v end, "Bấm Try Luck tại mộ đá Sea 3")

        ------------------------------------------------------------ 6. BOSS CLUSTER
        addSection(PS, "Boss: Elite Hunter · Rip Indra · Soul Reaper · Dough King · Darkbeard")
        local BOSS = {
            { key = "elite",  label = "Auto Elite Hunter",   names = { "Elite Hunter" },  npc = { "Elite Hunter" },  hop = true },
            { key = "indra",  label = "Auto Rip Indra (Sea 3)", names = { "rip_indra", "Rip Indra" }, npc = { "rip_indra True Form", "rip_indra" } },
            { key = "reaper", label = "Auto Soul Reaper",    names = { "Soul Reaper", "Cursed Captain" }, npc = { "SoulReaper", "Soul Reaper" } },
            { key = "dough",  label = "Auto Dough King",     names = { "Dough King", "Cake Queen" }, npc = { "Dough King" } },
            { key = "dark",   label = "Auto Darkbeard",      names = { "Darkbeard" }, npc = { "Darkbeard" }, summon = "Darkbeard" },
        }
        X.boss = {}
        for _, b in ipairs(BOSS) do
            addToggle(PS, b.label, false, function(v) X.boss[b.key] = v end, "Tự tìm / triệu hồi rồi đánh boss")
        end
        addToggle(PS, "Hop server khi không có boss (Elite Hunter)", false, function(v) X.on.bosshop = v end,
            "Chỉ dùng cho Elite Hunter: không thấy boss sau 20s thì hop")

        addSection(PS, "Teleport tới vật phẩm · Teleport Island")
        addButton(PS, "Tới quả đang rơi gần nhất", function()
            local f = findNamed({ "Fruit" })
            if f and f:IsA("BasePart") then tp(f.Position) else U.log("[FRUIT] không thấy quả nào trong map") end
        end)

        ------------------------------------------------------------ 7. VÒNG CHẠY
        local function stepMelee()
            if not meleePick then return end
            if hasTool(meleePick.name) then
                if not MB.done then
                    MB.done = true
                    U.log("[MELEE] hoàn tất: đã có " .. meleePick.name .. " (có thể tắt toggle)")
                end
                return
            end
            local okB, errB = pcall(buyEntry, meleePick, 1)
            if not okB then U.logEvery("meleeErr", 8, "[MELEE] lỗi: " .. tostring(errB)) end
        end

        local function stepMastery()
            local kind = X.masteryKind or "Đang cầm"
            if kind ~= "Đang cầm" then pcall(CMB.equipType, kind) end
            farmTick(nil)
        end

        local function stepSea()
            if not X.haveBoat then
                local boats = WS:FindFirstChild("Boats")
                if not boats or #boats:GetChildren() == 0 then comm("requestBoat") end
                X.haveBoat = (boats and #boats:GetChildren() > 0) or false
            end
            local beat = findMob({ "Sea Beast", "SeaBeast", "Fishman", "Pirate", "Shark" })
            if beat then
                hitMob(beat)
            else
                local beastHolder = WS:FindFirstChild("Sea Beasts")
                local b = beastHolder and beastHolder:GetChildren()[1]
                if b and b:FindFirstChild("HumanoidRootPart") then
                    tp(b.HumanoidRootPart.Position)
                    pcall(function() b.HumanoidRootPart.Size = Vector3.new(50, 50, 50) end)
                    swing()
                end
            end
        end

        local function cd(key, gap)
            local t = os.clock()
            if X[key] and t - X[key] < gap then return false end
            X[key] = t
            return true
        end

        local function stepLava()
            if not cd("cdLava", 3) then return end
            local n = 0
            for _, root in ipairs({ WS, RS }) do
                for _, d in ipairs(root:GetDescendants()) do
                    if d.Name == "Lava" then
                        pcall(function() d:Destroy() end)
                        n = n + 1
                    end
                end
            end
            U.logEvery("lava", 10, "[VOLCANIC] đã dọn " .. n .. " khối Lava (toggle vẫn bật)")
        end

        local function stepVolc()
            local m = findMob(nil)
            if m then hitMob(m) end
        end

        local function npcInteract(nameList)
            local npc = findNamed(nameList)
            if not npc then return false end
            local pos = npc:IsA("BasePart") and npc.Position or (npc:FindFirstChild("HumanoidRootPart") and npc.HumanoidRootPart.Position)
            if pos then tp(pos) end
            task.wait(0.2)
            local p = npc:IsA("BasePart") and npc or (npc:FindFirstChild("HumanoidRootPart"))
            if p then
                for _, d in ipairs(npc:GetDescendants()) do
                    if d:IsA("ProximityPrompt") then pcall(function() fireproximityprompt(d) end) end
                    if d:IsA("ClickDetector") then pcall(function() fireclickdetector(d) end) end
                end
            end
            return true
        end

        local function stepRace()
            local raceData = LP:FindFirstChild("Data") and LP.Data:FindFirstChild("Race")
            local evolved = raceData and raceData:FindFirstChild("Evolved") ~= nil
            if X.on.race2 and not evolved then
                if npcInteract({ "Alchemist" }) then comm("Alchemist") end
            end
            if X.on.race3 then npcInteract({ "Ancient Monk", "Race Master", "Trial Master" }) end
            if X.on.race4 then
                local gate = findNamed({ "Trial", "Temple" })
                if gate and gate:IsA("BasePart") then
                    tp(gate.Position)
                    pcall(function() fireproximityprompt(gate:FindFirstChildOfClass("ProximityPrompt")) end)
                end
            end
        end

        local function stepGuitar()
            if hasTool("Skull Guitar") then
                U.logEvery("gtr", 30, "[GUITAR] đã có Skull Guitar")
                return
            end
            local r = hrp()
            if not r then return end
            local targetPos = Vector3.new(-9681.458, 6.139, 6341.372)
            if (targetPos - r.Position).Magnitude > 5000 then
                tp(targetPos)
                return
            end
            local npcs = WS:FindFirstChild("NPCs")
            local machine = npcs and npcs:FindFirstChild("Skeleton Machine")
            if machine then
                comm("soulGuitarBuy", true)
                return
            end
            local map = WS:FindFirstChild("Map")
            local castle = map and map:FindFirstChild("Haunted Castle")
            if not castle then
                U.logEvery("gtr", 10, "[GUITAR] chưa tới Haunted Castle")
                tp(targetPos)
                return
            end
            local c1 = castle:FindFirstChild("Candle1")
            if c1 and c1.Transparency == 0 then
                local placard1 = castle:FindFirstChild("Placard1")
                if placard1 and placard1:FindFirstChild("Left") then
                    tp(Vector3.new(-8762.691, 176.847, 6171.308))
                    task.wait(0.6)
                    for i = 7, 1, -1 do
                        local pl = castle:FindFirstChild("Placard" .. i)
                        local left = pl and pl:FindFirstChild("Left")
                        local cd = left and left:FindFirstChild("ClickDetector")
                        if cd then pcall(function() fireclickdetector(cd) end) end
                        task.wait(0.4)
                    end
                end
                return
            end
            local tablet = castle:FindFirstChild("Tablet")
            if tablet then
                local lab = castle:FindFirstChild("Lab Puzzle")
                local floor = lab and (lab:FindFirstChild("ColorFloor") or lab)
                local model = floor and floor:FindFirstChild("Model")
                if model and model:FindFirstChild("Part1") then
                    tp(Vector3.new(-9553.599, 65.623, 6041.588))
                    task.wait(0.6)
                    local seq = { 3, 4, 4, 4, 6, 6, 8, 10, 10, 10 }
                    for _, num in ipairs(seq) do
                        local part = model:FindFirstChild("Part" .. num)
                        local cd = part and part:FindFirstChild("ClickDetector")
                        if part then tp(part.Position) end
                        task.wait(0.5)
                        if cd then pcall(function() fireclickdetector(cd) end) end
                        task.wait(0.3)
                    end
                end
                return
            end
            local ghost = npcs and npcs:FindFirstChild("Ghost")
            if ghost then comm("GuitarPuzzleProgress", true) end
            local z = findMob({ "Living Zombie" })
            if z then
                hitMob(z)
                tp(Vector3.new(-10160.787, 138.662, 5955.031))
            else
                tp(Vector3.new(-10160.787, 138.662, 5955.031))
            end
        end

        local function stepTushita()
            tp(Vector3.new(-8653.206, 140.985, 6160.033))
            task.wait(0.4)
            local n = findNamed({ "Gravestone", "Grave" })
            if n then
                for _, d in ipairs(n:GetDescendants()) do
                    if d:IsA("ProximityPrompt") then pcall(function() fireproximityprompt(d) end) end
                    if d:IsA("ClickDetector") then pcall(function() fireclickdetector(d) end) end
                end
            end
            comm("gravestoneEvent", 1)
        end

        local function stepPad()
            local map = WS:FindFirstChild("Map") or WS
            local r = hrp()
            if not r then return end
            for _, d in ipairs(map:GetDescendants()) do
                if d:IsA("BasePart") and string.find(string.lower(d.Name), "pad", 1, true) then
                    if (d.Position - r.Position).Magnitude < 400 then
                        local p = d:FindFirstChildOfClass("ProximityPrompt")
                        if p then pcall(function() fireproximityprompt(p) end)
                        else pcall(function() r.CFrame = CFrame.new(d.Position + Vector3.new(0, 3, 0)) end) end
                        task.wait(0.1)
                    end
                end
            end
        end

        local function stepPray(kind)
            tp(Vector3.new(-8653.206, 140.985, 6160.033))
            task.wait(0.3)
            comm("gravestoneEvent", kind)
        end

        local function stepBosses()
            for _, b in ipairs(BOSS) do
                if X.boss[b.key] then
                    local m = findMob(b.names)
                    if m then
                        hitMob(m)
                    else
                        local npc = npcInteract(b.npc)
                        if b.summon then comm(b.summon) end
                        if not npc and b.hop and X.on.bosshop then
                            X.hopAt = X.hopAt or os.clock()
                            if os.clock() - X.hopAt > 20 then
                                X.hopAt = os.clock()
                                U.log("[BOSS] không có " .. b.names[1] .. " → hop server")
                                pcall(MISC.hop)
                            end
                        end
                    end
                end
            end
        end

        -- vòng chạy chính
        task.spawn(function()
            while Running do
                local okS, errS = pcall(function()
                    if X.on.melee   then stepMelee() end
                    if X.on.mastery then stepMastery() end
                    if X.on.sea     then stepSea() end
                    if X.on.lava    then stepLava() end
                    if X.on.volc    then stepVolc() end
                    if X.on.race2 or X.on.race3 or X.on.race4 then stepRace() end
                    if X.on.guitar  then stepGuitar() end
                    if X.on.tushita then stepTushita() end
                    if X.on.pad     then stepPad() end
                    if X.on.pray    then stepPray(1) end
                    if X.on.luck    then stepPray(2) end
                    stepBosses()
                end)
                if not okS then U.logEvery("x510", 10, "[v5.10] lỗi vòng chạy: " .. tostring(errS)) end
                task.wait(0.2)
            end
        end)

        U.log("[v5.10] đã nạp cụm Banana: Melee · Mastery · Sea Event · Volcanic · Race · Vũ khí · Boss")
    end)
    if not okM then
        U.log("[v5.10] module lỗi: " .. tostring(errM))
    end
end

-- ===== v5.13: Shop · Haki Color · Trade Bone · Legendary Sword · Sniper Shop · Set Spawn · Spin Position (port từ BananaHub) =====
-- Lệnh gửi lên server giữ đúng như BananaHub (CommF_:InvokeServer ...). Kết quả trả về của server KHÔNG được đọc,
-- nên nút chỉ báo "đã gửi lệnh", không báo "mua thành công".
do
    local okM, errM = pcall(function()
        local P = UI.pages.UTIL
        local X = { on = {}, last = {} }

        local function sea()
            return tonumber(string.match(tostring(SeaName or ""), "(%d)")) or 0
        end

        local function comm(...)
            if not CommF then return false, "không tìm thấy remote CommF_" end
            local args = table.pack(...)
            local ok, res = pcall(function() return CommF:InvokeServer(table.unpack(args, 1, args.n)) end)
            return ok, res
        end

        local busy = {}
        local function once(key, fn)
            return function()
                if busy[key] then return end
                busy[key] = true
                local ok, err = pcall(fn)
                busy[key] = false
                if not ok then U.log("[SHOP] " .. key .. " lỗi: " .. tostring(err)) end
                UI.toast("Đã gửi lệnh: " .. key)
            end
        end

        local function bi(label, en, vi) UI.BI[label] = { en, vi } end

        -- ---------- Fighting Shop ----------
        addSection(P, "Fighting Shop")
        local fighting = {
            { "Black Leg",       "Mua võ Black Leg",       { "BuyBlackLeg" } },
            { "Fishman Karate",  "Mua võ Fishman Karate",  { "BuyFishmanKarate" } },
            { "Electro",         "Mua võ Electro",         { "BuyElectro" } },
            { "Dragon Breath",   "Mua võ Dragon Breath",   { "BlackbeardReward", "DragonClaw", "1" }, { "BlackbeardReward", "DragonClaw", "2" } },
            { "SuperHuman",      "Mua võ SuperHuman",      { "BuySuperhuman" } },
            { "Death Step",      "Mua võ Death Step",      { "BuyDeathStep" } },
            { "Sharkman Karate", "Mua võ Sharkman Karate", { "BuySharkmanKarate", true }, { "BuySharkmanKarate" } },
            { "Electric Claw",   "Mua võ Electric Claw",   { "BuyElectricClaw" } },
            { "Dragon Talon",    "Mua võ Dragon Talon",    { "BuyDragonTalon" } },
            { "God Human",       "Mua võ God Human",       { "BuyGodhuman" } },
            { "Sanguine Art",    "Mua võ Sanguine Art",    { "BuySanguineArt", true }, { "BuySanguineArt" } },
        }
        for _, e in ipairs(fighting) do
            local label = e[1] .. " "              -- khoảng trắng cuối để không trùng khoá với mục khác
            bi(label, e[1], e[2] .. " (gửi lệnh mua tới NPC)")
            addButton(P, label, once(e[1], function()
                for i = 3, #e do
                    local ok = comm(table.unpack(e[i]))
                    if not ok then return end
                    if i < #e then task.wait(0.2) end
                end
            end))
        end

        -- ---------- Abilities Shop ----------
        addSection(P, "Abilities Shop")
        local abil = {
            { "Skyjump [ $10,000 Beli ]",         "Skyjump",       "Mua nhảy trên không Geppo, 10.000 Beli",     { "BuyHaki", "Geppo" } },
            { "Buso Haki [ $25,000 Beli ]",       "Buso Haki",     "Mua Haki vũ trang, 25.000 Beli",             { "BuyHaki", "Buso" } },
            { "Observation haki [ $750,000 Beli ]", "Observation Haki", "Mua Haki quan sát, 750.000 Beli",       { "KenTalk", "Buy" } },
            { "Soru [ $100,000 Beli ]",           "Soru",          "Mua chiêu lướt Soru, 100.000 Beli",          { "BuyHaki", "Soru" } },
        }
        for _, e in ipairs(abil) do
            bi(e[1], e[2], e[3])
            addButton(P, e[1], once(e[2], function() comm(table.unpack(e[4])) end))
        end

        -- ---------- Misc Shop ----------
        addSection(P, "Misc Shop")
        bi("Buy Refund Stat (2500F)", "Refund Stats (2500F)", "Đặt lại điểm chỉ số, tốn 2500 Fragment")
        addButton(P, "Buy Refund Stat (2500F)", once("Refund Stat", function()
            comm("BlackbeardReward", "Refund", "1")
            comm("BlackbeardReward", "Refund", "2")
        end))
        bi("Buy Reroll Race (3000F)", "Reroll Race (3000F)", "Đổi ngẫu nhiên chủng tộc, tốn 3000 Fragment")
        addButton(P, "Buy Reroll Race (3000F)", once("Reroll Race", function()
            comm("BlackbeardReward", "Reroll", "1")
            comm("BlackbeardReward", "Reroll", "2")
        end))
        bi("Buy Ghoul Race", "Ghoul Race", "Đổi sang chủng tộc Ghoul (cần Ectoplasm)")
        addButton(P, "Buy Ghoul Race", once("Ghoul Race", function()
            comm("Ectoplasm", "BuyCheck", 4)
            task.wait(0.5)
            comm("Ectoplasm", "Change", 4)
        end))
        bi("Buy Cyborg Race (2500F)", "Cyborg Race (2500F)", "Đổi sang chủng tộc Cyborg, tốn 2500 Fragment")
        addButton(P, "Buy Cyborg Race (2500F)", once("Cyborg Race", function()
            comm("CyborgTrainer", "Buy")
            task.wait(0.5)
        end))

        -- ---------- Auto buy ----------
        addSection(P, "Auto Buy")
        bi("Auto Buy Haki Color", "Auto Buy Haki Color", "Mỗi 2 giây hỏi mua màu Haki ở Color Dealer")
        addToggle(P, "Auto Buy Haki Color", false, function(v) X.on.color = v end)
        bi("Auto Trade Bone", "Auto Trade Bone", "Đổi Bone lấy vật phẩm ở Death King (chỉ Sea 3)")
        addToggle(P, "Auto Trade Bone", false, function(v)
            X.on.bone = v
            if v and sea() ~= 3 then U.log("[SHOP] Auto Trade Bone chỉ chạy ở Sea 3 (đang: " .. tostring(SeaName) .. ")") end
        end)
        bi("Auto Buy Legendary Sword", "Auto Buy Legendary Sword", "Mỗi 2 giây hỏi mua kiếm huyền thoại (chỉ Sea 2)")
        addToggle(P, "Auto Buy Legendary Sword", false, function(v)
            X.on.lsword = v
            if v and sea() ~= 2 then U.log("[SHOP] Auto Buy Legendary Sword chỉ chạy ở Sea 2 (đang: " .. tostring(SeaName) .. ")") end
        end)
        bi("Auto Set Spawn Point", "Auto Set Spawn Point", "Bật là đặt điểm hồi sinh tại chỗ đang đứng (gửi 1 lần)")
        addToggle(P, "Auto Set Spawn Point", false, function(v)
            if v then comm("SetSpawnPoint"); UI.toast("Đã gửi lệnh: SetSpawnPoint") end
        end)

        -- ---------- Blox Fruit Sniper Shop ----------
        addSection(P, "Blox Fruit Sniper Shop")
        local FRUITS = {
            "Rocket-Rocket", "Spin-Spin", "Blade-Blade", "Spring-Spring", "Bomb-Bomb", "Smoke-Smoke", "Spike-Spike",
            "Flame-Flame", "Falcon-Falcon", "Ice-Ice", "Sand-Sand", "Dark-Dark", "Diamond-Diamond", "Light-Light",
            "Rubber-Rubber", "Barrier-Barrier", "Ghost-Ghost", "Magma-Magma", "Quake-Quake", "Buddha-Buddha",
            "Love-Love", "Spider-Spider", "Sound-Sound", "Phoenix-Phoenix", "Portal-Portal", "Rumble-Rumble",
            "Pain-Pain", "Blizzard-Blizzard", "Gravity-Gravity", "T-Rex-T-Rex", "Mammoth-Mammoth", "Dough-Dough",
            "Shadow-Shadow", "Venom-Venom", "Gas-Gas", "Control-Control", "Spirit-Spirit", "Leopard-Leopard",
            "Yeti-Yeti", "Kitsune-Kitsune", "Dragon-Dragon",
        }
        X.fruit = FRUITS[1]
        bi("Blox Fruit Sniper Shop", "Sniper Fruit", "Chọn trái muốn canh mua trong shop")
        addDropdown(P, "Blox Fruit Sniper Shop", FRUITS, FRUITS[1], function(v) X.fruit = v end)
        bi("Buy Blox Fruit Sniper Shop", "Auto Buy Sniper Fruit", "Mỗi giây làm mới shop và mua trái đã chọn nếu có")
        addToggle(P, "Buy Blox Fruit Sniper Shop", false, function(v) X.on.sniper = v end)

        -- ---------- Spin Position ----------
        addSection(P, "Farm Tweaks")
        bi("Spin Position", "Spin Position", "Khi cày, vị trí đứng trên đầu quái xoay 4 hướng mỗi 0.1 giây")
        addToggle(P, "Spin Position", false, function(v) S.SpinPos = v end)
        bi("Spin Radius (studs)", "Spin Radius (studs)", "Bán kính xoay, tối đa 12 (lớn hơn sẽ bị bay lại)")
        addNumber(P, "Spin Radius (studs)", 8, function(n) S.SpinRadius = math.clamp(n, 0, 12) end)

        -- ---------- vòng chạy nền ----------
        task.spawn(function()
            while Running do
                local now = os.clock()
                local function due(key, gap)
                    if now - (X.last[key] or -999) >= gap then X.last[key] = now return true end
                    return false
                end
                local okS, errS = pcall(function()
                    if X.on.color and due("color", 2) then comm("ColorsDealer", "2") end
                    if X.on.bone and sea() == 3 and due("bone", 1.5) then comm("Bones", "Buy", 1, 1) end
                    if X.on.lsword and sea() == 2 and due("lsword", 2) then
                        comm("LegendarySwordDealer", "1")
                        comm("LegendarySwordDealer", "2")
                        comm("LegendarySwordDealer", "3")
                    end
                    if X.on.sniper and X.fruit and due("sniper", 1) then
                        comm("GetFruits")
                        comm("PurchaseRawFruit", X.fruit)
                    end
                end)
                if not okS then U.logEvery("x513", 10, "[v5.13] lỗi vòng chạy: " .. tostring(errS)) end
                task.wait(0.25)
            end
        end)

        X.comm = comm
        T.shopX = X
        U.log("[v5.13] đã nạp: Shop · Haki Color · Bone · Legendary Sword · Sniper · Set Spawn · Spin Position")
    end)
    if not okM then U.log("[v5.13] module lỗi: " .. tostring(errM)) end
end

-- ===== v5.13.7: BananaHub Extra Features (Farm Material · Auto Boss · Dojo · Hydra Ember · FireFlower · Race V3/V4 · Reduce Lag · Server Status) =====
do
    local okB, errB = pcall(function()
        local PF = UI.pages.FARM
        local PS = UI.pages.STACK
        local PU = UI.pages.UTIL
        local B = {
            material = "Leather + Scrap Metal",
            boss = nil,
            on = {},
            last = {},
        }

        local function sea()
            return tonumber(string.match(tostring(SeaName or ""), "(%d)")) or 1
        end

        local function bi(label, en, vi) UI.BI[label] = { en, vi } end

        -- ---------- 1. Farm Material (BananaHub MaterialMon) ----------
        local MAT_LIST = {
            "Leather + Scrap Metal", "Angel Wings", "Magma Ore", "Fish Tail",
            "Radioactive Material", "Ectoplasm", "Mystic Droplet", "Vampire Fang",
            "Conjured Cocoa", "Dragon Scale", "Gunpowder", "Mini Tusk",
        }
        local MAT_DATA = {
            [1] = {
                ["Angel Wings"]           = { mobs = { "Shanda", "Royal Squad", "Royal Soldier", "Wysper", "Thunder God" }, pos = Vector3.new(-4698, 845, -1912) },
                ["Leather + Scrap Metal"] = { mobs = { "Brute", "Pirate" }, pos = Vector3.new(-1145, 15, 4350) },
                ["Magma Ore"]             = { mobs = { "Military Soldier", "Military Spy", "Magma Admiral" }, pos = Vector3.new(-5815, 84, 8820) },
                ["Fish Tail"]             = { mobs = { "Fishman Warrior", "Fishman Commando", "Fishman Lord" }, pos = Vector3.new(61123, 19, 1569) },
            },
            [2] = {
                ["Leather + Scrap Metal"] = { mobs = { "Marine Captain" }, pos = Vector3.new(-2010.5, 73.0, -3326.6) },
                ["Magma Ore"]             = { mobs = { "Magma Ninja", "Lava Pirate" }, pos = Vector3.new(-5428, 78, -5959) },
                ["Ectoplasm"]             = { mobs = { "Ship Deckhand", "Ship Engineer", "Ship Steward", "Ship Officer" }, pos = Vector3.new(911.4, 126.0, 33159.5) },
                ["Mystic Droplet"]        = { mobs = { "Water Fighter" }, pos = Vector3.new(-3385, 239, -10542) },
                ["Radioactive Material"]  = { mobs = { "Factory Staff" }, pos = Vector3.new(295, 73, -56) },
                ["Vampire Fang"]          = { mobs = { "Vampire" }, pos = Vector3.new(-6033, 7, -1317) },
            },
            [3] = {
                ["Leather + Scrap Metal"] = { mobs = { "Jungle Pirate", "Forest Pirate" }, pos = Vector3.new(-11975.8, 331.8, -10620.0) },
                ["Fish Tail"]             = { mobs = { "Fishman Raider", "Fishman Captain" }, pos = Vector3.new(-10993, 332, -8940) },
                ["Conjured Cocoa"]        = { mobs = { "Chocolate Bar Battler", "Cocoa Warrior" }, pos = Vector3.new(620.6, 78.9, -12581.4) },
                ["Dragon Scale"]          = { mobs = { "Dragon Crew Warrior" }, pos = Vector3.new(6594, 383, 139) },
                ["Gunpowder"]             = { mobs = { "Pistol Billionaire" }, pos = Vector3.new(-469, 74, 5904) },
                ["Mini Tusk"]             = { mobs = { "Mythological Pirate" }, pos = Vector3.new(-13545, 470, -6917) },
            },
        }

        addSection(PF, "Farm Material (Banana)")
        bi("Select Material (Banana)", "Select Material", "Chọn nguyên liệu cần cày theo Sea hiện tại")
        addDropdown(PF, "Select Material (Banana)", MAT_LIST, MAT_LIST[1], function(v) B.material = v end)
        bi("Farm Material (Banana)", "Farm Material", "Tự bay tới bãi quái rơi nguyên liệu đã chọn và đánh")
        addToggle(PF, "Farm Material (Banana)", false, function(v)
            B.on.mat = v
            if not v then CMB.fly = nil end
        end)

        -- ---------- 2. Auto Kill Boss / All Boss (BananaHub) ----------
        local BOSS_BY_SEA = {
            [1] = { "The Gorilla King", "Bobby", "Yeti", "Mob Leader", "Vice Admiral", "Warden", "Chief Warden", "Swan", "Magma Admiral", "Fishman Lord", "Wysper", "Thunder God", "Cyborg", "Saber Expert" },
            [2] = { "Diamond", "Jeremy", "Fajita", "Don Swan", "Smoke Admiral", "Cursed Captain", "Darkbeard", "Order", "Awakened Ice Admiral", "Tide Keeper" },
            [3] = { "Stone", "Island Empress", "Kilo Admiral", "Captain Elephant", "Beautiful Pirate", "rip_indra True Form", "Longma", "Soul Reaper", "Cake Queen", "Cake Prince", "Dough King" },
        }
        local ALL_BOSSES = {}
        for s = 1, 3 do
            for _, nm in ipairs(BOSS_BY_SEA[s]) do ALL_BOSSES[#ALL_BOSSES + 1] = nm end
        end
        B.boss = BOSS_BY_SEA[sea()] and BOSS_BY_SEA[sea()][1] or ALL_BOSSES[1]

        addSection(PS, "Auto Boss (Banana)")
        bi("Select Boss (Banana)", "Select Boss", "Chọn Boss muốn săn")
        addDropdown(PS, "Select Boss (Banana)", ALL_BOSSES, B.boss, function(v) B.boss = v end)
        bi("Auto Kill Boss (Banana)", "Auto Kill Boss", "Tự tìm, bay tới và đánh Boss đã chọn")
        addToggle(PS, "Auto Kill Boss (Banana)", false, function(v)
            B.on.boss = v
            if not v then CMB.fly = nil end
        end)
        bi("Auto Kill All Boss (Banana)", "Auto Kill All Boss", "Quét và đánh lần lượt mọi Boss đang sống trong Sea")
        addToggle(PS, "Auto Kill All Boss (Banana)", false, function(v)
            B.on.allboss = v
            if not v then CMB.fly = nil end
        end)

        -- ---------- 3. Dragon Dojo · Hydra Ember · FireFlower · Observation (BananaHub) ----------
        addSection(PS, "Dojo · Hydra · FireFlower · Ken (Banana)")
        bi("Teleport To Dragon Dojo", "Teleport To Dragon Dojo", "Dịch chuyển tới Dragon Dojo (Sea 3)")
        addButton(PS, "Teleport To Dragon Dojo", function()
            if CommF then pcall(function() CommF:InvokeServer("requestEntrance", Vector3.new(5661.53, 1013.09, -334.96)) end) end
            T.goPos(Vector3.new(5814.43, 1208.33, 884.58))
        end)
        bi("Auto Quest Dojo Trainer (Sea 3)", "Auto Quest Dojo Trainer", "Tự nhận và trả quest ở Dojo Trainer (Sea 3)")
        addToggle(PS, "Auto Quest Dojo Trainer (Sea 3)", false, function(v) B.on.dojo = v end)
        bi("Auto Upgrade Dragon Talon (Sea 3)", "Auto Upgrade Dragon Talon", "Tới Uzoth nâng cấp Dragon Talon (Sea 3)")
        addToggle(PS, "Auto Upgrade Dragon Talon (Sea 3)", false, function(v) B.on.dtalon = v end)
        bi("Auto Hydra Mob & Ember (Sea 3)", "Auto Hydra Mob & Ember", "Đánh Hydra Enforcer / Venomous Assailant kiếm Ember")
        addToggle(PS, "Auto Hydra Mob & Ember (Sea 3)", false, function(v) B.on.ember = v end)
        bi("Auto Collect FireFlower", "Auto Collect FireFlower", "Bay tới nhặt FireFlower trong map (làm Race V2)")
        addToggle(PS, "Auto Collect FireFlower", false, function(v) B.on.flower = v end)
        bi("Farm Observation (Banana)", "Farm Observation", "Đứng cạnh quái né đòn để cày Haki Quan Sát (Ken)")
        addToggle(PS, "Farm Observation (Banana)", false, function(v) B.on.obs = v end)

        -- ---------- 4. Race V3/V4 · Reduce Lag · Hide Mob · Server Status (BananaHub) ----------
        addSection(PU, "Banana Tweaks & Server Status")
        bi("Auto Turn On Race V3", "Auto Turn On Race V3", "Tự bật kỹ năng Race V3 định kỳ")
        addToggle(PU, "Auto Turn On Race V3", false, function(v)
            B.on.v3 = v
            if v and CommE then pcall(function() CommE:FireServer("ActivateAbility") end) end
        end)
        bi("Auto Turn On Race V4", "Auto Turn On Race V4", "Đủ RaceEnergy sẽ tự bấm phím Y biến hình Race V4")
        addToggle(PU, "Auto Turn On Race V4", false, function(v) B.on.v4 = v end)
        bi("Auto Reduce Lag Farm", "Auto Reduce Lag Farm", "Xoá hiệu ứng thừa trong _WorldOrigin để đỡ lag khi farm")
        addToggle(PU, "Auto Reduce Lag Farm", false, function(v) B.on.lag = v end)
        bi("Hide Mob (ẩn quái)", "Hide Mob", "Làm mờ/ẩn model quái xung quanh để giảm giật")
        addToggle(PU, "Hide Mob (ẩn quái)", false, function(v) B.on.hidemob = v end)
        bi("Check Server Status (Banana)", "Check Server Status", "Kiểm tra trạng thái Mirage, Kitsune, Prehistoric, Frozen, Cake Prince, Full Moon")
        addButton(PU, "Check Server Status (Banana)", function()
            local wo = WS:FindFirstChild("_WorldOrigin")
            local locs = wo and wo:FindFirstChild("Locations")
            local mir = locs and locs:FindFirstChild("Mirage Island") ~= nil
            local kit = locs and locs:FindFirstChild("Kitsune Island") ~= nil
            local pre = locs and locs:FindFirstChild("Prehistoric Island") ~= nil
            local fro = locs and locs:FindFirstChild("Frozen Dimension") ~= nil
            local lgt = game:GetService("Lighting")
            local fm = (lgt:GetAttribute("MoonPhase") == 5) or (string.find(tostring(lgt.Sky and lgt.Sky.MoonTextureId or ""), "9709149431", 1, true) ~= nil)
            local cakeTxt = "?"
            if CommF then
                local okC, resC = pcall(function() return CommF:InvokeServer("CakePrinceSpawner") end)
                if okC and resC then cakeTxt = tostring(resC) end
            end
            U.log(string.format("[STATUS] Mirage=%s | Kitsune=%s | Prehistoric=%s | Frozen=%s | FullMoon=%s | Cake=%s",
                tostring(mir), tostring(kit), tostring(pre), tostring(fro), tostring(fm), cakeTxt))
            UI.toast("Đã in Server Status ra Logs!")
        end)

        -- ---------- Helper: find mob by name list ----------
        local function findMobByNames(names)
            local en = WS:FindFirstChild("Enemies")
            local root = U.hrp()
            if not en or not root then return nil end
            local best, bd
            for _, m in ipairs(en:GetChildren()) do
                local okName = false
                for _, nm in ipairs(names) do
                    if m.Name == nm or string.sub(m.Name, 1, #nm) == nm then okName = true break end
                end
                if okName then
                    local hum, r = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
                    if hum and r and hum.Health > 0 then
                        local d = (r.Position - root.Position).Magnitude
                        if not bd or d < bd then best, bd = m, d end
                    end
                end
            end
            return best
        end

        -- ---------- Background Loop ----------
        task.spawn(function()
            while Running do
                local now = os.clock()
                local root = U.hrp()
                local function due(k, gap)
                    if now - (B.last[k] or -999) >= gap then B.last[k] = now return true end
                    return false
                end

                pcall(function()
                    -- Farm Material
                    if B.on.mat and root then
                        local d = MAT_DATA[sea()] and MAT_DATA[sea()][B.material]
                        if d then
                            local m = findMobByNames(d.mobs)
                            if m then
                                if CMB.fly and CMB.fly.target == T.goAnchor then CMB.fly = nil end
                                T.farmAttack(m, m.HumanoidRootPart, root)
                            else
                                T.goPos(d.pos)
                            end
                        else
                            U.logEvery("bmat0", 10, "[MAT] Nguyên liệu '" .. tostring(B.material) .. "' không có ở Sea " .. tostring(sea()))
                        end
                    end

                    -- Auto Kill Boss
                    if B.on.boss and B.boss and root then
                        local m = findMobByNames({ B.boss })
                        if m then
                            if CMB.fly and CMB.fly.target == T.goAnchor then CMB.fly = nil end
                            T.farmAttack(m, m.HumanoidRootPart, root)
                        else
                            local rsBoss = RS:FindFirstChild(B.boss)
                            local r2 = rsBoss and rsBoss:FindFirstChild("HumanoidRootPart")
                            if r2 then T.goPos(r2.Position) end
                        end
                    end

                    -- Auto Kill All Boss
                    if B.on.allboss and root then
                        local list = BOSS_BY_SEA[sea()] or {}
                        local m = findMobByNames(list)
                        if m then
                            if CMB.fly and CMB.fly.target == T.goAnchor then CMB.fly = nil end
                            T.farmAttack(m, m.HumanoidRootPart, root)
                        else
                            for _, bname in ipairs(list) do
                                local rsBoss = RS:FindFirstChild(bname)
                                local r2 = rsBoss and rsBoss:FindFirstChild("HumanoidRootPart")
                                if r2 then T.goPos(r2.Position) break end
                            end
                        end
                    end

                    -- Auto Quest Dojo Trainer (Sea 3)
                    if B.on.dojo and sea() == 3 and root and due("dojo", 1.2) then
                        local npcPos = Vector3.new(5855.20, 1208.32, 872.71)
                        if T.goPos(npcPos) then
                            local net = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
                            local rf = net and net:FindFirstChild("RF/InteractDragonQuest")
                            if rf then
                                pcall(function() rf:InvokeServer({ NPC = "Dojo Trainer", Command = "ClaimQuest" }) end)
                                pcall(function() rf:InvokeServer({ NPC = "Dojo Trainer", Command = "RequestQuest" }) end)
                            end
                        end
                    end

                    -- Auto Upgrade Dragon Talon (Sea 3)
                    if B.on.dtalon and sea() == 3 and root and due("dtalon", 1.0) then
                        local uzothPos = Vector3.new(5661.89, 1211.32, 864.84)
                        if T.goPos(uzothPos) then
                            local net = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
                            local rf = net and net:FindFirstChild("RF/InteractDragonQuest")
                            if rf then
                                pcall(function() rf:InvokeServer({ NPC = "Uzoth", Command = "Upgrade" }) end)
                            end
                        end
                    end

                    -- Auto Hydra Mob & Ember (Sea 3)
                    if B.on.ember and sea() == 3 and root then
                        local m = findMobByNames({ "Hydra Enforcer", "Venomous Assailant" })
                        if m then
                            if CMB.fly and CMB.fly.target == T.goAnchor then CMB.fly = nil end
                            T.farmAttack(m, m.HumanoidRootPart, root)
                        else
                            T.goPos(Vector3.new(5394.36, 1082.71, 561.99))
                        end
                    end

                    -- Auto Collect FireFlower
                    if B.on.flower and root then
                        local ff = WS:FindFirstChild("FireFlowers")
                        if ff then
                            for _, obj in ipairs(ff:GetChildren()) do
                                if obj:IsA("Model") and obj.PrimaryPart then
                                    if T.goPos(obj.PrimaryPart.Position, 0) and VIM then
                                        VIM:SendKeyEvent(true, Enum.KeyCode.E, false, game)
                                        task.wait(0.2)
                                        VIM:SendKeyEvent(false, Enum.KeyCode.E, false, game)
                                    end
                                    break
                                end
                            end
                        end
                    end

                    -- Farm Observation (Ken)
                    if B.on.obs and root then
                        if CommE and due("obsken", 1.5) then pcall(function() CommE:FireServer("Ken", true) end) end
                        local s = sea()
                        local obsMob = (s == 1 and "Galley Captain") or (s == 2 and "Lava Pirate") or "Venomous Assailant"
                        local obsPos = (s == 1 and Vector3.new(5533.3, 88.1, 4852.4)) or (s == 2 and Vector3.new(-5478.4, 16.0, -5246.9)) or Vector3.new(4638.8, 1078.9, 881.8)
                        local m = findMobByNames({ obsMob })
                        if m and m:FindFirstChild("HumanoidRootPart") then
                            T.nocAt = os.clock()
                            root.CFrame = m.HumanoidRootPart.CFrame * CFrame.new(3, 0, 0)
                            CMB.freezeVel(root)
                        else
                            T.goPos(obsPos)
                        end
                    end

                    -- Auto Race V3 / V4
                    if B.on.v3 and CommE and due("v3", 3) then
                        pcall(function() CommE:FireServer("ActivateAbility") end)
                    end
                    if B.on.v4 and VIM and due("v4", 0.8) then
                        local ch = LP.Character
                        local re = ch and ch:FindFirstChild("RaceEnergy")
                        local rt = ch and ch:FindFirstChild("RaceTransformed")
                        if re and rt and re.Value >= 1 and not rt.Value then
                            VIM:SendKeyEvent(true, Enum.KeyCode.Y, false, game)
                            task.wait(0.08)
                            VIM:SendKeyEvent(false, Enum.KeyCode.Y, false, game)
                        end
                    end

                    -- Auto Reduce Lag Farm
                    if B.on.lag and due("lag", 0.5) then
                        local wo = WS:FindFirstChild("_WorldOrigin")
                        if wo then
                            for _, v in ipairs(wo:GetChildren()) do
                                if v.Name == "CurvedRing" or v.Name == "SlashHit" or v.Name == "SwordSlash" or v.Name == "SlashTail" or v.Name == "Sounds" then
                                    pcall(function() v:Destroy() end)
                                end
                            end
                        end
                    end

                    -- Hide Mob
                    if B.on.hidemob and due("hidemob", 1.0) then
                        local en = WS:FindFirstChild("Enemies")
                        if en then
                            for _, m in ipairs(en:GetChildren()) do
                                for _, p in ipairs(m:GetDescendants()) do
                                    if p:IsA("BasePart") and p.Transparency < 1 then p.Transparency = 1 end
                                end
                            end
                        end
                    end
                end)

                task.wait(0.2)
            end
        end)

        T.bananaExtra = B
        U.log("[v5.13.7] đã nạp BananaHub: Farm Material · Auto Boss · Dojo · Hydra Ember · FireFlower · Observation · Race V3/V4 · Reduce Lag · Server Status")
    end)
    if not okB then U.log("[v5.13.7] module lỗi: " .. tostring(errB)) end
end
