-- === MODULE: 00_header_config.lua ===
--[[
    Pet Simulator 99 - Modular Kaitun Core
    Modules: Live Config Bridge, Anti-AFK, Pet Speed, Map/Render Optimizer, Fruits, Hatch/Craft Helpers, Black UI, Pet Drop Webhook, Auto Mail
]]

-- ============================================================================
-- 0. USER CONFIGURATION (Set getgenv().Config before loadstring, or edit here)
-- ============================================================================
-- Auto-injected header; Config can also be pushed live via Dashboard Script tab.
getgenv().Config = getgenv().Config or {
    Enabled = true,
    Debug = "auto",                   -- "auto" (false on Mobile/Delta, true on PC) | true | false

    -- Fruits & Egg Hatch Helpers
    AutoConsumeFruits = true,
    SuppressEggAnimation = true,

    -- Gold & Rainbow Craft
    AutoMakeGold = true,
    AutoMakeRainbow = true,
    CraftMaxInvokesPerCycle = 6,      -- Max batch invokes per 8s cycle (<= 150 pets/cycle, avoids lag/log spam)
    CraftProtectLocked = true,
    CraftProtectShiny = true,
    CraftProtectEquipped = true,
    CraftProtectHighRapEventPets = true, -- Protect high-RAP Box 5 event pets (Crystal Dumpling Monkey, Bead Jelly*)

    -- Performance & Headless Saver
    LowRamMode = true,                -- Unified Low-RAM bundle: 3D off + Black UI + Entity/FX cleanup + Remote muting
    FPSCap = 0,                       -- 0 = auto (Mobile uses 8 FPS 3D-off / 25 FPS 3D-on; > 0 forces FPS cap everywhere)

    -- Anti-AFK & Pet Speed
    AntiAFK = true,
    AntiAfkMode = "auto",
    AutoBuffPetSpeed = true,
    PetSpeedMultiplier = 999,

    -- Discord Pet Drop Webhook (Huge / Titanic / Gargantuan)
    WebhookEnabled = true,
    WebhookUrl = "",                  -- Personal Discord Webhook URL
    WebhookCategories = {
        Huge = true,
        Titanic = true,
        Gargantuan = true,
    },

    -- Auto Mail (Send Only, continuous via EF_Relay; auto-skips untradable/locked)
    AutoMail = false,                 -- Set true + configure MailUsernames & MailItems to enable Auto Send
    MailUsernames = {},               -- Recipient username(s): { "MainAcc" } or "MainAcc"
    MailItems = {                     -- Whitelist: ["Item Name"] = Amount | "Max" | { Class = "...", Amount = "Max", MinAmount = 1, Keep = 0 }
        -- ["Huge Pets"]     = { Class = "Pet", Amount = "Max" },
        -- ["Titanic Pets"]  = { Class = "Pet", Amount = "Max" },
        -- ["Diamonds"]      = { Class = "Currency", Amount = "Max", Keep = 100000 },
        -- ["Box Drops Boost"] = { Class = "Consumable", Amount = "Max" },
    },
    MailMinDiamondsReserve = 100000,  -- Diamonds kept on account when mailing Currency:Diamonds (fee added on top)
    MailMaxFee = 0,                   -- 0 = unlimited; > 0 = pause send if current mail fee exceeds cap
    MailRoundRobin = false,           -- false = send to first valid recipient; true = rotate recipient per send
    MailSkipEquippedPets = false,     -- false = allow mailing equipped pets; true = skip equipped pets
    MailWebhookEnabled = false,       -- true = log sent mails to WebhookUrl

    -- Event: Squishy Trading (MysteryStore) + Fall 2026 Season Pass
    SquishyTradingEnabled = true,
    SquishyAutoFarm = true,
    SquishyAutoTap = true,
    SquishyAutoLevelUp = true,
    SquishyAutoStock = true,
    SquishyCombineMode = "smart",     -- "smart" (keep Box4 cap after Box5) | "all" (always rush Box5) | "off"
    SquishyBox4PrimaryCap = 8,        -- Max Box 4 held when SquishyCombineMode = "smart" after >=1 Box 5
    SquishyBox5Target = 1,            -- Minimum Box 5 before holding Box 4 in "smart" mode
    SquishyProtectRareBoxes = false,
    SquishyAutoUpgrades = true,
    SquishyUpgradeStrategy = "balanced", -- "balanced" | "cheapest" | "booth_first"
    SquishyAutoDecorMerchant = true,
    SquishyAutoEquipDecor = true,
    SquishyAutoBoosts = true,
    SquishyAllowedBoosts = {          -- true = eat, false = keep to sell/mail
        ["Box Drops Boost"]       = { Tier1 = true, Tier2 = false },
        ["Customer Rarity Boost"] = { Tier1 = true, Tier2 = false },
    },
    SquishyAutoOpenGifts = true,
    SquishyAutoEventPass = true,
    SquishyAutoClaimForeverPack = true,
    SquishyAutoFreeGifts = true,
    SquishyAutoToys = true,
    SquishyAutoPotions = true,
    SquishyAutoEnchants = true,
}

-- ============================================================================
-- 1. RE-EXECUTION TEARDOWN GUARD
-- ============================================================================
local GEN_KEY = "_PS99KaitunCore"
do
    local genv = getgenv()
    for _, key in ipairs({ GEN_KEY, "_PumpkinTycoonKaitun" }) do
        local prevEnv = genv[key]
        if type(prevEnv) == "table" and type(prevEnv.Teardown) == "function" then
            pcall(prevEnv.Teardown)
        end
    end
    task.wait(0.15)
end

-- ============================================================================
-- 1B. INTERNAL DEFAULT CONFIGURATION (All keys can be overridden via getgenv().Config)
-- ============================================================================
local DEFAULT_CONFIG = {
    Enabled = true,
    ConfigPollInterval = 5.0,
    Debug = "auto",

    -- Anti-AFK (Roblox 20m + PS99 Idle Tracking)
    AntiAFK = true,
    AntiAfkMode = "auto",           -- "auto" ("safe" on Mobile/Delta or when Idle Tracking disables cleanly), "safe", "hook"
    AntiAFKRoblox = true,           -- Periodic VirtualUser pulse (< 120s) + LocalPlayer.Idled fallback against 20m kick
    AntiAFKP99 = true,              -- Disable/neutralize PS99 "Idle Tracking" client script (Blocks Idle Tracking / Move Server)
    AntiAFKRobloxPulseInterval = 45,
    AntiAFKP99PulseInterval = 6.5,
    SpoofIdleFocusTrue = true,

    -- Pet Speed Buff (PlayerPet.CalculateSpeedMultiplier)
    AutoBuffPetSpeed = true,
    PetSpeedMultiplier = 999,       -- 999x local speed multiplier (server validates move ticks cleanly)

    -- Fruits (PS99 Core Consumables)
    AutoConsumeFruits = true,       -- Automatically eat Fruits (Apple, Orange, Banana, Pineapple, Rainbow)
    FruitTargetStack = 99,
    FruitMinMissingToEat = 4,
    FruitConsumeCooldownSec = 6.0,

    -- Hatch Animation Suppression
    SuppressEggAnimation = true,

    -- Gold & Rainbow Craft Settings (shared library defaults)
    AutoMakeGold = true,
    AutoMakeRainbow = true,
    CraftMinBatch = 1,
    CraftMaxBatchPerInvoke = 25,
    CraftMaxInvokesPerCycle = 6,
    CraftCheckIntervalSec = 8.0,
    CraftFailCooldownSec = 10,
    CraftReserveMinTeamSlots = true,
    CraftProtectLocked = true,
    CraftProtectShiny = true,
    CraftProtectEquipped = true,
    CraftProtectHighRapEventPets = true,

    -- Map & Render Optimization
    LowRamMode = true,                  -- Single unified Low-RAM bundle
    UltraLowRAM = "auto",               -- "auto" (enabled on Mobile/Delta) | true | false
    FPSCap = 0,                         -- 0 = auto (PC uncapped; Mobile uses MobileFPSCap3dOff/On); > 0 forces FPS cap everywhere
    MobileFPSCap3dOff = 8,              -- Mobile/Delta FPS cap while 3D rendering is disabled
    MobileFPSCap3dOn = 25,              -- Mobile/Delta FPS cap while 3D rendering is enabled
    OptimizeMap = true,                 -- Master toggle for world cleanup + lighting/FX reduction
    StripWorldClutter = true,           -- Destroy unused world maps/props (PSX Portal, Border, Ornaments, __DEBRIS, Map FX)
    HideEntityVisuals = true,           -- Strip visual parts/FX on Pets/Breakables/Orbs/other characters (preserves models/attributes)
    OptimizeLightingAndEffects = true,  -- Disable Shadows/Sky/Bloom/Atmosphere/PostEffects/Particles and Terrain decoration
    ClearTerrainVoxels = "auto",        -- "auto" (true when LowRamMode + UltraLowRAM) | true | false
    MuteVisualRemotes = true,           -- Mute heavy visual/FX client remotes & RenderStepped loops cleanly when LowRamMode is on
    OptimizeScanInterval = 15.0,        -- Seconds between low-cost sweeps for newly streamed clutter/containers

    -- Dashboard UI
    ShowKaitunUI = true,                -- Full-screen black dashboard overlay + Set3dRenderingEnabled(false)

    -- Discord Pet Drop Webhook (Huge / Titanic / Gargantuan; runs alongside fixed global webhook)
    WebhookEnabled = true,              -- Enables optional personal WebhookUrl (does not disable built-in global webhook)
    WebhookUrl = "",                    -- Personal Discord Webhook URL (https://discord.com/api/webhooks/...)
    WebhookCategories = {
        Huge = true,
        Titanic = true,
        Gargantuan = true,
    },
    WebhookPollInterval = 1.0,          -- Snapshot poll interval (seconds)

    -- Auto Mail (Send Only; continuous via EF_Relay, no fee cap by default)
    AutoMail = false,                   -- Master toggle for Auto Send
    MailUsernames = {},                 -- Recipient username(s): { "Acc1" } or "Acc1" (self-username auto-skipped)
    MailItems = {},                     -- Whitelist: ["Name"] = Amount | "Max" | { Class, Amount, MinAmount, Keep } or "Class:Name"
    MailMinDiamondsReserve = 100000,    -- Diamonds kept on account when sending Currency:Diamonds (actual fee added on top)
    MailMaxFee = 0,                     -- 0 = unlimited (VIP or up to 5M cap); > 0 = pause send if current fee exceeds cap
    MailMessage = "",                   -- "" avoids PS99's 60s server message cooldown
    MailSendDelay = 2.2,                -- Delay (seconds) between consecutive EF_Relay sends
    MailScanInterval = 10.0,            -- Inventory scan interval (seconds)
    MailSkipLocked = true,              -- Skip locked items/pets (_lk / IsLocked)
    MailSkipEquippedPets = false,       -- false = allow mailing equipped pets; true = skip PetCmds.GetEquipped() counts
    MailRoundRobin = false,             -- false = send to first valid recipient; true = rotate recipient per send
    MailWebhookEnabled = false,         -- Optional Discord webhook on sent mail (uses WebhookUrl)

    -- Event: Squishy Trading (MysteryStore)
    SquishyTradingEnabled = true,
    SquishyAutoFarm = true,
    SquishyAutoTap = true,
    SquishyAutoLevelUp = true,
    SquishyAutoStock = true,
    SquishyCombineMode = "smart",
    SquishyProtectRareBoxes = false,
    SquishyAutoUpgrades = true,
    SquishyUpgradeStrategy = "balanced",
    SquishyAutoDecorMerchant = true,
    SquishyAutoEquipDecor = true,
    SquishyAutoBoosts = true,
    SquishyAllowedBoosts = {
        ["Box Drops Boost"]       = { Tier1 = true, Tier2 = false },
        ["Customer Rarity Boost"] = { Tier1 = true, Tier2 = false },
    },
    SquishyAutoOpenGifts = true,
    SquishyAutoEventPass = true,
    SquishyBox4PrimaryCap = 8,
    SquishyBox5Target = 1,
    SquishyAutoClaimForeverPack = true,
    SquishyAutoFreeGifts = true,
    SquishyAutoToys = true,
    SquishyAutoPotions = true,
    SquishyAutoEnchants = true,
}

local function ApplyConfigDefaults(dst, src)
    for k, v in pairs(src) do
        if dst[k] == nil then
            if type(v) == "table" then
                local clone = {}
                ApplyConfigDefaults(clone, v)
                dst[k] = clone
            else
                dst[k] = v
            end
        elseif type(v) == "table" and type(dst[k]) == "table" and #v == 0 then
            ApplyConfigDefaults(dst[k], v)
        end
    end
end

local Config = {}
do
    local userConfig = type(getgenv().Config) == "table" and getgenv().Config or {}
    if userConfig.LowRamMode == nil and userConfig.CPUSaver ~= nil then
        userConfig.LowRamMode = (userConfig.CPUSaver == true)
    end
    local userSet = {
        LowRamMode = userConfig.LowRamMode ~= nil,
        ShowKaitunUI = userConfig.ShowKaitunUI ~= nil,
        OptimizeMap = userConfig.OptimizeMap ~= nil,
        UltraLowRAM = userConfig.UltraLowRAM ~= nil,
        StripWorldClutter = userConfig.StripWorldClutter ~= nil,
        HideEntityVisuals = userConfig.HideEntityVisuals ~= nil,
        OptimizeLightingAndEffects = userConfig.OptimizeLightingAndEffects ~= nil,
        ClearTerrainVoxels = userConfig.ClearTerrainVoxels ~= nil,
        MuteVisualRemotes = userConfig.MuteVisualRemotes ~= nil,
        WebhookPollInterval = userConfig.WebhookPollInterval ~= nil,
        CraftCheckIntervalSec = userConfig.CraftCheckIntervalSec ~= nil,
        OptimizeScanInterval = userConfig.OptimizeScanInterval ~= nil,
        ConfigPollInterval = userConfig.ConfigPollInterval ~= nil,
    }
    ApplyConfigDefaults(Config, userConfig)
    ApplyConfigDefaults(Config, DEFAULT_CONFIG)

    local isMobileEnv = false
    pcall(function()
        if type(Delta) == "table" then
            if type(Delta.is_android) == "function" then
                local okA, resA = pcall(Delta.is_android)
                if okA and resA == true then isMobileEnv = true end
            end
            if not isMobileEnv and type(Delta.is_ios) == "function" then
                local okI, resI = pcall(Delta.is_ios)
                if okI and resI == true then isMobileEnv = true end
            end
            if not isMobileEnv and type(Delta.get_platform) == "function" then
                local okP, platStr = pcall(Delta.get_platform)
                if okP and type(platStr) == "string" then
                    local lp = string.lower(platStr)
                    if string.find(lp, "android", 1, true) or string.find(lp, "ios", 1, true) then
                        isMobileEnv = true
                    end
                end
            end
        end
    end)
    if not isMobileEnv then
        pcall(function()
            local uis = game:GetService("UserInputService")
            if uis then
                local okP, plat = pcall(uis.GetPlatform, uis)
                if okP and (plat == Enum.Platform.Android or plat == Enum.Platform.IOS) then
                    isMobileEnv = true
                elseif uis.TouchEnabled == true and uis.KeyboardEnabled ~= true then
                    isMobileEnv = true
                end
            end
        end)
    end
    if not isMobileEnv then
        pcall(function()
            local execName = ""
            if type(identifyexecutor) == "function" then
                execName = tostring(identifyexecutor() or "")
            elseif type(getexecutorname) == "function" then
                execName = tostring(getexecutorname() or "")
            end
            local lowerExec = string.lower(execName)
            for _, marker in ipairs({ "delta", "arceus", "codex", "fluxus", "hydrogen", "vegax", "cryptic" }) do
                if string.find(lowerExec, marker, 1, true) then
                    isMobileEnv = true
                    break
                end
            end
        end)
    end

    if userSet.LowRamMode then
        local lr = (userConfig.LowRamMode == true)
        Config.LowRamMode = lr
        if not userSet.ShowKaitunUI then Config.ShowKaitunUI = lr end
        if not userSet.OptimizeMap then Config.OptimizeMap = lr end
        if not userSet.UltraLowRAM then Config.UltraLowRAM = lr end
        if not userSet.StripWorldClutter then Config.StripWorldClutter = lr end
        if not userSet.HideEntityVisuals then Config.HideEntityVisuals = lr end
        if not userSet.OptimizeLightingAndEffects then Config.OptimizeLightingAndEffects = lr end
        if not userSet.MuteVisualRemotes then Config.MuteVisualRemotes = lr end
    end

    if type(Config.UltraLowRAM) == "string" then
        Config.UltraLowRAM = (string.lower(Config.UltraLowRAM) == "auto") and isMobileEnv or (string.lower(Config.UltraLowRAM) == "true")
    else
        Config.UltraLowRAM = (Config.UltraLowRAM == true)
    end
    if type(Config.Debug) == "string" then
        Config.Debug = (string.lower(Config.Debug) == "auto") and (not isMobileEnv) or (string.lower(Config.Debug) == "true")
    else
        Config.Debug = (Config.Debug ~= false)
    end
    Config.LowRamMode = (Config.LowRamMode ~= false)
    if type(Config.ClearTerrainVoxels) == "string" then
        local lowCtv = string.lower(Config.ClearTerrainVoxels)
        Config.ClearTerrainVoxels = (lowCtv == "auto") and (Config.LowRamMode and Config.UltraLowRAM) or (lowCtv == "true")
    else
        Config.ClearTerrainVoxels = (Config.ClearTerrainVoxels == true)
    end
    Config.MuteVisualRemotes = (Config.MuteVisualRemotes ~= false) and Config.LowRamMode

    if Config.UltraLowRAM then
        if not userSet.ShowKaitunUI and not userSet.LowRamMode then
            Config.ShowKaitunUI = true
        end
        if not userSet.ConfigPollInterval then
            Config.ConfigPollInterval = math.max(tonumber(Config.ConfigPollInterval) or 5.0, 5.0)
        end
        if not userSet.WebhookPollInterval then
            Config.WebhookPollInterval = math.max(tonumber(Config.WebhookPollInterval) or 1.5, 3.0)
        end
        if not userSet.CraftCheckIntervalSec then
            Config.CraftCheckIntervalSec = math.max(tonumber(Config.CraftCheckIntervalSec) or 8.0, 8.0)
        end
        if not userSet.OptimizeScanInterval then
            Config.OptimizeScanInterval = math.max(tonumber(Config.OptimizeScanInterval) or 15.0, 20.0)
        end
    end
end

do
    local function _DeepCopyCfg(v)
        if type(v) ~= "table" then return v end
        local out = {}
        for k, val in pairs(v) do out[k] = _DeepCopyCfg(val) end
        return out
    end
    local _g = (type(getgenv) == "function" and getgenv()) or _G
    _g.__PS99_KAITUN_DEFAULT_BASELINE = _DeepCopyCfg(DEFAULT_CONFIG)
    _g.__PS99_KAITUN_BOOT_BASELINE = _DeepCopyCfg(Config)
end

-- === MODULE: 01_core_runtime.lua ===
-- ============================================================================
-- 2. SERVICES & RUNTIME STATE
-- ============================================================================
if not game:IsLoaded() then
    pcall(function()
        game.Loaded:Wait()
    end)
end
while not game:IsLoaded() do
    task.wait(0.1)
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local VirtualInputManager = nil
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    task.wait(0.1)
    LocalPlayer = Players.LocalPlayer
end

local SessionToken = HttpService:GenerateGUID(false)
local Connections = {}

local Runtime = {
    Token = SessionToken,
    Running = true,
    Stats = {
        StartTime = os.time(),
        Phase = "Initializing",
        GoldCrafted = 0,
        RainbowCrafted = 0,
        ShinyCrafted = 0,
        PetSpeedMult = 1,
        AfkPulsesRoblox = 0,
        AfkPulsesP99 = 0,
        BlockedMoveServer = 0,
        BlockedIdleTelemetry = 0,
        MapDestroyedCount = 0,
        VisualsHiddenCount = 0,
        WebhookSent = 0,
        MailSentCount = 0,
        MailFailedCount = 0,
        MailLastFee = 0,
        ActiveFruitCount = 0,
    },
    Cache = {
        EggCostCache = {},
        TeamPowerSnapshotAt = 0,
        FruitConsumeCooldown = {},
        FruitRejectBackoff = {},
        FruitNextCheckAt = 0,
        FruitInvDirty = true,
        CraftInvDirty = true,
        CraftNextCheckAt = 0,
        SquishyLootboxDirty = true,
        SquishyMiscDirty = true,
        CustomOrbCollectorActive = false,
        MutedRemoteConns = {},
        MutedRemoteStubs = {},
        DisabledVisualLoopConns = {},
        CheckedVisualLoopFns = setmetatable({}, { __mode = "k" }),
        LastVisualSyncAt = 0,
        SuppressedExtraGuis = setmetatable({}, { __mode = "k" }),
        PrevExtraGuiEnabled = setmetatable({}, { __mode = "k" }),
        NormalizedUrlCache = {},
        CompiledMailRulesKey = nil,
        CompiledMailRules = nil,
        MailNextRetryAt = 0,
        MailLastScanAt = 0,
        PetSpeedHookActive = false,
        PetSpeedHookWrapper = nil,
        PetSpeedCreatedConnBound = false,
        PetSpeedLastTargetMult = nil,
        LastPetSpeedRefreshAt = 0,
        AntiAfkHookActive = false,
        AntiAfkEnv = nil,
        IdleTrackingDisabled = false,
        IdleTrackingScript = nil,
        IdleTrackingWatchBound = false,
        NetFireHookTarget = nil,
        LastRobloxAfkPulseAt = 0,
        LastP99AfkPulseAt = 0,
        LastP99SafeResetAt = 0,
        LastMoveServerBlockLogAt = 0,
        SavedLightingState = nil,
        MapOptimizerInitialized = false,
        MapClutterCleared = false,
        Is3dRenderingEnabled = (Config.ShowKaitunUI == false),
        PrevFpsCap = nil,
        PrevTargetFramerate = nil,
        ActiveFpsCap = nil,
        KaitunGuiUsedCoreGui = false,
        PrevNotificationsGuiEnabled = nil,
        PrevEggOpenGuiEnabled = nil,
        EggOpenGuiConnBound = false,
        PlayerCharConns = setmetatable({}, { __mode = "k" }),
        VisualStripQueue = {
            head = 1,
            tail = 0,
            items = {},
            cols = {},
            queued = setmetatable({}, { __mode = "k" }),
            maxSize = 2500,
        },
        VisualStripHbBound = false,
        LastDebrisSweepAt = 0,
        LastConnPruneAt = 0,
        UltraLowRamApplied = false,
        PrevPotatoMode = nil,
        LastOptimizeScanAt = 0,
        ItemsUpdateConnBound = false,
        WebhookInvDirty = true,
        WebhookLastSnapshot = nil,
        WebhookLastContainer = nil,
        WebhookLastInvRef = nil,
        WebhookLastReadAt = 0,
        LastFruitsStepAt = 0,
        WarnThrottle = {},
        MoveLockUntil = 0,
        MachineSessionDepth = 0,
        HatchYieldUntil = 0,
        HatchInFlight = false,
        LastTeleportAt = 0,
        LastCraftCheckAt = 0,
        LastCraftTripAt = 0,
        CraftFailUntil = { Gold = 0, Rainbow = 0 },
        KaitunGui = nil,
        KaitunUiToken = nil,
        WebhookThumbnails = {},
        WebhookWarnedState = nil,
        MailRecipientIdx = 0,
        MailMessageCooldownUntil = 0,
        MailFailCooldownByKey = {},
        MailPetFirstSeen = {},
        MailLastSkipLogAt = 0,
        MailLastNoRecipientLogAt = 0,
        MailInvDirty = true,
        MailWakeRequested = false,
        SquishyWakeRequested = false,
    },
    Helpers = {},
    EventModules = {},
}

function Runtime.RegisterEventModule(name, startFn)
    if type(name) ~= "string" or name == "" or type(startFn) ~= "function" then return false end
    Runtime.EventModules[name] = startFn
    return true
end

local KAITUN_GUI_NAME = "Kaitun_Dashboard_UI"

function Runtime.Helpers.DetectMobileAntiAfk()
    if Runtime.Cache.AntiAfkEnv then return Runtime.Cache.AntiAfkEnv end
    local isTouchOnly = false
    local isMobilePlatform = false
    local platformName = ""
    pcall(function()
        if UserInputService then
            isTouchOnly = (UserInputService.TouchEnabled == true) and (UserInputService.KeyboardEnabled ~= true)
            local okP, plat = pcall(UserInputService.GetPlatform, UserInputService)
            if okP and plat ~= nil then
                platformName = tostring(plat)
                if plat == Enum.Platform.Android or plat == Enum.Platform.IOS then
                    isMobilePlatform = true
                end
            end
        end
    end)
    local isDeltaMobile = false
    pcall(function()
        if type(Delta) == "table" then
            if type(Delta.is_android) == "function" then
                local okA, resA = pcall(Delta.is_android)
                if okA and resA == true then isDeltaMobile = true end
            end
            if not isDeltaMobile and type(Delta.is_ios) == "function" then
                local okI, resI = pcall(Delta.is_ios)
                if okI and resI == true then isDeltaMobile = true end
            end
            if not isDeltaMobile and type(Delta.get_platform) == "function" then
                local okP, platStr = pcall(Delta.get_platform)
                if okP and type(platStr) == "string" then
                    local lp = string.lower(platStr)
                    if string.find(lp, "android", 1, true) or string.find(lp, "ios", 1, true) then
                        isDeltaMobile = true
                    end
                end
            end
        end
    end)
    local execName = ""
    pcall(function()
        if type(identifyexecutor) == "function" then
            execName = tostring(identifyexecutor() or "")
        elseif type(getexecutorname) == "function" then
            execName = tostring(getexecutorname() or "")
        end
    end)
    local lowerExec = string.lower(execName)
    local isMobileExec = false
    for _, marker in ipairs({ "delta", "arceus", "codex", "fluxus", "hydrogen", "vegax", "cryptic" }) do
        if string.find(lowerExec, marker, 1, true) then
            isMobileExec = true
            break
        end
    end
    local envInfo = {
        isTouchOnly = isTouchOnly,
        isMobilePlatform = isMobilePlatform,
        isDeltaMobile = isDeltaMobile,
        isMobileExec = isMobileExec,
        platformName = platformName,
        execName = execName,
        isMobile = isTouchOnly or isMobilePlatform or isDeltaMobile or isMobileExec,
    }
    Runtime.Cache.AntiAfkEnv = envInfo
    return envInfo
end

local function IsSafeLuaClosure(fn)
    if type(fn) ~= "function" then return false end
    if type(iscclosure) == "function" then
        local okC, isC = pcall(iscclosure, fn)
        if okC and isC then return false end
    end
    return true
end

local function GetLuaFunctionSource(fn)
    if not IsSafeLuaClosure(fn) then return nil end
    if not (debug and debug.getinfo) then return nil end
    local okInfo, info = pcall(debug.getinfo, fn)
    if not okInfo or type(info) ~= "table" or info.what == "C" then return nil end
    return (type(info.source) == "string" and info.source ~= "") and info.source or nil
end

local function CompactConnectionList(list)
    if type(list) ~= "table" then return end
    local writeIdx = 0
    for i = 1, #list do
        local conn = list[i]
        if conn and conn.Connected ~= false then
            writeIdx = writeIdx + 1
            if writeIdx ~= i then
                list[writeIdx] = conn
            end
        end
    end
    for i = #list, writeIdx + 1, -1 do
        list[i] = nil
    end
end

function Runtime.Helpers.ApplyFpsCap(targetFps, forceReapply)
    local cap = tonumber(targetFps)
    if not cap or cap <= 0 then return false end
    cap = math.clamp(math.floor(cap + 0.5), 5, 240)
    local genv = (type(getgenv) == "function" and getgenv()) or _G
    if Runtime.Cache.ActiveFpsCap == cap then
        if not forceReapply then return true end
        local getCapFn = genv.getfpscap or genv.get_fps_cap or getfpscap
        if type(getCapFn) == "function" then
            local okCur, curVal = pcall(getCapFn)
            if okCur and type(curVal) == "number" and math.abs(curVal - cap) < 0.5 then
                return true
            end
        end
    end
    if Runtime.Cache.PrevFpsCap == nil then
        local getCapFn = genv.getfpscap or genv.get_fps_cap or getfpscap
        if type(getCapFn) == "function" then
            local okPrev, prevCap = pcall(getCapFn)
            if okPrev and type(prevCap) == "number" and prevCap > 0 then
                Runtime.Cache.PrevFpsCap = prevCap
            end
        end
    end
    local applied = false
    local setCapFn = genv.setfpscap or genv.set_fps_cap or setfpscap
    if type(setCapFn) == "function" then
        local okSet = pcall(setCapFn, cap)
        if okSet then applied = true end
    end
    pcall(function()
        local userSettings = UserSettings and UserSettings()
        local ugs = userSettings and userSettings:GetService("UserGameSettings")
        if ugs and ugs.TargetFramerate ~= nil then
            if Runtime.Cache.PrevTargetFramerate == nil then
                Runtime.Cache.PrevTargetFramerate = ugs.TargetFramerate
            end
            ugs.TargetFramerate = cap
            applied = true
        end
    end)
    if applied then
        Runtime.Cache.ActiveFpsCap = cap
    end
    return applied
end

function Runtime.Helpers.SyncFpsCapFor3d(is3dOn)
    local explicitCap = tonumber(Config.FPSCap) or 0
    if explicitCap > 0 then
        Runtime.Helpers.ApplyFpsCap(explicitCap, true)
        return
    end
    local envInfo = Runtime.Helpers.DetectMobileAntiAfk()
    if envInfo and envInfo.isMobile then
        local mobileCap = is3dOn
            and (tonumber(Config.MobileFPSCap3dOn) or 25)
            or (tonumber(Config.MobileFPSCap3dOff) or 15)
        if mobileCap > 0 then
            Runtime.Helpers.ApplyFpsCap(mobileCap, false)
        end
    end
end

function Runtime.Helpers.MaintainFpsCap()
    local explicitCap = tonumber(Config.FPSCap) or 0
    if explicitCap > 0 then
        Runtime.Helpers.ApplyFpsCap(explicitCap, true)
    end
end

function Runtime.Helpers.RestoreFpsCap()
    local prevCap = Runtime.Cache.PrevFpsCap
    local prevTf = Runtime.Cache.PrevTargetFramerate
    Runtime.Cache.ActiveFpsCap = nil
    if type(prevCap) == "number" and prevCap > 0 then
        local genv = (type(getgenv) == "function" and getgenv()) or _G
        local setCapFn = genv.setfpscap or genv.set_fps_cap or setfpscap
        if type(setCapFn) == "function" then
            pcall(setCapFn, prevCap)
        end
        Runtime.Cache.PrevFpsCap = nil
    end
    if prevTf ~= nil then
        pcall(function()
            local userSettings = UserSettings and UserSettings()
            local ugs = userSettings and userSettings:GetService("UserGameSettings")
            if ugs then
                ugs.TargetFramerate = prevTf
            end
        end)
        Runtime.Cache.PrevTargetFramerate = nil
    end
end

local function Set3dRenderingSafe(enabled)
    local active = (enabled == true)
    if Runtime.Cache then
        Runtime.Cache.Is3dRenderingEnabled = active
    end
    pcall(function()
        (RunService :: any):Set3dRenderingEnabled(active)
    end)
    if Runtime.Helpers and Runtime.Helpers.SyncFpsCapFor3d then
        Runtime.Helpers.SyncFpsCapFor3d(active)
    end
    if Runtime.Helpers and Runtime.Helpers.On3dRenderingChanged then
        Runtime.Helpers.On3dRenderingChanged(active)
    end
end

local function DestroyExistingKaitunGui(targetParent)
    if not targetParent then return end
    local existing = targetParent:FindFirstChild(KAITUN_GUI_NAME)
    if existing then
        pcall(existing.Destroy, existing)
    end
end

local function CleanupKaitunDashboard()
    local activeGui = Runtime.Cache and Runtime.Cache.KaitunGui
    if activeGui then
        Runtime.Cache.KaitunGui = nil
        if activeGui.Parent then
            pcall(activeGui.Destroy, activeGui)
        end
    end
    if Runtime.Cache then
        Runtime.Cache.KaitunUiToken = nil
    end
    local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
    if pg then
        DestroyExistingKaitunGui(pg)
    end
    if (not pg) or (Runtime.Cache and Runtime.Cache.KaitunGuiUsedCoreGui == true) then
        local okCg, cg = pcall(function()
            return (cloneref and cloneref(game:GetService("CoreGui"))) or game:GetService("CoreGui")
        end)
        if okCg and cg then
            DestroyExistingKaitunGui(cg)
        end
        if Runtime.Cache then
            Runtime.Cache.KaitunGuiUsedCoreGui = false
        end
    end
    Set3dRenderingSafe(true)
    if Runtime.Helpers and Runtime.Helpers.RestoreFpsCap then
        Runtime.Helpers.RestoreFpsCap()
    end
end

local function IsBridgeRunning()
    return Runtime.Running and Runtime.Token == SessionToken
end

local function IsRunning()
    return Runtime.Running and Config.Enabled and Runtime.Token == SessionToken
end

Runtime.IsBridgeRunning = IsBridgeRunning
Runtime.IsRunning = IsRunning

-- Register an early teardown guard so re-executing during cold boot cancels this waiter.
Runtime.Teardown = function()
    Runtime.Running = false
    for _, conn in ipairs(Connections) do
        pcall(function()
            conn:Disconnect()
        end)
    end
    table.clear(Connections)
    CleanupKaitunDashboard()
end
getgenv()[GEN_KEY] = Runtime
getgenv()._PS99KaitunCore = Runtime
getgenv()._PumpkinTycoonKaitun = Runtime

local function Log(level, fmt, ...)
    if level == "DEBUG" and not Config.Debug then return end
    local ok, text = pcall(string.format, fmt, ...)
    print(string.format("[PS99Core][%s] %s", level, ok and text or tostring(fmt)))
end

local function LogWarnThrottled(key, cooldownSec, fmt, ...)
    local now = os.clock()
    local bucket = Runtime.Cache and Runtime.Cache.WarnThrottle
    if type(bucket) == "table" and key ~= nil then
        local lastAt = bucket[key] or 0
        if (now - lastAt) < (tonumber(cooldownSec) or 15) then
            Log("DEBUG", fmt, ...)
            return
        end
        bucket[key] = now
    end
    Log("WARN", fmt, ...)
end

local function BindConn(signal, fn)
    if not signal then return nil end
    local conn = signal:Connect(fn)
    table.insert(Connections, conn)
    if Runtime and Runtime.Cache then
        local map = Runtime.Cache.OurConnMap
        if type(map) ~= "table" then
            map = setmetatable({}, { __mode = "k" })
            Runtime.Cache.OurConnMap = map
        end
        map[conn] = true
    end
    return conn
end

function Runtime.Helpers.PruneConnections()
    local n = #Connections
    if n == 0 then return 0 end
    local write = 1
    local removed = 0
    for i = 1, n do
        local conn = Connections[i]
        local keep = false
        if conn ~= nil then
            if typeof(conn) == "RBXScriptConnection" then
                keep = conn.Connected
            else
                keep = true
            end
        end
        if keep then
            if write ~= i then
                Connections[write] = conn
            end
            write = write + 1
        else
            removed = removed + 1
        end
    end
    for i = write, n do
        Connections[i] = nil
    end
    return removed
end

-- ============================================================================
-- 3. MODULE RESOLUTION (AUTOEXEC BOOT WAIT)
-- ============================================================================
local function GetBootReadiness()
    local lib = ReplicatedStorage:FindFirstChild("Library")
    if not lib then return false, "Library" end
    if lib:GetAttribute("IsLoaded") ~= true then return false, "Library.IsLoaded" end
    if not ReplicatedStorage:FindFirstChild("Assets") then return false, "Assets" end
    local things = Workspace:FindFirstChild("__THINGS")
    if not things or not things:FindFirstChild("Instances") or not things:FindFirstChild("__INSTANCE_CONTAINER") then return false, "Workspace.__THINGS" end
    if LocalPlayer:GetAttribute("__LOADED") ~= true then return false, "LocalPlayer.__LOADED" end
    if not LocalPlayer:FindFirstChild("PlayerGui") then return false, "PlayerGui" end
    local clientFolder = lib:FindFirstChild("Client")
    local saveInst = clientFolder and clientFolder:FindFirstChild("Save")
    if not saveInst then return false, "SaveModule" end
    local okReq, saveMod = pcall(require, saveInst)
    if not okReq or type(saveMod) ~= "table" or type(saveMod.Get) ~= "function" then return false, "SaveApi" end
    local okData, saveData = pcall(saveMod.Get)
    if not okData or type(saveData) ~= "table" then return false, "SaveData" end
    return true, "Ready"
end

local function WaitBootReady()
    local startAt = os.clock()
    local lastLogAt = 0
    local didWait = false

    while IsBridgeRunning() do
        local ready, stage = GetBootReadiness()
        if ready then
            if didWait then
                Log("INFO", "PS99 boot ready in %.1fs; resolving modules.", os.clock() - startAt)
            end
            return true
        end

        didWait = true
        local elapsed = os.clock() - startAt
        if (lastLogAt == 0 and elapsed >= 1.5) or (lastLogAt > 0 and elapsed - lastLogAt >= 15) then
            lastLogAt = elapsed
            Log("INFO", "Waiting for PS99 boot (stage=%s, elapsed=%.1fs)...", tostring(stage), elapsed)
        end
        task.wait(0.25)
    end

    return false
end

if not WaitBootReady() then return end

local Library = ReplicatedStorage:FindFirstChild("Library") or ReplicatedStorage:WaitForChild("Library", 30)

local function SafeRequire(parent, ...)
    local cur = parent
    for _, childName in ipairs({ ... }) do
        if not cur then return nil end
        cur = cur:FindFirstChild(childName) or cur:WaitForChild(childName, 10)
    end
    if not cur then return nil end
    local ok, mod = pcall(require, cur)
    return ok and mod or nil
end

local function SafeRequireFast(parent, ...)
    local cur = parent
    for _, childName in ipairs({ ... }) do
        if not cur then return nil end
        cur = cur:FindFirstChild(childName)
    end
    if not cur then return nil end
    local ok, mod = pcall(require, cur)
    return ok and mod or nil
end

local Modules = {
    -- Core Client & Util
    Network = SafeRequire(Library, "Client", "Network"),
    Signal = SafeRequire(Library, "Signal"),
    Save = SafeRequire(Library, "Client", "Save"),
    FFlags = SafeRequire(Library, "Client", "FFlags") or SafeRequire(Library, "Universal", "FFlags"),
    Variables = SafeRequire(Library, "Variables") or SafeRequire(Library, "Client", "Variables"),
    SettingsCmds = SafeRequire(Library, "Client", "SettingsCmds"),
    CurrencyCmds = SafeRequire(Library, "Client", "CurrencyCmds"),
    BoostCmds = SafeRequire(Library, "Client", "BoostCmds"),
    FruitCmds = SafeRequire(Library, "Client", "FruitCmds"),
    InstancingCmds = SafeRequire(Library, "Client", "InstancingCmds"),
    ClientPlot = SafeRequire(Library, "Client", "PlotCmds", "ClientPlot"),
    BreakableFrontend = SafeRequire(Library, "Client", "BreakableFrontend"),
    AutoFarmCmds = SafeRequire(Library, "Client", "AutoFarmCmds"),
    PlayerPet = SafeRequire(Library, "Client", "PlayerPet"),
    PetCmds = SafeRequire(Library, "Client", "PetCmds"),
    MasteryCmds = SafeRequire(Library, "Client", "MasteryCmds"),
    MachineCmds = SafeRequire(Library, "Client", "MachineCmds"),
    DaycareCmds = SafeRequire(Library, "Client", "DaycareCmds"),
    ExclusiveDaycareCmds = SafeRequire(Library, "Client", "ExclusiveDaycareCmds"),
    TabController = SafeRequire(Library, "Client", "TabController"),
    CustomEggsCmds = SafeRequire(Library, "Client", "CustomEggsCmds"),
    EggCmds = SafeRequire(Library, "Client", "EggCmds"),
    EventUpgradeCmds = SafeRequire(Library, "Client", "EventUpgradeCmds"),
    LootboxLocation = SafeRequire(Library, "Client", "LootboxCmds", "LocationFinder"),
    InventoryCmds = SafeRequire(Library, "Client", "InventoryCmds"),
    GlobalExistCmds = SafeRequire(Library, "Client", "GlobalExistCmds"),
    RAPCmds = SafeRequire(Library, "Client", "RAPCmds"),
    LeaderboardCmds = SafeRequire(Library, "Client", "LeaderboardCmds"),
    Directory = SafeRequire(Library, "Directory"),
    AbstractItem = SafeRequire(Library, "Items", "AbstractItem"),
    PetItem = SafeRequire(Library, "Items", "PetItem"),
    MiscItem = SafeRequire(Library, "Items", "MiscItem"),
    BalancingConstants = SafeRequire(Library, "Balancing", "Constants"),
    MailboxTypes = SafeRequire(Library, "Types", "Mailbox"),
    LootboxTypes = SafeRequireFast(Library, "Types", "Lootboxes"),
    OrbModule = SafeRequireFast(Library, "Client", "OrbCmds", "Orb"),
    TradingPlazaCmds = SafeRequireFast(Library, "Client", "TradingPlazaCmds"),
    PlaceFile = SafeRequireFast(Library, "Directory", "Places") or SafeRequireFast(Library, "Client", "PlaceFile"),
    WorldsUtil = SafeRequireFast(Library, "Util", "WorldsUtil"),
    BuffCmds = SafeRequireFast(Library, "Client", "BuffCmds"),
    FlexibleFlagCmds = SafeRequireFast(Library, "Client", "FlexibleFlagCmds"),
    UltimateCmds = SafeRequireFast(Library, "Client", "UltimateCmds"),
    ForeverPackConfig = SafeRequireFast(Library, "Directory", "ForeverPacks"),
    ForeverPacksTypes = SafeRequireFast(Library, "Types", "ForeverPacks"),
    PresentCmds = SafeRequireFast(Library, "Client", "PresentCmds"),
    PetsTypes = SafeRequireFast(Library, "Types", "Pets"),
}

local CRITICAL_MODULE_PATHS = {
    Network = { "Client", "Network" },
    Save = { "Client", "Save" },
    FFlags = { "Client", "FFlags" },
    Directory = { "Directory" },
    InstancingCmds = { "Client", "InstancingCmds" },
    ClientPlot = { "Client", "PlotCmds", "ClientPlot" },
    MachineCmds = { "Client", "MachineCmds" },
    PetCmds = { "Client", "PetCmds" },
    PetItem = { "Items", "PetItem" },
}

local function CollectMissingCriticalModules()
    local missing = {}
    for key, path in pairs(CRITICAL_MODULE_PATHS) do
        if not Modules[key] then
            Modules[key] = SafeRequire(Library, table.unpack(path))
            if not Modules[key] and key == "FFlags" then
                Modules[key] = SafeRequire(Library, "Universal", "FFlags")
            end
        end
        if not Modules[key] then
            table.insert(missing, key)
        end
    end
    return missing
end

local function WaitForFFlagsLoaded(timeoutSec)
    local ff = Modules.FFlags
    if not ff or type(ff.IsLoaded) ~= "function" then return end
    local deadline = os.clock() + (tonumber(timeoutSec) or 6.0)
    while IsBridgeRunning() and os.clock() < deadline do
        local ok, loaded = pcall(ff.IsLoaded)
        if ok and loaded == true then return end
        task.wait(0.15)
    end
end

local function EnsureCriticalModules()
    local missing = CollectMissingCriticalModules()
    if #missing == 0 then
        WaitForFFlagsLoaded(6.0)
        return true
    end

    for _ = 1, 6 do
        if not IsBridgeRunning() then return false end
        task.wait(0.5)
        missing = CollectMissingCriticalModules()
        if #missing == 0 then
            WaitForFFlagsLoaded(6.0)
            return true
        end
    end

    table.sort(missing)
    Log("WARN", "Some modules failed to resolve after boot: %s", table.concat(missing, ", "))
    WaitForFFlagsLoaded(3.0)
    return false
end

Runtime.Helpers.EnsureCriticalModules = function()
    return EnsureCriticalModules()
end

local NET_FIRE_HOOK_KEY = "_PS99KaitunCore_NetFireHookTarget"

function Runtime.Helpers.GetEffectiveAntiAfkStrategy()
    local envInfo = Runtime.Helpers.DetectMobileAntiAfk()
    local mode = string.lower(tostring(Config.AntiAfkMode or "auto"))
    if mode ~= "safe" and mode ~= "hook" then
        mode = "auto"
    end
    if not Config.AntiAFK or not Config.AntiAFKP99 then return mode, envInfo, false end
    local idleDisabled = (Runtime.Cache.IdleTrackingDisabled == true)
    local useHookFallback = (mode == "hook") or (mode == "auto" and not envInfo.isMobile and not idleDisabled)
    return mode, envInfo, useHookFallback
end

local function PulseRobloxAntiAfk()
    if not VirtualUser then return false end
    local ok = pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.zero)
    end)
    if ok then
        Runtime.Cache.LastRobloxAfkPulseAt = os.clock()
        Runtime.Stats.AfkPulsesRoblox = (Runtime.Stats.AfkPulsesRoblox or 0) + 1
    end
    return ok
end

local function PulseP99AntiAfk()
    local _, _, useHookFallback = Runtime.Helpers.GetEffectiveAntiAfkStrategy()
    if not useHookFallback then return false end
    if not VirtualInputManager then
        local okVim, svc = pcall(game.GetService, game, "VirtualInputManager")
        if okVim and svc then
            VirtualInputManager = svc
        end
    end
    if not VirtualInputManager or not VirtualInputManager.SendKeyEvent then return false end
    if UserInputService and UserInputService.GetFocusedTextBox then
        local okTb, focusedBox = pcall(UserInputService.GetFocusedTextBox, UserInputService)
        if okTb and focusedBox ~= nil then return false end
    end
    local ok = pcall(function()
        VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.F15, false, game)
        task.wait(0.02)
        VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.F15, false, game)
    end)
    if ok then
        Runtime.Cache.LastP99AfkPulseAt = os.clock()
        Runtime.Stats.AfkPulsesP99 = (Runtime.Stats.AfkPulsesP99 or 0) + 1
    end
    return ok
end

function Runtime.Helpers.PulseP99SafeIdleReset(isMobile)
    local net = Modules.Network
    if not net or type(net.Fire) ~= "function" then return false end
    local inputVal = isMobile and 7 or 0
    if Config.SpoofIdleFocusTrue then
        pcall(net.Fire, "Idle Tracking: Focus Changed", true)
    end
    local okStop = pcall(net.Fire, "Idle Tracking: Stop Timer", inputVal)
    if okStop then
        Runtime.Cache.LastP99SafeResetAt = os.clock()
        Runtime.Stats.AfkPulsesP99 = (Runtime.Stats.AfkPulsesP99 or 0) + 1
    end
    return okStop
end

local function RestoreAntiAfkNetworkHook()
    local rec = getgenv()[NET_FIRE_HOOK_KEY]
    if type(rec) == "table" then
        rec.enabled = false
        rec.runtime = nil
        rec.token = nil
        rec.config = nil
        rec.log = nil
        local hookedTarget = rec.target or Runtime.Cache.NetFireHookTarget
        local unhooked = false
        if hookedTarget and type(restorefunction) == "function" then
            local shouldRestore = true
            if type(isfunctionhooked) == "function" then
                local okH, hooked = pcall(isfunctionhooked, hookedTarget)
                shouldRestore = okH and (hooked == true)
            end
            if shouldRestore then
                local okR = pcall(restorefunction, hookedTarget)
                if okR then
                    if type(isfunctionhooked) == "function" then
                        local okH2, stillHooked = pcall(isfunctionhooked, hookedTarget)
                        unhooked = (not okH2) or (stillHooked ~= true)
                    else
                        unhooked = true
                    end
                end
            else
                unhooked = true
            end
        end
        if unhooked then
            getgenv()[NET_FIRE_HOOK_KEY] = nil
        end
    elseif rec then
        if type(restorefunction) == "function" then
            pcall(restorefunction, rec)
        end
        getgenv()[NET_FIRE_HOOK_KEY] = nil
    elseif Runtime.Cache.NetFireHookTarget and type(restorefunction) == "function" then
        pcall(restorefunction, Runtime.Cache.NetFireHookTarget)
    end
    Runtime.Cache.AntiAfkHookActive = false
    Runtime.Cache.NetFireHookTarget = nil
end

function Runtime.Helpers.DisableIdleScriptInstance(idleScript)
    if not idleScript or not (idleScript:IsA("LocalScript") or idleScript:IsA("Script")) then return false end
    pcall(function()
        idleScript.Disabled = true
    end)
    pcall(function()
        idleScript.Enabled = false
    end)
    local isDisabled = false
    local okCheck, resCheck = pcall(function()
        return idleScript.Disabled == true or idleScript.Enabled == false
    end)
    if okCheck then
        isDisabled = (resCheck == true)
    end
    if isDisabled then
        if Runtime.Cache.IdleTrackingScript ~= idleScript then
            Runtime.Cache.IdleTrackingScript = idleScript
            BindConn(idleScript:GetPropertyChangedSignal("Enabled"), function()
                if IsRunning() and Config.AntiAFK and Config.AntiAFKP99 and idleScript.Enabled then
                    pcall(function()
                        idleScript.Disabled = true
                        idleScript.Enabled = false
                    end)
                end
            end)
        end
        Runtime.Cache.IdleTrackingDisabled = true
        local mode = Runtime.Helpers.GetEffectiveAntiAfkStrategy()
        if mode == "auto" and Runtime.Cache.AntiAfkHookActive then
            RestoreAntiAfkNetworkHook()
        end
    end
    return isDisabled
end

function Runtime.Helpers.TryDisableIdleTracking()
    local ps = LocalPlayer and LocalPlayer:FindFirstChild("PlayerScripts")
    local scriptsFolder = ps and ps:FindFirstChild("Scripts")
    local coreFolder = scriptsFolder and scriptsFolder:FindFirstChild("Core")
    local idleScript = coreFolder and coreFolder:FindFirstChild("Idle Tracking")
    if idleScript and Runtime.Helpers.DisableIdleScriptInstance(idleScript) then return true end

    if not Runtime.Cache.IdleTrackingWatchBound and LocalPlayer then
        Runtime.Cache.IdleTrackingWatchBound = true
        local function attachCoreWatcher(core)
            if not core then return end
            BindConn(core.ChildAdded, function(child)
                if IsRunning() and Config.AntiAFK and Config.AntiAFKP99 and child and child.Name == "Idle Tracking" then
                    if Runtime.Helpers.DisableIdleScriptInstance(child) then
                        Log("INFO", "Disabled late-loaded Idle Tracking script.")
                    end
                end
            end)
        end
        local function attachScriptsWatcher(scripts)
            if not scripts then return end
            local c = scripts:FindFirstChild("Core")
            if c then
                attachCoreWatcher(c)
                local idle = c:FindFirstChild("Idle Tracking")
                if idle then
                    Runtime.Helpers.DisableIdleScriptInstance(idle)
                end
            else
                BindConn(scripts.ChildAdded, function(child)
                    if IsRunning() and child and child.Name == "Core" then
                        attachCoreWatcher(child)
                        local idle = child:FindFirstChild("Idle Tracking")
                        if idle then
                            Runtime.Helpers.DisableIdleScriptInstance(idle)
                        end
                    end
                end)
            end
        end
        local function attachPlayerScriptsWatcher(playerScripts)
            if not playerScripts then return end
            local s = playerScripts:FindFirstChild("Scripts")
            if s then
                attachScriptsWatcher(s)
            else
                BindConn(playerScripts.ChildAdded, function(child)
                    if IsRunning() and child and child.Name == "Scripts" then
                        attachScriptsWatcher(child)
                    end
                end)
            end
        end
        if ps then
            attachPlayerScriptsWatcher(ps)
        else
            BindConn(LocalPlayer.ChildAdded, function(child)
                if IsRunning() and child and child.Name == "PlayerScripts" then
                    attachPlayerScriptsWatcher(child)
                end
            end)
        end
    end
    return Runtime.Cache.IdleTrackingDisabled == true
end

local function EnsureAntiAfkNetworkHook()
    local _, envInfo, useHookFallback = Runtime.Helpers.GetEffectiveAntiAfkStrategy()
    if not useHookFallback then
        if Runtime.Cache.AntiAfkHookActive then
            RestoreAntiAfkNetworkHook()
        end
        return
    end
    if not envInfo.isMobile and type(getconnections) == "function" then
        pcall(function()
            for _, conn in ipairs(getconnections(RunService.RenderStepped)) do
                local src = GetLuaFunctionSource(conn and conn.Function)
                if src and string.find(src, "Idle Tracking", 1, true) then
                    if conn.Disable then
                        conn:Disable()
                    elseif conn.Disconnect then
                        conn:Disconnect()
                    end
                end
            end
        end)
    end
    local net = Modules.Network
    if not net or type(net.Fire) ~= "function" or type(hookfunction) ~= "function" then return end
    if Runtime.Cache.AntiAfkHookActive and Runtime.Cache.NetFireHookTarget == net.Fire then return end

    local existingRec = getgenv()[NET_FIRE_HOOK_KEY]
    if type(existingRec) == "table" and existingRec.installed == true and type(existingRec.orig) == "function" and existingRec.target == net.Fire then
        existingRec.runtime = Runtime
        existingRec.token = SessionToken
        existingRec.config = Config
        existingRec.log = Log
        existingRec.enabled = true
        Runtime.Cache.NetFireHookTarget = net.Fire
        Runtime.Cache.AntiAfkHookActive = true
        Log("INFO", "PS99 Anti-AFK fallback hook re-armed.")
        return
    end

    if type(isfunctionhooked) == "function" and type(restorefunction) == "function" then
        local okH, hooked = pcall(isfunctionhooked, net.Fire)
        if okH and hooked then
            pcall(restorefunction, net.Fire)
        end
    end

    local hookRec = {
        installed = false,
        enabled = true,
        runtime = Runtime,
        token = SessionToken,
        config = Config,
        log = Log,
        target = net.Fire,
        orig = nil,
    }
    local wrapper = function(eventName, ...)
        local origFire = hookRec.orig
        local rt = hookRec.runtime
        local cfg = hookRec.config
        local logFn = hookRec.log
        if hookRec.enabled and rt and rt.Running and rt.Token == hookRec.token and cfg and cfg.AntiAFK and cfg.AntiAFKP99 then
            if cfg.BlockNativeMoveServer and eventName == "Move Server" then
                rt.Stats.BlockedMoveServer = (rt.Stats.BlockedMoveServer or 0) + 1
                local now = os.clock()
                if now - (rt.Cache.LastMoveServerBlockLogAt or 0) >= 15 then
                    rt.Cache.LastMoveServerBlockLogAt = now
                    if logFn then
                        logFn("INFO", "Blocked PS99 AFK Move Server (#%d).", rt.Stats.BlockedMoveServer)
                    end
                end
                return
            elseif cfg.BlockNativeMoveServer and (eventName == "Idle Tracking: Engine Idle" or eventName == "Idle Tracking: Update Timer") then
                rt.Stats.BlockedIdleTelemetry = (rt.Stats.BlockedIdleTelemetry or 0) + 1
                return
            elseif cfg.SpoofIdleFocusTrue and eventName == "Idle Tracking: Focus Changed" then
                return origFire(eventName, true)
            end
        end
        return origFire(eventName, ...)
    end

    local hookedClosure = type(newcclosure) == "function" and newcclosure(wrapper) or wrapper
    local ok, prev = pcall(hookfunction, net.Fire, hookedClosure)
    if ok and type(prev) == "function" then
        hookRec.orig = prev
        hookRec.installed = true
        Runtime.Cache.NetFireHookTarget = net.Fire
        Runtime.Cache.AntiAfkHookActive = true
        getgenv()[NET_FIRE_HOOK_KEY] = hookRec
        Log("INFO", "PS99 Idle Tracking & Move Server PC fallback hook enabled.")
    else
        Log("DEBUG", "Failed to hook Network.Fire for PS99 Anti-AFK: %s", tostring(prev))
    end
end

local function SetupAntiAfk()
    if not Config.AntiAFK then
        RestoreAntiAfkNetworkHook()
        return
    end

    local mode, envInfo = Runtime.Helpers.GetEffectiveAntiAfkStrategy()
    local idleDisabled = Runtime.Helpers.TryDisableIdleTracking()
    local _, _, useHookFallback = Runtime.Helpers.GetEffectiveAntiAfkStrategy()

    if useHookFallback then
        EnsureAntiAfkNetworkHook()
    else
        RestoreAntiAfkNetworkHook()
    end

    Log("INFO", "Anti-AFK ready (mode=%s, mobile=%s, idleDisabled=%s, hookFallback=%s).",
        tostring(mode),
        tostring(envInfo.isMobile),
        tostring(idleDisabled),
        tostring(useHookFallback))

    if Runtime.Cache.AntiAfkLoopStarted then
        return
    end
    Runtime.Cache.AntiAfkLoopStarted = true

    BindConn(LocalPlayer.Idled, function()
        if not IsRunning() or not Config.AntiAFK then return end
        local _, curEnv = Runtime.Helpers.GetEffectiveAntiAfkStrategy()
        if Config.AntiAFKRoblox then
            PulseRobloxAntiAfk()
        end
        if Config.AntiAFKP99 then
            Runtime.Helpers.PulseP99SafeIdleReset(curEnv.isMobile)
        end
    end)

    task.spawn(function()
        if IsRunning() and Config.AntiAFK then
            if Config.AntiAFKRoblox then
                PulseRobloxAntiAfk()
            end
            if Config.AntiAFKP99 then
                Runtime.Helpers.PulseP99SafeIdleReset(envInfo.isMobile)
                if useHookFallback then
                    PulseP99AntiAfk()
                end
            end
        end

        while IsBridgeRunning() do
            local _, curEnv, curHookFallback = Runtime.Helpers.GetEffectiveAntiAfkStrategy()
            local idleWait = curHookFallback and 1 or ((Runtime.Cache.IdleTrackingDisabled == true) and 15 or 5)
            task.wait(idleWait)
            if not IsBridgeRunning() then break end
            if IsRunning() and Config.AntiAFK then
                if not Runtime.Cache.IdleTrackingDisabled then
                    Runtime.Helpers.TryDisableIdleTracking()
                end
            else
                if Runtime.Cache.AntiAfkHookActive then
                    RestoreAntiAfkNetworkHook()
                end
            end
            _, curEnv, curHookFallback = Runtime.Helpers.GetEffectiveAntiAfkStrategy()
            if curHookFallback then
                EnsureAntiAfkNetworkHook()
            elseif Runtime.Cache.AntiAfkHookActive then
                RestoreAntiAfkNetworkHook()
            end

            local now = os.clock()
            if Config.AntiAFK and Config.AntiAFKP99 and curHookFallback then
                local p99Interval = math.max(1, tonumber(Config.AntiAFKP99PulseInterval) or 6.5)
                if now - (Runtime.Cache.LastP99AfkPulseAt or 0) >= p99Interval then
                    PulseP99AntiAfk()
                end
            end
            if Config.AntiAFK then
                local rbxInterval = math.max(10, tonumber(Config.AntiAFKRobloxPulseInterval) or 45)
                if Config.AntiAFKRoblox and (now - (Runtime.Cache.LastRobloxAfkPulseAt or 0)) >= rbxInterval then
                    PulseRobloxAntiAfk()
                end
                if Config.AntiAFKP99 and (now - (Runtime.Cache.LastP99SafeResetAt or 0)) >= rbxInterval then
                    Runtime.Helpers.PulseP99SafeIdleReset(curEnv.isMobile)
                end
            end
        end
    end)
end

local function DisableNativeAutoFarmOnce()
    local af = Modules.AutoFarmCmds
    if af and af.IsEnabled and af.Disable then
        local okE, enabled = pcall(af.IsEnabled)
        if okE and enabled == true then
            pcall(af.Disable)
        end
    end
end

local function ReleaseHeldPets()
    if not Modules.PlayerPet or not Modules.PlayerPet.GetByPlayer then return end
    local releasedAny = false
    pcall(function()
        for _, pet in pairs(Modules.PlayerPet.GetByPlayer(LocalPlayer)) do
            if pet and (pet.AIHold == "PS99Core" or pet.AIHold == "PumpkinKaitun") then
                pet.AIHold = nil
                releasedAny = true
            end
        end
    end)
    if releasedAny and Modules.Signal and Modules.Signal.Fire then
        pcall(Modules.Signal.Fire, "PetAI_Reset")
    end
end

local ORIG_PET_SPEED_KEY = "_PS99KaitunCore_OrigCalcPetSpeed"
local HOOK_PET_SPEED_KEY = "_PS99KaitunCore_HookCalcPetSpeed"

local function RefreshLocalPetSpeeds(useOriginalCalc)
    local pp = Modules.PlayerPet
    if not pp or not pp.GetByPlayer then return 0 end
    local okPets, pets = pcall(pp.GetByPlayer, LocalPlayer)
    if not okPets or type(pets) ~= "table" then return 0 end

    local updated = 0
    local sampleMult = nil
    local targetMult = (not useOriginalCalc and Config.AutoBuffPetSpeed)
        and math.max(1, tonumber(Config.PetSpeedMultiplier) or 999)
        or nil

    for _, pet in pairs(pets) do
        if pet and not pet.destroyed then
            local mult = targetMult
            if not mult and type(pet.CalculateSpeedMultiplier) == "function" then
                local okM, calc = pcall(pet.CalculateSpeedMultiplier, pet)
                if okM and type(calc) == "number" and calc > 0 then
                    mult = calc
                end
            end
            if type(mult) == "number" and mult > 0 then
                sampleMult = mult
                if pet.speedMult ~= mult then
                    pet.speedMult = mult
                    updated = updated + 1
                end
                if pet.cpet and type(pet.cpet.Broadcast) == "function" then
                    local curIn = type(pet.cpet.parallelIn) == "table" and pet.cpet.parallelIn.petSpeedMult or nil
                    if curIn ~= mult then
                        pcall(pet.cpet.Broadcast, pet.cpet, "petSpeedMult", mult)
                    end
                end
            end
        end
    end
    if sampleMult ~= nil then
        Runtime.Stats.PetSpeedMult = sampleMult
    elseif targetMult ~= nil then
        Runtime.Stats.PetSpeedMult = targetMult
    end
    Runtime.Cache.LastPetSpeedRefreshAt = os.clock()
    return updated
end

local function RestorePetSpeedBuff()
    local pp = Modules.PlayerPet
    local env = getgenv()
    local orig = env[ORIG_PET_SPEED_KEY]
    local myWrapper = Runtime.Cache.PetSpeedHookWrapper
    if pp and type(orig) == "function" and (pp.CalculateSpeedMultiplier == myWrapper or pp.CalculateSpeedMultiplier == env[HOOK_PET_SPEED_KEY]) then
        local wasFrozen = type(table.isfrozen) == "function" and table.isfrozen(pp)
        if wasFrozen and type(setreadonly) == "function" then
            pcall(setreadonly, pp, false)
        end
        pcall(function()
            pp.CalculateSpeedMultiplier = orig
        end)
        if wasFrozen and type(setreadonly) == "function" then
            pcall(setreadonly, pp, true)
        end
    end
    if myWrapper ~= nil and env[HOOK_PET_SPEED_KEY] == myWrapper then
        env[HOOK_PET_SPEED_KEY] = nil
    end
    Runtime.Cache.PetSpeedHookActive = false
    Runtime.Cache.PetSpeedHookWrapper = nil
    Runtime.Cache.PetSpeedLastTargetMult = nil
    RefreshLocalPetSpeeds(true)
end

local function StepPetSpeedBuff()
    local pp = Modules.PlayerPet
    if not pp or type(pp.CalculateSpeedMultiplier) ~= "function" then return end
    local env = getgenv()
    local orig = env[ORIG_PET_SPEED_KEY]
    if type(orig) ~= "function" and pp.CalculateSpeedMultiplier ~= env[HOOK_PET_SPEED_KEY] then
        orig = pp.CalculateSpeedMultiplier
        env[ORIG_PET_SPEED_KEY] = orig
    end
    if type(orig) ~= "function" then return end

    if not Config.AutoBuffPetSpeed then
        if Runtime.Cache.PetSpeedHookActive or pp.CalculateSpeedMultiplier == env[HOOK_PET_SPEED_KEY] then
            RestorePetSpeedBuff()
        end
        return
    end

    if not Runtime.Cache.PetSpeedCreatedConnBound and pp.Created and pp.Created.Connect then
        Runtime.Cache.PetSpeedCreatedConnBound = true
        BindConn(pp.Created, function(pet)
            if not IsRunning() or not Config.AutoBuffPetSpeed then return end
            task.defer(function()
                if not IsRunning() or not Config.AutoBuffPetSpeed or not pet or pet.destroyed or pet.owner ~= LocalPlayer then return end
                local targetMult = math.max(1, tonumber(Config.PetSpeedMultiplier) or 999)
                if pet.speedMult ~= targetMult then
                    pet.speedMult = targetMult
                end
                if pet.cpet and type(pet.cpet.Broadcast) == "function" then
                    local curIn = type(pet.cpet.parallelIn) == "table" and pet.cpet.parallelIn.petSpeedMult or nil
                    if curIn ~= targetMult then
                        pcall(pet.cpet.Broadcast, pet.cpet, "petSpeedMult", targetMult)
                    end
                end
                Runtime.Stats.PetSpeedMult = targetMult
            end)
        end)
    end

    local targetMult = math.max(1, tonumber(Config.PetSpeedMultiplier) or 999)
    local myWrapper = Runtime.Cache.PetSpeedHookWrapper
    local needAttach = (type(myWrapper) ~= "function")
        or (pp.CalculateSpeedMultiplier ~= myWrapper)
        or (not Runtime.Cache.PetSpeedHookActive)
    if needAttach then
        myWrapper = function(petSelf, ...)
            if IsRunning() and Config.AutoBuffPetSpeed and petSelf and petSelf.owner == LocalPlayer then
                local cfgMult = tonumber(Config.PetSpeedMultiplier)
                if cfgMult and cfgMult > 0 then return cfgMult end
            end
            return orig(petSelf, ...)
        end
        env[HOOK_PET_SPEED_KEY] = myWrapper
        local wasFrozen = type(table.isfrozen) == "function" and table.isfrozen(pp)
        if wasFrozen and type(setreadonly) == "function" then
            pcall(setreadonly, pp, false)
        end
        local okSet = pcall(function()
            pp.CalculateSpeedMultiplier = myWrapper
        end)
        if wasFrozen and type(setreadonly) == "function" then
            pcall(setreadonly, pp, true)
        end
        if okSet then
            Runtime.Cache.PetSpeedHookWrapper = myWrapper
            Runtime.Cache.PetSpeedHookActive = true
            Runtime.Cache.PetSpeedLastTargetMult = targetMult
            Log("INFO", "Pet speed buff hook enabled (mult=%s).", tostring(targetMult))
            RefreshLocalPetSpeeds(false)
        end
        return
    end

    local now = os.clock()
    if Runtime.Cache.PetSpeedLastTargetMult ~= targetMult or (now - (Runtime.Cache.LastPetSpeedRefreshAt or 0)) >= 12.0 then
        Runtime.Cache.PetSpeedLastTargetMult = targetMult
        RefreshLocalPetSpeeds(false)
    end
end

-- ============================================================================
-- 3C. MAP & RENDER OPTIMIZER (METHOD B STRUCTURAL + CONDITIONAL BOUNDED 3D QUEUE)
-- ============================================================================
local WORLD_CLUTTER_NAMES = {
    ["PSX Portal"] = true,
    ["Border"] = true,
    ["PSX Hall"] = true,
    ["FlyBorder"] = true,
    ["GREYBOX_WIP"] = true,
    ["Tiles"] = true,
    ["__INSTANCE_SCENERY"] = true,
    ["MysteryStorePadBox"] = true,
    ["MysteryStoreBoothBloom"] = true,
    ["MysteryStoreSwap"] = true,
    ["Water"] = true,
}
local DEBRIS_PRESERVE_NAMES = {
    PERSISTENT = true,
    TravelingMerchant = true,
    Currency = true,
    GREYBOX_WIP = true,
    Ragdolls = true,
    ASSETS = true,
}
local THINGS_CLEAR_FOLDERS = {
    "Ornaments",
    "Ski Chairs",
    "BalloonGifts",
    "Hoverboards",
    "InfinityEggs",
    "VictoryScene",
    "__FAKE_INSTANCE_BREAK_ZONES",
}

local TrackedContainers = setmetatable({}, { __mode = "k" })
local HookedContainers = setmetatable({}, { __mode = "k" })

local function TrackContainer(container)
    if not container or TrackedContainers[container] then return end
    TrackedContainers[container] = true
end

local function DestroyClutterInstance(inst, defer)
    if not inst or not inst.Parent or inst == Workspace then return end
    Runtime.Stats.MapDestroyedCount = (Runtime.Stats.MapDestroyedCount or 0) + 1
    if defer then
        task.defer(function()
            if inst and inst.Parent then
                pcall(inst.Destroy, inst)
            end
        end)
    else
        pcall(inst.Destroy, inst)
    end
end

local function StripVisualObject(obj, stripCollision)
    if not obj or not obj.Parent then return end
    if obj.Name == "Highlight" and obj.Parent and obj.Parent.Name == "RenderedEggs" then return end
    if obj:IsA("BasePart") then
        local changed = false
        if obj.Transparency < 1 then
            obj.Transparency = 1
            changed = true
        end
        if obj.CastShadow then
            obj.CastShadow = false
        end
        if obj.Material ~= Enum.Material.SmoothPlastic then
            obj.Material = Enum.Material.SmoothPlastic
        end
        if stripCollision then
            if obj.CanCollide then
                obj.CanCollide = false
            end
            if obj.CanTouch then
                obj.CanTouch = false
            end
            if obj.CanQuery then
                obj.CanQuery = false
            end
        end
        if changed then
            Runtime.Stats.VisualsHiddenCount = (Runtime.Stats.VisualsHiddenCount or 0) + 1
        end
        return
    end

    if obj:IsA("Decal") or obj:IsA("Texture") then
        if obj.Transparency < 1 then
            obj.Transparency = 1
            Runtime.Stats.VisualsHiddenCount = (Runtime.Stats.VisualsHiddenCount or 0) + 1
        end
    elseif obj:IsA("ParticleEmitter") then
        if obj.Enabled or obj.Rate > 0 then
            obj.Enabled = false
            obj.Rate = 0
            Runtime.Stats.VisualsHiddenCount = (Runtime.Stats.VisualsHiddenCount or 0) + 1
        end
    elseif obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("Fire") or obj:IsA("Smoke") or obj:IsA("Sparkles") then
        if obj.Enabled then
            obj.Enabled = false
            Runtime.Stats.VisualsHiddenCount = (Runtime.Stats.VisualsHiddenCount or 0) + 1
        end
    elseif obj:IsA("Light") then
        if obj.Enabled or obj.Brightness > 0 then
            obj.Enabled = false
            obj.Brightness = 0
            Runtime.Stats.VisualsHiddenCount = (Runtime.Stats.VisualsHiddenCount or 0) + 1
        end
    elseif obj:IsA("Highlight") or obj:IsA("BillboardGui") or obj:IsA("SurfaceGui") then
        if obj.Enabled then
            obj.Enabled = false
            Runtime.Stats.VisualsHiddenCount = (Runtime.Stats.VisualsHiddenCount or 0) + 1
        end
    end
end

local function StripLocalCharacterFx(charModel)
    if not charModel then return end
    for _, d in ipairs(charModel:GetDescendants()) do
        if d:IsA("BasePart") then
            if d.CastShadow then
                d.CastShadow = false
            end
        elseif d:IsA("ParticleEmitter") then
            d.Enabled = false
            d.Rate = 0
        elseif d:IsA("Trail") or d:IsA("Beam") or d:IsA("Fire") or d:IsA("Smoke") or d:IsA("Sparkles") then
            d.Enabled = false
        elseif d:IsA("Light") then
            d.Enabled = false
            d.Brightness = 0
        end
    end
end

function Runtime.Helpers.ClearVisualQueue()
    local q = Runtime.Cache.VisualStripQueue
    if type(q) ~= "table" then return end
    table.clear(q.items)
    table.clear(q.cols)
    table.clear(q.queued)
    q.head = 1
    q.tail = 0
end

function Runtime.Helpers.EnsureVisualStripHeartbeat()
    if Runtime.Cache.VisualStripHbBound then return end
    Runtime.Cache.VisualStripHbBound = true
    BindConn(RunService.Heartbeat, function()
        local q = Runtime.Cache.VisualStripQueue
        if not q or q.head > q.tail then return end
        if not IsRunning() or not Config.OptimizeMap or (not Runtime.Cache.Is3dRenderingEnabled and not Config.HideEntityVisuals) then
            Runtime.Helpers.ClearVisualQueue()
            return
        end

        local startAt = os.clock()
        local processed = 0
        local maxOps = 120
        while q.head <= q.tail and processed < maxOps do
            local idx = q.head
            local inst = q.items[idx]
            local stripCol = q.cols[idx] == true
            q.items[idx] = nil
            q.cols[idx] = nil
            q.head = idx + 1

            if inst and inst.Parent then
                StripVisualObject(inst, stripCol)
                for _, child in ipairs(inst:GetChildren()) do
                    if not q.queued[child] and (q.tail - q.head + 1) < (q.maxSize or 2500) then
                        q.tail = q.tail + 1
                        q.items[q.tail] = child
                        q.cols[q.tail] = stripCol
                        q.queued[child] = true
                    end
                end
            end
            processed = processed + 1
            if processed >= 24 and (os.clock() - startAt) >= 0.0015 then break end
        end

        if q.head > q.tail then
            q.head = 1
            q.tail = 0
            table.clear(q.queued)
        end
    end)
end

function Runtime.Helpers.EnqueueVisualStrip(inst, stripCollision)
    if not IsRunning() or not Config.OptimizeMap then return end
    if (not Runtime.Cache.Is3dRenderingEnabled) and (not Config.HideEntityVisuals) then return end
    if not inst or not inst.Parent then return end
    local q = Runtime.Cache.VisualStripQueue
    if not q or q.queued[inst] then return end
    if (q.tail - q.head + 1) >= (q.maxSize or 2500) then return end
    Runtime.Helpers.EnsureVisualStripHeartbeat()
    q.tail = q.tail + 1
    q.items[q.tail] = inst
    q.cols[q.tail] = (stripCollision == true)
    q.queued[inst] = true
end

local function HookContainerChildAdded(container, stripCollision)
    if not container or HookedContainers[container] then return end
    HookedContainers[container] = true
    BindConn(container.ChildAdded, function(child)
        if not IsRunning() or not Config.OptimizeMap then return end
        if (not Runtime.Cache.Is3dRenderingEnabled) and (not Config.HideEntityVisuals) then return end
        Runtime.Helpers.EnqueueVisualStrip(child, stripCollision)
    end)
end

local function StripContainerTree(container, stripCollision, watchChildren, forceResweep)
    if not container or not container.Parent then return end
    if (not Runtime.Cache.Is3dRenderingEnabled) and (not Config.HideEntityVisuals) then return end
    local alreadyTracked = (TrackedContainers[container] == true)
    if alreadyTracked and not forceResweep then
        if watchChildren then
            HookContainerChildAdded(container, stripCollision)
        end
        return
    end

    TrackContainer(container)
    if watchChildren then
        HookContainerChildAdded(container, stripCollision)
    end
    Runtime.Helpers.EnqueueVisualStrip(container, stripCollision)
end

function Runtime.Helpers.SweepDebris(debrisFolder)
    local folder = debrisFolder or Workspace:FindFirstChild("__DEBRIS")
    if not folder or not folder.Parent then return end
    local swept = 0
    for _, child in ipairs(folder:GetChildren()) do
        if not child:IsA("Folder") and not DEBRIS_PRESERVE_NAMES[child.Name] then
            DestroyClutterInstance(child, true)
            swept = swept + 1
            if swept >= 64 then
                break
            end
        end
    end
end

function Runtime.Helpers.ClearFolderChildrenOnce(folder)
    if not folder or not folder.Parent then return end
    for _, child in ipairs(folder:GetChildren()) do
        DestroyClutterInstance(child, false)
    end
end

local function ApplyLightingAndEffectsOptimization()
    if not Config.OptimizeLightingAndEffects then return end
    if not Runtime.Cache.SavedLightingState then
        local savedChildren = setmetatable({}, { __mode = "k" })
        for _, child in ipairs(Lighting:GetChildren()) do
            local entry = {}
            if child:IsA("PostEffect") then
                entry.Enabled = child.Enabled
            elseif child:IsA("Atmosphere") then
                entry.Density = child.Density
                entry.Offset = child.Offset
                entry.Glare = child.Glare
                entry.Haze = child.Haze
            elseif child:IsA("Sky") then
                entry.SkyboxBk = child.SkyboxBk
                entry.SkyboxDn = child.SkyboxDn
                entry.SkyboxFt = child.SkyboxFt
                entry.SkyboxLf = child.SkyboxLf
                entry.SkyboxRt = child.SkyboxRt
                entry.SkyboxUp = child.SkyboxUp
                entry.StarCount = child.StarCount
                entry.CelestialBodiesShown = child.CelestialBodiesShown
            elseif child:IsA("Clouds") then
                entry.Enabled = child.Enabled
                entry.Cover = child.Cover
            end
            if next(entry) ~= nil then
                savedChildren[child] = entry
            end
        end
        local prevQualityLevel = nil
        local prevSavedQuality = nil
        pcall(function()
            local r = settings and settings().Rendering
            if r then
                prevQualityLevel = r.QualityLevel
                r.QualityLevel = Enum.QualityLevel.Level01
            end
        end)
        pcall(function()
            local userSettings = UserSettings()
            local ugs = userSettings and userSettings:GetService("UserGameSettings")
            if ugs then
                prevSavedQuality = ugs.SavedQualityLevel
                if ugs.SavedQualityLevel ~= Enum.SavedQualitySetting.QualityLevel1 then
                    ugs.SavedQualityLevel = Enum.SavedQualitySetting.QualityLevel1
                end
            end
        end)

        Runtime.Cache.SavedLightingState = {
            GlobalShadows = Lighting.GlobalShadows,
            FogEnd = Lighting.FogEnd,
            Brightness = Lighting.Brightness,
            EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
            EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
            RenderQualityLevel = prevQualityLevel,
            SavedQualityLevel = prevSavedQuality,
            Children = savedChildren,
        }

        local terrain = Workspace:FindFirstChildOfClass("Terrain")
        if terrain then
            pcall(function()
                terrain.Decoration = false
            end)
            terrain.WaterWaveSize = 0
            terrain.WaterWaveSpeed = 0
            terrain.WaterReflectance = 0
            terrain.WaterTransparency = 1
            if Config.ClearTerrainVoxels == true then
                pcall(function()
                    if terrain:CountCells() > 0 then
                        terrain:Clear()
                    end
                end)
            end
        end
    end

    if Lighting.GlobalShadows then
        Lighting.GlobalShadows = false
    end
    if Lighting.Brightness ~= 0 then
        Lighting.Brightness = 0
    end
    if Lighting.FogEnd < 9e8 then
        Lighting.FogEnd = 9e9
    end
    if Lighting.EnvironmentDiffuseScale ~= 0 then
        Lighting.EnvironmentDiffuseScale = 0
    end
    if Lighting.EnvironmentSpecularScale ~= 0 then
        Lighting.EnvironmentSpecularScale = 0
    end

    for _, child in ipairs(Lighting:GetChildren()) do
        if child:IsA("PostEffect") then
            if child.Enabled then
                child.Enabled = false
            end
        elseif child:IsA("Atmosphere") then
            child.Density = 0
            child.Offset = 0
            child.Glare = 0
            child.Haze = 0
        elseif child:IsA("Sky") then
            child.SkyboxBk = ""
            child.SkyboxDn = ""
            child.SkyboxFt = ""
            child.SkyboxLf = ""
            child.SkyboxRt = ""
            child.SkyboxUp = ""
            child.StarCount = 0
            child.CelestialBodiesShown = false
        elseif child:IsA("Clouds") then
            child.Enabled = false
            child.Cover = 0
        end
    end
end

local function CleanOtherPlayerCharacter(model)
    if (not Runtime.Cache.Is3dRenderingEnabled and not Config.HideEntityVisuals) or not model or model == LocalPlayer.Character or not model:IsA("Model") then return end
    local plr = Players:GetPlayerFromCharacter(model)
    local isOtherChar = (plr ~= nil and plr ~= LocalPlayer)
        or (model.Name ~= LocalPlayer.Name and model:FindFirstChildOfClass("Humanoid") ~= nil)
    if isOtherChar then
        StripContainerTree(model, true, false, false)
    end
end

do
    local PURE_VISUAL_REMOTES = {
        "TNT_Animate",
        "Pets_ReplicateChanges",
        "Random Events: Coin Jar Data",
        "Fruits: Activated",
        "Potions: Activated",
        "Potions: Expired",
        "Potions: Particles",
        "XPPotions: Particles",
        "New Machine VFX",
        "Goals_GoalCompleted",
        "Vending Machines: Update Stock",
        "Gold Machine: Activate",
        "Rainbow Machine: Activate",
    }
    local FILTERED_PET_REMOTES = {
        "Pets_ReplicateEquip",
        "Pets_ReplicateUnequip",
    }
    local VISUAL_LOOP_MARKERS = {
        "ButtonFX",
        "MysteryStoreCmds.Swap",
        "MysteryStoreCmds.Pad",
        "Instance Quests",
    }

    function Runtime.Helpers.SyncVisualRemoteMuting()
        if not Config.OptimizeMap or not Config.MuteVisualRemotes or type(getconnections) ~= "function" then
            return
        end
        local netFolder = ReplicatedStorage:FindFirstChild("Network")
        if not netFolder then return end

        local stubs = Runtime.Cache.MutedRemoteStubs
        local mutedConns = Runtime.Cache.MutedRemoteConns
        local ourMap = Runtime.Cache.OurConnMap
        CompactConnectionList(mutedConns)

        local function muteRemoteFull(remoteName)
            local remote = netFolder:FindFirstChild(remoteName)
            if not remote or not (remote:IsA("RemoteEvent") or remote:IsA("UnreliableRemoteEvent")) then return end
            local okConns, conns = pcall(getconnections, remote.OnClientEvent)
            if not okConns or type(conns) ~= "table" then return end

            local hasOurStub = (stubs[remote] ~= nil)
            local hasEnabledOther = false
            for _, conn in ipairs(conns) do
                if conn ~= stubs[remote] and not (ourMap and ourMap[conn]) then
                    if conn.Enabled ~= false then
                        if type(conn.Disable) == "function" and pcall(conn.Disable, conn) then
                            if #mutedConns < 128 then
                                table.insert(mutedConns, conn)
                            end
                        else
                            hasEnabledOther = true
                        end
                    end
                end
            end
            if not hasOurStub and not hasEnabledOther then
                local stub = remote.OnClientEvent:Connect(function() end)
                stubs[remote] = stub
                if ourMap then ourMap[stub] = true end
            end
        end

        local function muteRemoteOtherPlayers(remoteName)
            local remote = netFolder:FindFirstChild(remoteName)
            if not remote or not (remote:IsA("RemoteEvent") or remote:IsA("UnreliableRemoteEvent")) then return end
            if stubs[remote] ~= nil then return end
            local okConns, conns = pcall(getconnections, remote.OnClientEvent)
            if not okConns or type(conns) ~= "table" then return end

            local genv = (type(getgenv) == "function" and getgenv()) or _G
            if type(genv.__PS99_FILTERED_PET_ORIG) ~= "table" then
                genv.__PS99_FILTERED_PET_ORIG = setmetatable({}, { __mode = "k" })
            end

            local origFns = {}
            local disabled = {}
            for _, conn in ipairs(conns) do
                if not (ourMap and ourMap[conn]) and conn.Enabled ~= false and type(conn.Disable) == "function" and IsSafeLuaClosure(conn.Function) then
                    local okD = pcall(conn.Disable, conn)
                    if okD then
                        table.insert(disabled, conn)
                        table.insert(origFns, conn.Function)
                    end
                end
            end
            if #origFns > 0 then
                genv.__PS99_FILTERED_PET_ORIG[remote] = origFns
            elseif type(genv.__PS99_FILTERED_PET_ORIG[remote]) == "table" then
                origFns = genv.__PS99_FILTERED_PET_ORIG[remote]
            end
            if #disabled > 0 or #origFns > 0 then
                for _, c in ipairs(disabled) do
                    if #mutedConns < 128 then
                        table.insert(mutedConns, c)
                    end
                end
                local filterStub = remote.OnClientEvent:Connect(function(a1, ...)
                    if typeof(a1) == "Instance" and a1 ~= LocalPlayer then
                        return
                    end
                    for _, fn in ipairs(origFns) do
                        pcall(fn, a1, ...)
                    end
                end)
                stubs[remote] = filterStub
                if ourMap then ourMap[filterStub] = true end
            end
        end

        for _, rName in ipairs(PURE_VISUAL_REMOTES) do
            muteRemoteFull(rName)
        end
        for _, rName in ipairs(FILTERED_PET_REMOTES) do
            muteRemoteOtherPlayers(rName)
        end
    end

    function Runtime.Helpers.SyncVisualLoopSuppression()
        local shouldSuppress = Config.OptimizeMap and Config.MuteVisualRemotes and (Runtime.Cache.Is3dRenderingEnabled == false)
        local disabledList = Runtime.Cache.DisabledVisualLoopConns
        CompactConnectionList(disabledList)
        if not shouldSuppress then
            if type(disabledList) == "table" and #disabledList > 0 then
                for _, conn in ipairs(disabledList) do
                    if conn and type(conn.Enable) == "function" then
                        pcall(conn.Enable, conn)
                    end
                end
                table.clear(disabledList)
            end
            return
        end

        if type(getconnections) ~= "function" or not (debug and debug.getinfo) then return end
        local ourMap = Runtime.Cache.OurConnMap
        local muteOrbCmds = (Runtime.Cache.CustomOrbCollectorActive == true)
        local checkedFns = Runtime.Cache.CheckedVisualLoopFns
        if type(checkedFns) ~= "table" then
            checkedFns = setmetatable({}, { __mode = "k" })
            Runtime.Cache.CheckedVisualLoopFns = checkedFns
        end

        local function scanSignal(sig)
            local okC, conns = pcall(getconnections, sig)
            if not okC or type(conns) ~= "table" then return end
            for _, conn in ipairs(conns) do
                if not (ourMap and ourMap[conn]) and conn.Connected ~= false and conn.Enabled ~= false and type(conn.Disable) == "function" then
                    local fn = conn.Function
                    if IsSafeLuaClosure(fn) then
                        local tag = checkedFns[fn]
                        if tag == nil then
                            local src = GetLuaFunctionSource(fn)
                            tag = false
                            if src then
                                for _, marker in ipairs(VISUAL_LOOP_MARKERS) do
                                    if string.find(src, marker, 1, true) then
                                        tag = "marker"
                                        break
                                    end
                                end
                                if not tag and string.find(src, "OrbCmds", 1, true) then
                                    tag = "orb"
                                end
                            end
                            checkedFns[fn] = tag
                        end
                        local hit = (tag == "marker") or (muteOrbCmds and tag == "orb")
                        if hit and pcall(conn.Disable, conn) then
                            if #disabledList < 200 then
                                table.insert(disabledList, conn)
                            end
                        end
                    end
                end
            end
        end

        scanSignal(RunService.RenderStepped)
        scanSignal(RunService.Heartbeat)
    end

    function Runtime.Helpers.RestoreVisualMuting(reEnableNative)
        local stubs = Runtime.Cache.MutedRemoteStubs
        if type(stubs) == "table" then
            for remote, stub in pairs(stubs) do
                if stub then
                    pcall(stub.Disconnect, stub)
                end
                stubs[remote] = nil
            end
        end
        local mutedConns = Runtime.Cache.MutedRemoteConns
        if type(mutedConns) == "table" then
            if reEnableNative == true then
                for _, conn in ipairs(mutedConns) do
                    if conn and type(conn.Enable) == "function" then
                        pcall(conn.Enable, conn)
                    end
                end
            end
            table.clear(mutedConns)
        end
        local disabledList = Runtime.Cache.DisabledVisualLoopConns
        if type(disabledList) == "table" then
            if reEnableNative == true then
                for _, conn in ipairs(disabledList) do
                    if conn and type(conn.Enable) == "function" then
                        pcall(conn.Enable, conn)
                    end
                end
            end
            table.clear(disabledList)
        end
    end
end

function Runtime.Helpers.ApplyUltraLowRamSettings()
    if not Config.UltraLowRAM or Runtime.Cache.UltraLowRamApplied then return end
    Runtime.Cache.UltraLowRamApplied = true
    if Modules.Variables then
        if Runtime.Cache.PrevPotatoMode == nil then
            Runtime.Cache.PrevPotatoMode = Modules.Variables.PotatoMode
        end
        Modules.Variables.PotatoMode = true
    end

    local watchedGuis = Runtime.Cache.LowRamGuiWatched
    if type(watchedGuis) ~= "table" then
        watchedGuis = setmetatable({}, { __mode = "k" })
        Runtime.Cache.LowRamGuiWatched = watchedGuis
    end
    local extraHideGuis = {
        Monetization = true,
        Message = true,
        Popup = true,
        Alerts = true,
        RankRewards = true,
        Achievements = true,
        ExclusiveShop = true,
    }
    local function suppressLowRamGui(child)
        if not child or not child:IsA("ScreenGui") then return end
        local name = child.Name
        local shouldLock = false
        if name == "Notifications" then
            if Runtime.Cache.PrevNotificationsGuiEnabled == nil then
                Runtime.Cache.PrevNotificationsGuiEnabled = child.Enabled
            end
            shouldLock = true
        elseif Config.SuppressEggAnimation ~= false and (name == "EggOpenAnimation" or name == "HatchAnimation") then
            if name == "EggOpenAnimation" and Runtime.Cache.PrevEggOpenGuiEnabled == nil then
                Runtime.Cache.PrevEggOpenGuiEnabled = child.Enabled
            end
            shouldLock = true
        elseif Config.ShowKaitunUI ~= false and extraHideGuis[name] then
            if Runtime.Cache.PrevExtraGuiEnabled[child] == nil then
                Runtime.Cache.PrevExtraGuiEnabled[child] = child.Enabled
            end
            Runtime.Cache.SuppressedExtraGuis[child] = true
            shouldLock = true
        end
        if not shouldLock then return end
        if child.Enabled then
            pcall(function()
                child.Enabled = false
            end)
        end
        if not watchedGuis[child] then
            watchedGuis[child] = true
            BindConn(child:GetPropertyChangedSignal("Enabled"), function()
                if IsRunning() and Config.UltraLowRAM and child.Enabled then
                    pcall(function()
                        child.Enabled = false
                    end)
                end
            end)
        end
    end

    local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
    if pg then
        for _, child in ipairs(pg:GetChildren()) do
            suppressLowRamGui(child)
        end
        if not Runtime.Cache.EggOpenGuiConnBound then
            Runtime.Cache.EggOpenGuiConnBound = true
            BindConn(pg.ChildAdded, function(child)
                if IsRunning() and Config.UltraLowRAM then
                    suppressLowRamGui(child)
                end
            end)
        end
    end

    if Modules.Network and type(Modules.Network.Invoke) == "function" then
        task.spawn(function()
            local sc = Modules.SettingsCmds
            local hasSc = type(sc) == "table" and type(sc.Get) == "function" and type(sc.GetValue) == "function"
            local function readSetting(name)
                if hasSc then
                    local okG, strVal = pcall(sc.Get, name)
                    local okV, numVal = pcall(sc.GetValue, name)
                    return okG and strVal or nil, okV and numVal or nil
                end
                local saveData = Runtime.Helpers.GetSaveData and Runtime.Helpers.GetSaveData()
                local raw = saveData and saveData.Settings and saveData.Settings[name]
                return nil, raw
            end
            local function ensureToggleState(name, wantStr, wantNum)
                if not IsRunning() then return end
                local curStr, curNum = readSetting(name)
                if curStr == wantStr or (curStr == nil and curNum == wantNum) then return end
                if curStr == nil and curNum == nil then return end
                pcall(Modules.Network.Invoke, "Toggle Setting", name)
                task.wait(0.08)
            end
            local function ensureSliderZero(name)
                if not IsRunning() then return end
                local _, curNum = readSetting(name)
                if type(curNum) == "number" and curNum ~= 0 then
                    pcall(Modules.Network.Invoke, "Slider Setting", name, 0)
                    task.wait(0.08)
                end
            end

            -- Verified PS99 SettingsCmds values: 1="On", 2="Off"
            for _, settingName in ipairs({ "PotatoMode", "EggPotatoMode", "ReduceOrbs", "HideOwnPets" }) do
                ensureToggleState(settingName, "On", 1)
            end
            for _, settingName in ipairs({ "ShowOtherPets", "PetSFX", "NotificationsSFX", "Vibrations" }) do
                ensureToggleState(settingName, "Off", 2)
            end

            -- Multi-state ItemNotifications (1="All" -> cycle to "Off" / 2 with bounded attempts)
            for _ = 1, 6 do
                if not IsRunning() then break end
                local curStr, curNum = readSetting("ItemNotifications")
                if curStr == "Off" or curNum == 2 or (curStr == nil and curNum == nil) then break end
                local okInv = pcall(Modules.Network.Invoke, "Toggle Setting", "ItemNotifications")
                if not okInv then break end
                task.wait(0.08)
            end

            ensureSliderZero("SFX")
            ensureSliderZero("Music")
        end)
    end
end

local MAP_DECOR_FOLDER_NAMES = {
    DECORATIONS = true,
    Decorations = true,
    Props = true,
    Trees = true,
    Foliage = true,
    Clouds = true,
}

local MAP_SKIP_SUBTREE_NAMES = {
    INTERACT = true,
    PERSISTENT = true,
    SPAWNS = true,
}

local function StripMapVisualFx(rootObj)
    if not rootObj or not rootObj.Parent then return end
    local toDestroy = {}
    local function visit(node)
        if not node or not node.Parent then return end
        if node:IsA("Folder") then
            if MAP_SKIP_SUBTREE_NAMES[node.Name] then
                return
            end
            if MAP_DECOR_FOLDER_NAMES[node.Name] then
                toDestroy[#toDestroy + 1] = node
                return
            end
        elseif node:IsA("PointLight") or node:IsA("SpotLight") or node:IsA("SurfaceLight") then
            pcall(function()
                node.Enabled = false
                node.Brightness = 0
            end)
        elseif node:IsA("ParticleEmitter") or node:IsA("Trail") or node:IsA("Beam")
            or node:IsA("Fire") or node:IsA("Smoke") or node:IsA("Sparkles")
            or node:IsA("SurfaceAppearance") or node:IsA("Decal") or node:IsA("Texture") then
            toDestroy[#toDestroy + 1] = node
            return
        end
        for _, ch in ipairs(node:GetChildren()) do
            visit(ch)
        end
    end
    visit(rootObj)
    for _, inst in ipairs(toDestroy) do
        if inst and inst.Parent then
            DestroyClutterInstance(inst, false)
        end
    end
end

local function RunMapOptimizerPass()
    if not Config.OptimizeMap then return end

    local is3dOn = (Runtime.Cache.Is3dRenderingEnabled == true)
    local stripEntities = (is3dOn or Config.LowRamMode or Config.UltraLowRAM) and Config.HideEntityVisuals
    local things = Workspace:FindFirstChild("__THINGS")

    if Config.StripWorldClutter or stripEntities then
        for _, child in ipairs(Workspace:GetChildren()) do
            if Config.StripWorldClutter and WORLD_CLUTTER_NAMES[child.Name] then
                DestroyClutterInstance(child, false)
            elseif stripEntities and child:IsA("Model") and not TrackedContainers[child] then
                CleanOtherPlayerCharacter(child)
            end
        end
    end

    if Config.StripWorldClutter then
        Runtime.Helpers.SweepDebris(Workspace:FindFirstChild("__DEBRIS"))
        Runtime.Cache.LastDebrisSweepAt = os.clock()

        if not Runtime.Cache.MapVisualFxStripped then
            local mapFolder = Workspace:FindFirstChild("Map")
            if mapFolder then
                Runtime.Cache.MapVisualFxStripped = true
                StripMapVisualFx(mapFolder)
                if not HookedContainers[mapFolder] then
                    HookedContainers[mapFolder] = true
                    BindConn(mapFolder.ChildAdded, function(child)
                        if IsRunning() and Config.OptimizeMap and Config.StripWorldClutter then
                            task.defer(StripMapVisualFx, child)
                        end
                    end)
                end
            end
        end

        if things then
            for _, folderName in ipairs(THINGS_CLEAR_FOLDERS) do
                Runtime.Helpers.ClearFolderChildrenOnce(things:FindFirstChild(folderName))
            end

            if Config.UltraLowRAM then
                for _, subName in ipairs({ "Eggs", "ShinyRelics", "ZoneEggs" }) do
                    local subFolder = things:FindFirstChild(subName)
                    if subFolder and not TrackedContainers[subFolder] then
                        TrackContainer(subFolder)
                        Runtime.Helpers.ClearFolderChildrenOnce(subFolder)
                    end
                end
            end
        end
    end

    if stripEntities and things then
        for _, entityFolderName in ipairs({ "Breakables", "CustomEggs", "Pets", "PetsHidden", "Orbs" }) do
            StripContainerTree(things:FindFirstChild(entityFolderName), false, true, false)
        end

        -- Strip visuals on other players' plots only (never modify LocalPlayer's active plot)
        local plotsFolder = things:FindFirstChild("Plots")
        if plotsFolder then
            local myPlotModel = nil
            if Modules.ClientPlot and type(Modules.ClientPlot.GetLocal) == "function" then
                local okP, lp = pcall(Modules.ClientPlot.GetLocal, "MysteryStore")
                if okP and lp and type(lp.GetModel) == "function" then
                    local okM, mdl = pcall(lp.GetModel, lp)
                    if okM then myPlotModel = mdl end
                end
            end
            if myPlotModel then
                for _, pModel in ipairs(plotsFolder:GetChildren()) do
                    if pModel ~= myPlotModel then
                        StripContainerTree(pModel, false, false, false)
                    end
                end
            end
        end
    end

    Runtime.Cache.MapClutterCleared = true
end

local function HookOtherPlayerEvents(plr)
    if not plr or plr == LocalPlayer then return end
    local charConns = Runtime.Cache.PlayerCharConns
    if charConns[plr] then
        pcall(charConns[plr].Disconnect, charConns[plr])
        charConns[plr] = nil
    end
    if plr.Character and Config.OptimizeMap and Config.HideEntityVisuals then
        CleanOtherPlayerCharacter(plr.Character)
    end
    charConns[plr] = BindConn(plr.CharacterAdded, function(char)
        if IsRunning() and Config.OptimizeMap and Config.HideEntityVisuals then
            Runtime.Helpers.EnqueueVisualStrip(char, true)
        end
    end)
end

local function SetupMapOptimizer()
    if not Config.OptimizeMap then return end
    if Config.UltraLowRAM then
        Runtime.Helpers.ApplyUltraLowRamSettings()
    end
    if Config.MuteVisualRemotes then
        pcall(Runtime.Helpers.SyncVisualRemoteMuting)
        pcall(Runtime.Helpers.SyncVisualLoopSuppression)
    end
    if not Runtime.Cache.MapOptimizerInitialized then
        Runtime.Cache.MapOptimizerInitialized = true
        ApplyLightingAndEffectsOptimization()
        local myChar = LocalPlayer.Character
        if myChar and Config.OptimizeLightingAndEffects then
            StripLocalCharacterFx(myChar)
        end

        for _, plr in ipairs(Players:GetPlayers()) do
            HookOtherPlayerEvents(plr)
        end
        BindConn(Players.PlayerAdded, HookOtherPlayerEvents)
        BindConn(Players.PlayerRemoving, function(plr)
            local charConns = Runtime.Cache.PlayerCharConns
            local c = charConns and charConns[plr]
            if c then
                pcall(c.Disconnect, c)
                charConns[plr] = nil
            end
        end)

        BindConn(Workspace.ChildAdded, function(child)
            if not IsRunning() or not Config.OptimizeMap or not child then return end
            if Config.StripWorldClutter and WORLD_CLUTTER_NAMES[child.Name] then
                task.defer(DestroyClutterInstance, child, false)
                return
            end
            if not Runtime.Cache.Is3dRenderingEnabled and not Config.HideEntityVisuals then return end
            if Config.HideEntityVisuals and child:IsA("Model") then
                CleanOtherPlayerCharacter(child)
            end
        end)

        BindConn(Lighting.ChildAdded, function()
            if IsRunning() and Config.OptimizeMap and Config.OptimizeLightingAndEffects then
                task.defer(ApplyLightingAndEffectsOptimization)
            end
        end)

        BindConn(LocalPlayer.CharacterAdded, function(char)
            if IsRunning() and Config.OptimizeMap and Config.OptimizeLightingAndEffects then
                task.defer(StripLocalCharacterFx, char)
            end
        end)
    end

    task.spawn(function()
        RunMapOptimizerPass()
        Runtime.Cache.LastOptimizeScanAt = os.clock()
        Log("INFO", "Map optimizer active (3dOn=%s, destroyed=%d, visualsHidden=%d).",
            tostring(Runtime.Cache.Is3dRenderingEnabled == true),
            tonumber(Runtime.Stats.MapDestroyedCount) or 0,
            tonumber(Runtime.Stats.VisualsHiddenCount) or 0)
    end)
end

function Runtime.Helpers.On3dRenderingChanged(active)
    if not IsRunning() then return end
    if Config.MuteVisualRemotes then
        pcall(Runtime.Helpers.SyncVisualLoopSuppression)
    end
    if not active then
        if not Config.HideEntityVisuals then
            Runtime.Helpers.ClearVisualQueue()
        end
        return
    end
    if Config.OptimizeMap then
        table.clear(TrackedContainers)
        RunMapOptimizerPass()
    end
end

local function StepMapOptimizer()
    if not Config.OptimizeMap then return end
    local now = os.clock()
    if not Runtime.Cache.MapClutterCleared then
        Runtime.Cache.LastOptimizeScanAt = now
        RunMapOptimizerPass()
        return
    end

    if Config.StripWorldClutter and (now - (Runtime.Cache.LastDebrisSweepAt or 0)) >= 30.0 then
        Runtime.Cache.LastDebrisSweepAt = now
        Runtime.Helpers.SweepDebris(Workspace:FindFirstChild("__DEBRIS"))
    end

    if (now - (Runtime.Cache.LastConnPruneAt or 0)) >= 15.0 then
        Runtime.Cache.LastConnPruneAt = now
        Runtime.Helpers.PruneConnections()
    end

    if Config.MuteVisualRemotes and (now - (Runtime.Cache.LastVisualSyncAt or 0)) >= 45.0 then
        Runtime.Cache.LastVisualSyncAt = now
        pcall(Runtime.Helpers.SyncVisualRemoteMuting)
        pcall(Runtime.Helpers.SyncVisualLoopSuppression)
    end

    if Config.HideEntityVisuals and (Runtime.Cache.Is3dRenderingEnabled or Config.LowRamMode or Config.UltraLowRAM) then
        local interval = math.max(5.0, tonumber(Config.OptimizeScanInterval) or 15.0)
        if now - (Runtime.Cache.LastOptimizeScanAt or 0) >= interval then
            Runtime.Cache.LastOptimizeScanAt = now
            RunMapOptimizerPass()
        end
    end
end

local function RestoreMapOptimizer(reEnableNative)
    Runtime.Helpers.ClearVisualQueue()
    if Runtime.Helpers.RestoreVisualMuting then
        pcall(Runtime.Helpers.RestoreVisualMuting, reEnableNative)
    end
    Runtime.Cache.MapVisualFxStripped = false
    if Runtime.Cache.PrevPotatoMode ~= nil and Modules.Variables then
        Modules.Variables.PotatoMode = Runtime.Cache.PrevPotatoMode
        Runtime.Cache.PrevPotatoMode = nil
    end
    local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
    if pg then
        if Runtime.Cache.PrevNotificationsGuiEnabled ~= nil then
            local notifsGui = pg:FindFirstChild("Notifications")
            if notifsGui and notifsGui:IsA("ScreenGui") then
                pcall(function()
                    notifsGui.Enabled = Runtime.Cache.PrevNotificationsGuiEnabled
                end)
            end
            Runtime.Cache.PrevNotificationsGuiEnabled = nil
        end
        if Runtime.Cache.PrevEggOpenGuiEnabled ~= nil then
            local eggGui = pg:FindFirstChild("EggOpenAnimation")
            if eggGui and eggGui:IsA("ScreenGui") then
                pcall(function()
                    eggGui.Enabled = Runtime.Cache.PrevEggOpenGuiEnabled
                end)
            end
            Runtime.Cache.PrevEggOpenGuiEnabled = nil
        end
    end
    if type(Runtime.Cache.SuppressedExtraGuis) == "table" and type(Runtime.Cache.PrevExtraGuiEnabled) == "table" then
        for guiInst in pairs(Runtime.Cache.SuppressedExtraGuis) do
            if guiInst and guiInst.Parent and guiInst:IsA("ScreenGui") then
                local prevEn = Runtime.Cache.PrevExtraGuiEnabled[guiInst]
                if prevEn ~= nil then
                    pcall(function()
                        guiInst.Enabled = prevEn
                    end)
                end
            end
        end
        table.clear(Runtime.Cache.SuppressedExtraGuis)
        table.clear(Runtime.Cache.PrevExtraGuiEnabled)
    end
    Runtime.Cache.EggOpenGuiConnBound = false
    if type(Runtime.Cache.LowRamGuiWatched) == "table" then
        table.clear(Runtime.Cache.LowRamGuiWatched)
    end
    Runtime.Cache.UltraLowRamApplied = false
    Runtime.Cache.MapClutterCleared = false

    local charConns = Runtime.Cache.PlayerCharConns
    if type(charConns) == "table" then
        for _, c in pairs(charConns) do
            if c then
                pcall(c.Disconnect, c)
            end
        end
        table.clear(charConns)
    end

    local saved = Runtime.Cache.SavedLightingState
    if type(saved) == "table" then
        pcall(function()
            Lighting.GlobalShadows = saved.GlobalShadows
            Lighting.FogEnd = saved.FogEnd
            Lighting.Brightness = saved.Brightness
            Lighting.EnvironmentDiffuseScale = saved.EnvironmentDiffuseScale
            Lighting.EnvironmentSpecularScale = saved.EnvironmentSpecularScale
        end)
        if saved.RenderQualityLevel ~= nil then
            pcall(function()
                local r = settings and settings().Rendering
                if r then
                    r.QualityLevel = saved.RenderQualityLevel
                end
            end)
        end
        if saved.SavedQualityLevel ~= nil then
            pcall(function()
                local userSettings = UserSettings()
                local ugs = userSettings and userSettings:GetService("UserGameSettings")
                if ugs then
                    ugs.SavedQualityLevel = saved.SavedQualityLevel
                end
            end)
        end
        if type(saved.Children) == "table" then
            for inst, props in pairs(saved.Children) do
                if inst and inst.Parent then
                    pcall(function()
                        for k, v in pairs(props) do
                            (inst :: any)[k] = v
                        end
                    end)
                end
            end
        end
        Runtime.Cache.SavedLightingState = nil
    end
    table.clear(TrackedContainers)
    table.clear(HookedContainers)
    Runtime.Cache.MapOptimizerInitialized = false
end

Runtime.Teardown = function()
    Runtime.Running = false
    for _, conn in ipairs(Connections) do
        pcall(function()
            conn:Disconnect()
        end)
    end
    table.clear(Connections)
    CleanupKaitunDashboard()
    RestorePetSpeedBuff()
    RestoreAntiAfkNetworkHook()
    Runtime.Cache.CustomOrbCollectorActive = false
    RestoreMapOptimizer(false)
    ReleaseHeldPets()
    Runtime.Cache.MachineSessionDepth = 0
    Runtime.Cache.HatchYieldUntil = 0
    Runtime.Cache.HatchInFlight = false
    Runtime.Cache.MoveLockUntil = 0
    if type(Runtime.Cache.WarnThrottle) == "table" then
        table.clear(Runtime.Cache.WarnThrottle)
    end
    Runtime.Cache.MailRecipientIdx = 0
    Runtime.Cache.MailMessageCooldownUntil = 0
    if type(Runtime.Cache.MailFailCooldownByKey) == "table" then
        table.clear(Runtime.Cache.MailFailCooldownByKey)
    end
    if type(Runtime.Cache.MailPetFirstSeen) == "table" then
        table.clear(Runtime.Cache.MailPetFirstSeen)
    end
    Log("INFO", "Previous session cleaned up.")
end
getgenv()[GEN_KEY] = Runtime
getgenv()._PS99KaitunCore = Runtime
getgenv()._PumpkinTycoonKaitun = Runtime

-- ============================================================================
-- 4. CORE HELPER UTILITIES
-- ============================================================================
Runtime.Helpers = Runtime.Helpers or {}

local function GetCharacter()
    local char = LocalPlayer.Character
    local hrp = char and (char.PrimaryPart or char:FindFirstChild("HumanoidRootPart"))
    return char, hrp
end

local function WaitReady()
    local startAt = os.clock()
    local lastLogAt = 0

    while IsBridgeRunning() do
        local _, hrp = GetCharacter()
        local loadedAttr = LocalPlayer:GetAttribute("__LOADED") == true
        local hasGui = LocalPlayer:FindFirstChild("PlayerGui") ~= nil
        local saveOk, saveData = pcall(function()
            return Modules.Save and Modules.Save.Get and Modules.Save.Get()
        end)

        if loadedAttr and hasGui and hrp and saveOk and type(saveData) == "table" then return true end

        local elapsed = os.clock() - startAt
        if (lastLogAt == 0 and elapsed >= 2) or (lastLogAt > 0 and elapsed - lastLogAt >= 15) then
            lastLogAt = elapsed
            local missing = not loadedAttr and "LocalPlayer.__LOADED"
                or (not hasGui and "PlayerGui")
                or (not hrp and "HumanoidRootPart")
                or "SaveData"
            Log("INFO", "Waiting for character and player data (stage=%s, elapsed=%.1fs)...", missing, elapsed)
        end
        task.wait(0.25)
    end
    return false
end

local function HorizontalDist(a, b)
    local dx = a.X - b.X
    local dz = a.Z - b.Z
    return math.sqrt(dx * dx + dz * dz)
end

local function MoveNear(targetPos, minThreshold)
    local _, hrp = GetCharacter()
    if not hrp or not targetPos then return false end
    local dist = HorizontalDist(hrp.Position, targetPos)
    if dist <= (minThreshold or 14) then return true end
    -- Offset cleanly on the same Y+2 plane to avoid lodging inside models
    hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 2.5, 4))
    Runtime.Cache.LastTeleportAt = os.clock()
    return true
end

local function IsMoveLocked()
    return (Runtime.Cache.MoveLockUntil or 0) > os.clock()
end

local function AcquireMoveLock(durationSec)
    local untilTs = os.clock() + (tonumber(durationSec) or 3.0)
    if untilTs > (Runtime.Cache.MoveLockUntil or 0) then
        Runtime.Cache.MoveLockUntil = untilTs
    end
end

local function ReleaseMoveLock()
    Runtime.Cache.MoveLockUntil = 0
end

--- Close a machine UI modal only when TabController confirms that specific machine tab is open.
local function CloseMachineTab(machineName)
    local tc = Modules.TabController
    if not tc or type(machineName) ~= "string" then return end
    if type(tc.IsOpen) ~= "function" or type(tc.CloseTab) ~= "function" then return end
    local okOpen, isOpen = pcall(tc.IsOpen, machineName)
    if okOpen and isOpen == true then
        pcall(tc.CloseTab)
    end
end

--- Acquire a nested machine session lock and pause active AutoHatch cleanly before moving.
local function BeginMachineSession(waitTimeoutSec)
    Runtime.Cache.MachineSessionDepth = (Runtime.Cache.MachineSessionDepth or 0) + 1
    local lockSec = 4.0
    Runtime.Cache.HatchYieldUntil = math.max(Runtime.Cache.HatchYieldUntil or 0, os.clock() + lockSec)
    AcquireMoveLock(lockSec)

    if Runtime.Cache.MachineSessionDepth == 1 then
        local deadline = os.clock() + (tonumber(waitTimeoutSec) or 1.5)
        while IsRunning() and Runtime.Cache.HatchInFlight and os.clock() < deadline do
            Runtime.Cache.HatchYieldUntil = math.max(Runtime.Cache.HatchYieldUntil or 0, os.clock() + lockSec)
            AcquireMoveLock(lockSec)
            task.wait(0.03)
        end
    end
end

--- Extend both MoveLock and HatchYieldUntil during multi-invoke machine batches.
local function ExtendMachineSession(lockSec)
    local dur = tonumber(lockSec) or 4.0
    if (Runtime.Cache.MachineSessionDepth or 0) > 0 then
        Runtime.Cache.HatchYieldUntil = math.max(Runtime.Cache.HatchYieldUntil or 0, os.clock() + dur)
    end
    AcquireMoveLock(dur)
end

local function EndMachineSession()
    local depth = math.max(0, (Runtime.Cache.MachineSessionDepth or 1) - 1)
    Runtime.Cache.MachineSessionDepth = depth
    if depth == 0 then
        Runtime.Cache.HatchYieldUntil = 0
        ReleaseMoveLock()
    end
end

--- Run a callback across one or more machine visits while holding MoveLock and pausing AutoHatch.
local function WithMachineSession(callback)
    BeginMachineSession(1.5)
    local ok, err = pcall(callback)
    EndMachineSession()
    if not ok then
        Log("DEBUG", "Machine session error: %s", tostring(err))
        return false
    end
    return true
end

local function IsMobileLowFpsEnv()
    local envInfo = Runtime.Helpers and Runtime.Helpers.DetectMobileAntiAfk and Runtime.Helpers.DetectMobileAntiAfk()
    return (envInfo and envInfo.isMobile == true) or (Config.UltraLowRAM == true)
end

local function GetCurrency(currencyId)
    if Modules.CurrencyCmds and Modules.CurrencyCmds.Get then
        local ok, val = pcall(Modules.CurrencyCmds.Get, currencyId)
        if ok and type(val) == "number" then return val end
    end
    return 0
end

Runtime.Helpers = Runtime.Helpers or {}

function Runtime.Helpers.GetSaveData()
    if not Modules.Save or type(Modules.Save.Get) ~= "function" then return nil end
    local ok, saveData = pcall(Modules.Save.Get)
    return (ok and type(saveData) == "table") and saveData or nil
end

function Runtime.Helpers.GetSaveInventory(subKey)
    local saveData = Runtime.Helpers.GetSaveData()
    local inv = saveData and saveData.Inventory
    local tbl = type(inv) == "table" and inv[subKey] or nil
    return type(tbl) == "table" and tbl or nil
end

function Runtime.Helpers.GetChaseCategory(petId, pd)
    if type(pd) == "table" then
        if pd.gargantuan == true then return "Gargantuan" end
        if pd.titanic == true then return "Titanic" end
        if pd.huge == true then return "Huge" end
    end
    if type(petId) == "string" then
        if string.sub(petId, 1, 11) == "Gargantuan " then return "Gargantuan" end
        if string.sub(petId, 1, 8) == "Titanic " then return "Titanic" end
        if string.sub(petId, 1, 5) == "Huge " then return "Huge" end
    end
    return nil
end

function Runtime.Helpers.GetMaxEquippedPets()
    if Modules.PetCmds and type(Modules.PetCmds.GetMaxEquipped) == "function" then
        local ok, m = pcall(Modules.PetCmds.GetMaxEquipped)
        if ok and type(m) == "number" and m >= 1 then return math.floor(m) end
    end
    return 4
end

function Runtime.Helpers.FormatCommas(value, invalidFallback)
    if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
        return invalidFallback or "0"
    end
    local digits = string.format("%.0f", math.floor(value))
    return (digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function GetFlag(keyName, fallback)
    local FFlags = Modules.FFlags
    if FFlags and FFlags.Keys and FFlags.Get then
        local k = FFlags.Keys[keyName]
        if k ~= nil then
            local ok, v = pcall(FFlags.Get, k)
            if ok and v ~= nil then return v end
        end
    end
    return fallback
end

local function SafeDirLookup(dirTable, key)
    if type(dirTable) ~= "table" or key == nil then return nil end
    local rawVal = rawget(dirTable, key)
    if rawVal ~= nil then return rawVal end
    if getmetatable(dirTable) ~= nil then
        local ok, val = pcall(function()
            return dirTable[key]
        end)
        if ok then return val end
    end
    return nil
end
Runtime.Helpers.SafeDirLookup = SafeDirLookup
function Runtime.Helpers.CallWithSavedIdentity(fn, ...)
    if type(fn) ~= "function" then return false, "not_function" end
    local savedId = nil
    if type(getthreadidentity) == "function" and type(setthreadidentity) == "function" then
        local okId, curId = pcall(getthreadidentity)
        if okId and type(curId) == "number" then
            savedId = curId
        end
    end
    local results = { pcall(fn, ...) }
    if savedId ~= nil then
        pcall(setthreadidentity, savedId)
    end
    return table.unpack(results)
end
Runtime.Helpers.ApplyFpsCap = Runtime.Helpers.ApplyFpsCap
Runtime.Helpers.Set3dRenderingSafe = Set3dRenderingSafe
Runtime.Helpers.SetupAntiAfk = SetupAntiAfk
Runtime.Helpers.StepPetSpeedBuff = StepPetSpeedBuff
Runtime.Helpers.RestorePetSpeedBuff = RestorePetSpeedBuff
Runtime.Helpers.RestoreAntiAfkNetworkHook = RestoreAntiAfkNetworkHook
Runtime.Helpers.SetupMapOptimizer = SetupMapOptimizer
Runtime.Helpers.RestoreMapOptimizer = RestoreMapOptimizer
Runtime.Helpers.StepMapOptimizer = StepMapOptimizer
Runtime.Helpers.DisableNativeAutoFarmOnce = DisableNativeAutoFarmOnce

-- === MODULE: 02_core_config_bridge.lua ===
-- ============================================================================
-- 3D. LIVE CONFIG BRIDGE (Reads oc_bridge/script_config.json with zero-restart hot apply)
-- ============================================================================
do
    Runtime.Bridge = Runtime.Bridge or {
        Version = 1,
        ActiveRev = -1,
        ConfigApplied = false,
        LastSyncAt = 0,
        RawTextCache = {},
        DecodedCache = {},
        ReplaceTables = {
            MailItems = true,
            MailUsernames = true,
            WebhookCategories = true,
            SquishyAllowedBoosts = true,
        },
    }
    Runtime.Bridge.RawTextCache = Runtime.Bridge.RawTextCache or {}
    Runtime.Bridge.DecodedCache = Runtime.Bridge.DecodedCache or {}

    local function DeepCopy(val)
        if type(val) ~= "table" then return val end
        local copy = {}
        for k, v in pairs(val) do
            copy[k] = DeepCopy(v)
        end
        return copy
    end

    local _g = (type(getgenv) == "function" and getgenv()) or _G
    if not Runtime.Bridge.BootBaseline then
        Runtime.Bridge.BootBaseline = DeepCopy(_g.__PS99_KAITUN_BOOT_BASELINE or DEFAULT_CONFIG)
    end
    if not Runtime.Bridge.DefaultBaseline then
        Runtime.Bridge.DefaultBaseline = DeepCopy(_g.__PS99_KAITUN_DEFAULT_BASELINE or DEFAULT_CONFIG)
    end

    local function ReadJsonFileSafe(path)
        if type(isfile) ~= "function" or type(readfile) ~= "function" then
            return nil
        end
        local okExists, exists = pcall(isfile, path)
        if not okExists or exists ~= true then
            Runtime.Bridge.RawTextCache[path] = nil
            Runtime.Bridge.DecodedCache[path] = nil
            return nil
        end
        local okRead, raw = pcall(readfile, path)
        if not okRead or type(raw) ~= "string" or raw == "" then
            Runtime.Bridge.RawTextCache[path] = nil
            Runtime.Bridge.DecodedCache[path] = nil
            return nil
        end
        if Runtime.Bridge.RawTextCache[path] == raw and type(Runtime.Bridge.DecodedCache[path]) == "table" then
            return Runtime.Bridge.DecodedCache[path]
        end
        local okDec, decoded = pcall(function()
            return HttpService:JSONDecode(raw)
        end)
        if okDec and type(decoded) == "table" then
            Runtime.Bridge.RawTextCache[path] = raw
            Runtime.Bridge.DecodedCache[path] = decoded
            return decoded
        end
        return nil
    end

    function Runtime.Bridge.ReadLatestPayload()
        local uid = LocalPlayer and tostring(LocalPlayer.UserId or "") or ""
        local rootData = ReadJsonFileSafe("oc_bridge/script_config.json")
        local acctData = (uid ~= "" and uid ~= "0") and ReadJsonFileSafe("oc_bridge/" .. uid .. "/script_config.json") or nil

        local chosen = nil
        local sourcePath = nil
        if type(acctData) == "table" and type(rootData) == "table" then
            local aRev = tonumber(acctData._rev) or -1
            local rRev = tonumber(rootData._rev) or -1
            if aRev >= rRev then
                chosen = acctData
                sourcePath = "oc_bridge/" .. uid .. "/script_config.json"
            else
                chosen = rootData
                sourcePath = "oc_bridge/script_config.json"
            end
        elseif type(acctData) == "table" then
            chosen = acctData
            sourcePath = "oc_bridge/" .. uid .. "/script_config.json"
        elseif type(rootData) == "table" then
            chosen = rootData
            sourcePath = "oc_bridge/script_config.json"
        end
        return chosen, sourcePath
    end

    local function NormalizeSpecialField(key, val)
        if key == "Debug" or key == "UltraLowRAM" then
            if type(val) == "string" then
                local low = string.lower(val)
                if low == "true" then return true end
                if low == "false" then return false end
                if low == "auto" then
                    local envInfo = Runtime.Helpers.DetectMobileAntiAfk and Runtime.Helpers.DetectMobileAntiAfk()
                    local isMobile = envInfo and envInfo.isMobile == true
                    if key == "UltraLowRAM" then return isMobile end
                    return not isMobile
                end
            end
            return val == true
        end
        return val
    end

    function Runtime.Bridge.ApplyPayload(payload, isInitial)
        if type(payload) ~= "table" then return false end
        local rev = tonumber(payload._rev)
        if (not isInitial) and rev ~= nil and rev == Runtime.Bridge.ActiveRev and Runtime.Bridge.ConfigApplied then
            return false
        end

        local cfgMap = type(payload.config) == "table" and payload.config or payload
        local prevEnabled = Config.Enabled == true
        local prevLowRam = Config.LowRamMode ~= false
        local prevShowUI = Config.ShowKaitunUI ~= false
        local prevFps = tonumber(Config.FPSCap) or 0
        local prevUltra = Config.UltraLowRAM
        local prevOptMap = Config.OptimizeMap == true
        local prevHideEntity = Config.HideEntityVisuals == true
        local prevMuteRemotes = Config.MuteVisualRemotes == true
        local prevAntiAfk = Config.AntiAFK == true
        local prevAntiAfkMode = tostring(Config.AntiAfkMode or "auto")
        local prevPetSpeed = Config.AutoBuffPetSpeed == true
        local prevPetMult = tonumber(Config.PetSpeedMultiplier) or 999
        local prevAutoMail = Config.AutoMail == true
        local prevWebhookUrl = tostring(Config.WebhookUrl or "")
        local prevWebhookEn = Config.WebhookEnabled == true
        local prevSquishyEn = Config.SquishyTradingEnabled == true

        -- Reset known defaults from BootBaseline before applying remote keys so cleared fields actually reset.
        local baseline = Runtime.Bridge.BootBaseline or DEFAULT_CONFIG
        for k, v in pairs(baseline) do
            if type(v) == "table" then
                Config[k] = DeepCopy(v)
            else
                Config[k] = v
            end
        end

        for k, v in pairs(cfgMap) do
            if type(k) == "string" and string.sub(k, 1, 1) ~= "_" then
                if k == "MailUsernames" and type(v) == "string" then
                    Config[k] = v
                elseif Runtime.Bridge.ReplaceTables[k] then
                    Config[k] = (type(v) == "table") and DeepCopy(v) or DeepCopy(baseline[k] or {})
                elseif type(v) == "table" then
                    Config[k] = DeepCopy(v)
                else
                    Config[k] = NormalizeSpecialField(k, v)
                end
            end
        end

        -- Map unified LowRamMode toggle and ensure Debug/UltraLowRAM/ClearTerrainVoxels remain resolved booleans
        if cfgMap.LowRamMode ~= nil then
            local lr = (cfgMap.LowRamMode == true)
            Config.LowRamMode = lr
            if cfgMap.ShowKaitunUI == nil then Config.ShowKaitunUI = lr end
            if cfgMap.OptimizeMap == nil then Config.OptimizeMap = lr end
            if cfgMap.UltraLowRAM == nil then Config.UltraLowRAM = lr end
            if cfgMap.StripWorldClutter == nil then Config.StripWorldClutter = lr end
            if cfgMap.OptimizeLightingAndEffects == nil then Config.OptimizeLightingAndEffects = lr end
            if cfgMap.HideEntityVisuals == nil then Config.HideEntityVisuals = lr end
            if cfgMap.MuteVisualRemotes == nil then Config.MuteVisualRemotes = lr end
        else
            Config.LowRamMode = (Config.LowRamMode ~= false)
        end
        Config.Debug = NormalizeSpecialField("Debug", Config.Debug)
        Config.UltraLowRAM = NormalizeSpecialField("UltraLowRAM", Config.UltraLowRAM)
        if type(Config.ClearTerrainVoxels) == "string" then
            local lowCtv = string.lower(Config.ClearTerrainVoxels)
            Config.ClearTerrainVoxels = (lowCtv == "auto") and (Config.LowRamMode and Config.UltraLowRAM) or (lowCtv == "true")
        else
            Config.ClearTerrainVoxels = (Config.ClearTerrainVoxels == true)
        end
        Config.MuteVisualRemotes = (Config.MuteVisualRemotes ~= false) and Config.LowRamMode

        if rev ~= nil then
            Runtime.Bridge.ActiveRev = rev
        end
        Runtime.Bridge.ConfigApplied = true
        Runtime.Bridge.LastSyncAt = os.clock()

        if not isInitial then
            local nowEnabled = Config.Enabled == true
            local nowShowUI = Config.ShowKaitunUI ~= false
            local nowFps = tonumber(Config.FPSCap) or 0
            local nowOptMap = Config.OptimizeMap == true
            local nowAntiAfk = Config.AntiAFK == true
            local nowAntiAfkMode = tostring(Config.AntiAfkMode or "auto")
            local nowPetSpeed = Config.AutoBuffPetSpeed == true
            local nowPetMult = tonumber(Config.PetSpeedMultiplier) or 999
            local nowAutoMail = Config.AutoMail == true

            if prevEnabled and not nowEnabled then
                Runtime.Stats.Phase = "Paused (Live Config)"
                if Runtime.Helpers.RestorePetSpeedBuff then pcall(Runtime.Helpers.RestorePetSpeedBuff) end
                if Runtime.Helpers.RestoreAntiAfkNetworkHook then pcall(Runtime.Helpers.RestoreAntiAfkNetworkHook) end
                Log("INFO", "Live Config applied (rev=%s): paused via Enabled=false.", tostring(Runtime.Bridge.ActiveRev))
                return true
            end

            if (not prevEnabled) and nowEnabled then
                Runtime.Stats.Phase = "Resuming"
            end

            if nowShowUI ~= prevShowUI or ((not prevEnabled) and nowEnabled) then
                if not nowShowUI then
                    if Runtime.Helpers.CleanupKaitunDashboard then pcall(Runtime.Helpers.CleanupKaitunDashboard) end
                    if Runtime.Helpers.Set3dRenderingSafe then pcall(Runtime.Helpers.Set3dRenderingSafe, true) end
                elseif IsRunning() then
                    if not (Runtime.Cache.KaitunGui and Runtime.Cache.KaitunGui.Parent) then
                        if Runtime.Helpers.InitKaitunDashboard then pcall(Runtime.Helpers.InitKaitunDashboard) end
                    end
                end
            end

            if nowFps ~= prevFps or Config.UltraLowRAM ~= prevUltra or Config.LowRamMode ~= prevLowRam or ((not prevEnabled) and nowEnabled) then
                if nowFps > 0 and Runtime.Helpers.ApplyFpsCap then
                    Runtime.Cache.ActiveFpsCap = nil
                    pcall(Runtime.Helpers.ApplyFpsCap, nowFps, true)
                elseif prevFps > 0 and nowFps <= 0 and Runtime.Helpers.RestoreFpsCap then
                    pcall(Runtime.Helpers.RestoreFpsCap)
                    if Runtime.Helpers.SyncFpsCapFor3d then
                        pcall(Runtime.Helpers.SyncFpsCapFor3d, Runtime.Cache.Is3dRenderingEnabled == true)
                    end
                end
            end

            if nowAntiAfk ~= prevAntiAfk or nowAntiAfkMode ~= prevAntiAfkMode or ((not prevEnabled) and nowEnabled) then
                if Runtime.Helpers.SetupAntiAfk then pcall(Runtime.Helpers.SetupAntiAfk) end
            end

            if nowPetSpeed ~= prevPetSpeed or nowPetMult ~= prevPetMult or ((not prevEnabled) and nowEnabled) then
                if Runtime.Helpers.StepPetSpeedBuff then pcall(Runtime.Helpers.StepPetSpeedBuff) end
            end

            if nowOptMap ~= prevOptMap
                or (Config.HideEntityVisuals == true) ~= prevHideEntity
                or (Config.MuteVisualRemotes == true) ~= prevMuteRemotes
                or ((not prevEnabled) and nowEnabled)
            then
                if not nowOptMap then
                    if Runtime.Helpers.RestoreMapOptimizer then pcall(Runtime.Helpers.RestoreMapOptimizer, true) end
                else
                    if Config.MuteVisualRemotes ~= true and Runtime.Helpers.RestoreVisualMuting then
                        pcall(Runtime.Helpers.RestoreVisualMuting, true)
                    end
                    if Runtime.Helpers.SetupMapOptimizer then
                        pcall(Runtime.Helpers.SetupMapOptimizer)
                    end
                end
            end

            Runtime.Cache.CompiledMailRulesKey = nil
            Runtime.Cache.FruitNextCheckAt = 0
            Runtime.Cache.CraftNextCheckAt = 0

            if nowAutoMail then
                Runtime.Cache.MailWakeRequested = true
                Runtime.Cache.MailInvDirty = true
                if type(Runtime.Cache.MailFailCooldownByKey) == "table" then
                    table.clear(Runtime.Cache.MailFailCooldownByKey)
                end
            end

            if (Config.SquishyTradingEnabled == true) and not prevSquishyEn then
                Runtime.Cache.SquishyWakeRequested = true
            end

            if tostring(Config.WebhookUrl or "") ~= prevWebhookUrl or (Config.WebhookEnabled == true) ~= prevWebhookEn then
                Runtime.Cache.WebhookWarnedState = nil
            end

            Log("INFO", "Live Config updated (rev=%s, Enabled=%s, LowRamMode=%s, AutoMail=%s, Webhook=%s, Squishy=%s).",
                tostring(Runtime.Bridge.ActiveRev),
                tostring(Config.Enabled),
                tostring(Config.LowRamMode == true),
                tostring(Config.AutoMail == true),
                tostring(Config.WebhookEnabled == true),
                tostring(Config.SquishyTradingEnabled == true))
        end
        return true
    end

    function Runtime.Bridge.SyncOnce(isInitial)
        local payload, srcPath = Runtime.Bridge.ReadLatestPayload()
        if type(payload) ~= "table" then return false end
        local applied = Runtime.Bridge.ApplyPayload(payload, isInitial == true)
        if applied and isInitial then
            Log("INFO", "Loaded live bridge config from %s (rev=%s, Enabled=%s).",
                tostring(srcPath),
                tostring(Runtime.Bridge.ActiveRev),
                tostring(Config.Enabled))
        end
        return applied
    end

    function Runtime.Bridge.RunLoop()
        Log("INFO", "Live Config Bridge loop started.")
        while IsBridgeRunning() do
            local ok, err = pcall(Runtime.Bridge.SyncOnce, false)
            if not ok then
                Log("DEBUG", "Live Config Bridge poll error: %s", tostring(err))
            end
            task.wait(math.max(1.0, tonumber(Config.ConfigPollInterval) or 3.0))
        end
    end
end

-- === MODULE: 03_core_hatch.lua ===
-- ============================================================================
-- 11. EGG HATCH UTILITIES (CORE)
-- ============================================================================
local function SuppressEggAnimation()
    if Config.SuppressEggAnimation == false then return end
    if Workspace:GetAttribute("GlobalInstantHatch") ~= true then
        pcall(Workspace.SetAttribute, Workspace, "GlobalInstantHatch", true)
    end
    local vars = Modules.Variables
    if type(vars) == "table" then
        if vars.OpeningEgg ~= 0 then
            vars.OpeningEgg = 0
        end
        if vars.MessageOpen ~= false then
            vars.MessageOpen = false
        end
    end
end

local function GetEggPrice(eggName)
    if type(eggName) ~= "string" or eggName == "" then return 0 end
    if Runtime.Cache.EggCostCache[eggName] then return Runtime.Cache.EggCostCache[eggName] end
    local dirEggs = Modules.Directory and Modules.Directory.Eggs
    local info = SafeDirLookup(dirEggs, eggName)
    local cost = type(info) == "table" and (info.overrideCost or info.cost) or nil
    if type(cost) == "number" and cost > 0 then
        local finalCost = math.max(1, math.round(cost))
        Runtime.Cache.EggCostCache[eggName] = finalCost
        return finalCost
    end
    return 0
end

function Runtime.Helpers.GetMaxHatchCount()
    if Modules.EggCmds and Modules.EggCmds.GetMaxHatch then
        local ok, m = pcall(Modules.EggCmds.GetMaxHatch)
        if ok and type(m) == "number" and m >= 1 then return math.floor(m) end
    end
    return 1
end

Runtime.Helpers.SuppressEggAnimation = SuppressEggAnimation
Runtime.Helpers.GetEggPrice = GetEggPrice

-- === MODULE: 04_core_fruits.lua ===
function Runtime.Helpers.GetActiveFruitCount(targetFruitId, activeSnapshot)
    local active = activeSnapshot
    if type(active) ~= "table" then
        local fCmds = Modules.FruitCmds
        if not fCmds or type(fCmds.GetActiveFruits) ~= "function" then return 0 end
        local ok, res = pcall(fCmds.GetActiveFruits)
        if not ok or type(res) ~= "table" then return 0 end
        active = res
    end
    if type(targetFruitId) == "string" then
        local entry = active[targetFruitId]
        if type(entry) ~= "table" then return 0 end
        local sCnt = type(entry.Shiny) == "table" and #entry.Shiny or 0
        local nCnt = type(entry.Normal) == "table" and #entry.Normal or 0
        return sCnt + nCnt
    end
    local total = 0
    for _, entry in pairs(active) do
        if type(entry) == "table" then
            total = total + (type(entry.Shiny) == "table" and #entry.Shiny or 0) + (type(entry.Normal) == "table" and #entry.Normal or 0)
        end
    end
    Runtime.Stats.ActiveFruitCount = total
    return total
end

local DEFAULT_FRUIT_IDS = { "Apple", "Banana", "Orange", "Pineapple", "Rainbow", "Watermelon" }

function Runtime.Helpers.StepConsumeFruits()
    local fCmds = Modules.FruitCmds
    if not Config.AutoConsumeFruits or not fCmds or not Modules.Save or type(fCmds.Consume) ~= "function" then return end
    local now = os.clock()
    if (now - (Runtime.Cache.LastFruitsStepAt or 0)) < 1.5 then return end
    if Runtime.Cache.FruitInvDirty ~= true and now < (Runtime.Cache.FruitNextCheckAt or 0) then return end
    Runtime.Cache.LastFruitsStepAt = now

    local targetStack = math.clamp(math.floor(tonumber(Config.FruitTargetStack) or 20), 1, 30)
    if type(fCmds.ComputeFruitQueueLimit) == "function" then
        local okL, lim = pcall(fCmds.ComputeFruitQueueLimit)
        if okL and type(lim) == "number" and lim >= 1 then
            targetStack = math.clamp(math.floor(tonumber(Config.FruitTargetStack) or 20), 1, math.floor(lim))
        end
    end
    local minMissing = math.max(1, math.floor(tonumber(Config.FruitMinRefillMissing or Config.FruitMinMissingToEat) or 4))
    local cooldownSec = math.max(2, tonumber(Config.FruitConsumeCooldownSec) or 6)
    local allowed = Config.AllowedFruits

    local rejectBackoff = Runtime.Cache.FruitRejectBackoff
    if type(rejectBackoff) ~= "table" then
        rejectBackoff = {}
        Runtime.Cache.FruitRejectBackoff = rejectBackoff
    end

    local okActive, activeSnap = pcall(fCmds.GetActiveFruits)
    activeSnap = (okActive and type(activeSnap) == "table") and activeSnap or {}
    Runtime.Helpers.GetActiveFruitCount(nil, activeSnap)

    local anyFruitNeedsEat = false
    if type(allowed) == "table" then
        for fruitId, isAllowed in pairs(allowed) do
            if isAllowed == true then
                local nextAt = Runtime.Cache.FruitConsumeCooldown[fruitId] or 0
                if now >= nextAt then
                    local activeCnt = Runtime.Helpers.GetActiveFruitCount(fruitId, activeSnap)
                    local missing = targetStack - activeCnt
                    if missing > 0 and (activeCnt == 0 or missing >= minMissing) then
                        anyFruitNeedsEat = true
                        break
                    end
                end
            end
        end
    else
        for _, fruitId in ipairs(DEFAULT_FRUIT_IDS) do
            local nextAt = Runtime.Cache.FruitConsumeCooldown[fruitId] or 0
            if now >= nextAt then
                local activeCnt = Runtime.Helpers.GetActiveFruitCount(fruitId, activeSnap)
                local missing = targetStack - activeCnt
                if missing > 0 and (activeCnt == 0 or missing >= minMissing) then
                    anyFruitNeedsEat = true
                    break
                end
            end
        end
    end
    if not anyFruitNeedsEat then
        Runtime.Cache.FruitNextCheckAt = now + 8.0
        return
    end

    local invFruits = Runtime.Helpers.GetSaveInventory("Fruit")
    if not invFruits or next(invFruits) == nil then
        Runtime.Cache.FruitInvDirty = false
        Runtime.Cache.FruitNextCheckAt = now + 15.0
        return
    end

    local stacks = {}
    for uid, data in pairs(invFruits) do
        if type(data) == "table" and type(data.id) == "string" and (allowed == nil or allowed[data.id] == true) then
            local amt = math.max(1, math.floor(tonumber(data._am) or 1))
            table.insert(stacks, {
                uid = tostring(uid),
                id = data.id,
                amt = amt,
                shiny = data.sh == true,
            })
        end
    end
    if #stacks == 0 then
        Runtime.Cache.FruitInvDirty = false
        Runtime.Cache.FruitNextCheckAt = now + 15.0
        return
    end
    Runtime.Cache.FruitInvDirty = false
    Runtime.Cache.FruitNextCheckAt = now + 4.0
    table.sort(stacks, function(a, b)
        if a.id ~= b.id then return a.id < b.id end
        if a.shiny ~= b.shiny then return a.shiny and not b.shiny end
        return a.uid < b.uid
    end)

    local function TryConsumeAndConfirm(uid, fruitId, amt, beforeCnt)
        local cOk = pcall(fCmds.Consume, uid, amt)
        if not cOk then return beforeCnt end
        local deadline = os.clock() + 0.45
        local cur = Runtime.Helpers.GetActiveFruitCount(fruitId)
        while IsRunning() and cur <= beforeCnt and os.clock() < deadline do
            task.wait(0.05)
            cur = Runtime.Helpers.GetActiveFruitCount(fruitId)
        end
        return cur
    end

    for _, st in ipairs(stacks) do
        local nextAt = Runtime.Cache.FruitConsumeCooldown[st.id] or 0
        if os.clock() >= nextAt then
            local activeCnt = Runtime.Helpers.GetActiveFruitCount(st.id)
            local missing = targetStack - activeCnt
            if missing > 0 and (activeCnt == 0 or missing >= minMissing) then
                local maxCan = missing
                if type(fCmds.GetMaxConsume) == "function" then
                    local okM, lim = pcall(fCmds.GetMaxConsume, st.uid)
                    if okM and type(lim) == "number" then
                        maxCan = math.min(maxCan, math.floor(lim))
                    end
                end
                local eatAmt = math.min(missing, maxCan, st.amt)
                if eatAmt >= 1 then
                    local afterCnt = TryConsumeAndConfirm(st.uid, st.id, eatAmt, activeCnt)
                    if afterCnt <= activeCnt and eatAmt > 1 then
                        -- Server queue may sit closer to cap than client timer (client/server drift); retry with 1x
                        afterCnt = TryConsumeAndConfirm(st.uid, st.id, 1, activeCnt)
                    end
                    if afterCnt > activeCnt then
                        rejectBackoff[st.id] = 0
                        Runtime.Cache.FruitConsumeCooldown[st.id] = os.clock() + cooldownSec
                        Runtime.Stats.ActiveFruitCount = Runtime.Helpers.GetActiveFruitCount()
                        Log("INFO", "Consumed %dx %s (%d->%d/%d)",
                            afterCnt - activeCnt, st.id, activeCnt, afterCnt, targetStack)
                    else
                        local prevBo = tonumber(rejectBackoff[st.id]) or 0
                        local nextBo = (prevBo <= 0) and 30 or math.min(120, prevBo * 2)
                        rejectBackoff[st.id] = nextBo
                        Runtime.Cache.FruitConsumeCooldown[st.id] = os.clock() + nextBo
                        if prevBo == 0 then
                            Log("DEBUG", "Fruit consume deferred [%s] (client=%d/%d, server full; retry in %ds)",
                                st.id, activeCnt, targetStack, nextBo)
                        end
                    end
                end
            end
        end
    end
end

-- === MODULE: 05_core_craft.lua ===
-- ============================================================================
-- 11B. PET CRAFTING LIBRARY (GOLD & RAINBOW MACHINE)
-- ============================================================================
local CRAFT_SPECS = {
    {
        kind = "Gold",
        configKey = "AutoMakeGold",
        machineName = "GoldMachine",
        invokeName = "GoldMachine_Activate",
        perkName = "GoldReduction",
        statKey = "GoldCrafted",
        requireNormal = true,
        requireGolden = false,
        canCraftFnName = "CanGoldMachine",
    },
    {
        kind = "Rainbow",
        configKey = "AutoMakeRainbow",
        machineName = "RainbowMachine",
        invokeName = "RainbowMachine_Activate",
        perkName = "RainbowReduction",
        statKey = "RainbowCrafted",
        requireNormal = false,
        requireGolden = true,
        canCraftFnName = "CanRainbowMachine",
    },
}

local Craft = {
    SPECS = CRAFT_SPECS,
    HIGH_RAP_EVENT_PETS = {
        ["Crystal Dumpling Monkey"] = true,
        ["Bead Jelly Agony"] = true,
        ["Bead Jelly Shark"] = true,
    },
}

local function ResolvePetItem(uid)
    local petItemCls = Modules.PetItem
    if not petItemCls or uid == nil or type(petItemCls.Get) ~= "function" then return nil end
    local okG, inst = pcall(petItemCls.Get, petItemCls, uid)
    if okG and inst then return inst end
    return nil
end

function Craft.SafeMethodBool(obj, methodName)
    if not obj or type(obj[methodName]) ~= "function" then return nil end
    local ok, res = pcall(obj[methodName], obj)
    return ok and (res == true) or nil
end

function Craft.GetPetPower(data, inst, pd)
    local pw = 0
    if inst and inst.CalculatePower then
        local okP, val = pcall(inst.CalculatePower, inst)
        if okP and type(val) == "number" then pw = val end
    end
    if pw <= 0 and pd then
        pw = (type(pd.cachedPower) == "table" and tonumber(pd.cachedPower[1])) or tonumber(pd.power) or 1
    end
    return pw
end

--- Compute required pets per single craft after Mastery GoldReduction / RainbowReduction perks.
function Craft.GetCost(spec)
    local cost = 10
    local mastery = Modules.MasteryCmds
    if mastery and type(mastery.HasPerk) == "function" and type(mastery.GetPerkPower) == "function" then
        local okHas, hasPerk = pcall(mastery.HasPerk, "Pets", spec.perkName)
        if okHas and hasPerk then
            local okPow, power = pcall(mastery.GetPerkPower, "Pets", spec.perkName)
            if okPow and type(power) == "number" then
                cost = math.max(1, 10 - math.floor(power))
            end
        end
    end
    return cost
end

function Craft.CollectDaycareUIDs(cmdModule, daycareUids)
    if not cmdModule or type(cmdModule.GetActive) ~= "function" then return end
    local ok, active = pcall(cmdModule.GetActive)
    if not ok or type(active) ~= "table" then return end
    for slotKey, entry in pairs(active) do
        if type(slotKey) == "string" and slotKey ~= "" then daycareUids[slotKey] = true end
        if type(entry) == "table" then
            local u1, u2 = entry.uid, entry._uid
            if type(u1) == "string" and u1 ~= "" then daycareUids[u1] = true end
            if type(u2) == "string" and u2 ~= "" then daycareUids[u2] = true end
            if type(entry.Pet) == "table" then
                local petUid = entry.Pet.uid or entry.Pet._uid or entry.Pet._id or entry.Pet.UID
                if type(petUid) == "string" and petUid ~= "" then daycareUids[petUid] = true end
            end
        end
    end
end

function Craft.GetProtectedSets()
    local daycareUids = {}
    Craft.CollectDaycareUIDs(Modules.DaycareCmds, daycareUids)
    Craft.CollectDaycareUIDs(Modules.ExclusiveDaycareCmds, daycareUids)

    local equippedCounts = {}
    if Config.CraftProtectEquipped ~= false and Modules.PetCmds and type(Modules.PetCmds.GetEquipped) == "function" then
        local okEq, equipped = pcall(Modules.PetCmds.GetEquipped)
        if okEq and type(equipped) == "table" then
            for _, eq in pairs(equipped) do
                local stackUid = type(eq) == "table" and (eq.uid or eq._uid) or (type(eq) == "string" and eq or nil)
                if type(stackUid) == "string" and stackUid ~= "" then
                    equippedCounts[stackUid] = (equippedCounts[stackUid] or 0) + 1
                end
            end
        end
    end

    return {
        daycare = daycareUids,
        equippedCounts = equippedCounts,
        maxEquip = Runtime.Helpers.GetMaxEquippedPets(),
    }
end

function Craft.CollectInventoryState(invPets)
    local totalOwnedPets = 0
    for _, data in pairs(invPets) do
        if type(data) == "table" and type(data.id) == "string" then
            totalOwnedPets = totalOwnedPets + math.max(1, math.floor(tonumber(data._am) or 1))
        end
    end
    return totalOwnedPets, Craft.GetProtectedSets()
end

function Craft.IsStackEligible(uid, data, spec, protected, petWhitelistSet, petsDir, cost)
    if type(data) ~= "table" or type(data.id) ~= "string" then return false end
    if type(petWhitelistSet) == "table" and not petWhitelistSet[data.id] then return false end
    if protected.daycare[uid] then return false end

    if spec.requireNormal then
        if data.pt ~= nil and data.pt ~= 0 then return false end
    elseif spec.requireGolden then
        if data.pt ~= 1 then return false end
    else
        return false
    end

    if Config.CraftProtectLocked ~= false and (data._lk == true or data.l == true or data.lock == true) then return false end
    if Config.CraftProtectShiny ~= false and data.sh == true then return false end

    local available = math.max(1, math.floor(tonumber(data._am) or 1)) - (protected.equippedCounts[uid] or 0)
    if available < (cost or 1) then return false end

    local pd = SafeDirLookup(petsDir, data.id)
    if Runtime.Helpers.GetChaseCategory(data.id, pd) ~= nil then return false end
    if Config.CraftProtectHighRapEventPets ~= false and Craft.HIGH_RAP_EVENT_PETS[data.id] then return false end
    if pd then
        if type(pd.exclusiveLevel) == "number" and pd.exclusiveLevel > 0 then return false end
        if spec.requireNormal and (pd.preventGolden == true or pd.preventGoldMachine == true) then return false end
        if spec.requireGolden and (pd.preventRainbow == true or pd.preventRainbowMachine == true) then return false end
    end

    local inst = ResolvePetItem(uid)
    if inst then
        if spec.requireNormal and Craft.SafeMethodBool(inst, "IsNormal") == false then return false end
        if spec.requireGolden and Craft.SafeMethodBool(inst, "IsGolden") == false then return false end
        if Config.CraftProtectLocked ~= false and Craft.SafeMethodBool(inst, "IsLocked") == true then return false end
        if Config.CraftProtectShiny ~= false and Craft.SafeMethodBool(inst, "IsShiny") == true then return false end
        if Craft.SafeMethodBool(inst, spec.canCraftFnName) == false then return false end
        if Craft.SafeMethodBool(inst, "IsHuge") == true or Craft.SafeMethodBool(inst, "IsTitanic") == true or Craft.SafeMethodBool(inst, "IsGargantuan") == true then
            return false
        end
        if type(inst.GetExclusiveLevel) == "function" then
            local okEx, exLvl = pcall(inst.GetExclusiveLevel, inst)
            if okEx and type(exLvl) == "number" and exLvl > 0 then return false end
        end
    end

    return true, inst, pd, available
end

--- Build deterministic craft batches for one machine spec while honoring team protections.
function Craft.BuildPlans(spec, cost, invPets, protected, petWhitelistSet, totalOwnedPets, minBatchOverride, powerFn)
    local plans = {}
    if type(invPets) ~= "table" or cost < 1 then return plans end

    local petsDir = Modules.Directory and Modules.Directory.Pets
    local scoreFn = type(powerFn) == "function" and powerFn or Craft.GetPetPower
    local candidates = {}
    for uid, data in pairs(invPets) do
        local eligible, inst, pd, available = Craft.IsStackEligible(uid, data, spec, protected, petWhitelistSet, petsDir, cost)
        if eligible then
            table.insert(candidates, {
                uid = uid,
                petId = data.id,
                available = available,
                power = tonumber(scoreFn(data, inst, pd)) or 0,
            })
        end
    end

    table.sort(candidates, function(a, b)
        if a.power ~= b.power then return a.power > b.power end
        if a.available ~= b.available then return a.available > b.available end
        if a.petId ~= b.petId then return a.petId < b.petId end
        return tostring(a.uid) < tostring(b.uid)
    end)

    local minBatch = math.max(1, math.floor(tonumber(minBatchOverride or Config.CraftMinBatch) or 1))
    local reserveTeam = Config.CraftReserveMinTeamSlots ~= false
    local spareSlots = reserveTeam and math.max(0, totalOwnedPets - (protected.maxEquip or 4)) or math.huge

    for _, cand in ipairs(candidates) do
        local crafts = math.floor(cand.available / cost)
        if reserveTeam and cost > 1 then
            crafts = math.min(crafts, math.floor(spareSlots / (cost - 1)))
        end
        if crafts >= minBatch then
            if reserveTeam and cost > 1 then
                spareSlots = spareSlots - (crafts * (cost - 1))
            end
            table.insert(plans, {
                uid = cand.uid,
                petId = cand.petId,
                crafts = crafts,
                consume = crafts * cost,
            })
        end
    end

    return plans
end

function Craft.ExecutePlans(spec, plans, cost, padRunner)
    local totalCrafted, totalShiny = 0, 0
    local hadFailure = false
    local consumedByUid = {}
    local invokeCount = 0
    local craftedBySpecies = {}
    local hitCycleCap = false

    local function runInvokes()
        Runtime.Stats.Phase = "Crafting " .. spec.kind
        CloseMachineTab(spec.machineName)

        local maxPerInvoke = math.max(1, math.floor(tonumber(Config.CraftMaxBatchPerInvoke) or 25))
        local maxInvokes = math.max(1, math.floor(tonumber(Config.CraftMaxInvokesPerCycle) or 6))
        local deadline = os.clock() + 2.0

        for _, plan in ipairs(plans) do
            local remaining = plan.crafts
            while IsRunning() and remaining > 0 do
                if invokeCount >= maxInvokes or (invokeCount > 0 and os.clock() >= deadline) then
                    hitCycleCap = true
                    break
                end
                ExtendMachineSession(5.0)
                local batch = math.min(remaining, maxPerInvoke)
                invokeCount = invokeCount + 1
                local callOk, invokeOk, errOrMsg, shinyCount = pcall(Modules.Network.Invoke, spec.invokeName, plan.uid, batch)
                if callOk and invokeOk == true then
                    Runtime.Cache.CraftFailUntil[spec.kind] = 0
                    local shinyMade = type(shinyCount) == "number" and math.max(0, math.floor(shinyCount)) or 0
                    totalCrafted = totalCrafted + batch
                    totalShiny = totalShiny + shinyMade
                    consumedByUid[plan.uid] = (consumedByUid[plan.uid] or 0) + (batch * cost)
                    local spName = tostring(plan.petId)
                    craftedBySpecies[spName] = (craftedBySpecies[spName] or 0) + batch
                    Runtime.Stats[spec.statKey] = (Runtime.Stats[spec.statKey] or 0) + batch
                    Runtime.Stats.ShinyCrafted = (Runtime.Stats.ShinyCrafted or 0) + shinyMade
                    remaining = remaining - batch
                    if remaining > 0 and invokeCount < maxInvokes then task.wait(0.08) end
                else
                    hadFailure = true
                    local errStr = string.lower(tostring(errOrMsg or invokeOk or ""))
                    if string.find(errStr, "own", 1, true) or string.find(errStr, "unlock", 1, true) or string.find(errStr, "far", 1, true) then
                        Runtime.Cache.CraftMachineBlockedUntil = Runtime.Cache.CraftMachineBlockedUntil or {}
                        Runtime.Cache.CraftMachineBlockedUntil[spec.kind] = os.clock() + 180.0
                    else
                        Runtime.Cache.CraftFailUntil[spec.kind] = os.clock() + (tonumber(Config.CraftFailCooldownSec) or 10)
                    end
                    LogWarnThrottled("craft_fail_" .. spec.kind, 15, "Craft %s failed [%s x%d]: %s",
                        spec.kind, tostring(plan.petId), batch, tostring(errOrMsg or invokeOk))
                    break
                end
            end
            if hadFailure or hitCycleCap or not IsRunning() then break end
        end

        CloseMachineTab(spec.machineName)
    end

    if type(padRunner) == "function" then
        local padOk, padErr = padRunner(spec.machineName, runInvokes)
        if not padOk then
            hadFailure = true
            Runtime.Cache.CraftFailUntil[spec.kind] = os.clock() + (tonumber(Config.CraftFailCooldownSec) or 10)
            LogWarnThrottled("craft_pad_" .. spec.kind, 15, "Craft %s machine pad unavailable [%s] (reason=%s)",
                spec.kind, tostring(spec.machineName), tostring(padErr or "unknown"))
        end
    else
        WithMachineSession(runInvokes)
    end

    if totalCrafted > 0 then
        local summaryParts = {}
        for spName, cnt in pairs(craftedBySpecies) do
            table.insert(summaryParts, string.format("%s x%d", spName, cnt))
        end
        table.sort(summaryParts)
        if #summaryParts > 4 then
            local trimmed = { summaryParts[1], summaryParts[2], summaryParts[3], string.format("+%d more", #summaryParts - 3) }
            summaryParts = trimmed
        end
        Log("INFO", "Crafted +%d %s (%d batch%s%s): %s",
            totalCrafted,
            spec.kind,
            invokeCount,
            invokeCount == 1 and "" or "es",
            totalShiny > 0 and string.format(", %dx Shiny", totalShiny) or "",
            table.concat(summaryParts, ", ")
        )
    end

    return totalCrafted, totalShiny, hadFailure, consumedByUid
end

function Craft.CountGoldPets(invPets)
    local total = 0
    if type(invPets) ~= "table" then return 0 end
    for _, entry in pairs(invPets) do
        if type(entry) == "table" and entry.pt == 1 then
            total = total + math.max(1, math.floor(tonumber(entry._am) or 1))
        end
    end
    return total
end

--- Poll Save.Inventory.Pet briefly after Gold crafting until source deductions & crafted output replicate.
function Craft.WaitForReplication(prevGoldCount, beforeAmounts, consumedByUid, crafted, timeoutSec)
    if crafted <= 0 then
        local curInv = Runtime.Helpers.GetSaveInventory("Pet")
        if not curInv then return nil end
        local curTotal, curProtected = Craft.CollectInventoryState(curInv)
        return curInv, curTotal, curProtected
    end

    local deadline = os.clock() + (tonumber(timeoutSec) or 0.90)
    local lastDeductedInv, lastDeductedTotal, lastDeductedProtected

    while IsRunning() do
        ExtendMachineSession(4.0)
        local curInv = Runtime.Helpers.GetSaveInventory("Pet")
        if curInv then
            local allDeducted = true
            for uid, consumed in pairs(consumedByUid) do
                if consumed > 0 then
                    local curEntry = curInv[uid]
                    local curAm = (type(curEntry) == "table") and math.max(1, math.floor(tonumber(curEntry._am) or 1)) or 0
                    if curAm > math.max(0, (beforeAmounts[uid] or 0) - consumed) then
                        allDeducted = false
                        break
                    end
                end
            end

            if Craft.CountGoldPets(curInv) >= (prevGoldCount + crafted) then
                local curTotal, curProtected = Craft.CollectInventoryState(curInv)
                return curInv, curTotal, curProtected
            end
            if allDeducted then
                lastDeductedInv = curInv
                lastDeductedTotal, lastDeductedProtected = Craft.CollectInventoryState(curInv)
            end
        end

        if os.clock() >= deadline then break end
        task.wait(0.05)
    end

    if lastDeductedInv then return lastDeductedInv, lastDeductedTotal, lastDeductedProtected end
    return nil
end

function Craft.RefreshTeamPower()
    Runtime.Cache.TeamPowerSnapshotAt = 0
    if Modules.PetCmds and type(Modules.PetCmds.EquipBest) == "function" then
        if Runtime.Helpers.CallWithSavedIdentity then
            Runtime.Helpers.CallWithSavedIdentity(Modules.PetCmds.EquipBest)
        else
            pcall(Modules.PetCmds.EquipBest)
        end
    end
end

function Craft.Step()
    if Config.AutoMakeGold ~= true and Config.AutoMakeRainbow ~= true then return 0 end
    if not (Modules.Network and type(Modules.Network.Invoke) == "function") then return 0 end

    local now = os.clock()
    local minInterval = math.max(4.0, tonumber(Config.CraftCheckIntervalSec) or 8.0)
    if now < (Runtime.Cache.CraftNextCheckAt or 0) then return 0 end
    local dirty = (Runtime.Cache.CraftInvDirty ~= false)
    local fallbackDue = (now - (Runtime.Cache.LastCraftCheckAt or 0)) >= 30.0
    if not dirty and not fallbackDue then
        Runtime.Cache.CraftNextCheckAt = now + minInterval
        return 0
    end

    Runtime.Cache.LastCraftCheckAt = now
    Runtime.Cache.CraftNextCheckAt = now + minInterval

    local invPets = Runtime.Helpers.GetSaveInventory("Pet")
    if not invPets or next(invPets) == nil then
        Runtime.Cache.CraftInvDirty = false
        return 0
    end

    local totalOwnedPets, protected = Craft.CollectInventoryState(invPets)
    local totalCraftedAll = 0
    local blockedMap = Runtime.Cache.CraftMachineBlockedUntil

    for _, spec in ipairs(CRAFT_SPECS) do
        if not IsRunning() then break end
        if Config[spec.configKey] == true then
            local failUntil = (Runtime.Cache.CraftFailUntil and Runtime.Cache.CraftFailUntil[spec.kind]) or 0
            local blockedUntil = (type(blockedMap) == "table" and blockedMap[spec.kind]) or 0
            if now >= failUntil and now >= blockedUntil then
                local cost = Craft.GetCost(spec)
                local plans = Craft.BuildPlans(spec, cost, invPets, protected, nil, totalOwnedPets, Config.CraftMinBatch)
                if #plans > 0 then
                    local beforeAmounts = {}
                    for _, p in ipairs(plans) do
                        local entry = invPets[p.uid]
                        beforeAmounts[p.uid] = (type(entry) == "table") and math.max(1, math.floor(tonumber(entry._am) or 1)) or 0
                    end
                    local prevGold = (spec.kind == "Gold" and Config.AutoMakeRainbow == true) and Craft.CountGoldPets(invPets) or 0
                    local crafted, _, _, consumedByUid = Craft.ExecutePlans(spec, plans, cost)
                    if crafted > 0 then
                        totalCraftedAll = totalCraftedAll + crafted
                        local updatedInv, updatedTotal, updatedProt = Craft.WaitForReplication(prevGold, beforeAmounts, consumedByUid, crafted, 0.90)
                        if updatedInv then
                            invPets = updatedInv
                            totalOwnedPets = updatedTotal or totalOwnedPets
                            protected = updatedProt or protected
                        else
                            invPets = Runtime.Helpers.GetSaveInventory("Pet") or invPets
                            totalOwnedPets, protected = Craft.CollectInventoryState(invPets)
                        end
                    end
                end
            end
        end
    end

    if totalCraftedAll > 0 then
        Runtime.Cache.CraftInvDirty = true
        Craft.RefreshTeamPower()
    else
        Runtime.Cache.CraftInvDirty = false
    end
    return totalCraftedAll
end

function Craft.RunLoop()
    Log("INFO", "Pet craft loop started (Gold=%s, Rainbow=%s).", tostring(Config.AutoMakeGold == true), tostring(Config.AutoMakeRainbow == true))
    while IsBridgeRunning() do
        if IsRunning()
            and (Config.AutoMakeGold == true or Config.AutoMakeRainbow == true)
            and not (Runtime.Mail and Runtime.Mail.IsTradeActive and Runtime.Mail.IsTradeActive())
        then
            local ok, err = pcall(Craft.Step)
            if not ok then
                LogWarnThrottled("craft_loop_err", 30, "Craft loop error: %s", tostring(err))
            end
        end
        task.wait(math.max(4.0, tonumber(Config.CraftCheckIntervalSec) or 8.0))
    end
end

Runtime.Craft = Craft

-- === MODULE: 06_core_ui.lua ===
-- ============================================================================
-- 12B. PS99 CORE BLACK DASHBOARD UI
-- ============================================================================
local UI = {
    COMPACT_SUFFIXES = {
        { 1e39, "Dd" }, { 1e36, "Ud" }, { 1e33, "Dc" }, { 1e30, "No" },
        { 1e27, "Oc" }, { 1e24, "Sp" }, { 1e21, "Sx" }, { 1e18, "Qi" },
        { 1e15, "Qa" }, { 1e12, "T" },  { 1e9,  "B" },  { 1e6,  "M" },  { 1e3, "K" },
    },
}

function UI.FormatTime(seconds)
    seconds = math.max(0, tonumber(seconds) or 0)
    return string.format("%02d:%02d:%02d", math.floor(seconds / 3600), math.floor((seconds % 3600) / 60), math.floor(seconds % 60))
end

function UI.FormatCompactNumber(n)
    n = tonumber(n) or 0
    if n ~= n or n == math.huge or n == -math.huge then return "0" end
    local sign = ""
    if n < 0 then
        sign = "-"
        n = -n
    end
    if n < 1000 then return sign .. tostring(math.floor(n)) end
    for idx, entry in ipairs(UI.COMPACT_SUFFIXES) do
        if n >= entry[1] then
            local rounded = math.floor((n / entry[1]) * 100 + 0.5) / 100
            if rounded >= 1000 and idx > 1 then
                entry = UI.COMPACT_SUFFIXES[idx - 1]
                rounded = math.floor((n / entry[1]) * 100 + 0.5) / 100
            end
            local text = string.format("%.2f", rounded):gsub("%.00$", ""):gsub("(%.[1-9])0$", "%1")
            return sign .. text .. entry[2]
        end
    end
    return sign .. tostring(math.floor(n))
end

function UI.FindDashboardParent()
    local pg = LocalPlayer and (LocalPlayer:FindFirstChild("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 5))
    if pg then
        DestroyExistingKaitunGui(pg)
        if Runtime.Cache.KaitunGuiUsedCoreGui == true then
            local okCg, cg = pcall(function()
                return (cloneref and cloneref(game:GetService("CoreGui"))) or game:GetService("CoreGui")
            end)
            if okCg and cg then DestroyExistingKaitunGui(cg) end
            Runtime.Cache.KaitunGuiUsedCoreGui = false
        end
        return pg
    end
    local okCg, cg = pcall(function()
        return (cloneref and cloneref(game:GetService("CoreGui"))) or game:GetService("CoreGui")
    end)
    if okCg and cg then
        DestroyExistingKaitunGui(cg)
        Runtime.Cache.KaitunGuiUsedCoreGui = true
        return cg
    end
    return nil
end

local function InitKaitunDashboard()
    if Config.ShowKaitunUI == false then return end

    local okInit, initErr = pcall(function()
        local parent = UI.FindDashboardParent()
        if not parent or not IsBridgeRunning() then return end

        local C_GOLD   = Color3.fromRGB(255, 170, 0)
        local C_DIM    = Color3.fromRGB(200, 205, 220)
        local C_WHITE  = Color3.new(1, 1, 1)
        local C_GREEN  = Color3.fromRGB(80, 220, 120)
        local C_PURPLE = Color3.fromRGB(180, 150, 255)
        local C_CYAN   = Color3.fromRGB(90, 215, 255)

        local sg = Instance.new("ScreenGui")
        sg.Name = KAITUN_GUI_NAME
        sg.DisplayOrder = 999
        sg.ResetOnSpawn = false
        sg.IgnoreGuiInset = true
        sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        sg.Parent = parent

        local uiToken = HttpService:GenerateGUID(false)
        Runtime.Cache.KaitunGui = sg
        Runtime.Cache.KaitunUiToken = uiToken

        local bg = Instance.new("Frame")
        bg.Name = "BlackOverlay"
        bg.Size = UDim2.new(1, 0, 1, 0)
        bg.BackgroundColor3 = Color3.new(0, 0, 0)
        bg.BackgroundTransparency = 0
        bg.BorderSizePixel = 0
        bg.ZIndex = 999
        bg.Parent = sg

        local container = Instance.new("Frame")
        container.Name = "ContentContainer"
        container.Size = UDim2.new(1, 0, 0, 376)
        container.AnchorPoint = Vector2.new(0.5, 0.5)
        container.Position = UDim2.new(0.5, 0, 0.5, 0)
        container.BackgroundTransparency = 1
        container.BorderSizePixel = 0
        container.ZIndex = 1000
        container.Parent = sg

        local function MkText(name, parentObj, text, size, color, bold, yPos, h)
            local l = Instance.new("TextLabel")
            l.Name = name
            l.Size = UDim2.new(1, 0, 0, h or (size + 6))
            l.Position = UDim2.new(0, 0, 0, yPos)
            l.BackgroundTransparency = 1
            l.Text = text
            l.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
            l.TextSize = size
            l.TextColor3 = color or C_WHITE
            l.TextXAlignment = Enum.TextXAlignment.Center
            l.TextYAlignment = Enum.TextYAlignment.Center
            l.ZIndex = 1000
            l.Parent = parentObj
            return l
        end

        local function MkSep(parentObj, yPos)
            local s = Instance.new("Frame")
            s.Size = UDim2.new(0, 420, 0, 2)
            s.Position = UDim2.new(0.5, -210, 0, yPos)
            s.BackgroundColor3 = C_GOLD
            s.BackgroundTransparency = 0.4
            s.BorderSizePixel = 0
            s.ZIndex = 1000
            s.Parent = parentObj
            return s
        end

        MkText("lblName", container, LocalPlayer and LocalPlayer.Name or "Player", 42, C_GOLD, true, 10, 48)
        MkSep(container, 72)
        local lblTime    = MkText("lblTime", container, "Session Time: 00:00:00", 24, C_WHITE, true, 88, 32)
        local lblWealth  = MkText("lblWealth", container, "Diamonds: 0", 22, C_GOLD, true, 128, 32)
        local lblFruits  = MkText("lblFruits", container, "Fruits: Auto (0)  |  Craft: G 0 / R 0", 19, C_GREEN, true, 168, 28)
        local lblMail    = MkText("lblMail", container, "Webhook: On (0)  |  AutoMail: Off (0 sent)", 19, C_PURPLE, false, 204, 28)
        local lblSquishy = MkText("lblSquishy", container, "Squishy: Initializing", 19, C_GOLD, true, 240, 28)
        local lblStatus  = MkText("lblStatus", container, "Status: Initializing  |  Bridge Rev: -", 18, C_CYAN, false, 276, 28)
        MkSep(container, 316)
        local lblRunning = MkText("lblRunning", container, "Running: PS99 Modular Core", 21, C_WHITE, true, 330, 34)

        local toggleBtn = Instance.new("TextButton")
        toggleBtn.Name = "ToggleBtn"
        toggleBtn.Size = UDim2.new(0, 36, 0, 36)
        toggleBtn.Position = UDim2.new(1, -48, 0, 10)
        toggleBtn.BackgroundColor3 = Color3.fromRGB(30, 25, 50)
        toggleBtn.BorderSizePixel = 0
        toggleBtn.Text = "-"
        toggleBtn.TextSize = 22
        toggleBtn.Font = Enum.Font.GothamBold
        toggleBtn.TextColor3 = C_WHITE
        toggleBtn.ZIndex = 1001
        toggleBtn.Parent = sg

        local btnCorner = Instance.new("UICorner")
        btnCorner.CornerRadius = UDim.new(0, 6)
        btnCorner.Parent = toggleBtn

        local isHidden = false
        container.Visible = true
        bg.Visible = true
        Set3dRenderingSafe(false)

        BindConn(toggleBtn.MouseButton1Click, function()
            isHidden = not isHidden
            container.Visible = not isHidden
            bg.Visible = not isHidden
            toggleBtn.Text = isHidden and "+" or "-"
            Set3dRenderingSafe(isHidden)
        end)

        local prevTexts = {}
        local function SetTextIfChanged(lbl, newText)
            if prevTexts[lbl] ~= newText then
                prevTexts[lbl] = newText
                lbl.Text = newText
            end
        end

        local function RefreshLabels()
            local elapsed = os.time() - (tonumber(Runtime.Stats.StartTime) or os.time())
            SetTextIfChanged(lblTime, "Session Time: " .. UI.FormatTime(elapsed))

            local diamonds = GetCurrency("Diamonds")
            SetTextIfChanged(lblWealth, string.format("Diamonds: %s  |  Pet Speed: %sx",
                UI.FormatCompactNumber(diamonds),
                tostring(Config.AutoBuffPetSpeed and Config.PetSpeedMultiplier or 1)))

            local fruitCnt = tonumber(Runtime.Stats.ActiveFruitCount) or 0
            local goldCrafted = tonumber(Runtime.Stats.GoldCrafted) or 0
            local rbCrafted = tonumber(Runtime.Stats.RainbowCrafted) or 0
            SetTextIfChanged(lblFruits, string.format("Fruits (%s): %d active  |  Craft: G %s / R %s",
                Config.AutoConsumeFruits and "On" or "Off",
                fruitCnt,
                UI.FormatCompactNumber(goldCrafted),
                UI.FormatCompactNumber(rbCrafted)))

            SetTextIfChanged(lblMail, string.format("Webhook: %s (%d sent)  |  AutoMail: %s (%d sent)",
                Config.WebhookEnabled and "On" or "Off",
                tonumber(Runtime.Stats.WebhookSent) or 0,
                Config.AutoMail and "On" or "Off",
                tonumber(Runtime.Stats.MailSentCount) or 0))

            local squishyLine = (Config.SquishyTradingEnabled == false)
                and "Squishy: Disabled"
                or tostring(Runtime.Stats.SquishySummary or "Squishy: Standby")
            SetTextIfChanged(lblSquishy, squishyLine)

            local phaseText = (not Config.Enabled) and "Paused (Live Config)" or tostring(Runtime.Stats.Phase or "PS99 Core Active")
            local revText = (Runtime.Bridge and Runtime.Bridge.ActiveRev and Runtime.Bridge.ActiveRev >= 0)
                and tostring(Runtime.Bridge.ActiveRev)
                or "-"
            SetTextIfChanged(lblStatus, string.format("Status: %s  |  Config Rev: %s", phaseText, revText))
            SetTextIfChanged(lblRunning, "Running: PS99 Modular Core")
        end

        pcall(RefreshLabels)

        local lastErrLogAt = 0
        task.spawn(function()
            while IsBridgeRunning() and sg and sg.Parent and Runtime.Cache.KaitunUiToken == uiToken do
                task.wait((Config.UltraLowRAM or Config.LowRamMode) and 4.0 or 0.5)
                if not (IsBridgeRunning() and sg and sg.Parent and Runtime.Cache.KaitunUiToken == uiToken) then break end
                local uOk, uErr = pcall(RefreshLabels)
                if not uOk then
                    local now = os.clock()
                    if (now - lastErrLogAt) >= 10 then
                        lastErrLogAt = now
                        Log("DEBUG", "Kaitun UI updater error: %s", tostring(uErr))
                    end
                end
            end
        end)

        Log("INFO", "PS99 Core Dashboard UI initialized (3D rendering disabled).")
    end)

    if not okInit then
        CleanupKaitunDashboard()
        Log("DEBUG", "Failed to initialize PS99 Core Dashboard UI: %s", tostring(initErr))
    end
end

Runtime.UI = UI
Runtime.Helpers.InitKaitunDashboard = InitKaitunDashboard
Runtime.Helpers.CleanupKaitunDashboard = CleanupKaitunDashboard

-- === MODULE: 07_core_webhook.lua ===
-- ============================================================================
-- 12C. DISCORD PET DROP WEBHOOK (HUGE / TITANIC / GARGANTUAN)
-- ============================================================================
Runtime.Webhook = Runtime.Webhook or {}

function Runtime.Webhook.NormalizeUrl(raw)
    if type(raw) ~= "string" then return nil, "empty" end
    local cache = Runtime.Cache.NormalizedUrlCache
    local cached = type(cache) == "table" and cache[raw] or nil
    if cached ~= nil then
        return cached.url, cached.err
    end
    local cleaned = raw:match("^%s*(.-)%s*$") or ""
    local outUrl, outErr = nil, nil
    if cleaned == "" then
        outErr = "empty"
    else
        local base = (cleaned:match("^(.-)%?.*$") or cleaned):gsub("/+$", "")
        if base:match("^https://[%w%-]+%.discord%.com/api/webhooks/%d+/[%w%-_]+$")
            or base:match("^https://[%w%-]+%.discord%.com/api/v%d+/webhooks/%d+/[%w%-_]+$")
            or base:match("^https://discord%.com/api/webhooks/%d+/[%w%-_]+$")
            or base:match("^https://discord%.com/api/v%d+/webhooks/%d+/[%w%-_]+$")
            or base:match("^https://discordapp%.com/api/webhooks/%d+/[%w%-_]+$")
            or base:match("^https://discordapp%.com/api/v%d+/webhooks/%d+/[%w%-_]+$")
        then
            outUrl = base
        else
            outErr = "invalid_format"
        end
    end
    if type(cache) == "table" then
        if next(cache) ~= nil and raw ~= "" then
            -- Bound cache to small size
            local cnt = 0
            for _ in pairs(cache) do cnt = cnt + 1 end
            if cnt >= 16 then table.clear(cache) end
        end
        cache[raw] = { url = outUrl, err = outErr }
    end
    return outUrl, outErr
end

function Runtime.Webhook.GetHttpSender()
    if type(request) == "function" then return request end
    if type(http_request) == "function" then return http_request end
    if type(syn) == "table" and type(syn.request) == "function" then return syn.request end
    if type(http) == "table" and type(http.request) == "function" then return http.request end
    return nil
end

function Runtime.Helpers.EnsureItemsUpdateHook()
    if Runtime.Cache.ItemsUpdateConnBound then return end
    local net = Modules.Network
    if not net or type(net.Fired) ~= "function" then return end
    local okSig, sig = pcall(net.Fired, "Items: Update")
    if okSig and sig and type(sig.Connect) == "function" then
        Runtime.Cache.ItemsUpdateConnBound = true
        BindConn(sig, function(plr)
            if plr == nil or plr == LocalPlayer then
                Runtime.Cache.WebhookInvDirty = true
                Runtime.Cache.GiftBagDirty = true
                Runtime.Cache.MailInvDirty = true
                Runtime.Cache.FruitInvDirty = true
                Runtime.Cache.CraftInvDirty = true
                Runtime.Cache.SquishyLootboxDirty = true
                Runtime.Cache.SquishyMiscDirty = true
                Runtime.Cache.TeamPowerSnapshotAt = 0
            end
        end)
    end
end

function Runtime.Webhook.ReadSnapshot(forceRefresh)
    if not (Modules.Save and Modules.InventoryCmds and Modules.Directory) then return nil, nil end
    local invPets = Runtime.Helpers.GetSaveInventory("Pet")
    if not invPets then return nil, nil end
    local okCont, container = pcall(Modules.InventoryCmds.Container)
    if not okCont or not container then return nil, nil end

    local now = os.clock()
    local activitySig = tostring(Runtime.Stats.GoldCrafted or 0)
        .. "|" .. tostring(Runtime.Stats.RainbowCrafted or 0)
        .. "|" .. tostring(Runtime.Stats.MailSentCount or 0)
    if Runtime.Cache.WebhookLastActivitySig ~= activitySig then
        Runtime.Cache.WebhookLastActivitySig = activitySig
        Runtime.Cache.WebhookInvDirty = true
    end

    if not forceRefresh
        and not Runtime.Cache.WebhookInvDirty
        and Runtime.Cache.WebhookLastSnapshot ~= nil
        and container == Runtime.Cache.WebhookLastContainer
        and invPets == Runtime.Cache.WebhookLastInvRef
        and (now - (Runtime.Cache.WebhookLastReadAt or 0)) < 30.0
    then
        return Runtime.Cache.WebhookLastSnapshot, container
    end

    local petsDir = Modules.Directory.Pets
    local snapshot = {}
    for _, itemData in pairs(invPets) do
        if type(itemData) == "table" and type(itemData.id) == "string" then
            local pd = SafeDirLookup(petsDir, itemData.id)
            local category = Runtime.Helpers.GetChaseCategory(itemData.id, pd)
            if category then
                local petType = tonumber(itemData.pt) or 0
                local shiny = (itemData.sh == true)
                local key = itemData.id .. ":" .. tostring(petType) .. ":" .. tostring(shiny)
                local record = snapshot[key]
                if not record then
                    record = { id = itemData.id, petType = petType, shiny = shiny, category = category, amount = 0 }
                    snapshot[key] = record
                end
                record.amount = record.amount + math.max(1, math.floor(tonumber(itemData._am) or 1))
            end
        end
    end

    Runtime.Cache.WebhookLastSnapshot = snapshot
    Runtime.Cache.WebhookLastContainer = container
    Runtime.Cache.WebhookLastInvRef = invPets
    Runtime.Cache.WebhookLastReadAt = now
    Runtime.Cache.WebhookInvDirty = false
    return snapshot, container
end

function Runtime.Webhook.ResolveThumbnail(icon)
    local assetId = type(icon) == "string" and icon:match("(%d+)$") or nil
    if not assetId then return nil end
    local cached = Runtime.Cache.WebhookThumbnails[assetId]
    if cached then return cached end
    local ok, imageUrl = pcall(function()
        local raw = game:HttpGet(
            "https://thumbnails.roblox.com/v1/assets?assetIds=" .. assetId .. "&size=150x150&format=Png&isCircular=false"
        )
        local decoded = HttpService:JSONDecode(raw)
        local row = decoded and decoded.data and decoded.data[1]
        if row and row.state == "Completed" and type(row.imageUrl) == "string" and row.imageUrl:match("^https://") then return row.imageUrl end
        return nil
    end)
    if ok and imageUrl then
        Runtime.Cache.WebhookThumbnails[assetId] = imageUrl
        return imageUrl
    end
    return "https://biggamesapi.io/image/" .. assetId
end

local WEBHOOK_CATEGORY_COLOR = {
    Huge = 16769288,
    Titanic = 16729344,
    Gargantuan = 11731199,
}

function Runtime.Webhook.BuildDropPayload(record, gained)
    local item = Modules.PetItem(record.id):SetType(tonumber(record.petType) or 0):SetShiny(record.shiny == true)
    local petName = tostring(item:GetName() or record.id)
    local okEx, existVal = false, nil
    if Modules.GlobalExistCmds and type(Modules.GlobalExistCmds.Get) == "function" then
        okEx, existVal = pcall(Modules.GlobalExistCmds.Get, item)
    end
    local okRap, rapVal = false, nil
    if Modules.RAPCmds and type(Modules.RAPCmds.Get) == "function" then
        okRap, rapVal = pcall(Modules.RAPCmds.Get, item)
    end

    local amountLine = (type(gained) == "number" and gained > 1) and string.format("**Amount: +%d**\n", gained) or ""
    local embed = {
        title = string.upper(tostring(record.category)) .. " DROP",
        description = string.format(
            "**Name Pet: %s**\n%s**Exist: %s**\n**Rap: %s**\n**Account:**\n||%s||",
            petName,
            amountLine,
            Runtime.Helpers.FormatCommas(okEx and existVal or nil, "No data"),
            Runtime.Helpers.FormatCommas(okRap and rapVal or nil, "No data"),
            LocalPlayer and LocalPlayer.Name or "Unknown"
        ),
        color = WEBHOOK_CATEGORY_COLOR[record.category] or 16769288,
        timestamp = DateTime.now():ToIsoDate(),
    }
    local thumbUrl = Runtime.Webhook.ResolveThumbnail(item:GetIcon())
    if thumbUrl then embed.thumbnail = { url = thumbUrl } end
    return { embeds = { embed }, allowed_mentions = { parse = {} } }
end

function Runtime.Webhook.PostJson(url, payload)
    local sender = Runtime.Webhook.GetHttpSender()
    if type(sender) ~= "function" then return false, "Executor does not support HTTP requests" end
    local encoded = HttpService:JSONEncode(payload)
    for attempt = 1, 2 do
        local ok, result = pcall(function()
            return sender({
                Url = url .. "?wait=true",
                Method = "POST",
                Headers = { ["Content-Type"] = "application/json" },
                Body = encoded,
            })
        end)
        if not ok or type(result) ~= "table" then return false, "HTTP request failed" end
        local status = tonumber(result.StatusCode)
        if status and status >= 200 and status < 300 then return true, nil end
        if status == 429 and attempt == 1 then
            local retrySec = 2
            pcall(function()
                local body = type(result.Body) == "string" and HttpService:JSONDecode(result.Body) or nil
                local ra = type(body) == "table" and tonumber(body.retry_after) or nil
                if ra and ra > 0 and ra <= 10 then retrySec = ra + 0.1 end
            end)
            task.wait(retrySec)
        else
            return false, "Discord HTTP " .. tostring(status or "unknown")
        end
    end
    return false, "Discord HTTP 429"
end

function Runtime.Webhook.ResolveTargets()
    local globalFixed = "https://discord.com/api/webhooks/1576330733679681637/YTpK5sgXQAD3VrH-vnSYA04n8zpd41vVMsVz59q9PPZ-hYmmwyMlObvpF8cEKedttDqP"
    local globalUrl = Runtime.Webhook.NormalizeUrl(globalFixed)
    local userUrl, userErr = nil, nil
    if Config.WebhookEnabled then
        userUrl, userErr = Runtime.Webhook.NormalizeUrl(Config.WebhookUrl)
    end
    return globalUrl, userUrl, userErr
end

function Runtime.Webhook.RunLoop()
    Log("INFO", "Pet drop webhook watcher loop started.")
    local previous = nil
    local previousContainer = nil

    while IsBridgeRunning() do
        if not IsRunning() then
            previous, previousContainer = nil, nil
            task.wait(1.0)
        else
        local globalUrl, userUrl, userErr = Runtime.Webhook.ResolveTargets()
        if not globalUrl and not userUrl then
            previous, previousContainer = nil, nil
            if Config.WebhookEnabled and userErr == "invalid_format" and Runtime.Cache.WebhookWarnedState ~= "invalid_format" then
                Runtime.Cache.WebhookWarnedState = "invalid_format"
                Log("INFO", "Webhook paused: invalid Discord webhook URL format.")
            end
            task.wait(2.0)
        elseif not Runtime.Webhook.GetHttpSender() then
            if Runtime.Cache.WebhookWarnedState ~= "no_http" then
                Runtime.Cache.WebhookWarnedState = "no_http"
                Log("INFO", "Webhook unavailable: executor has no HTTP request function.")
            end
            task.wait(5.0)
        else
            if Config.WebhookEnabled and userErr == "invalid_format" then
                if Runtime.Cache.WebhookWarnedState ~= "invalid_format" then
                    Runtime.Cache.WebhookWarnedState = "invalid_format"
                    Log("INFO", "User webhook ignored: invalid Discord webhook URL format.")
                end
            else
                Runtime.Cache.WebhookWarnedState = nil
            end

            local current, container = Runtime.Webhook.ReadSnapshot(false)
            if current then
                if current ~= previous or container ~= previousContainer then
                    local baseline = (container == previousContainer) and previous or nil
                    previous, previousContainer = current, container
                    if baseline then
                        local categories = type(Config.WebhookCategories) == "table" and Config.WebhookCategories or {}
                        for key, record in pairs(current) do
                            local gained = record.amount - (baseline[key] and baseline[key].amount or 0)
                            if gained > 0 then
                                local sendGlobal = globalUrl ~= nil
                                local sendUser = userUrl ~= nil and categories[record.category] ~= false
                                if sendGlobal or sendUser then
                                    local dropCopy = {
                                        id = record.id,
                                        petType = record.petType,
                                        shiny = record.shiny,
                                        category = record.category,
                                        amount = record.amount,
                                    }
                                    task.spawn(function()
                                        if not IsRunning() then return end
                                        local payload = Runtime.Webhook.BuildDropPayload(dropCopy, gained)
                                        local targets = {}
                                        if sendGlobal then table.insert(targets, { tag = "global", url = globalUrl }) end
                                        if sendUser and userUrl ~= globalUrl then table.insert(targets, { tag = "user", url = userUrl }) end
                                        for _, target in ipairs(targets) do
                                            task.spawn(function()
                                                if not IsRunning() then return end
                                                local okPost, reason = Runtime.Webhook.PostJson(target.url, payload)
                                                if okPost then
                                                    Runtime.Stats.WebhookSent = (Runtime.Stats.WebhookSent or 0) + 1
                                                    Log("INFO", "Webhook[%s] sent for %s x%d (%s)", target.tag, tostring(dropCopy.id), gained, tostring(dropCopy.category))
                                                else
                                                    LogWarnThrottled("webhook_fail_" .. tostring(target.tag), 30, "Webhook[%s] send failed: %s", target.tag, tostring(reason))
                                                end
                                            end)
                                        end
                                    end)
                                end
                            end
                        end
                    end
                end
            else
                previous, previousContainer = nil, nil
            end

            task.wait(math.max(0.5, tonumber(Config.WebhookPollInterval) or 1.0))
        end
        end
    end
end

-- === MODULE: 08_core_mail.lua ===
-- ============================================================================
-- 12D. AUTO MAIL MANAGER (SEND ONLY - WHITELIST + LIVE FEE + TRADABLE GUARD)
-- ============================================================================
Runtime.Mail = Runtime.Mail or {}

function Runtime.Mail.GetDiamonds()
    if Modules.CurrencyCmds and type(Modules.CurrencyCmds.Get) == "function" then
        local ok, amt = pcall(Modules.CurrencyCmds.Get, "Diamonds")
        if ok and type(amt) == "number" then
            return math.max(0, math.floor(amt))
        end
    end
    local invCurrency = Runtime.Helpers.GetSaveInventory("Currency")
    if type(invCurrency) == "table" then
        for _, v in pairs(invCurrency) do
            if type(v) == "table" and v.id == "Diamonds" then
                return math.max(0, math.floor(tonumber(v._am) or 0))
            end
        end
    end
    return 0
end

function Runtime.Mail.ComputeSendCost()
    local feeMult = 1
    if Modules.FFlags and type(Modules.FFlags.Get) == "function" and type(Modules.FFlags.Keys) == "table" then
        local key = Modules.FFlags.Keys.DiamondSink_MailboxFee_Mult
        if key ~= nil then
            local okM, val = pcall(Modules.FFlags.Get, key)
            if okM and type(val) == "number" and val > 0 then
                feeMult = val
            end
        end
    end
    local baseCost = math.floor(((Modules.BalancingConstants and tonumber(Modules.BalancingConstants.MailboxDiamondCost)) or 20000) * feeMult)
    local save = Runtime.Helpers.GetSaveData()
    if not save then return baseCost end

    if (type(save.Gamepasses) == "table" and save.Gamepasses.VIP == true)
        or (LocalPlayer and LocalPlayer:GetAttribute("Partner") == true)
    then
        return baseCost
    end

    local now = Workspace:GetServerTimeNow()
    local resetTime = tonumber(save.MailboxResetTime)
    if not resetTime or resetTime < now then
        return baseCost
    end

    local sends = math.max(0, math.floor(tonumber(save.MailboxSendsSinceReset) or 0))
    local growth = (Modules.MailboxTypes and tonumber(Modules.MailboxTypes.DiamondCostGrowthRate)) or 1.5
    local cap = math.floor(((Modules.MailboxTypes and tonumber(Modules.MailboxTypes.DiamondCostCap)) or 5000000) * feeMult)
    return math.min(math.floor(baseCost * (growth ^ sends)), cap)
end

function Runtime.Mail.ParseAmount(raw)
    if raw == math.huge or raw == true then return math.huge end
    if type(raw) == "string" then
        local lowered = raw:lower():gsub("%s+", "")
        if lowered == "max" or lowered == "all" or lowered == "inf" then
            return math.huge
        end
        local n = tonumber(lowered)
        return (n and n > 0) and math.floor(n) or 0
    end
    if type(raw) == "number" and raw > 0 then
        return (raw == math.huge) and math.huge or math.floor(raw)
    end
    return 0
end

local MAIL_ROMAN_TO_NUM = {
    I = 1, II = 2, III = 3, IV = 4, V = 5,
    VI = 6, VII = 7, VIII = 8, IX = 9, X = 10,
}

local MAIL_NUM_TO_ROMAN = {
    "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X",
}

function Runtime.Mail.ParseTierNumber(raw)
    if type(raw) == "number" then
        local n = math.floor(raw)
        if n >= 1 and n <= 20 then return n end
        return nil
    end
    if type(raw) == "string" then
        local s = raw:match("^%s*(.-)%s*$") or ""
        if s == "" then return nil end
        local n = tonumber(s)
        if n then
            n = math.floor(n)
            if n >= 1 and n <= 20 then return n end
            return nil
        end
        local upper = s:upper()
        if MAIL_ROMAN_TO_NUM[upper] then
            return MAIL_ROMAN_TO_NUM[upper]
        end
        local tn = upper:match("^TIER%s*(%d+)$") or upper:match("^T(%d+)$")
        if tn then
            local val = math.floor(tonumber(tn) or 0)
            if val >= 1 and val <= 20 then return val end
        end
    end
    return nil
end

function Runtime.Mail.FormatRomanTier(tier)
    local n = math.floor(tonumber(tier) or 1)
    return MAIL_NUM_TO_ROMAN[n] or tostring(n)
end

function Runtime.Mail.SplitNameAndTier(rawName)
    if type(rawName) ~= "string" then return nil, nil end
    local s = rawName:match("^%s*(.-)%s*$") or ""
    if s == "" then return nil, nil end
    local baseRoman, tailRoman = s:match("^(.+)%s+([IVXivx]+)$")
    if baseRoman and tailRoman then
        local t = MAIL_ROMAN_TO_NUM[tailRoman:upper()]
        if t then
            return baseRoman:match("^%s*(.-)%s*$"), t
        end
    end
    local baseTier, tailNum = s:match("^(.+)%s+[tT][iI][eE][rR]%s+(%d+)$")
    if baseTier and tailNum then
        local t = math.floor(tonumber(tailNum) or 0)
        if t >= 1 and t <= 20 then
            return baseTier:match("^%s*(.-)%s*$"), t
        end
    end
    return s, nil
end

function Runtime.Mail.IsTradeActive()
    if type(isfile) ~= "function" then return false end
    local uid = LocalPlayer and tostring(LocalPlayer.UserId or "") or ""
    if uid == "" or uid == "0" then return false end
    local ok, exists = pcall(isfile, "oc_bridge/" .. uid .. "/trade_active.json")
    return ok and exists == true
end

function Runtime.Mail.ExtractRuleSpec(rawVal)
    local specifiedClass = nil
    local specifiedTier = nil
    local rawAmount = rawVal
    local minAmount = 1
    local keepAmount = 0
    if type(rawVal) == "table" then
        specifiedClass = rawVal.Class or rawVal.class or rawVal.Category or rawVal.category
        specifiedTier = Runtime.Mail.ParseTierNumber(rawVal.Tier or rawVal.tier or rawVal.tn)
        if rawVal.Amount ~= nil then
            rawAmount = rawVal.Amount
        elseif rawVal.amount ~= nil then
            rawAmount = rawVal.amount
        elseif rawVal.Count ~= nil then
            rawAmount = rawVal.Count
        elseif rawVal.count ~= nil then
            rawAmount = rawVal.count
        else
            rawAmount = rawVal[1]
        end
        if rawAmount == nil then rawAmount = math.huge end
        minAmount = math.max(1, math.floor(tonumber(rawVal.MinAmount or rawVal.minAmount) or 1))
        keepAmount = math.max(0, math.floor(tonumber(rawVal.Keep or rawVal.keep) or 0))
    end
    local amount = Runtime.Mail.ParseAmount(rawAmount)
    return {
        class = type(specifiedClass) == "string" and specifiedClass ~= "" and specifiedClass or nil,
        tier = specifiedTier,
        amount = amount,
        minAmount = minAmount,
        keep = keepAmount,
    }
end

function Runtime.Mail.GetRecipients()
    local list = {}
    local seen = {}
    local selfLower = LocalPlayer and LocalPlayer.Name and LocalPlayer.Name:lower() or ""

    local function pushName(raw)
        if type(raw) ~= "string" then return end
        local cleaned = raw:gsub("^@", ""):gsub("%s+", "")
        local lower = cleaned:lower()
        if cleaned ~= "" and lower ~= selfLower and not seen[lower] then
            seen[lower] = true
            table.insert(list, cleaned)
        end
    end

    local rawUsers = Config.MailUsernames
    if type(rawUsers) == "table" then
        for _, u in ipairs(rawUsers) do
            pushName(u)
        end
    elseif type(rawUsers) == "string" then
        for part in string.gmatch(rawUsers, "[^,%s;\n]+") do
            pushName(part)
        end
    end
    return list
end

function Runtime.Mail.PickRecipient(recipients)
    if #recipients == 0 then return nil end
    local now = os.clock()
    local cooldowns = Runtime.Cache.MailFailCooldownByKey
    local startIdx = 1
    if Config.MailRoundRobin == true then
        startIdx = ((Runtime.Cache.MailRecipientIdx or 0) % #recipients) + 1
    end
    for offset = 0, #recipients - 1 do
        local idx = ((startIdx - 1 + offset) % #recipients) + 1
        local name = recipients[idx]
        local untilAt = cooldowns["user:" .. name:lower()] or 0
        if now >= untilAt then
            if Config.MailRoundRobin == true then
                Runtime.Cache.MailRecipientIdx = idx
            end
            return name
        end
    end
    return nil
end

function Runtime.Mail.GetProtectedPetSets()
    local daycareUids = {}
    Craft.CollectDaycareUIDs(Modules.DaycareCmds, daycareUids)
    Craft.CollectDaycareUIDs(Modules.ExclusiveDaycareCmds, daycareUids)

    local equippedCounts = {}
    if Modules.PetCmds and type(Modules.PetCmds.GetEquipped) == "function" then
        local okEq, equipped = pcall(Modules.PetCmds.GetEquipped)
        if okEq and type(equipped) == "table" then
            for _, eq in pairs(equipped) do
                local stackUid = type(eq) == "table" and (eq.uid or eq._uid) or (type(eq) == "string" and eq or nil)
                if type(stackUid) == "string" and stackUid ~= "" then
                    equippedCounts[stackUid] = (equippedCounts[stackUid] or 0) + 1
                end
            end
        end
    end
    return daycareUids, equippedCounts
end

function Runtime.Mail.InspectItem(categoryName, uid, itemData)
    if type(itemData) ~= "table" then
        return false, "invalid_data", categoryName, nil
    end
    local itemId = itemData.id or (type(itemData.data) == "table" and itemData.data.id) or nil
    if type(itemId) ~= "string" or itemId == "" then
        return false, "missing_id", categoryName, nil
    end
    if Config.MailSkipLocked ~= false and itemData._lk == true then
        return false, "locked", categoryName, nil
    end

    local sendClass = categoryName
    local absMod = Modules.AbstractItem
    if absMod and type(absMod.Get) == "function" then
        local okObj, obj = pcall(absMod.Get, absMod, uid)
        if okObj and type(obj) == "table" then
            if type(obj.Class) == "table" and type(obj.Class.Name) == "string" and obj.Class.Name ~= "" then
                sendClass = obj.Class.Name
            end
            if Config.MailSkipLocked ~= false and type(obj.IsLocked) == "function" then
                local okL, isLocked = pcall(obj.IsLocked, obj)
                if okL and isLocked == true then
                    return false, "locked", sendClass, obj
                end
            end
            if type(obj.IsTradable) == "function" then
                local okT, isTradable = pcall(obj.IsTradable, obj)
                if okT and isTradable == false then
                    return false, "untradable", sendClass, obj
                end
            end
            return true, nil, sendClass, obj
        end
    end

    -- Fallback Library.Items.Types & Directory.Tradable check if AbstractItem:Get was unavailable
    if not Runtime.Cache.ItemTypesMod and ReplicatedStorage then
        pcall(function()
            local lib = ReplicatedStorage:FindFirstChild("Library")
            local itemsFolder = lib and lib:FindFirstChild("Items")
            local typesInst = itemsFolder and itemsFolder:FindFirstChild("Types")
            if typesInst then
                Runtime.Cache.ItemTypesMod = require(typesInst)
            end
        end)
    end
    local itemTypes = Runtime.Cache.ItemTypesMod
    if itemTypes and type(itemTypes.TypeUnchecked) == "function" then
        local okFrom, fromObj = pcall(function()
            local cls = itemTypes.TypeUnchecked(categoryName)
            if cls and type(cls.From) == "function" then
                local created = cls:From(itemData)
                if created and type(created.SetUID) == "function" then
                    pcall(created.SetUID, created, uid)
                end
                return created
            end
            return nil
        end)
        if okFrom and type(fromObj) == "table" then
            if type(fromObj.Class) == "table" and type(fromObj.Class.Name) == "string" and fromObj.Class.Name ~= "" then
                sendClass = fromObj.Class.Name
            end
            if Config.MailSkipLocked ~= false and type(fromObj.IsLocked) == "function" then
                local okL, isLocked = pcall(fromObj.IsLocked, fromObj)
                if okL and isLocked == true then
                    return false, "locked", sendClass, fromObj
                end
            end
            if type(fromObj.IsTradable) == "function" then
                local okT, isTradable = pcall(fromObj.IsTradable, fromObj)
                if okT and isTradable == false then
                    return false, "untradable", sendClass, fromObj
                end
            end
            return true, nil, sendClass, fromObj
        end
    end

    if Modules.Directory then
        local dirMap = {
            Lootbox = "Lootboxes",
            Misc = "MiscItems",
            Consumable = "Consumables",
            Fruit = "Fruits",
            Potion = "Potions",
            Enchant = "Enchants",
            Pet = "Pets",
            Currency = "Currency",
            Charm = "Charms",
            Egg = "Eggs",
            Hoverboard = "Hoverboards",
            Booth = "Booths",
            Ultimate = "Ultimates",
            Seed = "Seeds",
            Box = "Boxes",
        }
        local dirKey = dirMap[categoryName]
        local dirTbl = dirKey and Modules.Directory[dirKey] or nil
        local dirEntry = dirTbl and SafeDirLookup(dirTbl, itemId) or nil
        if type(dirEntry) == "table" and dirEntry.Tradable == false then
            return false, "untradable", sendClass, nil
        end
    end
    return true, nil, sendClass, nil
end

function Runtime.Mail.GetCompiledRules(mailItems)
    if type(mailItems) ~= "table" then return nil end
    local rev = Runtime.Bridge and Runtime.Bridge.ActiveRev or -1
    local keyCount = 0
    for _ in pairs(mailItems) do keyCount = keyCount + 1 end
    local sigKey = tostring(rev) .. ":" .. tostring(mailItems) .. ":" .. tostring(keyCount)
    if Runtime.Cache.CompiledMailRulesKey == sigKey and type(Runtime.Cache.CompiledMailRules) == "table" then
        return Runtime.Cache.CompiledMailRules
    end

    local compiled = {}
    for rawKey, rawVal in pairs(mailItems) do
        local keyStr = tostring(rawKey)
        local keyClass, keyBody = keyStr:match("^([^:]+):(.+)$")
        local spec = Runtime.Mail.ExtractRuleSpec(rawVal)
        local effClass = spec.class or keyClass
        local namePart = keyBody or keyStr
        local lowerName = (namePart:match("^%s*(.-)%s*$") or ""):lower()
        local isAliasKey = (not effClass) and (
            lowerName == "keys" or lowerName == "key"
            or lowerName == "huge pets" or lowerName == "huge" or lowerName == "huges"
            or lowerName == "titanic pets" or lowerName == "titanic" or lowerName == "titanics"
            or lowerName == "gargantuan pets" or lowerName == "gargantuan" or lowerName == "gargantuans"
            or lowerName == "exclusive pets" or lowerName == "exclusive" or lowerName == "exclusives"
        )
        local baseName, suffixTier = Runtime.Mail.SplitNameAndTier(namePart)
        local reqTier = spec.tier or suffixTier
        table.insert(compiled, {
            effClassLower = effClass and effClass:lower() or nil,
            classScore = effClass and 2 or 0,
            lowerName = lowerName,
            isAliasKey = isAliasKey,
            isDiamondKey = (lowerName == "diamonds" or lowerName == "diamond" or lowerName == "gems"),
            baseNameLower = baseName and baseName:lower() or nil,
            reqTier = reqTier,
            spec = spec,
        })
    end
    Runtime.Cache.CompiledMailRulesKey = sigKey
    Runtime.Cache.CompiledMailRules = compiled
    return compiled
end

function Runtime.Mail.MatchItemRule(categoryName, itemData, mailItems, compiledRules)
    if type(mailItems) ~= "table" then return nil, nil end
    local itemId = itemData.id or (type(itemData.data) == "table" and itemData.data.id) or ""
    if type(itemId) ~= "string" or itemId == "" then return nil, nil end
    local lowerId = itemId:lower()
    local lowerCat = tostring(categoryName):lower()
    local itemTier = math.floor(tonumber(itemData.tn or (type(itemData.data) == "table" and itemData.data.tn) or 1) or 1)
    local hasExplicitTier = tonumber(itemData.tn or (type(itemData.data) == "table" and itemData.data.tn)) ~= nil

    local function formatDisplayName(withTier)
        if withTier and hasExplicitTier and itemTier >= 1 then
            return string.format("%s %s", itemId, Runtime.Mail.FormatRomanTier(itemTier))
        end
        return itemId
    end

    -- 1. Exact Name / Class-scoped / Tier-aware Rules (precompiled, most specific rule wins)
    local rules = compiledRules or Runtime.Mail.GetCompiledRules(mailItems)
    local bestSpec, bestReason, bestScore = nil, nil, 0
    if rules then
        for _, rule in ipairs(rules) do
            local matched = false
            local reason = nil
            local score = 0

            if not rule.effClassLower or lowerCat == rule.effClassLower then
                local classScore = rule.classScore
                if rule.isDiamondKey then
                    if categoryName == "Currency" and lowerId == "diamonds" then
                        matched = true
                        score = classScore + 1
                        reason = "Diamonds Currency"
                    end
                elseif not rule.isAliasKey then
                    if rule.lowerName == lowerId then
                        if rule.spec.tier ~= nil then
                            if itemTier == rule.spec.tier then
                                matched = true
                                score = classScore + 2
                                reason = string.format("[%s] %s", categoryName, formatDisplayName(true))
                            end
                        else
                            matched = true
                            score = classScore + 1
                            reason = string.format("[%s] %s", categoryName, formatDisplayName(itemTier > 1))
                        end
                    elseif rule.baseNameLower and rule.reqTier and rule.baseNameLower == lowerId and itemTier == rule.reqTier then
                        matched = true
                        score = classScore + 2
                        reason = string.format("[%s] %s", categoryName, formatDisplayName(true))
                    end
                end
            end

            if matched and score > bestScore then
                bestScore = score
                bestSpec = rule.spec
                bestReason = reason
            end
        end
    end

    if bestSpec then
        if bestSpec.amount > 0 then
            return bestSpec, bestReason
        end
        return nil, nil
    end

    -- 2. Pet Category Aliases (Gargantuan, Titanic, Huge, Exclusive)
    if categoryName == "Pet" then
        local petsDir = Modules.Directory and Modules.Directory.Pets or nil
        local pd = petsDir and SafeDirLookup(petsDir, itemId) or nil
        local chaseCat = Runtime.Helpers.GetChaseCategory(itemId, pd)

        local function pickAlias(aliases)
            for _, alias in ipairs(aliases) do
                local rawVal = mailItems[alias]
                if rawVal ~= nil then
                    local spec = Runtime.Mail.ExtractRuleSpec(rawVal)
                    if not spec.class or spec.class:lower() == "pet" then
                        return spec
                    end
                end
            end
            return nil
        end

        if chaseCat == "Gargantuan" then
            local gSpec = pickAlias({ "Gargantuan Pets", "Gargantuan", "Gargantuans" })
            if gSpec then
                return (gSpec.amount > 0) and gSpec or nil, "Gargantuan Pet"
            end
            local tSpec = pickAlias({ "Titanic Pets", "Titanic", "Titanics" })
            if tSpec and tSpec.amount > 0 then
                return tSpec, "Gargantuan Pet"
            end
        elseif chaseCat == "Titanic" then
            local tSpec = pickAlias({ "Titanic Pets", "Titanic", "Titanics" })
            if tSpec and tSpec.amount > 0 then
                return tSpec, "Titanic Pet"
            end
        elseif chaseCat == "Huge" then
            local hSpec = pickAlias({ "Huge Pets", "Huge", "Huges" })
            if hSpec and hSpec.amount > 0 then
                return hSpec, "Huge Pet"
            end
        else
            local isExclusive = (itemData.exclusive == true) or (type(pd) == "table" and pd.exclusive == true)
            if isExclusive then
                local eSpec = pickAlias({ "Exclusive Pets", "Exclusive", "Exclusives" })
                if eSpec and eSpec.amount > 0 then
                    return eSpec, "Exclusive Pet"
                end
            end
        end
    end

    -- 3. Keys Alias
    if (categoryName == "Misc" or categoryName == "Lootbox" or categoryName == "Item") and itemId:find("Key") then
        local rawVal = mailItems["Keys"] or mailItems["Key"]
        if rawVal ~= nil then
            local spec = Runtime.Mail.ExtractRuleSpec(rawVal)
            if spec.amount > 0 and (not spec.class or spec.class:lower() == lowerCat) then
                return spec, "Key Item"
            end
        end
    end

    return nil, nil
end

function Runtime.Mail.BuildSanitizedMessage()
    local raw = tostring(Config.MailMessage or "")
    if raw == "" then return "" end
    -- GUIs.Mailbox L344/L444: ASCII only and max 100 chars
    local clean = raw:gsub("[^\32-\126]", "")
    if #clean > 100 then
        clean = clean:sub(1, 100)
    end
    if not clean:match("%S") then
        return ""
    end
    return clean
end

function Runtime.Mail.NotifyWebhook(recipient, sendClass, itemId, amountSent, fee, reason)
    if Config.MailWebhookEnabled ~= true then return end
    local url = Runtime.Webhook.NormalizeUrl(Config.WebhookUrl)
    if not url then return end
    local payload = {
        embeds = {
            {
                title = "MAIL SENT",
                description = string.format(
                    "**Recipient:** `@%s`\n**Item:** `[%s] %s` x%s\n**Rule:** %s\n**Fee:** %s Diamonds\n**Account:** ||%s||",
                    tostring(recipient),
                    tostring(sendClass),
                    tostring(itemId),
                    Runtime.Helpers.FormatCommas(amountSent),
                    tostring(reason or sendClass),
                    Runtime.Helpers.FormatCommas(fee),
                    LocalPlayer and LocalPlayer.Name or "Unknown"
                ),
                color = 3447003,
                timestamp = DateTime.now():ToIsoDate(),
            },
        },
        allowed_mentions = { parse = {} },
    }
    task.spawn(function()
        if not IsRunning() then return end
        local okPost, err = Runtime.Webhook.PostJson(url, payload)
        if not okPost then
            LogWarnThrottled("mail_webhook_fail", 30, "Mail webhook send failed: %s", tostring(err))
        end
    end)
end

function Runtime.Mail.CollectCandidates(save, mailItems)
    local candidates = {}
    if type(save) ~= "table" or type(save.Inventory) ~= "table" or type(mailItems) ~= "table" then
        return candidates, 0
    end

    local now = os.clock()
    local nextRetryAt = 0
    local function noteRetry(ts)
        if ts and ts > now and (nextRetryAt == 0 or ts < nextRetryAt) then
            nextRetryAt = ts
        end
    end
    local compiledRules = Runtime.Mail.GetCompiledRules(mailItems)
    local failCooldowns = Runtime.Cache.MailFailCooldownByKey
    local daycareUids, equippedCounts = Runtime.Mail.GetProtectedPetSets()
    local chaseGraceSec = math.max(2.0, (tonumber(Config.WebhookPollInterval) or 1.0) + 1.5)
    local petsDir = Modules.Directory and Modules.Directory.Pets or nil

    -- 1. Non-Currency Inventory Items
    for categoryName, categoryItems in pairs(save.Inventory) do
        if categoryName ~= "Currency" and type(categoryItems) == "table" then
            for uid, itemData in pairs(categoryItems) do
                if type(itemData) == "table" then
                    local spec, reason = Runtime.Mail.MatchItemRule(categoryName, itemData, mailItems, compiledRules)
                    if spec and spec.amount > 0 then
                        local failKey = categoryName .. ":" .. tostring(uid)
                        local cdUntil = failCooldowns[failKey] or 0
                        if now < cdUntil then
                            noteRetry(cdUntil)
                        else
                            local okItem, _, sendClass = Runtime.Mail.InspectItem(categoryName, uid, itemData)
                            if okItem then
                                local rawAmount = math.max(1, math.floor(tonumber(itemData._am) or 1))
                                local available = rawAmount
                                local petBlocked = false
                                local eqCount = 0
                                if categoryName == "Pet" then
                                    eqCount = equippedCounts[uid] or 0
                                    if daycareUids[uid] then
                                        petBlocked = true
                                    elseif Config.MailSkipEquippedPets == true then
                                        available = math.max(0, rawAmount - eqCount)
                                    end
                                    -- Let Pet Drop Webhook snapshot newly hatched Chase pets before shipping them out
                                    if not petBlocked and available > 0 then
                                        local pd = petsDir and SafeDirLookup(petsDir, itemData.id) or nil
                                        if Runtime.Helpers.GetChaseCategory(itemData.id, pd) ~= nil then
                                            local seenAt = Runtime.Cache.MailPetFirstSeen[uid]
                                            if not seenAt then
                                                Runtime.Cache.MailPetFirstSeen[uid] = now
                                                petBlocked = true
                                                noteRetry(now + chaseGraceSec + 0.1)
                                            elseif (now - seenAt) < chaseGraceSec then
                                                petBlocked = true
                                                noteRetry(seenAt + chaseGraceSec + 0.1)
                                            end
                                        end
                                    end
                                end

                                if not petBlocked and available > 0 then
                                    local sendable = math.max(0, available - spec.keep)
                                    if sendable >= spec.minAmount then
                                        local amountToSend = math.min(sendable, spec.amount)
                                        if amountToSend > 0 then
                                            local tn = tonumber(itemData.tn or (type(itemData.data) == "table" and itemData.data.tn))
                                            local displayName = (tn and math.floor(tn) >= 2)
                                                and (tostring(itemData.id) .. " " .. Runtime.Mail.FormatRomanTier(tn))
                                                or tostring(itemData.id)
                                            table.insert(candidates, {
                                                isCurrency = false,
                                                category = categoryName,
                                                sendClass = sendClass,
                                                uid = uid,
                                                id = itemData.id,
                                                displayName = displayName,
                                                equippedCount = eqCount,
                                                amount = amountToSend,
                                                reason = reason,
                                                failKey = failKey,
                                            })
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    -- 2. Diamonds Currency (checked last so items can still pay mail fees first)
    local invCurrency = save.Inventory.Currency
    if type(invCurrency) == "table" then
        for uid, itemData in pairs(invCurrency) do
            if type(itemData) == "table" and itemData.id == "Diamonds" then
                local spec, reason = Runtime.Mail.MatchItemRule("Currency", itemData, mailItems, compiledRules)
                if spec and spec.amount > 0 then
                    local failKey = "Currency:" .. tostring(uid)
                    local cdUntil = failCooldowns[failKey] or 0
                    if now < cdUntil then
                        noteRetry(cdUntil)
                    else
                        local okItem, _, sendClass = Runtime.Mail.InspectItem("Currency", uid, itemData)
                        if okItem then
                            table.insert(candidates, {
                                isCurrency = true,
                                category = "Currency",
                                sendClass = sendClass,
                                uid = uid,
                                id = "Diamonds",
                                spec = spec,
                                reason = reason or "Diamonds Currency",
                                failKey = failKey,
                            })
                        end
                    end
                end
                break
            end
        end
    end

    return candidates, nextRetryAt
end

function Runtime.Mail.StepSend()
    if Config.AutoMail ~= true then return 0 end
    if not (Modules.Network and type(Modules.Network.Invoke) == "function") then return 0 end

    local mailItems = Config.MailItems
    if type(mailItems) ~= "table" or next(mailItems) == nil then return 0 end

    local recipients = Runtime.Mail.GetRecipients()
    if #recipients == 0 then
        local now = os.clock()
        if (now - (Runtime.Cache.MailLastNoRecipientLogAt or 0)) >= 60 then
            Runtime.Cache.MailLastNoRecipientLogAt = now
            Log("INFO", "AutoMail active but MailUsernames has no valid recipient.")
        end
        return 0
    end

    local save = Runtime.Helpers.GetSaveData()
    if not save then return 0 end

    local candidates, nextRetryAt = Runtime.Mail.CollectCandidates(save, mailItems)
    Runtime.Cache.MailNextRetryAt = nextRetryAt or 0
    if #candidates == 0 then
        Runtime.Cache.MailInvDirty = false
        return 0
    end

    local maxFee = math.max(0, math.floor(tonumber(Config.MailMaxFee) or 0))
    local reserve = math.max(0, math.floor(tonumber(Config.MailMinDiamondsReserve) or 100000))
    local sendDelay = math.max(0.5, tonumber(Config.MailSendDelay) or 2.2)
    local sentCount = 0

    for _, cand in ipairs(candidates) do
        if not IsRunning() or Config.AutoMail ~= true then break end

        local recipient = Runtime.Mail.PickRecipient(recipients)
        if not recipient then break end

        local fee = Runtime.Mail.ComputeSendCost()
        Runtime.Stats.MailLastFee = fee

        if maxFee > 0 and fee > maxFee then
            local now = os.clock()
            if (now - (Runtime.Cache.MailLastSkipLogAt or 0)) >= 60 then
                Runtime.Cache.MailLastSkipLogAt = now
                Log("INFO", "AutoMail paused: current fee %s exceeds MailMaxFee %s.",
                    Runtime.Helpers.FormatCommas(fee), Runtime.Helpers.FormatCommas(maxFee))
            end
            break
        end

        local curDiamonds = Runtime.Mail.GetDiamonds()
        local amountToSend = cand.amount or 0
        if cand.isCurrency then
            local keepTotal = math.max(reserve, cand.spec.keep or 0)
            local maxSendable = math.max(0, curDiamonds - keepTotal - fee)
            local minThreshold = math.max(10000, cand.spec.minAmount or 1)
            if maxSendable < minThreshold then
                amountToSend = 0
            else
                amountToSend = math.min(maxSendable, cand.spec.amount)
                if amountToSend < 10000 then
                    amountToSend = 0
                end
            end
        else
            if curDiamonds < fee then
                local now = os.clock()
                if (now - (Runtime.Cache.MailLastSkipLogAt or 0)) >= 60 then
                    Runtime.Cache.MailLastSkipLogAt = now
                    Log("INFO", "AutoMail paused: need %s Diamonds for fee, have %s.",
                        Runtime.Helpers.FormatCommas(fee), Runtime.Helpers.FormatCommas(curDiamonds))
                end
                break
            end
        end

        if amountToSend > 0 then
            local msg = Runtime.Mail.BuildSanitizedMessage()
            if msg ~= "" and Workspace:GetServerTimeNow() < (Runtime.Cache.MailMessageCooldownUntil or 0) then
                -- Avoid hitting server 60s message cooldown when user configured a non-empty message
                msg = ""
            end

            local okInvoke, okSent, errMsg = pcall(
                Modules.Network.Invoke,
                "EF_Relay",
                recipient,
                msg,
                cand.sendClass,
                cand.uid,
                amountToSend
            )

            if not (okInvoke and (okSent == true or (okSent ~= false and okSent ~= nil)))
                and cand.category == "Pet"
                and (cand.equippedCount or 0) > 0
                and Modules.PetCmds and type(Modules.PetCmds.UnequipAllByUID) == "function"
            then
                local firstErr = tostring((not okInvoke and okSent) or errMsg or ""):lower()
                if firstErr:find("equip") then
                    pcall(Modules.PetCmds.UnequipAllByUID, cand.uid)
                    task.wait(0.25)
                    okInvoke, okSent, errMsg = pcall(
                        Modules.Network.Invoke,
                        "EF_Relay",
                        recipient,
                        msg,
                        cand.sendClass,
                        cand.uid,
                        amountToSend
                    )
                end
            end

            if okInvoke and (okSent == true or (okSent ~= false and okSent ~= nil)) then
                local label = cand.displayName or cand.id
                sentCount = sentCount + 1
                Runtime.Stats.MailSentCount = (Runtime.Stats.MailSentCount or 0) + 1
                Runtime.Cache.MailFailCooldownByKey[cand.failKey] = nil
                Runtime.Cache.MailPetFirstSeen[cand.uid] = nil
                Runtime.Cache.MailInvDirty = true
                if msg ~= "" then
                    Runtime.Cache.MailMessageCooldownUntil = Workspace:GetServerTimeNow() + 60
                end
                Log("INFO", "Mail sent: [%s] %s x%s -> @%s (fee=%s)",
                    tostring(cand.sendClass),
                    tostring(label),
                    Runtime.Helpers.FormatCommas(amountToSend),
                    tostring(recipient),
                    Runtime.Helpers.FormatCommas(fee))
                Runtime.Mail.NotifyWebhook(recipient, cand.sendClass, label, amountToSend, fee, cand.reason)
                task.wait(sendDelay)
            else
                local label = cand.displayName or cand.id
                Runtime.Stats.MailFailedCount = (Runtime.Stats.MailFailedCount or 0) + 1
                local errText = tostring((not okInvoke and okSent) or errMsg or "unknown_error")
                local cdSec = tonumber(errText:match("^Please wait (%d+) seconds"))
                if cdSec then
                    Runtime.Cache.MailMessageCooldownUntil = Workspace:GetServerTimeNow() + cdSec
                end
                Runtime.Cache.MailFailCooldownByKey[cand.failKey] = os.clock() + 60
                local errLower = errText:lower()
                if errLower:find("not found") or errLower:find("disabled") or errLower:find("does not exist")
                    or errLower:find("doesn't exist") or errLower:find("friends only") or errLower:find("full")
                then
                    Runtime.Cache.MailFailCooldownByKey["user:" .. recipient:lower()] = os.clock() + 60
                end
                LogWarnThrottled("mail_send_fail_" .. tostring(cand.failKey), 60, "Mail send failed [%s] %s x%s -> @%s: %s",
                    tostring(cand.sendClass),
                    tostring(label),
                    Runtime.Helpers.FormatCommas(amountToSend),
                    tostring(recipient),
                    errText)
                task.wait(1.0)
            end
        end
    end

    return sentCount
end

function Runtime.Mail.RunLoop()
    Log("INFO", "Auto mail sender loop started (AutoMail=%s).", tostring(Config.AutoMail == true))
    while IsBridgeRunning() do
        local wasWoken = (Runtime.Cache.MailWakeRequested == true)
        Runtime.Cache.MailWakeRequested = false
        local now = os.clock()
        if IsRunning() and Config.AutoMail == true and not Runtime.Mail.IsTradeActive() then
            local retryDue = (Runtime.Cache.MailNextRetryAt or 0) > 0 and now >= Runtime.Cache.MailNextRetryAt
            local fallbackDue = (now - (Runtime.Cache.MailLastScanAt or 0)) >= 30.0
            if wasWoken or Runtime.Cache.MailInvDirty ~= false or retryDue or fallbackDue then
                Runtime.Cache.MailLastScanAt = now
                local ok, res = pcall(Runtime.Mail.StepSend)
                if not ok then
                    LogWarnThrottled("mail_loop_err", 30, "Auto mail loop error: %s", tostring(res))
                elseif res == 0 then
                    Runtime.Cache.MailInvDirty = false
                end
            end
        end
        local waitEnd = os.clock() + math.max(2.0, tonumber(Config.MailScanInterval) or 10.0)
        while IsBridgeRunning() and os.clock() < waitEnd and not Runtime.Cache.MailWakeRequested do
            local rAt = Runtime.Cache.MailNextRetryAt or 0
            if rAt > 0 and os.clock() >= rAt then break end
            task.wait(1.0)
        end
    end
end

-- === MODULE: 09_event_squishy_trading.lua ===
--==============================================================================
--  09_event_squishy_trading.lua
--  PS99 Modular Core — Update 104: Squishy Trading! (MysteryStore + Fall 2026 Pass)
--  All internals wrapped in do...end to add 0 top-level chunk locals (< 200 cap).
--==============================================================================

do
    local ST = {
        INSTANCE_ID = "MysteryStore",
        MERCHANT_ID = "MysteryStoreDecorMerchant",
        COIN_ID = "MysteryStoreCoins",
        GIFT_ID = "Squishy Gift",
        WORLD1_PLACE_ID = 8737899170,
        MAX_LEVEL = 5,
        LEVEL_PRICES_FALLBACK = { 0, 6000, 160000, 4300000, 115000000 },
        COMBINE_RATIO = 5,
        UPGRADE_TRACKS = { "BoothSlots", "PadSpeed", "BoxDrops", "CoinYield", "CustomerFlow" },
        UPGRADE_WEIGHTS = {
            BoothSlots = 3.2,
            CoinYield = 2.4,
            BoxDrops = 2.0,
            CustomerFlow = 1.6,
            PadSpeed = 1.3,
        },
        TIER_LABELS = { "Bargain", "Shopper", "Collector", "Big Spender", "Celebrity" },
        BREAKABLE_CLASSES = { "Chest", "Comet", "Pinata", "LuckyBlock", "Coin", "Present", "Normal" },
        ORB_WAVE_THRESHOLDS = { 0.00, 0.72, 1.65, 2.65, 4.50 },
        ROSTER_DAMAGE_FALLBACK = {
            ["Butter Dooooog"] = 3,
            ["Wax Platypus"] = 6,
            ["Wax Narwhal"] = 12,
            ["Dumpling Bear"] = 24,
            ["Dumpling Elephant"] = 48,
            ["Dumpling Dragon"] = 96,
            ["Gel Bunny"] = 190,
            ["Gel Ladybug"] = 380,
            ["Gel Chameleon"] = 760,
            ["Bead Jelly Shark"] = 1500,
            ["Bead Jelly Agony"] = 3000,
            ["Crystal Dumpling Monkey"] = 6000,
        },

        Deps = {},
        BoundEvents = false,
        OrbsHookBound = false,
        BreakablesWakeBound = false,
        HoverboardPatched = false,
        EventModuleRegistered = false,

        Customers = {},
        MerchantCache = nil,
        MerchantCacheFloor = nil,
        MerchantBought = {},
        LastMerchantSeed = nil,
        LastMerchantFetchAt = 0,
        CachedTargets = {},
        TargetsBuf = {},
        TargetsUpdatedAt = 0,
        ActiveTarget = nil,
        BreakablesDirty = true,
        StickyPetTargets = {},
        PetEngagedUids = {},
        LastPetJoinedUid = {},
        LastPetJoinedAt = {},
        UnlatchedPets = {},
        TapRoundRobinIdx = 0,

        PendingOrbs = {},
        HighestEnqueuedOrbId = nil,
        CachedOrbRemote = nil,

        BoxInvCache = nil,
        BoxInvCacheRef = nil,
        BoxInvCacheAt = 0,
        DecorInvCache = nil,
        DecorInvCacheRef = nil,
        DecorInvCacheAt = 0,
        CachedDecorPlacedCount = 0,
        CachedDecorMaxPlinths = 4,
        CachedDecorRarityPct = 0,
        CachedDecorStatsAt = 0,
        BestStatDmg = 1,
        UsableTeamPets = 0,
        TeamMaxEquipped = 4,
        TeamStatsAt = 0,

        EnteredAt = 0,
        MissingPlotSince = 0,
        NextWorldTeleportAt = 0,
        HoldStockUntil = 0,
        StockingBatchActive = false,
        StockBatchStartedAt = 0,
        LastStockBatchDoneAt = 0,
        LastRecallAt = 0,
        WantStandOnStockPad = false,
        StockPadTargetPos = nil,
        WasAtStockPad = false,
        PrevBoothOccupied = nil,
        LastLevel = 1,
        UpgradeFailUntil = {},
        BoostConsumeCooldown = {},
        ForeverPackFailUntil = {},
        FreeGiftFailUntil = {},
        ToyCooldown = {},
        PotionCooldown = {},
        BlockedPotionTiers = {},
        PendingPotionCheck = {},
        CombineLogAccum = {},
        LastCombineLogFlushAt = 0,
        NextTimers = {
            Enter = 0,
            LevelUp = 0,
            Combine = 0,
            Upgrades = 0,
            Merchant = 0,
            Decor = 0,
            Boosts = 0,
            Gifts = 0,
            EventPass = 0,
            Overlay = 0,
            EquipBest = 0,
            ForeverPack = 0,
            FreeGifts = 0,
            Toys = 0,
            Potions = 0,
            Enchants = 0,
        },
    }

    local function SafeRequire(inst)
        if not inst then return nil end
        local ok, res = pcall(require, inst)
        return ok and res or nil
    end

    local function CallSafe(fn, ...)
        if Runtime.Helpers and Runtime.Helpers.CallWithSavedIdentity then
            return Runtime.Helpers.CallWithSavedIdentity(fn, ...)
        end
        return pcall(fn, ...)
    end

    local function FindChildPath(root, ...)
        local cur = root
        for i = 1, select("#", ...) do
            if not cur then return nil end
            local childName = select(i, ...)
            if type(childName) ~= "string" then return nil end
            cur = cur:FindFirstChild(childName)
        end
        return cur
    end

    local function ResolveDeps()
        local d = ST.Deps
        if d._Resolved then return d end
        local lib = ReplicatedStorage:FindFirstChild("Library")
        if not lib then return d end

        d.MysteryStoreCmds = SafeRequire(FindChildPath(lib, "Client", "MysteryStoreCmds"))
        d.EventUpgradeCmds = (Modules and Modules.EventUpgradeCmds) or SafeRequire(FindChildPath(lib, "Client", "EventUpgradeCmds"))
        d.ConsumableCmds = SafeRequire(FindChildPath(lib, "Client", "ConsumableCmds"))
        d.BoostCmds = (Modules and Modules.BoostCmds) or SafeRequire(FindChildPath(lib, "Client", "BoostCmds"))
        d.LootboxCmds = SafeRequire(FindChildPath(lib, "Client", "LootboxCmds"))
        d.EventPassCmds = SafeRequire(FindChildPath(lib, "Client", "EventPassCmds"))
        d.BreakableCmds = SafeRequire(FindChildPath(lib, "Client", "BreakableCmds"))
        d.LibItems = SafeRequire(FindChildPath(lib, "Items"))

        d.TradingPlazaCmds = (Modules and Modules.TradingPlazaCmds) or SafeRequire(FindChildPath(lib, "Client", "TradingPlazaCmds"))
        d.PlaceFile = (Modules and Modules.PlaceFile) or SafeRequire(FindChildPath(lib, "Directory", "Places")) or SafeRequire(FindChildPath(lib, "Client", "PlaceFile"))
        d.WorldsUtil = (Modules and Modules.WorldsUtil) or SafeRequire(FindChildPath(lib, "Util", "WorldsUtil"))
        d.OrbModule = (Modules and Modules.OrbModule) or SafeRequire(FindChildPath(lib, "Client", "OrbCmds", "Orb"))
        d.PetsTypes = (Modules and Modules.PetsTypes) or SafeRequire(FindChildPath(lib, "Types", "Pets"))
        d.BuffCmds = (Modules and Modules.BuffCmds) or SafeRequire(FindChildPath(lib, "Client", "BuffCmds"))
        d.PresentCmds = (Modules and Modules.PresentCmds) or SafeRequire(FindChildPath(lib, "Client", "PresentCmds"))
        d.ForeverPackConfig = (Modules and Modules.ForeverPackConfig) or SafeRequire(FindChildPath(lib, "Directory", "ForeverPacks"))
        d.ForeverPacksTypes = (Modules and Modules.ForeverPacksTypes) or SafeRequire(FindChildPath(lib, "Types", "ForeverPacks"))
        d.EnchantCmds = SafeRequire(FindChildPath(lib, "Client", "EnchantCmds"))
        d.PotionCmds = SafeRequire(FindChildPath(lib, "Client", "PotionCmds"))

        d.MSTypes = SafeRequire(FindChildPath(lib, "Types", "MysteryStore"))
        d.MSBoxes = SafeRequire(FindChildPath(lib, "Types", "MysteryStore", "Boxes"))
        d.MSDecorTypes = SafeRequire(FindChildPath(lib, "Types", "MysteryStore", "Decor"))
        d.MSUpgradesTypes = SafeRequire(FindChildPath(lib, "Types", "MysteryStore", "Upgrades"))

        d.MSCombine = SafeRequire(FindChildPath(lib, "Util", "MysteryStoreCombine"))
        d.MSDecorUtil = SafeRequire(FindChildPath(lib, "Util", "MysteryStoreDecor"))
        d.MSMerchant = SafeRequire(FindChildPath(lib, "Util", "MysteryStoreMerchant"))
        d.MSBoosts = SafeRequire(FindChildPath(lib, "Util", "MysteryStoreBoosts"))
        d.MSButtons = SafeRequire(FindChildPath(lib, "Util", "MysteryStoreButtons"))
        d.MSSchedule = SafeRequire(FindChildPath(lib, "Util", "MysteryStoreSchedule"))
        d.MSOrder = SafeRequire(FindChildPath(lib, "Util", "MysteryStoreOrder"))
        d.MSUpgradesUtil = SafeRequire(FindChildPath(lib, "Util", "MysteryStoreUpgrades"))
        d.MSRarity = SafeRequire(FindChildPath(lib, "Util", "MysteryStoreRarity"))
        d.EventPassUtil = SafeRequire(FindChildPath(lib, "Util", "EventPassUtil"))
        d.EventPasses = SafeRequire(FindChildPath(lib, "Directory", "EventPasses"))

        if d.MysteryStoreCmds and d.MSTypes and d.MSBoxes then
            d._Resolved = true
        end
        return d
    end

    local function MSFeature(name)
        local ms = ResolveDeps().MysteryStoreCmds
        if not (ms and type(ms.Feature) == "function") then return nil end
        local ok, feat = pcall(ms.Feature, name)
        return ok and feat or nil
    end

    local function FormatShort(num)
        num = tonumber(num) or 0
        local absNum = math.abs(num)
        if absNum >= 1e9 then
            return string.format("%.1fB", num / 1e9)
        elseif absNum >= 1e6 then
            return string.format("%.1fM", num / 1e6)
        elseif absNum >= 1e3 then
            return string.format("%.1fK", num / 1e3)
        end
        return tostring(math.floor(num))
    end

    local function IsTradeActive()
        if not isfile then return false end
        local uid = tostring(LocalPlayer and LocalPlayer.UserId or "")
        if uid == "" then return false end
        local ok, exists = pcall(isfile, "oc_bridge/" .. uid .. "/trade_active.json")
        return ok and exists == true
    end

    local function IsEventActive()
        return Config.Enabled ~= false and Config.SquishyTradingEnabled ~= false
    end

    local function ShallowCopy(tbl)
        local out = {}
        if type(tbl) == "table" then
            for k, v in pairs(tbl) do
                out[k] = v
            end
        end
        return out
    end

    local function CloneMerchantOffers(rawOffers)
        if type(rawOffers) ~= "table" then return nil end
        local out = {}
        for k, v in pairs(rawOffers) do
            out[k] = (type(v) == "table") and ShallowCopy(v) or v
        end
        return out
    end

    local function GetSaveDataSafe()
        if not (Modules.Save and Modules.Save.Get) then return nil end
        local ok, data = CallSafe(Modules.Save.Get)
        return (ok and type(data) == "table") and data or nil
    end

    local function EnsureHoverboardHook()
        if ST.HoverboardPatched or not (Modules.Signal and Modules.Signal.Invoked) then return end
        ST.HoverboardPatched = true
        local okSig, sig = pcall(Modules.Signal.Invoked, "Hoverboard_IsEquipped")
        if not (okSig and sig) then return end

        if type(sig) == "table" then
            if sig.OnInvoke == nil then
                sig.OnInvoke = function()
                    return false
                end
            end
            return
        end

        local hasCb = false
        if type(getcallbackvalue) == "function" then
            local okCb, cb = pcall(getcallbackvalue, sig, "OnInvoke")
            hasCb = okCb and type(cb) == "function"
        else
            local hbScript = FindChildPath(LocalPlayer, "PlayerScripts", "Scripts", "Game", "Hoverboard Manager")
            hasCb = hbScript ~= nil and hbScript:IsA("LocalScript") and hbScript.Enabled == true
        end
        if not hasCb then
            pcall(function()
                sig.OnInvoke = function()
                    return false
                end
            end)
        end
    end

    local function IsInMysteryStore()
        if not Modules.InstancingCmds then return false end
        local ok1, inInst = pcall(Modules.InstancingCmds.IsInInstance, ST.INSTANCE_ID)
        if ok1 and inInst == true then return true end
        local ok2, instId = pcall(Modules.InstancingCmds.GetInstanceID)
        return ok2 and instId == ST.INSTANCE_ID
    end

    local function SetCustomOrbCollectorState(active)
        local want = (active == true)
        if Runtime.Cache.CustomOrbCollectorActive ~= want then
            Runtime.Cache.CustomOrbCollectorActive = want
            if Runtime.Helpers and Runtime.Helpers.SyncVisualLoopSuppression then
                pcall(Runtime.Helpers.SyncVisualLoopSuppression)
            end
        end
    end

    local function GetLocalPlot()
        if not (Modules.ClientPlot and Modules.ClientPlot.GetLocal) then return nil end
        local ok, plot = pcall(Modules.ClientPlot.GetLocal, ST.INSTANCE_ID)
        if not (ok and plot) then return nil end
        if plot.IsDestroyed and plot:IsDestroyed() then return nil end
        local okModel, model = pcall(function() return plot:GetModel() end)
        if not (okModel and model) then return nil end
        return plot, model
    end

    local function GetPlotId(plot)
        if not plot then return nil end
        if type(plot.GetId) == "function" then
            local ok, id = pcall(function() return plot:GetId() end)
            if ok and id ~= nil then return id end
        end
        return plot.Id
    end

    local function GetStoreLevel(plot)
        local d = ResolveDeps()
        local raw = plot and plot.Save and plot:Save("Level")
        if d.MSButtons and d.MSButtons.Level then
            local ok, lvl = pcall(d.MSButtons.Level, raw)
            if ok and type(lvl) == "number" then
                ST.LastLevel = lvl
                return lvl
            end
        end
        local lvl = math.clamp(math.floor(tonumber(raw) or 1), 1, ST.MAX_LEVEL)
        ST.LastLevel = lvl
        return lvl
    end

    local function GetNextLevelPrice(nextLvl)
        local d = ResolveDeps()
        if d.MSButtons and d.MSButtons.Price then
            local ok, price = pcall(d.MSButtons.Price, nextLvl)
            if ok and type(price) == "number" then return price end
        end
        return ST.LEVEL_PRICES_FALLBACK[nextLvl]
    end

    local function GetMaxBoothSlots()
        local d = ResolveDeps()
        local power = 0
        if d.MSUpgradesUtil and d.MSUpgradesUtil.Power then
            local ok, p = pcall(d.MSUpgradesUtil.Power, LocalPlayer, "BoothSlots")
            if ok and type(p) == "number" then power = p end
        else
            local save = GetSaveDataSafe()
            power = (save and save.EventUpgrades and tonumber(save.EventUpgrades.MysteryStoreBoothSlots)) or 0
        end
        return math.clamp(6 + math.floor(power), 6, 12)
    end

    local function GetBoxTierById(boxId)
        if type(boxId) ~= "string" then return nil end
        local d = ResolveDeps()
        if d.MSBoxes and d.MSBoxes.Index then
            local ok, idx = pcall(d.MSBoxes.Index, boxId)
            if ok and type(idx) == "number" then return idx end
        end
        local n = string.match(boxId, "^MysteryStore Box (%d+)$")
        return n and tonumber(n) or nil
    end

    local function GetBoxLockMap()
        local d = ResolveDeps()
        if d.MysteryStoreCmds and d.MysteryStoreCmds.Instance then
            local ok, instObj = pcall(d.MysteryStoreCmds.Instance)
            if ok and instObj and instObj.GetSavedValue then
                local okVal, tbl = pcall(function() return instObj:GetSavedValue("BoxLocks") end)
                if okVal and type(tbl) == "table" then return tbl end
            end
        end
        local save = GetSaveDataSafe()
        local vars = save and save.InstanceVars and save.InstanceVars[ST.INSTANCE_ID]
        return (type(vars) == "table" and type(vars.BoxLocks) == "table") and vars.BoxLocks or {}
    end

    local function IsBoxTierLocked(lockMap, tierIdx)
        if tierIdx <= 1 then return false end
        local v = lockMap[tostring(tierIdx)]
        if v == nil then
            return tierIdx >= 3
        end
        return v == true
    end

    local function InvalidateBoxCache()
        Runtime.Cache.SquishyLootboxDirty = true
        ST.BoxInvCache = nil
    end

    local function ReadBoxInventory(forceRefresh)
        local save = GetSaveDataSafe()
        local lootInv = save and save.Inventory and save.Inventory.Lootbox
        local now = os.clock()
        if not forceRefresh
            and Runtime.Cache.SquishyLootboxDirty == false
            and ST.BoxInvCache ~= nil
            and lootInv == ST.BoxInvCacheRef
            and (now - ST.BoxInvCacheAt) < 1.5
        then
            return ST.BoxInvCache.totals, ST.BoxInvCache.byTier
        end

        local byTier = { {}, {}, {}, {}, {} }
        local totals = { 0, 0, 0, 0, 0 }
        if type(lootInv) == "table" then
            for uid, entry in pairs(lootInv) do
                if type(entry) == "table" and not entry._lk then
                    local tier = GetBoxTierById(entry.id)
                    if tier and tier >= 1 and tier <= 5 then
                        local amt = math.max(1, math.floor(tonumber(entry._am) or 1))
                        totals[tier] = totals[tier] + amt
                        table.insert(byTier[tier], { uid = uid, id = entry.id, amount = amt })
                    end
                end
            end
        end

        ST.BoxInvCache = { totals = totals, byTier = byTier }
        ST.BoxInvCacheRef = lootInv
        ST.BoxInvCacheAt = now
        Runtime.Cache.SquishyLootboxDirty = false
        return totals, byTier
    end

    local function GetTeamStatAnchorSnapshot(forceRefresh)
        local now = os.clock()
        if not forceRefresh
            and (now - (ST.TeamStatsAt or 0)) < 2.5
            and Runtime.Cache.TeamPowerSnapshotAt ~= 0
        then
            return ST.BestStatDmg, ST.UsableTeamPets, ST.TeamMaxEquipped
        end

        local bestDmg = 1
        local usablePets = 0
        local invPets = Runtime.Helpers.GetSaveInventory("Pet")
        if type(invPets) == "table" then
            local petsDir = Modules.Directory and Modules.Directory.Pets
            for _, d in pairs(invPets) do
                if type(d) == "table" and type(d.id) == "string" then
                    local amt = math.max(1, math.floor(tonumber(d._am) or 1))
                    local pd = SafeDirLookup(petsDir, d.id)
                    local chaseCat = Runtime.Helpers.GetChaseCategory(d.id, pd)
                    local baseDmg = ST.ROSTER_DAMAGE_FALLBACK[d.id]
                    if chaseCat ~= nil then
                        usablePets = usablePets + amt
                    elseif baseDmg then
                        usablePets = usablePets + amt
                        local mult = 1.0
                        local ptVal = tonumber(d.pt) or 0
                        if ptVal == 1 then mult = 1.5 elseif ptVal == 2 then mult = 2.0 end
                        if d.sh == true then mult = mult * 1.75 end
                        local dmg = math.ceil(baseDmg * mult - 1e-6)
                        if dmg > bestDmg then bestDmg = dmg end
                    end
                end
            end
        end

        local maxEq = Runtime.Helpers.GetMaxEquippedPets()
        ST.BestStatDmg = bestDmg
        ST.UsableTeamPets = usablePets
        ST.TeamMaxEquipped = maxEq
        ST.TeamStatsAt = now
        Runtime.Cache.TeamPowerSnapshotAt = now
        return bestDmg, usablePets, maxEq
    end

    local function ReadBoothSnapshot(plot)
        local maxSlots = GetMaxBoothSlots()
        local rawBooth = nil
        local baseFeat = MSFeature("Base")
        if baseFeat and baseFeat.Booth then
            local ok, b = pcall(baseFeat.Booth, plot)
            if ok and type(b) == "table" then rawBooth = b end
        end
        if not rawBooth then
            rawBooth = plot:Save("Booth")
        end

        local slots = {}
        local tierCounts = { 0, 0, 0, 0, 0 }
        local occupied = 0
        if type(rawBooth) == "table" then
            for k, v in pairs(rawBooth) do
                local sIdx = tonumber(k)
                if sIdx and sIdx >= 1 and sIdx <= maxSlots and type(v) == "table" and type(v.Id) == "string" then
                    local t = GetBoxTierById(v.Id)
                    slots[sIdx] = { slot = sIdx, id = v.Id, tier = t or 1 }
                    occupied = occupied + 1
                    if t and t >= 1 and t <= 5 then
                        tierCounts[t] = tierCounts[t] + 1
                    end
                end
            end
        end

        return {
            maxSlots = maxSlots,
            occupied = occupied,
            freeSlots = math.max(0, maxSlots - occupied),
            slots = slots,
            tierCounts = tierCounts,
        }
    end

    local function GetDemandSnapshot(plot)
        local d = ResolveDeps()
        local wanted = {}
        local orderNeed = { 0, 0, 0, 0, 0 }
        local bestTier = 0

        local boothFeat = MSFeature("Booth")
        if boothFeat and boothFeat.WantedRungs then
            local ok, wr = pcall(boothFeat.WantedRungs, plot)
            if ok and type(wr) == "table" then
                for rung, isWanted in pairs(wr) do
                    local rNum = tonumber(rung)
                    if isWanted and rNum then wanted[rNum] = true end
                end
            end
        end

        local now = os.clock()
        local serverNow = Workspace:GetServerTimeNow()
        local myPlotId = tonumber(GetPlotId(plot)) or GetPlotId(plot)
        for id, cust in pairs(ST.Customers) do
            local freshByAt = (now - (cust.At or 0)) <= 120
            local freshByWait = cust.WaitUntil ~= nil and cust.WaitUntil > (serverNow - 2)
            if not freshByAt and not freshByWait then
                ST.Customers[id] = nil
            elseif cust.Base == myPlotId then
                local tier = tonumber(cust.Tier) or 1
                if tier > bestTier then bestTier = tier end
                if d.MSSchedule and d.MSSchedule.WantRung then
                    local okW, r = pcall(d.MSSchedule.WantRung, tier, cust.Want)
                    if okW and type(r) == "number" then wanted[r] = true end
                elseif cust.Want and tonumber(cust.Want) then
                    wanted[tonumber(cust.Want)] = true
                elseif tier >= 3 then
                    wanted[tier] = true
                end
            end
        end

        if d.MSOrder then
            local okState, ordState = pcall(d.MSOrder.State)
            if okState and type(ordState) == "table" and ordState.active then
                local attrKey = d.MSOrder.PLAYER_ATTR and d.MSOrder.PLAYER_ATTR.Basket or "MysteryStoreOrderBasket"
                local rawBasket = LocalPlayer:GetAttribute(attrKey)
                if type(rawBasket) == "string" and rawBasket ~= "" and d.MSOrder.Decode then
                    local okDec, basket = pcall(d.MSOrder.Decode, rawBasket)
                    if okDec and type(basket) == "table" then
                        for _, r in ipairs(basket) do
                            local rn = tonumber(r)
                            if rn and rn >= 1 and rn <= 5 then
                                orderNeed[rn] = orderNeed[rn] + 1
                                wanted[rn] = true
                            end
                        end
                    end
                end
            end
        end

        return {
            wanted = wanted,
            orderNeed = orderNeed,
            bestTier = bestTier,
        }
    end

    local function UpsertCustomer(entry, now)
        if type(entry) ~= "table" or type(entry.Id) ~= "string" then return end
        local existing = ST.Customers[entry.Id]
        ST.Customers[entry.Id] = {
            Id = entry.Id,
            Base = tonumber(entry.Base) or (existing and existing.Base),
            Tier = tonumber(entry.Tier) or (existing and existing.Tier) or 1,
            Want = tonumber(entry.Want) or (existing and existing.Want),
            Slot = tonumber(entry.Slot) or (existing and existing.Slot),
            WaitUntil = tonumber(entry.WaitUntil) or (existing and existing.WaitUntil),
            At = now or os.clock(),
        }
    end

    local function FlushCombineLogs(force)
        local now = os.clock()
        if not force and (now - (ST.LastCombineLogFlushAt or 0)) < 15.0 then
            return
        end
        if next(ST.CombineLogAccum) == nil then return end
        ST.LastCombineLogFlushAt = now
        local parts = {}
        for tier = 1, 4 do
            local sets = ST.CombineLogAccum[tier]
            if sets and sets > 0 then
                table.insert(parts, string.format("B%d->B%d x%d", tier, tier + 1, sets))
                ST.CombineLogAccum[tier] = nil
            end
        end
        if #parts > 0 then
            Log("INFO", "Combined boxes: %s", table.concat(parts, ", "))
        end
    end

    -- =========================================================================
    -- 0ms Event-Driven Orbs & Lootbags Collector (Zero RenderStepped Dependency)
    -- =========================================================================
    local function ApplyOrbPickupDistance()
        local d = ResolveDeps()
        if type(d.OrbModule) == "table" then
            d.OrbModule.DefaultPickupDistance = 75
            d.OrbModule.CollectDistance = 75
            d.OrbModule.CombineDistance = 16
        end
    end

    local function FireOrbsCollect(batch)
        if #batch == 0 then return end
        local startIdx = 1
        local total = #batch
        while startIdx <= total do
            local endIdx = math.min(startIdx + 49, total)
            local chunk = table.move(batch, startIdx, endIdx, 1, table.create(endIdx - startIdx + 1))
            if Modules.Network and type(Modules.Network.Fire) == "function" then
                pcall(Modules.Network.Fire, "Orbs: Collect", chunk)
            else
                local orbRemote = ST.CachedOrbRemote
                if not orbRemote or not orbRemote.Parent then
                    local netFolder = ReplicatedStorage:FindFirstChild("Network")
                    orbRemote = netFolder and netFolder:FindFirstChild("Orbs: Collect")
                    ST.CachedOrbRemote = orbRemote
                end
                if orbRemote and orbRemote:IsA("RemoteEvent") then
                    pcall(orbRemote.FireServer, orbRemote, chunk)
                end
            end
            startIdx = endIdx + 1
        end
    end

    local function RequeueRecentOrbsAfterReturn()
        if not IsInMysteryStore() then return end
        local highId = tonumber(ST.HighestEnqueuedOrbId)
        if not highId or highId < 1 then return end
        local now = os.clock()
        local startId = math.max(1, highId - 80)
        local immediateBatch = {}
        for id = startId, highId do
            local rec = ST.PendingOrbs[id]
            if rec == nil then
                ST.PendingOrbs[id] = { born = now - 2.7, stage = 3, slow = false }
                table.insert(immediateBatch, id)
            elseif not rec.slow and (rec.stage or 0) >= 2 then
                rec.stage = 2
                table.insert(immediateBatch, id)
            end
        end
        if #immediateBatch > 0 then
            FireOrbsCollect(immediateBatch)
        end
    end

    local function IngestOrbsCreateBatch(data)
        if not IsRunning() or not IsEventActive() or type(data) ~= "table" then return end
        if not IsInMysteryStore() then return end
        local now = os.clock()
        local instantBatch = {}

        for _, orb in ipairs(data) do
            local id = type(orb) == "table" and tonumber(orb.id) or nil
            if id and id >= 1 then
                id = math.floor(id)
                local prevHigh = tonumber(ST.HighestEnqueuedOrbId)
                if prevHigh == nil then
                    local backfillStart = math.max(1, id - 200)
                    for oldId = backfillStart, id - 1 do
                        if ST.PendingOrbs[oldId] == nil then
                            ST.PendingOrbs[oldId] = { born = now - 3.0, stage = 3, slow = false }
                        end
                    end
                    ST.HighestEnqueuedOrbId = id
                elseif id > prevHigh then
                    local gap = id - prevHigh - 1
                    if gap >= 1 and gap <= 60 then
                        for midId = prevHigh + 1, id - 1 do
                            if ST.PendingOrbs[midId] == nil then
                                ST.PendingOrbs[midId] = { born = now, stage = 0, slow = false }
                            end
                        end
                    end
                    ST.HighestEnqueuedOrbId = id
                end

                if ST.PendingOrbs[id] == nil then
                    local cfg = type(orb.config) == "table" and orb.config or nil
                    local explicitDelay = cfg and tonumber(cfg.PickupDelay) or nil
                    local isSlow = (cfg ~= nil and (cfg.Chest == true or cfg.Type == 2))
                        or (explicitDelay ~= nil and explicitDelay >= 1.0)
                    ST.PendingOrbs[id] = {
                        born = now,
                        stage = 1,
                        slow = isSlow,
                    }
                    if not isSlow then
                        table.insert(instantBatch, id)
                    end
                end
            end
        end

        if #instantBatch > 0 then
            FireOrbsCollect(instantBatch)
        end
    end

    local function SweepOrbsAndLootbags()
        if not IsRunning() or not IsEventActive() or not IsInMysteryStore() then return end
        ApplyOrbPickupDistance()

        local now = os.clock()
        local dueBatch = {}
        for id, rec in pairs(ST.PendingOrbs) do
            local age = now - (rec.born or now)
            local nextStage = (rec.stage or 0) + 1
            if rec.slow and nextStage == 2 then
                nextStage = 3
            end
            local reqAge = ST.ORB_WAVE_THRESHOLDS[nextStage]
            if not reqAge then
                ST.PendingOrbs[id] = nil
            elseif age >= reqAge then
                table.insert(dueBatch, id)
                if nextStage >= #ST.ORB_WAVE_THRESHOLDS then
                    ST.PendingOrbs[id] = nil
                else
                    rec.stage = nextStage
                end
            end
        end

        local things = Workspace:FindFirstChild("__THINGS")
        if things then
            local lootbags = things:FindFirstChild("Lootbags")
            if lootbags and Modules.Network and type(Modules.Network.Fire) == "function" then
                local lbBatch = {}
                for _, lb in ipairs(lootbags:GetChildren()) do
                    if lb.Name ~= "" then
                        table.insert(lbBatch, lb.Name)
                    end
                end
                if #lbBatch > 0 then
                    pcall(Modules.Network.Fire, "Lootbags_Claim", lbBatch)
                end
            end

            local orbs = things:FindFirstChild("Orbs")
            if orbs then
                for _, ch in ipairs(orbs:GetChildren()) do
                    local id = tonumber(ch.Name) or tonumber(ch:GetAttribute("OrbID") or ch:GetAttribute("id"))
                    if id and ST.PendingOrbs[id] == nil then
                        table.insert(dueBatch, id)
                    end
                end
            end
        end

        if #dueBatch > 0 then
            FireOrbsCollect(dueBatch)
        end
    end

    local function BindNetworkListeners()
        if ST.BoundEvents then return end
        if not (Modules.Network and Modules.Network.Fired) then return end
        ST.BoundEvents = true

        BindConn(Modules.Network.Fired("Instancing_FireCustomFromServer"), function(instId, pushName, payload)
            if instId ~= ST.INSTANCE_ID or type(payload) ~= "table" then return end
            if pushName == "MST_Customer" then
                local kind = payload.Kind
                local now = os.clock()
                if kind == "Snapshot" then
                    local list = type(payload.List) == "table" and payload.List or {}
                    local present = {}
                    for _, entry in ipairs(list) do
                        if type(entry) == "table" and type(entry.Id) == "string" then
                            present[entry.Id] = true
                        end
                    end
                    for k in pairs(ST.Customers) do
                        if not present[k] then
                            ST.Customers[k] = nil
                        end
                    end
                    for _, entry in ipairs(list) do
                        UpsertCustomer(entry, now)
                    end
                elseif kind == "Spawn" then
                    UpsertCustomer(payload, now)
                    if (tonumber(payload.Tier) or 1) >= 4 then
                        ST.NextTimers.Combine = 0
                    end
                elseif kind == "Browse" then
                    local existing = type(payload.Id) == "string" and ST.Customers[payload.Id] or nil
                    if existing then
                        existing.Slot = tonumber(payload.Slot)
                        existing.WaitUntil = nil
                        existing.At = now
                    end
                elseif kind == "Queue" then
                    local existing = type(payload.Id) == "string" and ST.Customers[payload.Id] or nil
                    if existing then
                        existing.QueueIndex = tonumber(payload.Index)
                        existing.At = now
                    end
                elseif kind == "Wait" then
                    local existing = type(payload.Id) == "string" and ST.Customers[payload.Id] or nil
                    if existing then
                        existing.WaitUntil = tonumber(payload.Until)
                        existing.At = now
                    end
                elseif kind == "Leave" then
                    if type(payload.Id) == "string" then
                        ST.Customers[payload.Id] = nil
                    end
                elseif kind == "Clear" then
                    local targetBase = tonumber(payload.Base)
                    for k, v in pairs(ST.Customers) do
                        if targetBase == nil or v.Base == targetBase then
                            ST.Customers[k] = nil
                        end
                    end
                end
            elseif pushName == "MST_Sale" then
                local slotIdx = tonumber(payload.Slot)
                if slotIdx then
                    for _, cust in pairs(ST.Customers) do
                        if cust.Slot == slotIdx then
                            cust.Slot = nil
                        end
                    end
                end
            elseif pushName == "MST_Order" then
                ST.NextTimers.Combine = 0
            end
        end)

        BindConn(Modules.Network.Fired("Merchant_Updated"), function(allMerchants, maybeData)
            local data = nil
            if type(allMerchants) == "table" then
                data = allMerchants[ST.MERCHANT_ID] or ((allMerchants.Offers or allMerchants.Seed) and allMerchants or nil)
            elseif allMerchants == ST.MERCHANT_ID and type(maybeData) == "table" then
                data = maybeData
            end
            if type(data) == "table" and (data.Offers or data.Seed) then
                local d = ResolveDeps()
                local curFloor = (d.MSMerchant and d.MSMerchant.FloorTier) and d.MSMerchant.FloorTier(ST.LastLevel or 1) or nil
                ST.MerchantCache = {
                    Seed = data.Seed,
                    Offers = CloneMerchantOffers(data.Offers),
                    UpdatedAt = os.clock(),
                }
                ST.MerchantCacheFloor = curFloor
                table.clear(ST.MerchantBought)
            end
        end)

        if not ST.OrbsHookBound then
            local boundAny = false
            local okSig, sig = pcall(Modules.Network.Fired, "Orbs: Create")
            if okSig and sig and type(sig.Connect) == "function" then
                BindConn(sig, IngestOrbsCreateBatch)
                boundAny = true
            end
            local okClr, clrSig = pcall(Modules.Network.Fired, "Orbs: Clear")
            if okClr and clrSig and type(clrSig.Connect) == "function" then
                BindConn(clrSig, function()
                    table.clear(ST.PendingOrbs)
                end)
            end
            local netFolder = ReplicatedStorage:FindFirstChild("Network")
            local rawCreate = netFolder and netFolder:FindFirstChild("Orbs: Create")
            if rawCreate and rawCreate:IsA("RemoteEvent") then
                BindConn(rawCreate.OnClientEvent, IngestOrbsCreateBatch)
                boundAny = true
            end
            if boundAny then
                ST.OrbsHookBound = true
            end
        end
    end

    local function EnsureBreakablesWakeHook()
        if ST.BreakablesWakeBound then return end
        local brkFolder = FindChildPath(Workspace, "__THINGS", "Breakables")
        if not brkFolder then return end
        ST.BreakablesWakeBound = true
        local function markDirty()
            ST.BreakablesDirty = true
        end
        BindConn(brkFolder.ChildRemoved, markDirty)
        BindConn(brkFolder.ChildAdded, markDirty)
    end

    local function StepEnsureInstance()
        if IsInMysteryStore() then
            local plot = GetLocalPlot()
            if plot then
                ST.MissingPlotSince = 0
                return true
            end
            local nowMissing = os.clock()
            if ST.MissingPlotSince == 0 then
                ST.MissingPlotSince = nowMissing
            elseif (nowMissing - ST.MissingPlotSince) >= 15.0 and Modules.InstancingCmds and type(Modules.InstancingCmds.Leave) == "function" then
                ST.MissingPlotSince = 0
                ST.NextTimers.Enter = nowMissing + 3.5
                LogWarnThrottled("ms_missing_plot", 15, "Inside MysteryStore without bound plot for 15s; leaving to recover.")
                task.spawn(pcall, Modules.InstancingCmds.Leave, true, true)
            end
            return false
        end

        ST.MissingPlotSince = 0
        SetCustomOrbCollectorState(false)
        local now = os.clock()
        if now < ST.NextTimers.Enter then return false end
        ST.NextTimers.Enter = now + 3.5

        local ic = Modules.InstancingCmds
        if not ic then return false end
        if type(ic.IsBusy) == "function" then
            local okB, busy = pcall(ic.IsBusy)
            if okB and busy == true then
                Runtime.Stats.Phase = "Loading MysteryStore"
                return false
            end
        end

        -- 1. Leave any other active PS99 instance first
        if type(ic.IsInInstance) == "function" then
            local okAny, inAny = pcall(ic.IsInInstance)
            if okAny and inAny == true and type(ic.Leave) == "function" then
                local okCur, curId = pcall(ic.GetInstanceID)
                if not (okCur and curId == ST.INSTANCE_ID) then
                    Runtime.Stats.Phase = "Leaving Other Instance"
                    Log("INFO", "Leaving instance [%s] before entering MysteryStore.", tostring(okCur and curId or "Unknown"))
                    task.spawn(pcall, ic.Leave, true, true)
                    return false
                end
            end
        end

        -- 2. Return to World 1 (8737899170) if spawned in Trading Plaza or another World (e.g. 16498369169)
        local d = ResolveDeps()
        local w1PlaceId = (d.PlaceFile and d.PlaceFile.LocalPlaces and tonumber(d.PlaceFile.LocalPlaces.World1)) or ST.WORLD1_PLACE_ID
        if d.TradingPlazaCmds and type(d.TradingPlazaCmds.IsOnTradingPlaza) == "function" then
            local okTp, onTp = pcall(d.TradingPlazaCmds.IsOnTradingPlaza)
            if okTp and onTp == true then
                Runtime.Stats.Phase = "Leaving Trading Plaza"
                if now >= ST.NextWorldTeleportAt then
                    ST.NextWorldTeleportAt = now + 25.0
                    Log("INFO", "Leaving Trading Plaza -> World 1 (%d).", w1PlaceId)
                    task.spawn(function()
                        local okReq = (type(d.TradingPlazaCmds.RequestMainGame) == "function") and pcall(d.TradingPlazaCmds.RequestMainGame) or false
                        if not okReq then
                            local ts = game:GetService("TeleportService")
                            pcall(ts.Teleport, ts, w1PlaceId, LocalPlayer)
                        end
                    end)
                end
                return false
            end
        end

        local instFolder = FindChildPath(Workspace, "__THINGS", "Instances")
        local msFolder = instFolder and instFolder:FindFirstChild(ST.INSTANCE_ID)
        local instReady = (instFolder ~= nil) and (instFolder:GetAttribute("Ready") == true)
        local onMainWorld = true
        if d.WorldsUtil and type(d.WorldsUtil.GetWorld) == "function" then
            local okW, worldObj = pcall(d.WorldsUtil.GetWorld)
            if okW and worldObj == nil then onMainWorld = false end
        end
        if game.PlaceId ~= w1PlaceId and ((not onMainWorld and not msFolder) or (instReady and not msFolder)) then
            Runtime.Stats.Phase = "Teleporting to World 1"
            if now >= ST.NextWorldTeleportAt then
                ST.NextWorldTeleportAt = now + 25.0
                Log("INFO", "Wrong world PlaceId=%s; teleporting to World 1 (%d).", tostring(game.PlaceId), w1PlaceId)
                local ts = game:GetService("TeleportService")
                pcall(ts.Teleport, ts, w1PlaceId, LocalPlayer)
            end
            return false
        end

        EnsureHoverboardHook()
        Runtime.Stats.Phase = "Entering MysteryStore"
        Runtime.Stats.SquishySummary = "Squishy: Entering Event"

        if type(ic.HeldModel) == "function" and Modules.Network and type(Modules.Network.Fire) == "function" then
            local okH, hm = pcall(ic.HeldModel, ST.INSTANCE_ID)
            if not (okH and hm ~= nil) then
                pcall(Modules.Network.Fire, "Instancing_PrepareEnter", ST.INSTANCE_ID)
            end
        end

        local ok, res, err = pcall(ic.Enter, ST.INSTANCE_ID, true)
        if not ok or res == false then
            LogWarnThrottled("ms_enter_err", 15, "MysteryStore enter failed: %s", tostring(err or res))
            return false
        end

        local deadline = os.clock() + 8
        while IsRunning() and IsEventActive() and not IsTradeActive() and os.clock() < deadline do
            if IsInMysteryStore() then
                local plot = GetLocalPlot()
                if plot then
                    table.clear(ST.Customers)
                    table.clear(ST.CachedTargets)
                    table.clear(ST.StickyPetTargets)
                    ST.ActiveTarget = nil
                    ST.HoldStockUntil = 0
                    ST.StockingBatchActive = false
                    ST.EnteredAt = os.clock()
                    ST.MissingPlotSince = 0
                    Log("INFO", "Entered MysteryStore plot %s (Level %d).", tostring(GetPlotId(plot)), GetStoreLevel(plot))
                    return true
                end
            end
            task.wait(0.25)
        end
        return false
    end

    local function GetBreakZoneInfo(plotModel)
        local bz = FindChildPath(plotModel, "BreakArea", "BREAK_ZONES", "BreakZone")
        if bz and bz:IsA("BasePart") then
            return bz.CFrame, bz.Size, bz
        end
        return nil, nil, nil
    end

    local function BelongsToMyStore(model, attrs, plotId, areaTag, bzCf, bzSize)
        if type(attrs) == "table" and attrs.Plot ~= nil then
            return tostring(attrs.Plot) == tostring(plotId)
        end
        local areaId = model:GetAttribute("AreaID")
        if type(areaId) == "string" then
            local suffix = "_" .. tostring(plotId)
            if areaId == areaTag or string.sub(areaId, -#suffix) == suffix then
                return true
            end
            if string.find(areaId, "MysteryStoreZone_", 1, true) then
                return false
            end
        end
        if bzCf and bzSize and model:IsA("Model") then
            local rel = bzCf:PointToObjectSpace(model:GetPivot().Position)
            return math.abs(rel.X) <= (bzSize.X * 0.5 + 8) and math.abs(rel.Z) <= (bzSize.Z * 0.5 + 8)
        end
        return false
    end

    local function ScoreBreakable(breakableId, isSpecial, dist)
        local lower = string.lower(breakableId)
        local tierBonus = 1000
        if isSpecial
            or string.find(lower, "vault", 1, true)
            or string.find(lower, "safe", 1, true)
            or string.find(lower, "chest", 1, true)
            or string.find(lower, "comet", 1, true)
            or string.find(lower, "pinata", 1, true)
            or string.find(lower, "jar", 1, true)
        then
            tierBonus = 9500
        elseif string.find(lower, "large", 1, true) or string.find(lower, "crate", 1, true) then
            tierBonus = 4000
        elseif string.find(lower, "medium", 1, true) then
            tierBonus = 2500
        end
        return tierBonus - (dist * 0.15)
    end

    local function RefreshBreakableTargets(plot, plotModel)
        local plotId = GetPlotId(plot)
        if plotId == nil then return end
        local areaTag = "MysteryStoreZone_" .. tostring(plotId)
        local bzCf, bzSize = GetBreakZoneInfo(plotModel)
        local _, hrp = GetCharacter()
        local myPos = hrp and hrp.Position
        local targets = ST.TargetsBuf
        table.clear(targets)

        local function pushEntry(uid, data, fallbackClass)
            local m = type(data) == "table" and data.model or nil
            local attrs = type(data) == "table" and data.clientAttributes or nil
            if m and m.Parent and m:IsA("Model") and BelongsToMyStore(m, attrs, plotId, areaTag, bzCf, bzSize) then
                local clsName = tostring((data and data.class) or m:GetAttribute("BreakableClass") or fallbackClass)
                local isSpecial = (clsName ~= "Normal")
                local pos = m:GetPivot().Position
                local dist = myPos and HorizontalDist(myPos, pos) or 0
                local bId = tostring((data and (data.breakableId or data.id)) or m:GetAttribute("BreakableID") or clsName)
                table.insert(targets, {
                    uid = tostring(uid),
                    model = m,
                    pos = pos,
                    id = bId,
                    isChest = isSpecial,
                    dist = dist,
                    score = ScoreBreakable(bId, isSpecial, dist),
                })
            end
        end

        local bf = Modules.BreakableFrontend
        if bf and type(bf.AllByInstanceAndClasses) == "function" then
            local okAll, mergedMap = pcall(bf.AllByInstanceAndClasses, table.unpack(ST.BREAKABLE_CLASSES))
            if okAll and type(mergedMap) == "table" then
                for uid, data in pairs(mergedMap) do
                    pushEntry(uid, data, "Normal")
                end
            end
        elseif bf and type(bf.AllByInstanceAndClass) == "function" then
            for _, cls in ipairs(ST.BREAKABLE_CLASSES) do
                local okC, map = pcall(bf.AllByInstanceAndClass, cls)
                if okC and type(map) == "table" then
                    for uid, data in pairs(map) do
                        pushEntry(uid, data, cls)
                    end
                end
            end
        end

        local d = ResolveDeps()
        if #targets == 0 and d.BreakableCmds and d.BreakableCmds.AllByAreaId then
            local ok, map = pcall(d.BreakableCmds.AllByAreaId, areaTag)
            if ok and type(map) == "table" then
                for uid, model in pairs(map) do
                    if type(uid) == "string" and typeof(model) == "Instance" and model.Parent ~= nil then
                        local pos = model:IsA("Model") and model:GetPivot().Position or (myPos or Vector3.zero)
                        local dist = myPos and HorizontalDist(myPos, pos) or 0
                        table.insert(targets, {
                            uid = uid,
                            model = model,
                            pos = pos,
                            id = tostring(model:GetAttribute("BreakableID") or "Breakable"),
                            isChest = false,
                            dist = dist,
                            score = 1000 - dist * 0.15,
                        })
                    end
                end
            end
        end

        if #targets == 0 then
            local breakFolder = FindChildPath(Workspace, "__THINGS", "Breakables")
            if breakFolder then
                for _, child in ipairs(breakFolder:GetChildren()) do
                    if child:IsA("Model") and BelongsToMyStore(child, nil, plotId, areaTag, bzCf, bzSize) then
                        local pos = child:GetPivot().Position
                        local dist = myPos and HorizontalDist(myPos, pos) or 0
                        local bId = tostring(child:GetAttribute("BreakableID") or "Normal")
                        local cls = tostring(child:GetAttribute("BreakableClass") or "Normal")
                        table.insert(targets, {
                            uid = child.Name,
                            model = child,
                            pos = pos,
                            id = bId,
                            isChest = (cls ~= "Normal"),
                            dist = dist,
                            score = ScoreBreakable(bId, cls ~= "Normal", dist),
                        })
                    end
                end
            end
        end

        if #targets > 1 then
            table.sort(targets, function(a, b) return a.score > b.score end)
        end
        ST.CachedTargets = targets
        ST.ActiveTarget = targets[1]
        ST.TargetsUpdatedAt = os.clock()
    end

    local function DispatchStickyPets(targets)
        if #targets == 0 then
            table.clear(ST.PetEngagedUids)
            return
        end
        if Config.SquishyAutoFarm == false then return end
        local pp = Modules.PlayerPet
        if not pp or type(pp.GetByPlayer) ~= "function" then return end
        local okPets, rawPets = pcall(pp.GetByPlayer, LocalPlayer)
        if not okPets or type(rawPets) ~= "table" then return end

        local pets = {}
        for _, pet in pairs(rawPets) do
            if pet and not pet.destroyed and (pet.AIHold == nil or pet.AIHold == "PS99Core" or pet.AIHold == "PumpkinKaitun") then
                table.insert(pets, pet)
            end
        end
        if #pets == 0 then return end

        local d = ResolveDeps()
        local targetTypeId = (d.PetsTypes and d.PetsTypes.TargetTypeId and d.PetsTypes.TargetTypeId.Breakable) or 2
        local engaged = ST.PetEngagedUids
        table.clear(engaged)

        local assignments = {}
        local chosen = targets[1]
        if (chosen and chosen.isChest) or (#targets == 1 and chosen) then
            engaged[chosen.uid] = #pets
            for _, pet in ipairs(pets) do
                local euid = tostring(pet.euid or "")
                if euid ~= "" then ST.StickyPetTargets[euid] = chosen.uid end
                table.insert(assignments, { pet = pet, entry = chosen })
            end
        else
            local byUid = {}
            for _, entry in ipairs(targets) do
                if entry and entry.uid and entry.model and entry.model.Parent then
                    byUid[entry.uid] = entry
                end
            end
            local maxPerTarget = math.max(1, math.ceil(#pets / math.max(1, #targets)))
            local unassigned = {}
            for _, pet in ipairs(pets) do
                local euid = tostring(pet.euid or "")
                local curUid = (euid ~= "") and ST.StickyPetTargets[euid] or nil
                local entry = curUid and byUid[curUid] or nil
                if entry and (engaged[curUid] or 0) < maxPerTarget then
                    engaged[curUid] = (engaged[curUid] or 0) + 1
                    table.insert(assignments, { pet = pet, entry = entry })
                else
                    table.insert(unassigned, pet)
                end
            end
            for _, pet in ipairs(unassigned) do
                local bestEntry = nil
                local bestLoad = math.huge
                for _, entry in ipairs(targets) do
                    if entry and entry.model and entry.model.Parent then
                        local load = engaged[entry.uid] or 0
                        if load < bestLoad then
                            bestLoad = load
                            bestEntry = entry
                            if load == 0 then break end
                        end
                    end
                end
                if bestEntry then
                    local euid = tostring(pet.euid or "")
                    if euid ~= "" then ST.StickyPetTargets[euid] = bestEntry.uid end
                    engaged[bestEntry.uid] = (engaged[bestEntry.uid] or 0) + 1
                    table.insert(assignments, { pet = pet, entry = bestEntry })
                end
            end
        end

        if #assignments == 0 then return end

        local now = os.clock()
        local steerPayload = {}
        local latchPayload = {}
        local joinPayload = {}
        local anyChanged = false
        local anyUnlatched = false

        for _, item in ipairs(assignments) do
            local pet = item.pet
            local entry = item.entry
            if entry and entry.model and entry.model.Parent then
                local okT, tType = pcall(pet.GetTargetType, pet)
                local okG, curModel = pcall(pet.GetTarget, pet)
                if not okT or not okG or tType ~= "Breakable" or curModel ~= entry.model then
                    pcall(pet.SetAnchored, pet, false)
                    pcall(pet.SetTarget, pet, entry.model)
                end
                pet.AIHold = "PS99Core"

                local euid = tostring(pet.euid or "")
                if euid ~= "" then
                    if not ST.UnlatchedPets[euid] then
                        ST.UnlatchedPets[euid] = true
                        latchPayload[euid] = false
                        anyUnlatched = true
                    end
                    if ST.LastPetJoinedUid[euid] ~= entry.uid or (now - (ST.LastPetJoinedAt[euid] or 0)) >= 4.5 then
                        ST.LastPetJoinedUid[euid] = entry.uid
                        ST.LastPetJoinedAt[euid] = now
                        steerPayload[euid] = { t = targetTypeId, v = entry.uid }
                        joinPayload[euid] = entry.uid
                        anyChanged = true
                    end
                end
            end
        end

        if Modules.Network and type(Modules.Network.Fire) == "function" then
            if anyUnlatched then
                pcall(Modules.Network.Fire, "SW_Latch", latchPayload)
            end
            if anyChanged then
                pcall(Modules.Network.Fire, "SW_Steer", steerPayload)
                pcall(Modules.Network.Fire, "Breakables_JoinPetBulk", joinPayload)
            end
        end
    end

    local function StepAutoFarm(plot, plotModel)
        EnsureBreakablesWakeHook()
        SetCustomOrbCollectorState(true)

        local now = os.clock()
        local activeDead = (ST.ActiveTarget == nil) or (not ST.ActiveTarget.model) or (not ST.ActiveTarget.model.Parent)
        if activeDead or ST.BreakablesDirty or now >= (ST.TargetsUpdatedAt + 0.35) then
            ST.BreakablesDirty = false
            RefreshBreakableTargets(plot, plotModel)
        end

        -- Keep character anchored motionless at BreakZone Center unless stocking in calm batches
        if not IsMoveLocked() then
            local _, hrp = GetCharacter()
            if hrp then
                if ST.WantStandOnStockPad and typeof(ST.StockPadTargetPos) == "Vector3" then
                    ST.WasAtStockPad = true
                    local spPos = ST.StockPadTargetPos
                    if HorizontalDist(hrp.Position, spPos) > 3.2 or math.abs(hrp.Position.Y - spPos.Y) > 6 then
                        pcall(function()
                            hrp.AssemblyLinearVelocity = Vector3.zero
                            hrp.AssemblyAngularVelocity = Vector3.zero
                        end)
                        hrp.CFrame = CFrame.new(spPos)
                    end
                else
                    local bzCf, _, bz = GetBreakZoneInfo(plotModel)
                    local anchorPos = bzCf and (bzCf.Position + Vector3.new(0, 3.0, 0)) or (bz and bz.Position + Vector3.new(0, 3.0, 0))
                    if anchorPos then
                        local movedFromPad = (ST.WasAtStockPad == true)
                        if HorizontalDist(hrp.Position, anchorPos) > 4.0 or math.abs(hrp.Position.Y - anchorPos.Y) > 6 then
                            pcall(function()
                                hrp.AssemblyLinearVelocity = Vector3.zero
                                hrp.AssemblyAngularVelocity = Vector3.zero
                            end)
                            hrp.CFrame = CFrame.new(anchorPos)
                        end
                        if movedFromPad then
                            ST.WasAtStockPad = false
                            RequeueRecentOrbsAfterReturn()
                        end
                    end
                end
            end
        end

        if Config.SquishyAutoFarm ~= false then
            DispatchStickyPets(ST.CachedTargets)
        end

        if now >= ST.NextTimers.EquipBest and Modules.PetCmds and type(Modules.PetCmds.EquipBest) == "function" then
            ST.NextTimers.EquipBest = now + 15.0
            CallSafe(Modules.PetCmds.EquipBest)
        end
    end

    local function StepLevelUp(plot, lvl, coins)
        if Config.SquishyAutoLevelUp == false or lvl >= ST.MAX_LEVEL then return false end
        local now = os.clock()
        if now < ST.NextTimers.LevelUp then return false end

        local nextLvl = lvl + 1
        local price = GetNextLevelPrice(nextLvl)
        if not price or coins < price then return false end

        ST.NextTimers.LevelUp = now + 1.5
        local ok, res, err = pcall(function()
            return plot:Invoke("GL_Ascend", nextLvl)
        end)
        if ok and res == true then
            ST.LastLevel = nextLvl
            table.clear(ST.CachedTargets)
            ST.MerchantCache = nil
            ST.MerchantCacheFloor = nil
            ST.LastMerchantFetchAt = 0
            ST.NextTimers.Decor = 0
            ST.NextTimers.Upgrades = 0
            ST.NextTimers.Merchant = 0
            Log("INFO", "Leveled MysteryStore to Level %d (cost %s coins).", nextLvl, FormatShort(price))
            return true
        elseif not ok or res == false then
            LogWarnThrottled("ms_levelup_fail", 15, "MysteryStore level up %d failed: %s", nextLvl, tostring(err or res))
        end
        return false
    end

    local function GetMinSellRung(bestDmg, usableTeamPets, maxEquipped, total5, basket4)
        local targetTeam = math.min(maxEquipped, 15)
        if usableTeamPets < targetTeam or bestDmg < 12 then
            return 1
        elseif bestDmg < 96 then
            return 2
        elseif bestDmg < 380 then
            return 3
        end
        if total5 >= 1 or basket4 > 0 then
            return 4
        end
        return 4
    end

    local function StepCombineAndLocks(plot, totals, byTier, booth, demand)
        local mode = string.lower(tostring(Config.SquishyCombineMode or "smart"))
        local lockMap = GetBoxLockMap()
        local now = os.clock()
        local bestDmg, usableTeamPets, maxEquipped = GetTeamStatAnchorSnapshot(false)
        local total4 = (totals[4] or 0) + (booth.tierCounts[4] or 0)
        local total5 = (totals[5] or 0) + (booth.tierCounts[5] or 0)
        local minSellRung = GetMinSellRung(bestDmg, usableTeamPets, maxEquipped, total5, demand.orderNeed[4] or 0)
        local basketActive = ((demand.orderNeed[1] or 0) + (demand.orderNeed[2] or 0) + (demand.orderNeed[3] or 0) + (demand.orderNeed[4] or 0) + (demand.orderNeed[5] or 0)) > 0

        if mode ~= "off" and now >= ST.NextTimers.Combine then
            ST.NextTimers.Combine = now + 0.50
            local combinedAny = false
            local targetTeam = math.min(maxEquipped, 15)
            local skipStage1Merge = (mode == "smart" and minSellRung == 1 and usableTeamPets < targetTeam)

            if not skipStage1Merge then
                for tier = 1, 4 do
                    local reserve = demand.orderNeed[tier] or 0
                    if mode == "smart" or mode == "titanic_huge_fast" then
                        if tier == 1 then
                            if minSellRung == 1 then
                                reserve = math.max(reserve, math.max(0, 3 - (booth.tierCounts[1] or 0)))
                            elseif booth.occupied == 0 then
                                reserve = math.max(reserve, 1)
                            end
                        elseif tier == 2 then
                            if minSellRung == 2 then
                                reserve = math.max(reserve, math.max(0, 2 - (booth.tierCounts[2] or 0)))
                            elseif minSellRung >= 4 and not basketActive then
                                reserve = math.max(reserve, 1)
                            end
                        elseif tier == 3 then
                            if minSellRung == 3 then
                                reserve = math.max(reserve, math.max(0, 2 - (booth.tierCounts[3] or 0)))
                            elseif minSellRung >= 4 and not basketActive then
                                reserve = math.max(reserve, 2)
                            end
                        elseif tier == 4 then
                            total5 = (totals[5] or 0) + (booth.tierCounts[5] or 0)
                            local target5 = math.max(1, math.floor(tonumber(Config.SquishyBox5Target) or 1), demand.orderNeed[5] or 0)
                            local cap4 = math.max(2, math.floor(tonumber(Config.SquishyBox4PrimaryCap) or 8))
                            if total5 < target5 then
                                reserve = math.max(reserve, math.max(0, 1 - (booth.tierCounts[4] or 0)))
                            else
                                reserve = math.max(reserve, math.max(0, cap4 - (booth.tierCounts[4] or 0)))
                            end
                        end
                    end

                    local excess = math.max(0, (totals[tier] or 0) - reserve)
                    local maxSetsWanted = math.floor(excess / ST.COMBINE_RATIO)
                    if tier == 4 and (mode == "smart" or mode == "titanic_huge_fast") then
                        total5 = (totals[5] or 0) + (booth.tierCounts[5] or 0)
                        local max5Cap = math.max(2, math.floor(tonumber(Config.SquishyBox5Target) or 1), demand.orderNeed[5] or 0)
                        if total5 < 1 then max5Cap = 1 end
                        maxSetsWanted = math.min(maxSetsWanted, math.max(0, max5Cap - total5))
                    end

                    if maxSetsWanted >= 1 then
                        for _, stack in ipairs(byTier[tier]) do
                            if maxSetsWanted <= 0 then break end
                            local sets = math.min(maxSetsWanted, math.floor(stack.amount / ST.COMBINE_RATIO), 1000)
                            if sets >= 1 then
                                local ok, res = pcall(function()
                                    return plot:Invoke("BX_Merge", stack.uid, sets)
                                end)
                                if ok and res == true then
                                    local used = sets * ST.COMBINE_RATIO
                                    totals[tier] = totals[tier] - used
                                    totals[tier + 1] = (totals[tier + 1] or 0) + sets
                                    maxSetsWanted = maxSetsWanted - sets
                                    ST.CombineLogAccum[tier] = (ST.CombineLogAccum[tier] or 0) + sets
                                    combinedAny = true
                                    task.wait(0.06)
                                else
                                    break
                                end
                            end
                        end
                    end
                end
            end

            if combinedAny then
                InvalidateBoxCache()
                totals, byTier = ReadBoxInventory(true)
                lockMap = GetBoxLockMap()
                ST.NextTimers.Combine = now + 0.15
            end
        end

        FlushCombineLogs(false)

        if Config.SquishyAutoStock ~= false then
            local protectRare = (Config.SquishyProtectRareBoxes == true)
            for tier = 2, 5 do
                local shouldLock = false
                if protectRare and tier >= 3 then
                    local needNow = (demand.wanted[tier] == true or (demand.orderNeed[tier] or 0) > 0)
                        and (booth.tierCounts[tier] or 0) == 0
                        and (totals[tier] or 0) > 0
                    shouldLock = not needNow
                elseif mode == "smart" and tier < minSellRung and (demand.orderNeed[tier] or 0) <= 0 then
                    shouldLock = true
                end
                local curLock = IsBoxTierLocked(lockMap, tier)
                if curLock ~= shouldLock then
                    local ok, res, err = pcall(function()
                        return plot:Invoke("BX_Hold", tier, shouldLock)
                    end)
                    if ok and res == true then
                        lockMap[tostring(tier)] = shouldLock
                        Log("INFO", "%s Box Tier %d.", shouldLock and "Locked" or "Unlocked", tier)
                        task.wait(0.05)
                    else
                        LogWarnThrottled("ms_box_lock_" .. tostring(tier), 15, "Box Tier %d %s failed: %s",
                            tier, shouldLock and "lock" or "unlock", tostring(err or res))
                    end
                end
            end
        end

        return totals, lockMap, total4, total5
    end

    local function FindRecallSlotForRare(plot, booth, maxTierLimit)
        local boothFeat = MSFeature("Booth")
        local tierCap = math.min(3, maxTierLimit or 3)
        local bestSlot, bestTier, bestScore = nil, 99, 999
        for slotIdx, info in pairs(booth.slots) do
            if info.tier < tierCap then
                local isBrowsing = false
                if boothFeat and boothFeat.BrowsingTier then
                    local okB, bt = pcall(boothFeat.BrowsingTier, plot, slotIdx)
                    if okB and bt ~= nil then isBrowsing = true end
                end
                if not isBrowsing then
                    local score = info.tier * 10 + (slotIdx == 1 and 50 or 0)
                    if score < bestScore then
                        bestScore = score
                        bestSlot = slotIdx
                        bestTier = info.tier
                    end
                end
            end
        end
        return bestSlot, bestTier
    end

    local function StepStockBooth(plot, plotModel, totals, lockMap, booth, demand)
        if Config.SquishyAutoStock == false then
            ST.StockingBatchActive = false
            ST.WantStandOnStockPad = false
            ST.HoldStockUntil = 0
            return
        end

        local now = os.clock()
        local pad = plotModel and plotModel:FindFirstChild("StockPad")
        local padPart = (pad and pad:IsA("BasePart")) and pad or nil
        local canStockAttr = padPart and padPart:GetAttribute("CanStock") or nil
        local serverAllowsStock = (padPart ~= nil) and (canStockAttr ~= false)

        local urgentTier = nil
        local hasOrderOrCustomer = false
        for tier = 5, 2, -1 do
            if not IsBoxTierLocked(lockMap, tier) and (totals[tier] or 0) > 0 then
                if (demand.wanted[tier] == true or (demand.orderNeed[tier] or 0) > 0) and (booth.tierCounts[tier] or 0) == 0 then
                    urgentTier = tier
                    hasOrderOrCustomer = true
                    break
                elseif tier >= 4 and (booth.tierCounts[tier] or 0) == 0 then
                    urgentTier = tier
                end
            end
        end

        local recalledThisTick = false
        local cdRecall = now - ST.LastRecallAt
        if booth.freeSlots == 0 and canStockAttr == false and urgentTier and hasOrderOrCustomer and cdRecall >= 3.0 then
            local recallSlot = FindRecallSlotForRare(plot, booth, urgentTier)
            if recallSlot then
                ST.LastRecallAt = now
                local ok, res = pcall(function()
                    return plot:Invoke("BX_Recall", recallSlot)
                end)
                if ok and res == true then
                    booth.freeSlots = booth.freeSlots + 1
                    recalledThisTick = true
                end
            end
        end

        local anyUnlockedInv = (totals[1] or 0)
        for tier = 2, 5 do
            if not IsBoxTierLocked(lockMap, tier) then
                anyUnlockedInv = anyUnlockedInv + (totals[tier] or 0)
            end
        end

        local canStockNow = serverAllowsStock or recalledThisTick
        local lowWatermark = (booth.maxSlots <= 4) and 1 or 2
        local cdElapsed = now - ST.LastStockBatchDoneAt

        if padPart == nil then
            ST.StockingBatchActive = false
        elseif ST.StockingBatchActive then
            local batchAge = now - ST.StockBatchStartedAt
            local stillNeedFill = canStockNow and (
                hasOrderOrCustomer
                or (urgentTier ~= nil and urgentTier >= 4)
                or (booth.freeSlots > 0 and anyUnlockedInv > 0)
            )
            if not stillNeedFill or batchAge >= 3.0 then
                ST.StockingBatchActive = false
                ST.LastStockBatchDoneAt = now
            end
        else
            local startBatch = false
            if hasOrderOrCustomer and canStockNow and cdElapsed >= 2.0 then
                startBatch = true
            elseif booth.occupied == 0 and anyUnlockedInv >= 1 and canStockNow and cdElapsed >= 2.0 then
                startBatch = true
            elseif urgentTier ~= nil and urgentTier >= 4 and canStockNow and cdElapsed >= 8.0 then
                startBatch = true
            elseif booth.occupied <= lowWatermark and anyUnlockedInv >= 1 and canStockNow and cdElapsed >= 8.0 then
                startBatch = true
            end
            if startBatch then
                ST.StockingBatchActive = true
                ST.StockBatchStartedAt = now
            end
        end

        if ST.StockingBatchActive and padPart then
            ST.WantStandOnStockPad = true
            ST.StockPadTargetPos = padPart.Position + Vector3.new(0, (padPart.Size.Y * 0.5) + 2.8, 0)
            ST.HoldStockUntil = now + 1.5
        else
            ST.WantStandOnStockPad = false
            ST.StockPadTargetPos = nil
            ST.HoldStockUntil = 0
        end
    end

    local function StepUpgrades(lvl, coins)
        if Config.SquishyAutoUpgrades == false then return coins end
        local now = os.clock()
        if now < ST.NextTimers.Upgrades then return coins end

        local d = ResolveDeps()
        local upgCmds = d.EventUpgradeCmds or (Modules and Modules.EventUpgradeCmds)
        if not upgCmds then
            local lib = ReplicatedStorage:FindFirstChild("Library")
            upgCmds = SafeRequire(FindChildPath(lib, "Client", "EventUpgradeCmds"))
            d.EventUpgradeCmds = upgCmds
        end
        if not (d.MSUpgradesTypes and upgCmds) then
            LogWarnThrottled("ms_upg_deps", 30, "Upgrades deps unavailable (MSUpgradesTypes=%s, EventUpgradeCmds=%s).",
                tostring(d.MSUpgradesTypes ~= nil), tostring(upgCmds ~= nil))
            ST.NextTimers.Upgrades = now + 3.0
            return coins
        end

        local strategy = tostring(Config.SquishyUpgradeStrategy or "balanced")
        local nextLvlPrice = (Config.SquishyAutoLevelUp ~= false and lvl < ST.MAX_LEVEL) and GetNextLevelPrice(lvl + 1) or nil
        local tracks = (type(d.MSUpgradesTypes.TRACKS) == "table" and d.MSUpgradesTypes.TRACKS) or ST.UPGRADE_TRACKS
        local boughtAny = false

        for _ = 1, 3 do
            local checkNow = os.clock()
            local bestUpgId, bestPrice, bestCurTier, bestScore = nil, nil, 0, -1
            for _, track in ipairs(tracks) do
                local upgId = d.MSUpgradesTypes.Id(track)
                if checkNow >= (ST.UpgradeFailUntil[upgId] or 0) then
                    local maxTier = d.MSUpgradesTypes.MaxTier(track)
                    local okT, curTier = CallSafe(upgCmds.GetTier, upgId)
                    if not okT or type(curTier) ~= "number" then
                        local save = GetSaveDataSafe()
                        curTier = (save and save.EventUpgrades and tonumber(save.EventUpgrades[upgId])) or 0
                    end

                    if curTier < maxTier then
                        local price = d.MSUpgradesTypes.Price(track, curTier + 1)
                        if price and price <= coins then
                            local holdForLevel = nextLvlPrice and nextLvlPrice <= price * 1.5 and coins < nextLvlPrice
                            if not holdForLevel then
                                local score
                                if strategy == "cheapest" then
                                    score = 1 / math.max(1, price)
                                elseif strategy == "booth_first" then
                                    score = (track == "BoothSlots" and 1e15 or 0) + (1 / math.max(1, price))
                                else
                                    local w = ST.UPGRADE_WEIGHTS[track] or 1.0
                                    if track == "BoothSlots" and curTier >= 4 then
                                        w = 1.6
                                    end
                                    score = w / math.max(1, price)
                                end
                                if score > bestScore then
                                    bestScore = score
                                    bestUpgId = upgId
                                    bestPrice = price
                                    bestCurTier = curTier
                                end
                            end
                        end
                    end
                end
            end

            if not bestUpgId then break end
            local ok, res, err = CallSafe(upgCmds.Purchase, bestUpgId)
            if ok and res == true then
                boughtAny = true
                coins = math.max(0, coins - bestPrice)
                Log("INFO", "Purchased upgrade %s (T%d -> T%d, cost %s coins).", bestUpgId, bestCurTier, bestCurTier + 1, FormatShort(bestPrice))
                task.wait(0.18)
            else
                ST.UpgradeFailUntil[bestUpgId] = os.clock() + 5.0
                LogWarnThrottled("ms_upg_fail_" .. bestUpgId, 15, "Upgrade %s purchase failed: %s", bestUpgId, tostring(err or res))
                break
            end
        end

        ST.NextTimers.Upgrades = os.clock() + (boughtAny and 0.4 or 1.5)
        return coins
    end

    local function InvalidateDecorInvCache()
        Runtime.Cache.SquishyMiscDirty = true
        ST.DecorInvCache = nil
    end

    local function CollectUnlockedDecorInventory(forceRefresh)
        local d = ResolveDeps()
        local save = GetSaveDataSafe()
        local miscInv = save and save.Inventory and save.Inventory.Misc
        local now = os.clock()
        if not forceRefresh
            and Runtime.Cache.SquishyMiscDirty == false
            and ST.DecorInvCache ~= nil
            and miscInv == ST.DecorInvCacheRef
            and (now - ST.DecorInvCacheAt) < 6.0
        then
            return ST.DecorInvCache
        end

        local items = {}
        if type(miscInv) == "table" and d.MSDecorTypes and d.MSDecorTypes.Piece then
            for _, entry in pairs(miscInv) do
                if type(entry) == "table" and not entry._lk and type(entry.id) == "string" then
                    local piece = d.MSDecorTypes.Piece(entry.id)
                    if piece then
                        local amt = math.max(1, math.floor(tonumber(entry._am) or 1))
                        local val = (d.MSDecorUtil and d.MSDecorUtil.Value and d.MSDecorUtil.Value(entry.id)) or (piece.Tier or 0)
                        for _ = 1, math.min(amt, 8) do
                            table.insert(items, { id = entry.id, val = val })
                        end
                    end
                end
            end
        end
        if #items > 1 then
            table.sort(items, function(a, b) return a.val > b.val end)
        end
        ST.DecorInvCache = items
        ST.DecorInvCacheRef = miscInv
        ST.DecorInvCacheAt = now
        Runtime.Cache.SquishyMiscDirty = false
        return items
    end

    local function GetPlacedDecorMap(plot, d)
        d = d or ResolveDeps()
        local placed = (d.MSDecorUtil and d.MSDecorUtil.Placed) and d.MSDecorUtil.Placed(plot) or {}
        if type(placed) ~= "table" or next(placed) == nil then
            local raw = plot and plot.Save and plot:Save("Plinths")
            if type(raw) == "table" and d.MSDecorTypes and d.MSDecorTypes.Piece then
                placed = {}
                local count = (d.MSDecorUtil and d.MSDecorUtil.Count) and d.MSDecorUtil.Count(plot)
                    or (d.MSDecorTypes.PlinthCount and d.MSDecorTypes.PlinthCount(GetStoreLevel(plot)))
                    or 4
                for k, v in pairs(raw) do
                    local idx = (d.MSTypes and d.MSTypes.SlotIndex and d.MSTypes.SlotIndex(k)) or tonumber(k)
                    if idx and idx >= 1 and idx <= count and type(v) == "string" and d.MSDecorTypes.Piece(v) then
                        placed[idx] = v
                    end
                end
            end
        end
        return ShallowCopy(placed)
    end

    local function BuildOwnedDecorPool(plot)
        local d = ResolveDeps()
        local invItems = CollectUnlockedDecorInventory(false)
        local pool = {}
        for _, item in ipairs(invItems) do
            table.insert(pool, item)
        end
        local placed = GetPlacedDecorMap(plot, d)
        for _, decorId in pairs(placed) do
            local val = (d.MSDecorUtil and d.MSDecorUtil.Value and d.MSDecorUtil.Value(decorId)) or 0
            table.insert(pool, { id = decorId, val = val })
        end
        if #pool > 1 then
            table.sort(pool, function(a, b) return a.val > b.val end)
        end
        return pool, placed
    end

    local function GroupMerchantShelf(rawShelf, stockUnit)
        local byId = {}
        local grouped = {}
        local unit = tonumber(stockUnit) or 1
        for _, entry in ipairs(rawShelf) do
            local id = type(entry) == "table" and entry.id or nil
            if type(id) == "string" then
                local existing = byId[id]
                if existing then
                    existing.Stock = existing.Stock + unit
                else
                    local slotObj = {
                        id = id,
                        price = tonumber(entry.price) or 0,
                        Stock = unit,
                    }
                    byId[id] = slotObj
                    table.insert(grouped, slotObj)
                end
            end
        end
        return grouped
    end

    local function StepDecorMerchant(plot, lvl, coins)
        if Config.SquishyAutoDecorMerchant == false then return coins end
        local now = os.clock()
        if now < ST.NextTimers.Merchant then return coins end
        ST.NextTimers.Merchant = now + 4.0

        local d = ResolveDeps()
        if not (d.MSMerchant and d.MSDecorUtil and d.MSDecorTypes) then return coins end

        if d.MSRarity and type(d.MSRarity.Maxed) == "function" then
            local okMax, isMaxed = pcall(d.MSRarity.Maxed, plot)
            if okMax and isMaxed == true then return coins end
        else
            local rarityCap = (d.MSRarity and d.MSRarity.Cap) and d.MSRarity.Cap() or 300
            local curDecorPct = (d.MSDecorUtil and d.MSDecorUtil.Percent) and d.MSDecorUtil.Percent(plot) or 0
            if curDecorPct >= rarityCap then return coins end
        end

        local serverNow = Workspace:GetServerTimeNow()
        local currentCycle = d.MSMerchant.Cycle and d.MSMerchant.Cycle(serverNow) or nil
        local curFloor = d.MSMerchant.FloorTier and d.MSMerchant.FloorTier(lvl) or 1
        local cacheSeed = ST.MerchantCache and tonumber(ST.MerchantCache.Seed) or nil
        local needRefresh = (not ST.MerchantCache)
            or (currentCycle and cacheSeed and cacheSeed ~= currentCycle)
            or (ST.MerchantCacheFloor ~= curFloor)

        if needRefresh and (now - (ST.LastMerchantFetchAt or 0)) >= 12.0 and (now - (ST.EnteredAt or 0)) >= 3.0 and Modules.Network then
            ST.LastMerchantFetchAt = now
            local okM, allOffers = pcall(Modules.Network.Invoke, "Merchant_GetOffers")
            local mine = okM and type(allOffers) == "table" and allOffers[ST.MERCHANT_ID] or nil
            if type(mine) == "table" and (mine.Offers or mine.Seed) then
                ST.MerchantCache = {
                    Seed = mine.Seed,
                    Offers = CloneMerchantOffers(mine.Offers),
                    UpdatedAt = now,
                }
                ST.MerchantCacheFloor = curFloor
            end
        end

        local save = GetSaveDataSafe()
        local merchSave = save and save.MerchantPurchases and save.MerchantPurchases[ST.MERCHANT_ID]
        local freshCacheSeed = (ST.MerchantCache and ST.MerchantCache.Seed ~= nil)
            and ((not currentCycle) or (tonumber(ST.MerchantCache.Seed) or 0) == currentCycle)
            and ST.MerchantCache.Seed
            or nil
        local freshSaveSeed = (type(merchSave) == "table" and merchSave.Seed ~= nil)
            and ((not currentCycle) or (tonumber(merchSave.Seed) or 0) == currentCycle)
            and merchSave.Seed
            or nil
        local seed = freshCacheSeed or freshSaveSeed or currentCycle

        if not seed then return coins end

        if ST.LastMerchantSeed ~= seed then
            ST.LastMerchantSeed = seed
            table.clear(ST.MerchantBought)
        end

        local purchases = (type(merchSave) == "table" and merchSave.Seed == seed and type(merchSave.Purchases) == "table")
            and merchSave.Purchases
            or {}

        local usingCache = ST.MerchantCache and ST.MerchantCache.Seed == seed and type(ST.MerchantCache.Offers) == "table"
        local offers = nil
        if usingCache then
            offers = ST.MerchantCache.Offers
        elseif d.MSMerchant.Shelf then
            local okShelf, rawShelf = pcall(d.MSMerchant.Shelf, seed, lvl)
            if okShelf and type(rawShelf) == "table" then
                offers = GroupMerchantShelf(rawShelf, d.MSMerchant.STOCK)
            end
        end
        if type(offers) ~= "table" or next(offers) == nil then return coins end

        -- Quick affordability pre-check before building owned decor pool
        local minCost, anyStock = math.huge, false
        for _, off in pairs(offers) do
            if type(off) == "table" then
                local st = tonumber(off.Stock or off.stock) or 1
                local c = tonumber((off.PriceData and off.PriceData.data and off.PriceData.data._am) or off.Price or off.price)
                if st > 0 and c and c < minCost then
                    minCost = c
                    anyStock = true
                end
            end
        end
        if not anyStock or coins < minCost then return coins end

        local plinthCount = d.MSDecorUtil.Count(plot)
        local pool = BuildOwnedDecorPool(plot)
        local nextLvlPrice = (Config.SquishyAutoLevelUp ~= false and lvl < ST.MAX_LEVEL) and GetNextLevelPrice(lvl + 1) or nil

        local slotNums = {}
        for k in pairs(offers) do
            local n = tonumber(k)
            if n then table.insert(slotNums, n) end
        end
        table.sort(slotNums)

        for _, slot in ipairs(slotNums) do
            local offer = offers[tostring(slot)] or offers[slot]
            local itemId = offer and ((offer.ItemData and offer.ItemData.data and offer.ItemData.data.id) or offer.Id or offer.id)
            local cost = offer and tonumber(
                (offer.PriceData and offer.PriceData.data and offer.PriceData.data._am)
                or offer.Price
                or offer.price
            )
            local totalStock = (offer and tonumber(offer.Stock or offer.stock)) or 1
            if itemId and cost and totalStock > 0 then
                local buyKey = tostring(seed) .. ":" .. tostring(slot)
                local remaining = totalStock
                if not usingCache then
                    local pVal = purchases[tostring(slot)]
                    local boughtSave = (pVal == true and totalStock) or (type(pVal) == "number" and pVal or 0)
                    local boughtCount = math.max(boughtSave, ST.MerchantBought[buyKey] or 0)
                    remaining = math.max(0, totalStock - boughtCount)
                end
                local val = d.MSDecorUtil.Value(itemId)
                local holdForLevel = nextLvlPrice and nextLvlPrice <= cost * 1.5 and coins < (nextLvlPrice + cost)

                while remaining > 0 and coins >= cost and not holdForLevel do
                    local weakestVal = (#pool >= plinthCount and pool[plinthCount]) and pool[plinthCount].val or 0
                    if val <= weakestVal then break end

                    local ok, res, err = pcall(Modules.Network.Invoke, "Merchant_RequestPurchase", ST.MERCHANT_ID, slot, false, seed)
                    if not (ok and res == true) then
                        local errText = tostring(err or res or "")
                        ST.MerchantCache = nil
                        ST.MerchantCacheFloor = nil
                        if string.find(string.lower(errText), "new offers", 1, true) then
                            ST.LastMerchantFetchAt = 0
                            ST.NextTimers.Merchant = os.clock() + 1.0
                            Log("DEBUG", "Decor merchant cycle changed at slot %d; re-fetching fresh offers in 1s.", slot)
                        else
                            LogWarnThrottled("ms_merch_buy_" .. tostring(slot), 15, "Decor merchant buy slot %d failed: %s", slot, errText)
                        end
                        break
                    end

                    remaining = remaining - 1
                    if usingCache and type(offer) == "table" then
                        offer.Stock = remaining
                    else
                        ST.MerchantBought[buyKey] = math.max(ST.MerchantBought[buyKey] or 0, totalStock - remaining)
                    end
                    coins = math.max(0, coins - cost)
                    table.insert(pool, { id = itemId, val = val })
                    table.sort(pool, function(a, b) return a.val > b.val end)
                    InvalidateDecorInvCache()
                    ST.NextTimers.Decor = 0
                    Log("INFO", "Bought decor %s from slot %d (cost %s coins, rem %d).", tostring(itemId), slot, FormatShort(cost), remaining)
                    task.wait(0.45)
                end
            end
        end
        return coins
    end

    local function StepEquipDecor(plot)
        if Config.SquishyAutoEquipDecor == false then return end
        local now = os.clock()
        if now < ST.NextTimers.Decor then return end
        ST.NextTimers.Decor = now + 4.0

        local d = ResolveDeps()
        if not (d.MSDecorUtil and d.MSDecorTypes) then return end

        local invItems = CollectUnlockedDecorInventory(false)
        if #invItems == 0 then return end

        local plinthCount = d.MSDecorUtil.Count(plot)
        local placed = GetPlacedDecorMap(plot, d)
        local invIdx = 1
        local changed = false

        for slot = 1, plinthCount do
            if not placed[slot] and invItems[invIdx] then
                local item = invItems[invIdx]
                local ok, res, err = pcall(function() return plot:Invoke("DP_Arrange", slot, item.id) end)
                if ok and res == true then
                    placed[slot] = item.id
                    invIdx = invIdx + 1
                    changed = true
                    Log("INFO", "Equipped decor %s onto plinth %d.", tostring(item.id), slot)
                    task.wait(0.15)
                else
                    local errStr = tostring(err or res or "")
                    LogWarnThrottled("ms_decor_arrange_" .. tostring(slot), 15, "Decor arrange failed on plinth %d: %s", slot, errStr)
                    if string.find(string.lower(errStr), "level", 1, true) then
                        break
                    end
                end
            end
        end

        while invItems[invIdx] do
            local bestItem = invItems[invIdx]
            local minSlot, minVal = nil, math.huge
            for slot = 1, plinthCount do
                local id = placed[slot]
                local val = id and d.MSDecorUtil.Value(id) or 0
                if val < minVal then
                    minVal = val
                    minSlot = slot
                end
            end
            if not minSlot or bestItem.val <= minVal then break end

            local oldId = placed[minSlot]
            if oldId ~= nil then
                local okClear, resClear, errClear = pcall(function() return plot:Invoke("DP_Arrange", minSlot, nil) end)
                if not (okClear and resClear == true) then
                    LogWarnThrottled("ms_decor_clear_" .. tostring(minSlot), 15, "Decor clear failed on plinth %d: %s", minSlot, tostring(errClear or resClear))
                    break
                end
                placed[minSlot] = nil
                changed = true
                task.wait(0.15)
            end

            local okPlace, resPlace, errPlace = pcall(function() return plot:Invoke("DP_Arrange", minSlot, bestItem.id) end)
            if okPlace and resPlace == true then
                placed[minSlot] = bestItem.id
                invIdx = invIdx + 1
                changed = true
                Log("INFO", "Upgraded plinth %d decor: %s -> %s.", minSlot, tostring(oldId), tostring(bestItem.id))
                task.wait(0.15)
            else
                LogWarnThrottled("ms_decor_place_" .. tostring(minSlot), 15, "Decor upgrade failed on plinth %d: %s", minSlot, tostring(errPlace or resPlace))
                break
            end
        end

        if changed then
            InvalidateDecorInvCache()
            ST.CachedDecorStatsAt = 0
        end
    end

    local function IsSquishyBoostAllowed(itemName, tier)
        local cfg = Config.SquishyAllowedBoosts
        if type(cfg) ~= "table" then return true end
        local rule = cfg[itemName]
        if rule == nil then return true end
        if type(rule) == "boolean" then return rule end
        if type(rule) == "table" then
            local t = math.floor(tonumber(tier) or 1)
            if type(rule[t]) == "boolean" then return rule[t] end
            local tStr = tostring(t)
            if type(rule[tStr]) == "boolean" then return rule[tStr] end
            if type(rule["T" .. tStr]) == "boolean" then return rule["T" .. tStr] end
            if type(rule["Tier" .. tStr]) == "boolean" then return rule["Tier" .. tStr] end
            return true
        end
        return true
    end

    local function FindConsumableUidByIdAndTier(itemId, tn)
        local save = GetSaveDataSafe()
        local consumables = save and type(save.Inventory) == "table" and save.Inventory.Consumable or nil
        if type(consumables) ~= "table" then return nil end
        local targetTier = math.floor(tonumber(tn) or 1)
        for uid, entry in pairs(consumables) do
            if type(entry) == "table" and entry._lk ~= true then
                local entryId = tostring(entry.id or entry._id or "")
                local entryTier = math.floor(tonumber(entry.tn or entry.tier or 1) or 1)
                local amt = math.floor(tonumber(entry._am) or 1)
                if entryId == itemId and entryTier == targetTier and amt >= 1 then
                    return tostring(uid)
                end
            end
        end
        return nil
    end

    local function ShouldPauseLowerTiers()
        local ff = Modules and Modules.FFlags
        if not (ff and type(ff.Get) == "function" and type(ff.Keys) == "table") then
            return false
        end
        local key = ff.Keys.Boosts_PauseLowerTiers
        if key == nil then return false end
        local ok, val = pcall(ff.Get, key)
        return ok and val == true
    end

    local function StepBoosts()
        if Config.SquishyAutoBoosts == false then return end
        local now = os.clock()
        if (now - (ST.EnteredAt or 0)) < 5.0 then return end
        if now < ST.NextTimers.Boosts then return end
        ST.NextTimers.Boosts = now + 5.0

        local d = ResolveDeps()
        local boostCmds = d.BoostCmds or (Modules and Modules.BoostCmds)
        if not (d.MSBoosts and boostCmds and type(boostCmds.GetTimer) == "function" and Modules and Modules.Network and type(Modules.Network.Invoke) == "function") then
            return
        end

        local pauseLower = ShouldPauseLowerTiers()
        for _, axis in ipairs(d.MSBoosts.AXES) do
            local lastAt = ST.BoostConsumeCooldown[axis] or 0
            if (now - lastAt) >= 10.0 then
                local id2 = d.MSBoosts.Id(axis, 2)
                local id1 = d.MSBoosts.Id(axis, 1)
                local itemName = d.MSBoosts.ITEMS[axis]
                local ok2, t2 = CallSafe(boostCmds.GetTimer, id2)
                local ok1, t1 = CallSafe(boostCmds.GetTimer, id1)
                t2 = (ok2 and type(t2) == "number") and t2 or 0
                t1 = (ok1 and type(t1) == "number") and t1 or 0

                local allow2 = IsSquishyBoostAllowed(itemName, 2)
                local allow1 = IsSquishyBoostAllowed(itemName, 1)
                local tried2 = false

                if allow2 and t2 <= 30 and (pauseLower or t1 <= 30) then
                    local uid2 = FindConsumableUidByIdAndTier(itemName, 2)
                    if uid2 then
                        tried2 = true
                        local okUse, res, err = pcall(Modules.Network.Invoke, "Consumables_Consume", uid2, 1)
                        ST.BoostConsumeCooldown[axis] = os.clock()
                        if okUse and res == true then
                            Log("INFO", "Activated %s II.", tostring(itemName))
                            task.wait(0.25)
                        else
                            LogWarnThrottled("ms_boost_use_" .. tostring(axis), 20, "Boost consume failed (%s II): %s", tostring(itemName), tostring((not okUse and res) or err or res))
                        end
                    end
                end

                if not tried2 and allow1 and t2 <= 0 and t1 <= 30 then
                    local uid1 = FindConsumableUidByIdAndTier(itemName, 1)
                    if uid1 then
                        local okUse, res, err = pcall(Modules.Network.Invoke, "Consumables_Consume", uid1, 1)
                        ST.BoostConsumeCooldown[axis] = os.clock()
                        if okUse and res == true then
                            Log("INFO", "Activated %s I.", tostring(itemName))
                            task.wait(0.25)
                        else
                            LogWarnThrottled("ms_boost_use_" .. tostring(axis), 20, "Boost consume failed (%s I): %s", tostring(itemName), tostring((not okUse and res) or err or res))
                        end
                    end
                end
            end
        end
    end

    local function StepOpenGifts()
        if Config.SquishyAutoOpenGifts == false then return end
        if os.clock() <= ST.HoldStockUntil then return end
        local now = os.clock()
        if now < ST.NextTimers.Gifts then return end
        ST.NextTimers.Gifts = now + 3.5

        local d = ResolveDeps()
        if not (d.LootboxCmds and d.LibItems and d.LibItems.Lootbox) then return end

        local okList, list = CallSafe(function() return d.LibItems.Lootbox(ST.GIFT_ID):FindAny() end)
        if not (okList and type(list) == "table" and #list > 0) then return end

        for _, giftObj in ipairs(list) do
            local okLock, locked = CallSafe(function() return giftObj:IsLocked() end)
            if not okLock or not locked then
                local okAmt, amt = CallSafe(function() return giftObj:GetAmount() end)
                amt = (okAmt and type(amt) == "number") and math.floor(amt) or 1
                if amt >= 1 then
                    local qty = math.clamp(amt, 1, 8)
                    local ok, res, err = CallSafe(d.LootboxCmds.Open, giftObj, qty)
                    if not (ok and res ~= false) and qty > 1 then
                        ok, res, err = CallSafe(d.LootboxCmds.Open, giftObj, 1)
                        qty = 1
                    end
                    if ok and res ~= false then
                        if d.PresentCmds and type(d.PresentCmds.Current) == "function" then
                            task.delay(0.75, function()
                                if not IsRunning() then return end
                                CallSafe(function()
                                    if d.PresentCmds.OpenCurrent then d.PresentCmds.OpenCurrent() end
                                    local cur = d.PresentCmds.Current()
                                    if type(cur) == "table" then
                                        for k, p in pairs(cur) do
                                            if type(p) == "table" then p._destroyed = true end
                                            cur[k] = nil
                                        end
                                    end
                                end)
                            end)
                        end
                        InvalidateBoxCache()
                        InvalidateDecorInvCache()
                        Runtime.Cache.TeamPowerSnapshotAt = 0
                        ST.NextTimers.Decor = 0
                        Log("INFO", "Opened %dx %s.", qty, ST.GIFT_ID)
                    elseif err and tostring(err) ~= "" then
                        LogWarnThrottled("ms_gift_open", 20, "Squishy Gift open deferred: %s", tostring(err))
                    end
                    break
                end
            end
        end
    end

    local function StepEventPass()
        if Config.SquishyAutoEventPass == false then return end
        local now = os.clock()
        if now < ST.NextTimers.EventPass then return end
        ST.NextTimers.EventPass = now + 20.0

        local d = ResolveDeps()
        if not (d.EventPassUtil and d.EventPassCmds and Modules.Network) then return end

        local passId = (d.EventPassUtil.Current and d.EventPassUtil.Current()) or "Fall 2026"
        local okGet, state = pcall(Modules.Network.Invoke, "EventPass_Get", passId)
        if not (okGet and type(state) == "table" and state.Buying) then return end
        if d.EventPassCmds.Apply then CallSafe(d.EventPassCmds.Apply, state) end

        local dir = d.EventPassUtil.Get and d.EventPassUtil.Get(passId)
        if not (dir and type(state.Week) == "number" and state.Week > 0) then return end
        local weekSet = d.EventPassUtil.WeekSet and d.EventPassUtil.WeekSet(dir, state.Week)
        if not (weekSet and type(weekSet.Tiers) == "table") then return end

        local owned = ShallowCopy(state.Owned)
        local tierUnlock = type(state.TierUnlock) == "table" and state.TierUnlock or {}
        local spent = tonumber(state.Spent) or 0
        local stars = tonumber(state.Stars) or 0

        for tierIdx, rewards in ipairs(weekSet.Tiers) do
            local reqSpent = tierUnlock[tierIdx]
            if reqSpent ~= nil and spent >= reqSpent and type(rewards) == "table" then
                for _, reward in ipairs(rewards) do
                    local key = type(reward) == "table" and reward.Key
                    local cost = type(reward) == "table" and (tonumber(reward.Cost) or 0) or 0
                    local comingSoon = d.EventPassUtil.ComingSoon and d.EventPassUtil.ComingSoon(reward)
                    local soldOut = d.EventPassUtil.SoldOut and d.EventPassUtil.SoldOut(reward)
                    local gateOk = (not reward.Gate) or (Modules.InstancingCmds and Modules.InstancingCmds.IsInInstance(reward.Gate))
                    local premOk = (not reward.Premium) or (state.Premium == true)
                    if type(key) == "string" and not owned[key] and not comingSoon and not soldOut and gateOk and premOk and stars >= cost then
                        local okBuy, bought = CallSafe(d.EventPassCmds.Buy, key)
                        if okBuy and bought == true then
                            owned[key] = true
                            stars = stars - cost
                            spent = spent + cost
                            Log("INFO", "Claimed EventPass reward %s (cost %d stars).", key, cost)
                            task.wait(0.25)
                        end
                    end
                end
            end
        end
    end

    local function StepProgressionAndBuffs()
        local now = os.clock()
        local d = ResolveDeps()

        -- 1. ForeverPacks free claim (e.g., Squishy Pack every 4h)
        if Config.SquishyAutoClaimForeverPack ~= false
            and now >= ST.NextTimers.ForeverPack
            and d.ForeverPackConfig and type(d.ForeverPackConfig.Loaded) == "table"
            and Modules.Network and type(Modules.Network.Invoke) == "function"
        then
            ST.NextTimers.ForeverPack = now + 25.0
            local saveData = GetSaveDataSafe()
            if saveData then
                local nowSrv = Workspace:GetServerTimeNow()
                for packId, cfg in pairs(d.ForeverPackConfig.Loaded) do
                    local packStr = tostring(packId)
                    if now >= (ST.ForeverPackFailUntil[packStr] or 0) and type(cfg) == "table" and type(cfg.saveKey) == "string" then
                        local state = saveData[cfg.saveKey]
                        local validTime = true
                        if type(state) == "table" and d.ForeverPacksTypes and type(d.ForeverPacksTypes.ComputeEndTime) == "function" then
                            if d.ForeverPacksTypes.VersionNumber ~= nil and state.VersionNumber ~= d.ForeverPacksTypes.VersionNumber then
                                validTime = false
                            else
                                local okEnd, endTs = pcall(d.ForeverPacksTypes.ComputeEndTime, state, nowSrv)
                                if okEnd and type(endTs) == "number" and endTs <= nowSrv then
                                    validTime = false
                                end
                            end
                        end
                        local nextIdx = (type(state) == "table" and type(state.Slot) == "number") and (state.Slot + 1) or nil
                        local slotData = (validTime and nextIdx and type(state.Slots) == "table") and state.Slots[nextIdx] or nil
                        if type(slotData) == "table" and (slotData.Free == true or not slotData.Price or slotData.Credit == true) then
                            local okC, resC = pcall(Modules.Network.Invoke, "ForeverPacks: Claim Free", packStr)
                            if okC and resC ~= false then
                                Log("INFO", "Claimed free ForeverPack slot #%d [%s].", nextIdx or 1, packStr)
                                ST.NextTimers.EquipBest = 0
                                task.wait(0.15)
                            else
                                ST.ForeverPackFailUntil[packStr] = os.clock() + 60.0
                            end
                        end
                    end
                end
            end
        end

        -- 2. Playtime Free Gifts (1..12)
        if Config.SquishyAutoFreeGifts ~= false
            and now >= ST.NextTimers.FreeGifts
            and Modules.Network and type(Modules.Network.Invoke) == "function"
        then
            ST.NextTimers.FreeGifts = now + 20.0
            local saveData = GetSaveDataSafe()
            local fgDir = Modules.Directory and Modules.Directory.FreeGifts
            if saveData and type(fgDir) == "table" then
                local redeemed = {}
                if type(saveData.FreeGiftsRedeemed) == "table" then
                    for k, v in pairs(saveData.FreeGiftsRedeemed) do
                        local nVal = tonumber(v)
                        local nKey = tonumber(k)
                        if v == true and nKey then redeemed[nKey] = true
                        elseif nVal then redeemed[nVal] = true end
                    end
                end
                local baseTime = tonumber(saveData.FreeGiftsTime) or 0
                local estPlaytime = baseTime + math.max(0, os.time() - (tonumber(Runtime.Stats.StartTime) or os.time()))
                for giftId = 1, 12 do
                    if not redeemed[giftId] and now >= (ST.FreeGiftFailUntil[giftId] or 0) then
                        local entry = SafeDirLookup(fgDir, tostring(giftId)) or SafeDirLookup(fgDir, giftId)
                        local reqSec = (type(entry) == "table" and tonumber(entry.waitTime or entry.WaitTime or entry.Seconds))
                            or ((giftId == 1) and 0 or 999999)
                        if estPlaytime >= reqSec then
                            local okG, resG = pcall(Modules.Network.Invoke, "Redeem Free Gift", giftId)
                            if okG and resG ~= false then
                                Log("INFO", "Claimed Playtime Free Gift #%d.", giftId)
                                task.wait(0.10)
                            else
                                ST.FreeGiftFailUntil[giftId] = os.clock() + 45.0
                            end
                            break
                        end
                    end
                end
            end
        end

        -- 3. Basic Pet Toys (Squeaky Toy / Toy Bone / Toy Ball)
        if Config.SquishyAutoToys ~= false
            and now >= ST.NextTimers.Toys
            and Modules.Network and type(Modules.Network.Invoke) == "function"
        then
            ST.NextTimers.Toys = now + 30.0
            local invMisc = Runtime.Helpers.GetSaveInventory("Misc")
            local buffsDir = Modules.Directory and Modules.Directory.Buffs
            if type(invMisc) == "table" then
                for _, spec in ipairs({
                    { id = "Squeaky Toy", remote = "SqueakyToy_Consume" },
                    { id = "Toy Bone", remote = "ToyBone_Consume" },
                    { id = "Toy Ball", remote = "ToyBall_Consume" },
                }) do
                    if now >= (ST.ToyCooldown[spec.id] or 0) then
                        local hasItem = false
                        for _, entry in pairs(invMisc) do
                            if type(entry) == "table" and entry._lk ~= true and entry.id == spec.id and (tonumber(entry._am) or 1) >= 1 then
                                hasItem = true
                                break
                            end
                        end
                        if hasItem then
                            local isActive = false
                            if d.BuffCmds and type(d.BuffCmds.IsActive) == "function" and type(buffsDir) == "table" and buffsDir[spec.id] ~= nil then
                                local okB, act = CallSafe(d.BuffCmds.IsActive, buffsDir[spec.id])
                                isActive = (okB and act == true)
                            end
                            if not isActive then
                                local okT, resT = pcall(Modules.Network.Invoke, spec.remote)
                                ST.ToyCooldown[spec.id] = os.clock() + ((okT and resT ~= false) and 45.0 or 180.0)
                                if okT and resT ~= false then
                                    Log("INFO", "Activated Pet Buff [%s].", spec.id)
                                    task.wait(0.08)
                                end
                            else
                                ST.ToyCooldown[spec.id] = now + 30.0
                            end
                        end
                    end
                end
            end
        end

        -- 4. Basic Potions (Coins / Damage / Treasure Hunter / Lucky / Diamonds)
        if Config.SquishyAutoPotions ~= false
            and now >= ST.NextTimers.Potions
            and (
                (d.PotionCmds and type(d.PotionCmds.Consume) == "function")
                or (Modules.Network and type(Modules.Network.Fire) == "function")
            )
        then
            ST.NextTimers.Potions = now + 30.0
            local invPotions = Runtime.Helpers.GetSaveInventory("Potion")
            if type(invPotions) == "table" and next(invPotions) ~= nil then
                local activePotions = nil
                if d.PotionCmds and type(d.PotionCmds.GetActivePotions) == "function" then
                    local okA, resA = CallSafe(d.PotionCmds.GetActivePotions)
                    if okA and type(resA) == "table" then
                        activePotions = resA
                    end
                end
                if not activePotions then
                    local saveDataPot = GetSaveDataSafe()
                    activePotions = saveDataPot and saveDataPot.Potions or nil
                end

                local function isPotionTierActive(potId, targetTier)
                    if type(activePotions) == "table" then
                        local actEntry = activePotions[potId]
                        if type(actEntry) == "table" then
                            for tKey, expData in pairs(actEntry) do
                                local actTier = tonumber(tKey) or targetTier
                                local rem = (type(expData) == "table" and tonumber(expData.TimeLeft or expData.time))
                                    or tonumber(expData)
                                    or 0
                                if actTier >= targetTier and rem > 25 then
                                    return true
                                end
                            end
                        end
                    elseif d.PotionCmds and type(d.PotionCmds.GetTimer) == "function" then
                        local okTm, rem = CallSafe(d.PotionCmds.GetTimer, potId)
                        if okTm and (tonumber(rem) or 0) > 25 then
                            return true
                        end
                    end
                    return false
                end

                for _, potId in ipairs({ "Coins", "Damage", "Treasure Hunter", "Lucky", "Diamonds" }) do
                    local prevTry = ST.PendingPotionCheck[potId]
                    if prevTry and (now - prevTry.triedAt) >= 8.0 then
                        ST.PendingPotionCheck[potId] = nil
                        local curEntry = invPotions[prevTry.uid]
                        local curAmt = (type(curEntry) == "table") and math.max(1, math.floor(tonumber(curEntry._am) or 1)) or 0
                        if curAmt >= prevTry.prevAmt and not isPotionTierActive(potId, prevTry.tier) then
                            ST.BlockedPotionTiers[potId .. ":" .. tostring(prevTry.tier)] = now + 1800.0
                            Log("INFO", "Potion [%s Tier %d] not accepted (mastery/cap); backing off 30m.", potId, prevTry.tier)
                        end
                    end

                    if now >= (ST.PotionCooldown[potId] or 0) then
                        local bestUid, bestTier, bestAmt = nil, -1, 0
                        for uid, entry in pairs(invPotions) do
                            if type(entry) == "table" and entry._lk ~= true and entry.id == potId then
                                local amt = math.floor(tonumber(entry._am) or 1)
                                local tn = math.max(1, math.floor(tonumber(entry.tn or entry.tier or 1) or 1))
                                local blkUntil = ST.BlockedPotionTiers[potId .. ":" .. tostring(tn)] or 0
                                if amt >= 1 and now >= blkUntil and tn > bestTier then
                                    bestTier = tn
                                    bestUid = tostring(uid)
                                    bestAmt = amt
                                end
                            end
                        end
                        if bestUid and not isPotionTierActive(potId, bestTier) then
                            local used = false
                            if d.PotionCmds and type(d.PotionCmds.Consume) == "function" then
                                local okC, resC = CallSafe(d.PotionCmds.Consume, bestUid)
                                used = (okC and resC ~= false)
                            elseif Modules.Network and type(Modules.Network.Fire) == "function" then
                                local okC = CallSafe(Modules.Network.Fire, "Potions: Consume", bestUid)
                                used = (okC == true)
                            end
                            ST.PotionCooldown[potId] = os.clock() + (used and 30.0 or 90.0)
                            if used then
                                ST.PendingPotionCheck[potId] = {
                                    uid = bestUid,
                                    tier = bestTier,
                                    prevAmt = bestAmt,
                                    triedAt = os.clock(),
                                }
                                Log("INFO", "Consumed Potion [%s Tier %d].", potId, bestTier)
                                task.wait(0.08)
                            else
                                ST.BlockedPotionTiers[potId .. ":" .. tostring(bestTier)] = os.clock() + 300.0
                            end
                        end
                    end
                end
            end
        end

        -- 5. Fill empty unlocked Enchant slots with best available farming Enchants
        if Config.SquishyAutoEnchants ~= false
            and now >= ST.NextTimers.Enchants
            and (
                (d.EnchantCmds and type(d.EnchantCmds.Equip) == "function")
                or (Modules.Network and type(Modules.Network.Fire) == "function")
            )
        then
            ST.NextTimers.Enchants = now + 30.0
            local saveData = GetSaveDataSafe()
            local invEnchants = saveData and type(saveData.Inventory) == "table" and saveData.Inventory.Enchant or nil
            if type(invEnchants) == "table" then
                local maxSlots = 1
                if d.EnchantCmds and type(d.EnchantCmds.GetMaxEquippedEnchants) == "function" then
                    local okM, m = CallSafe(d.EnchantCmds.GetMaxEquippedEnchants)
                    if okM and type(m) == "number" and m >= 1 then maxSlots = math.floor(m) end
                elseif d.EnchantCmds and type(d.EnchantCmds.GetMaxEquipped) == "function" then
                    local okM, m = CallSafe(d.EnchantCmds.GetMaxEquipped)
                    if okM and type(m) == "number" and m >= 1 then maxSlots = math.floor(m) end
                end
                local equippedMap = type(saveData.EquippedEnchants) == "table" and saveData.EquippedEnchants or {}
                local occupied = 0
                local eqUids = {}
                local eqCounts = {}
                for _, eqUid in pairs(equippedMap) do
                    local uStr = tostring(eqUid)
                    if uStr ~= "" then
                        occupied = occupied + 1
                        eqUids[uStr] = (eqUids[uStr] or 0) + 1
                        local item = invEnchants[uStr] or invEnchants[eqUid]
                        if type(item) == "table" and type(item.id) == "string" then
                            eqCounts[item.id] = (eqCounts[item.id] or 0) + 1
                        end
                    end
                end
                if occupied < maxSlots then
                    local weights = {
                        ["Coins"] = 100,
                        ["Strong Pets"] = 95,
                        ["Treasure Hunter"] = 90,
                        ["Lucky Eggs"] = 85,
                        ["Tap Power"] = 80,
                        ["Critical"] = 75,
                    }
                    while occupied < maxSlots do
                        local bestUid, bestScore, bestId, bestTier = nil, -1, nil, 1
                        for uid, data in pairs(invEnchants) do
                            local uStr = tostring(uid)
                            if type(data) == "table" and type(data.id) == "string" and data._lk ~= true then
                                local avail = math.max(1, math.floor(tonumber(data._am) or 1)) - (eqUids[uStr] or 0)
                                local baseW = weights[data.id]
                                if avail >= 1 and baseW and (eqCounts[data.id] or 0) < 3 then
                                    local tier = math.max(1, math.floor(tonumber(data.tn or data.tier or 1) or 1))
                                    local sc = baseW + (tier * 10)
                                    if sc > bestScore then
                                        bestScore = sc
                                        bestUid = uStr
                                        bestId = data.id
                                        bestTier = tier
                                    end
                                end
                            end
                        end
                        if not bestUid then break end
                        local eqOk = false
                        if d.EnchantCmds and type(d.EnchantCmds.Equip) == "function" then
                            local okE, resE = CallSafe(d.EnchantCmds.Equip, bestUid)
                            eqOk = (okE and resE ~= false)
                        elseif Modules.Network and type(Modules.Network.Fire) == "function" then
                            local okE = CallSafe(Modules.Network.Fire, "Enchants_Equip", bestUid)
                            eqOk = (okE == true)
                        end
                        if eqOk then
                            occupied = occupied + 1
                            eqUids[bestUid] = (eqUids[bestUid] or 0) + 1
                            eqCounts[bestId] = (eqCounts[bestId] or 0) + 1
                            Log("INFO", "Equipped Enchant [%s Tier %d].", tostring(bestId), bestTier)
                            task.wait(0.10)
                        else
                            break
                        end
                    end
                end
            end
        end
    end

    local function UpdateOverlayStats(plot, lvl, coins, booth, demand, phase)
        local now = os.clock()
        if now < ST.NextTimers.Overlay then return end
        ST.NextTimers.Overlay = now + 2.0

        local d = ResolveDeps()
        if now >= (ST.CachedDecorStatsAt + 6.0) then
            ST.CachedDecorStatsAt = now
            ST.CachedDecorRarityPct = (d.MSRarity and plot) and math.floor(d.MSRarity.Percent(plot)) or 0
            ST.CachedDecorMaxPlinths = (d.MSDecorUtil and d.MSDecorUtil.Count and plot) and d.MSDecorUtil.Count(plot) or (lvl + 3)
            local placedMap = plot and GetPlacedDecorMap(plot, d) or {}
            local plinthUsed = 0
            for _ in pairs(placedMap) do
                plinthUsed = plinthUsed + 1
            end
            ST.CachedDecorPlacedCount = plinthUsed
        end

        local custTag = (demand and demand.bestTier and demand.bestTier >= 3)
            and (ST.TIER_LABELS[demand.bestTier] or "")
            or phase

        Runtime.Stats.SquishyLevel = lvl
        Runtime.Stats.SquishyCoins = coins
        Runtime.Stats.SquishyBooth = string.format("%d/%d", booth.occupied, booth.maxSlots)
        Runtime.Stats.SquishySummary = string.format(
            "Squishy: L%d | %s Coins | Booth %d/%d | Decor %d/%d (%d%%) | %s",
            lvl,
            FormatShort(coins),
            booth.occupied,
            booth.maxSlots,
            ST.CachedDecorPlacedCount,
            ST.CachedDecorMaxPlinths,
            ST.CachedDecorRarityPct,
            custTag
        )
        Runtime.Stats.Phase = phase
    end

    local function StartTapperLoop()
        task.spawn(function()
            while IsBridgeRunning() do
                if IsEventActive() and Config.SquishyAutoTap ~= false and not IsTradeActive() and IsInMysteryStore() then
                    local _, hrp = GetCharacter()
                    local net = Modules.Network
                    if hrp and net and net.UnreliableFire then
                        local fired = false
                        local active = ST.ActiveTarget
                        if active and active.isChest and active.model and active.model.Parent then
                            if HorizontalDist(hrp.Position, active.model:GetPivot().Position) <= 125 then
                                pcall(net.UnreliableFire, "Breakables_PlayerDealDamage", active.uid)
                                fired = true
                            end
                        end

                        if not fired then
                            local list = ST.CachedTargets
                            local n = #list
                            if n > 0 then
                                local startIdx = (ST.TapRoundRobinIdx % n) + 1
                                for pass = 1, 2 do
                                    for offset = 0, n - 1 do
                                        local idx = ((startIdx - 1 + offset) % n) + 1
                                        local e = list[idx]
                                        if e and e.model and e.model.Parent then
                                            local hasPet = (ST.PetEngagedUids[e.uid] or 0) > 0
                                            if (pass == 2 or hasPet) and HorizontalDist(hrp.Position, e.model:GetPivot().Position) <= 125 then
                                                ST.TapRoundRobinIdx = idx
                                                pcall(net.UnreliableFire, "Breakables_PlayerDealDamage", e.uid)
                                                fired = true
                                                break
                                            end
                                        end
                                    end
                                    if fired then break end
                                end
                            end
                        end
                    end
                    task.wait(0.065)
                else
                    task.wait(0.40)
                end
            end
        end)
    end

    local function StartOrbCollectorLoop()
        task.spawn(function()
            while IsBridgeRunning() do
                if IsEventActive() and not IsTradeActive() and IsInMysteryStore() then
                    pcall(SweepOrbsAndLootbags)
                    task.wait(0.25)
                else
                    task.wait(0.50)
                end
            end
        end)
    end

    local function RunSquishyLoop()
        ResolveDeps()
        BindNetworkListeners()
        StartTapperLoop()
        StartOrbCollectorLoop()

        while IsBridgeRunning() do
            if not IsEventActive() then
                ReleaseMoveLock()
                SetCustomOrbCollectorState(false)
                ST.HoldStockUntil = 0
                ST.StockingBatchActive = false
                ST.WantStandOnStockPad = false
                Runtime.Stats.SquishySummary = (Config.Enabled == false) and "Squishy: Core Paused" or "Squishy: Disabled"
                if Runtime.Cache then Runtime.Cache.SquishyWakeRequested = false end
                for _ = 1, 5 do
                    if not IsBridgeRunning() or (Runtime.Cache and Runtime.Cache.SquishyWakeRequested) or IsEventActive() then break end
                    task.wait(0.5)
                end
            elseif IsTradeActive() then
                ReleaseMoveLock()
                SetCustomOrbCollectorState(false)
                ST.HoldStockUntil = 0
                ST.StockingBatchActive = false
                ST.WantStandOnStockPad = false
                Runtime.Stats.Phase = "Trading Yield"
                Runtime.Stats.SquishySummary = string.format("Squishy: Yielding for Trade (L%d)", ST.LastLevel or 1)
                task.wait(0.5)
            elseif not StepEnsureInstance() then
                task.wait(0.5)
            else
                local plot, plotModel = GetLocalPlot()
                if not plot then
                    task.wait(0.4)
                else
                    local lvl = GetStoreLevel(plot)
                    local coins = GetCurrency(ST.COIN_ID)
                    local booth = ReadBoothSnapshot(plot)
                    if ST.PrevBoothOccupied ~= nil and booth.occupied ~= ST.PrevBoothOccupied then
                        InvalidateBoxCache()
                    end
                    ST.PrevBoothOccupied = booth.occupied
                    local totals, byTier = ReadBoxInventory(false)
                    local demand = GetDemandSnapshot(plot)

                    StepAutoFarm(plot, plotModel)
                    if StepLevelUp(plot, lvl, coins) then
                        lvl = GetStoreLevel(plot)
                        coins = GetCurrency(ST.COIN_ID)
                    end

                    local lockMap
                    totals, lockMap = StepCombineAndLocks(plot, totals, byTier, booth, demand)
                    StepStockBooth(plot, plotModel, totals, lockMap, booth, demand)

                    coins = StepUpgrades(lvl, coins)
                    coins = StepDecorMerchant(plot, lvl, coins)
                    StepEquipDecor(plot)
                    StepBoosts()
                    StepOpenGifts()
                    StepEventPass()
                    StepProgressionAndBuffs()

                    local phase = (os.clock() <= ST.HoldStockUntil) and "Stocking" or "Farming"
                    UpdateOverlayStats(plot, lvl, coins, booth, demand, phase)
                    task.wait(0.45)
                end
            end
        end
        SetCustomOrbCollectorState(false)
        FlushCombineLogs(true)
    end

    if not ST.EventModuleRegistered and Runtime then
        ST.EventModuleRegistered = true
        if Runtime.RegisterEventModule then
            Runtime.RegisterEventModule("SquishyTrading", RunSquishyLoop)
        else
            Runtime.EventModules = Runtime.EventModules or {}
            Runtime.EventModules["SquishyTrading"] = RunSquishyLoop
        end
    end
end

-- === MODULE: 99_entrypoint.lua ===
-- ============================================================================
-- 13. MAIN CORE LOOPS & EXTENSIBLE MODULE REGISTRY
-- ============================================================================
Runtime.EventModules = Runtime.EventModules or {}

function Runtime.RegisterEventModule(name, startFn)
    if type(name) ~= "string" or name == "" or type(startFn) ~= "function" then return false end
    Runtime.EventModules[name] = startFn
    return true
end

local function StartLoops()
    Runtime.Helpers.EnsureItemsUpdateHook()

    -- Live Config Bridge (polls oc_bridge/script_config.json without restarting tabs)
    task.spawn(Runtime.Bridge.RunLoop)

    -- Shared PS99 Core Maintenance Loop (Fruits, Pet Speed Buff, Map Optimizer, Egg Anim Suppress, FPS Cap)
    task.spawn(function()
        Log("INFO", "PS99 Core maintenance loop started.")
        local lastFpsCheckAt = 0
        local lastPetSpeedCheckAt = 0
        local lastEggCheckAt = 0
        if Workspace and Workspace.GetAttributeChangedSignal then
            BindConn(Workspace:GetAttributeChangedSignal("GlobalInstantHatch"), function()
                if IsRunning() and Config.SuppressEggAnimation ~= false then
                    pcall(SuppressEggAnimation)
                end
            end)
        end
        while IsBridgeRunning() do
            if IsRunning() then
                if Runtime.Stats.Phase == "Initializing" or Runtime.Stats.Phase == "Paused (Live Config)" then
                    Runtime.Stats.Phase = "PS99 Core Active"
                end
                pcall(Runtime.Helpers.StepConsumeFruits)
                if Config.OptimizeMap then
                    pcall(StepMapOptimizer)
                end
                local now = os.clock()
                if (now - lastEggCheckAt) >= 3.0 then
                    lastEggCheckAt = now
                    if Config.SuppressEggAnimation ~= false then
                        pcall(SuppressEggAnimation)
                    end
                end
                if (now - lastPetSpeedCheckAt) >= 10.0 then
                    lastPetSpeedCheckAt = now
                    pcall(StepPetSpeedBuff)
                end
                if (now - lastFpsCheckAt) >= 10.0 then
                    lastFpsCheckAt = now
                    if Runtime.Helpers.MaintainFpsCap then
                        pcall(Runtime.Helpers.MaintainFpsCap)
                    end
                    if Config.ShowKaitunUI ~= false and (not Runtime.Cache.KaitunGui or not Runtime.Cache.KaitunGui.Parent) then
                        pcall(InitKaitunDashboard)
                    end
                end
            else
                Runtime.Stats.Phase = "Paused (Live Config)"
            end
            task.wait(1.5)
        end
    end)

    -- Pet Drop Discord Webhook Watcher (Huge / Titanic / Gargantuan)
    task.spawn(Runtime.Webhook.RunLoop)

    -- Auto Mail Sender (Whitelist + Live Fee + Tradable/Lock/Equip Guard)
    task.spawn(Runtime.Mail.RunLoop)

    -- Gold / Rainbow Pet Craft Loop (dirty-flagged, high-RAP Box 5 protected)
    if Runtime.Craft and type(Runtime.Craft.RunLoop) == "function" then
        task.spawn(Runtime.Craft.RunLoop)
    end

    -- Launch any dynamically registered seasonal/custom event modules
    for modName, startFn in pairs(Runtime.EventModules) do
        task.spawn(function()
            Log("INFO", "Starting registered event module: %s", tostring(modName))
            local ok, err = pcall(startFn)
            if not ok then
                Log("WARN", "Event module %s error: %s", tostring(modName), tostring(err))
            end
        end)
    end
end

-- ============================================================================
-- 14. ENTRYPOINT
-- ============================================================================
if Runtime.Bridge and Runtime.Bridge.SyncOnce then
    pcall(Runtime.Bridge.SyncOnce, true)
end
if Runtime.Helpers and Runtime.Helpers.EnsureCriticalModules then
    Runtime.Helpers.EnsureCriticalModules()
end
if WaitReady() and IsBridgeRunning() then
    SetupAntiAfk()
    DisableNativeAutoFarmOnce()
    StepPetSpeedBuff()
    Runtime.Helpers.EnsureItemsUpdateHook()
    if Config.ShowKaitunUI ~= false then
        InitKaitunDashboard()
    else
        Set3dRenderingSafe(true)
    end
    SetupMapOptimizer()
    if Config.SuppressEggAnimation ~= false then
        SuppressEggAnimation()
    end
    local initEnv = Runtime.Helpers.DetectMobileAntiAfk()
    Log("INFO", "PS99 Modular Core initialized (Enabled=%s, Fruits=%s, SkipEggAnim=%s, PetSpeed=%sx, LowRamMode=%s, Mobile=%s, FPSCap=%s, Webhook=%s, AutoMail=%s).",
        tostring(Config.Enabled == true),
        tostring(Config.AutoConsumeFruits ~= false),
        tostring(Config.SuppressEggAnimation ~= false),
        tostring(Config.AutoBuffPetSpeed and Config.PetSpeedMultiplier or 1),
        tostring(Config.LowRamMode == true),
        tostring(initEnv and initEnv.isMobile == true),
        tostring(Runtime.Cache.ActiveFpsCap or "uncapped"),
        tostring(Config.WebhookEnabled == true),
        tostring(Config.AutoMail == true)
    )
    StartLoops()
end
