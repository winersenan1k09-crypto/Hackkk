--[[
    Duckk Hub — Pet Simulator 99 Kaitun Engine (Update 104: Squishy Trading! / MysteryStore)
    Architecture: Shared Core Head & Tail + Custom Duckk Max-Profit Event Engine (by c4)
]]

-- ============================================================================
-- 0. USER CONFIGURATION (Set getgenv().Config before loadstring, or edit here)
-- ============================================================================
getgenv().Config = getgenv().Config or {
    FPSCap = 60,
    CPUSaver = true,
    Enchants = {},
    AutoOpen = {
        "Charm Stone", "Large Gift Bag", "Gift Bag", "Potion Bundle",
        "Enchant Bundle", "Toy Bundle", "Fruit Bundle", "Flag Bundle",
        "Large Enchant Bundle", "Large Potion Bundle", "Mini Chest",
    },
    Potions = { "Diamonds", "Damage", "Treasure Hunter", "Lucky", "Walkspeed", "Coins", "The Cocktail" },
    -- Economic Rule: ONLY consume Customer Rarity Boost Tier 1 (~130k); hold Tier 2 (1.64M) & Box Drops Boost I/II (1.26M-4.19M) to sell/mail!
    AutoBoosts = {
        ["Customer Rarity Boost"] = { Tier1 = true, Tier2 = false },
        ["Box Drops Boost"] = false,
    },
    MysteryStore = {
        Strategy = "TITANIC_HUGE_FAST",    -- "TITANIC_HUGE_FAST" (2.3x Titanic + 3.3x Huge + Fastest Rush) | "CELEBRITY_BOX5_FIRST" | "MAX_HUGE"
        Box4PrimaryCap = 8,                -- Hold up to 8x Box 4 for Big Spenders & Celebrities (2.3x higher Titanic/Box1 than Box 5!)
        TargetBox5Buffer = 4,              -- Used by CELEBRITY_BOX5_FIRST (or overflow cap 2 in TITANIC_HUGE_FAST)
        Box4OverflowKeep = 2,              -- Keep 2x Box 4 in CELEBRITY_BOX5_FIRST
        MinBox5BeforeBox4 = 1,             -- Used by CELEBRITY_BOX5_FIRST
        FirstBox5PowerSpike = true,        -- Rush 1x Box 5 first until BestStatPetDmg >= 1500 (50% chance for 1500-6000 dmg anchor!)
        OrderReserveEnable = true,         -- Keep 1x Box2 + 2x Box3 reserve to instant-win 1st Place Celebrity Order (<0.5s)
        AutoClaimPass = true,              -- Auto claim Fall Season Pass (Huge Dumpling Bear)
        AutoBuyDecorMerchant = true,       -- Snipe Mythical/Legendary/Epic Decor every 10m restock
        AutoPlaceDecor = true,             -- Auto equip strongest Decor onto all unlocked Plinths (up to +300% cap)
        AutoCombine = true,                -- Instant 5->1 Box combiner
        AutoUnstockLeak = true,            -- Recall unwanted lower boxes off Booth safely (never dropping Booth to 0)
        AutoPivotOnSoldOut = false,        -- Pivot to MAX_HUGE if Titanic+Garg sold out
        ProtectStatPetsFromCraft = true,   -- Prevent -30% to -51% RAP loss from fusing Box 5 stat pets into Gold/Rainbow
    },
    Upgrades = {
        ["MysteryStoreBoxDrops"] = 99,
        ["MysteryStoreCustomerFlow"] = 99,
        ["MysteryStoreBoothSlots"] = 99,
        ["MysteryStorePadSpeed"] = 99,
        ["MysteryStoreCoinYield"] = 99,
    },
    Lootbox = { "Squishy Gift" },
    AutoMail = {
        Enable = false,
        User = { "" },
        Items = {
            ["Gargantuan Pets"] = { Class = "Pet", Amount = "Max" },
            ["Titanic Pets"] = { Class = "Pet", Amount = "Max" },
            ["Huge Pets"] = { Class = "Pet", Amount = "Max" },
            ["Crystal Dumpling Monkey"] = { Class = "Pet", Amount = "Max" },
            ["Bead Jelly Agony"] = { Class = "Pet", Amount = "Max" },
            ["Bead Jelly Shark"] = { Class = "Pet", Amount = "Max" },
            ["Box Drops Boost"] = { Class = "Consumable", Amount = "Max" },
            ["Customer Rarity Boost 2"] = { Class = "Consumable", Tier = 2, Amount = "Max" },
            -- ["Diamonds"] = { Class = "Currency", Amount = "Max", MinAmount = 5000000, Keep = 500000 },
        },
    },
    Webhook = {
        Enable = true,
        HugeWebhookURL = "",
        TitanicWebhookURL = "",
        GargantuanWebhookURL = "",
        DiscordID = "",
    },
}

-- ============================================================================
-- 1. RE-EXECUTION TEARDOWN GUARD
-- ============================================================================
local GEN_KEY = "_DuckkKaitun"
local EPOCH_KEY = "_DuckkKaitun_Epoch"
local MyEpoch = (tonumber(getgenv()[EPOCH_KEY]) or 0) + 1
getgenv()[EPOCH_KEY] = MyEpoch

for _, k in ipairs({ "_DuckkKaitun", "_MysteryStoreKaitun", "_PumpkinTycoonKaitun", "_PS99KaitunCore" }) do
    local prevEnv = getgenv()[k]
    if type(prevEnv) == "table" then
        prevEnv.Running = false
        if type(prevEnv.Teardown) == "function" then
            pcall(prevEnv.Teardown)
        end
        getgenv()[k] = nil
    end
end

-- Sweep any orphan pre-epoch Runtime tables left by overlapping executions via native C++ filtergc
pcall(function()
    local g = getfenv() :: any
    if type(g.filtergc) == "function" then
        local matches = g.filtergc("table", { Keys = { "Running", "Token", "Teardown", "Stats" } }, false)
        if type(matches) == "table" then
            for _, obj in ipairs(matches) do
                if type(obj) == "table" and rawget(obj, "Running") == true then
                    obj.Running = false
                    if type(rawget(obj, "Teardown")) == "function" then
                        pcall(obj.Teardown)
                    end
                end
            end
        end
    end
end)
if getgenv()[EPOCH_KEY] ~= MyEpoch then return end
task.wait(0.08)
if getgenv()[EPOCH_KEY] ~= MyEpoch then return end

-- ============================================================================
-- 1B. INTERNAL DEFAULT CONFIGURATION (All keys can be overridden via getgenv().Config)
-- ============================================================================
local DEFAULT_CONFIG = {
    Enabled = true,
    Debug = "auto",

    -- Instance & Onboarding
    AutoJoin = true,
    AutoTutorial = true,

    -- Anti-AFK (Roblox 20m + PS99 Idle Tracking)
    AntiAFK = true,
    AntiAfkMode = "auto",
    AntiAFKRoblox = true,
    AntiAFKRobloxPulseInterval = 45,
    AntiAFKP99 = true,
    AntiAFKP99PulseInterval = 6.5,
    BlockNativeMoveServer = true,
    SpoofIdleFocusTrue = true,

    -- MysteryStore Progression & Economic Strategy (Update 104)
    AutoBuyLevels = true,
    AutoUpgrades = true,
    Strategy = "TITANIC_HUGE_FAST",
    Box4PrimaryCap = 8,
    TargetBox5Buffer = 4,
    TitanicFirstBox5Buffer = 2,
    Box4OverflowKeep = 2,
    MinBox5BeforeBox4 = 1,
    FirstBox5PowerSpike = true,
    OrderReserveEnable = true,
    AutoCombine = true,
    AutoStockBooth = true,
    AutoUnstockLeak = true,
    AutoCelebrityOrder = true,
    AutoStoreRush = true,
    AutoPivotOnSoldOut = false,
    AutoBuyDecorMerchant = true,
    AutoPlaceDecor = true,
    DecorReserveCoins = true,
    AutoEquipBestPets = true,

    -- Farm & Combat Speed (Stand-Still Fast Farm + 0ms Server Pet Join + 30Hz Full-Zone Tap + SuperMagnet)
    AutoFarm = true,
    StandStillFastFarm = true,
    PrimaryBreakZoneAnchor = true,
    AutoTap = true,
    TapMaxRange = 125,
    AutoPetFocus = true,
    InstantPetBulkJoin = true,
    AutoSpreadZoneBreakables = true,
    AutoTeleportToTarget = true,
    AutoBuffPetSpeed = true,
    PetSpeedMultiplier = 9999,
    AutoCollectOrbs = true,
    AutoConsumeToys = true,
    AutoZoneFlags = true,
    AutoZoneSprinklers = true,
    AutoUltimates = true,
    TapInterval = 0.06,
    FarmLoopInterval = 0.05,
    OrbSweepInterval = 0.12,

    -- Boosts, Fruits, Squishy Gifts & Fall Season Pass
    AutoConsumeBoosts = true,
    BoostRequireSetup = true,
    AllowedConsumableBoosts = {
        ["Customer Rarity Boost"] = { Tier1 = true, Tier2 = false },
        ["Box Drops Boost"]       = { Tier1 = false, Tier2 = false },
    },

    AutoConsumeFruits = true,
    FruitTargetStack = 20,
    FruitMinRefillMissing = 4,
    FruitConsumeCooldownSec = 6,
    AllowedFruits = {
        Rainbow = true,
        Banana = true,
        Orange = true,
        Pineapple = true,
        Apple = true,
    },

    AutoOpenGifts = true,
    GiftBatchAmount = 8,
    AutoEventPass = true,
    AutoClaimForeverPackFree = true,
    AutoClaimFreePlaytimeGifts = true,
    AutoRankAndPetSlots = true,
    AutoDropBreakZoneItems = true,
    AutoBestEnchantsWhenEmpty = true,

    -- Pet Crafting (Smart Mode: crafts Tier 1-8 freely & protects Box 5 RAP unless forging 1 stronger Anchor)
    AutoMakeGold = true,
    AutoMakeRainbow = true,
    ProtectStatPetsFromCraft = true,
    CraftProtectShiny = true,
    CraftProtectLocked = true,
    CraftProtectEquipped = true,

    -- Map & Render Optimization
    UltraLowRAM = "auto",
    FPSCap = 0,
    MobileFPSCap3dOff = 15,
    MobileFPSCap3dOn = 25,
    ClearTerrainVoxels = "auto",
    OptimizeMap = true,
    StripWorldClutter = true,
    HideIslandVisuals = true,
    HideEntityVisuals = true,
    OptimizeLightingAndEffects = true,
    SafeFloorEnabled = true,
    OptimizeScanInterval = 15.0,

    -- Dashboard UI
    ShowKaitunUI = true,

    -- Discord Pet Drop Webhook (Huge / Titanic / Gargantuan)
    WebhookEnabled = true,
    WebhookUrl = "",
    WebhookCategories = {
        Huge = true,
        Titanic = true,
        Gargantuan = true,
    },
    WebhookPollInterval = 1.0,

    -- Auto Mail (Continuous via EF_Relay + Tier-Aware + Best Stat Damage Anchor Protection)
    AutoMail = false,
    MailUsernames = {},
    MailItems = {},
    MailKeepBestStatPet = true,
    MailMinDiamondsReserve = 100000,
    MailMaxFee = 0,
    MailMessage = "",
    MailSendDelay = 2.2,
    MailScanInterval = 10.0,
    MailSkipLocked = true,
    MailSkipEquippedPets = false,
    MailRoundRobin = false,
    MailWebhookEnabled = false,
    MailWebhookUrl = "",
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
    local userSet = {
        ShowKaitunUI = (userConfig.ShowKaitunUI ~= nil or userConfig.CPUSaver ~= nil),
        FarmLoopInterval = userConfig.FarmLoopInterval ~= nil,
        TapInterval = userConfig.TapInterval ~= nil,
        WebhookPollInterval = userConfig.WebhookPollInterval ~= nil,
        OptimizeScanInterval = userConfig.OptimizeScanInterval ~= nil,
    }

    if userConfig.CPUSaver ~= nil then
        if userConfig.ShowKaitunUI == nil then
            Config.ShowKaitunUI = (userConfig.CPUSaver == true)
        end
        if userConfig.OptimizeMap == nil then
            Config.OptimizeMap = (userConfig.CPUSaver == true)
        end
    end
    if type(userConfig.FPSCap) == "number" then
        Config.FPSCap = userConfig.FPSCap
    end
    if type(userConfig.Enchants) == "table" then
        Config.Enchants = userConfig.Enchants
    end
    if type(userConfig.AutoOpen) == "table" then
        Config.AutoOpen = userConfig.AutoOpen
    end
    if type(userConfig.Potions) == "table" then
        Config.Potions = userConfig.Potions
    end
    if type(userConfig.AutoBoosts) == "table" then
        local boostMap = {
            ["Customer Rarity Boost"] = { Tier1 = false, Tier2 = false },
            ["Box Drops Boost"] = { Tier1 = false, Tier2 = false },
        }
        local anyBoost = false
        for k, v in pairs(userConfig.AutoBoosts) do
            if type(k) == "number" and type(v) == "string" and v ~= "" then
                if v == "Customer Rarity Boost" then
                    -- Default safe economic tier if passed as plain string
                    boostMap[v] = { Tier1 = true, Tier2 = false }
                elseif v == "Customer Rarity Boost 1" or v == "Customer Rarity Boost I" then
                    boostMap["Customer Rarity Boost"] = { Tier1 = true, Tier2 = false }
                elseif v == "Customer Rarity Boost 2" or v == "Customer Rarity Boost II" then
                    boostMap["Customer Rarity Boost"] = { Tier1 = true, Tier2 = true }
                else
                    boostMap[v] = { Tier1 = true, Tier2 = true }
                end
                anyBoost = true
            elseif type(k) == "string" then
                if v == false then
                    boostMap[k] = { Tier1 = false, Tier2 = false }
                elseif type(v) == "table" then
                    boostMap[k] = v
                    if v.Tier1 == true or v.Tier2 == true or v[1] == true or v[2] == true then
                        anyBoost = true
                    end
                elseif v == true then
                    boostMap[k] = { Tier1 = true, Tier2 = true }
                    anyBoost = true
                end
            end
        end
        if userConfig.AutoConsumeBoosts == nil then
            Config.AutoConsumeBoosts = anyBoost
        end
        if userConfig.AllowedConsumableBoosts == nil then
            Config.AllowedConsumableBoosts = boostMap
        end
    end

    if type(userConfig.MysteryStore) == "table" then
        local ms = userConfig.MysteryStore
        if type(ms.Strategy) == "string" and ms.Strategy ~= "" then
            Config.Strategy = string.upper(ms.Strategy)
        end
        if ms.Box4PrimaryCap ~= nil then Config.Box4PrimaryCap = math.max(1, math.floor(tonumber(ms.Box4PrimaryCap) or 8)) end
        if ms.TargetBox5Buffer ~= nil then Config.TargetBox5Buffer = math.max(0, math.floor(tonumber(ms.TargetBox5Buffer) or 4)) end
        if ms.Box4OverflowKeep ~= nil then Config.Box4OverflowKeep = math.max(0, math.floor(tonumber(ms.Box4OverflowKeep) or 2)) end
        if ms.MinBox5BeforeBox4 ~= nil then Config.MinBox5BeforeBox4 = math.max(0, math.floor(tonumber(ms.MinBox5BeforeBox4) or 1)) end
        if ms.FirstBox5PowerSpike ~= nil then Config.FirstBox5PowerSpike = (ms.FirstBox5PowerSpike ~= false) end
        if ms.OrderReserveEnable ~= nil then Config.OrderReserveEnable = (ms.OrderReserveEnable ~= false) end
        if ms.AutoClaimPass ~= nil then Config.AutoEventPass = (ms.AutoClaimPass == true) end
        if ms.AutoBuyDecorMerchant ~= nil then Config.AutoBuyDecorMerchant = (ms.AutoBuyDecorMerchant == true) end
        if ms.AutoPlaceDecor ~= nil then Config.AutoPlaceDecor = (ms.AutoPlaceDecor == true) end
        if ms.AutoCombine ~= nil then Config.AutoCombine = (ms.AutoCombine == true) end
        if ms.AutoStockBooth ~= nil then Config.AutoStockBooth = (ms.AutoStockBooth == true) end
        if ms.AutoUnstockLeak ~= nil then Config.AutoUnstockLeak = (ms.AutoUnstockLeak == true) end
        if ms.AutoPivotOnSoldOut ~= nil then Config.AutoPivotOnSoldOut = (ms.AutoPivotOnSoldOut == true) end
        if ms.ProtectStatPetsFromCraft ~= nil then
            Config.ProtectStatPetsFromCraft = (ms.ProtectStatPetsFromCraft == true)
        end
    elseif type(userConfig.PumpkinTycoon) == "table" then
        local pt = userConfig.PumpkinTycoon
        if pt.AutoClaimPass ~= nil then Config.AutoEventPass = (pt.AutoClaimPass == true) end
        if pt.AutoBuyMerchant ~= nil then Config.AutoBuyDecorMerchant = (pt.AutoBuyMerchant == true) end
    end

    if type(userConfig.Upgrades) == "table" then
        local maxTiers = {}
        local anyUpgrade = false
        local hasMsUpgrade = false
        for rawKey, maxVal in pairs(userConfig.Upgrades) do
            local cap = math.max(0, math.floor(tonumber(maxVal) or 0))
            local keyStr = tostring(rawKey)
            if string.sub(keyStr, 1, 12) == "MysteryStore" then
                hasMsUpgrade = true
                local cleanKey = keyStr:gsub("^MysteryStore", "")
                maxTiers[cleanKey] = cap
                maxTiers[keyStr] = cap
                if cap > 0 then anyUpgrade = true end
            elseif not string.find(keyStr, "^PumpkinTycoon") then
                maxTiers[keyStr] = cap
                maxTiers["MysteryStore" .. keyStr] = cap
                hasMsUpgrade = true
                if cap > 0 then anyUpgrade = true end
            end
        end
        if hasMsUpgrade then
            Config.UpgradeMaxTiers = maxTiers
            if userConfig.AutoUpgrades == nil then
                Config.AutoUpgrades = anyUpgrade
            end
        end
    end

    if type(userConfig.Lootbox) == "table" then
        Config.Lootbox = userConfig.Lootbox
        if userConfig.AutoOpenGifts == nil then
            Config.AutoOpenGifts = next(userConfig.Lootbox) ~= nil
        end
    end
    if type(userConfig.AutoMail) == "table" then
        local am = userConfig.AutoMail
        Config.AutoMail = (am.Enable == true)
        if am.User ~= nil then
            Config.MailUsernames = am.User
        elseif am.Users ~= nil then
            Config.MailUsernames = am.Users
        end
        if type(am.Items) == "table" then
            Config.MailItems = am.Items
        end
        if am.KeepBestStatPet ~= nil then
            Config.MailKeepBestStatPet = (am.KeepBestStatPet ~= false)
        end
    end
    if type(userConfig.Webhook) == "table" then
        local wh = userConfig.Webhook
        Config.WebhookEnabled = (wh.Enable ~= false)
        Config.HugeWebhookURL = tostring(wh.HugeWebhookURL or "")
        Config.TitanicWebhookURL = tostring(wh.TitanicWebhookURL or "")
        Config.GargantuanWebhookURL = tostring(wh.GargantuanWebhookURL or "")
        Config.DiscordID = tostring(wh.DiscordID or "")
        if (Config.WebhookUrl == nil or Config.WebhookUrl == "") and Config.HugeWebhookURL ~= "" then
            Config.WebhookUrl = Config.HugeWebhookURL
        end
    end

    ApplyConfigDefaults(Config, userConfig)
    ApplyConfigDefaults(Config, DEFAULT_CONFIG)

    local isMobileEnv = false
    pcall(function()
        local g = getfenv() :: any
        local deltaTbl = g.Delta
        if type(deltaTbl) == "table" then
            if type(deltaTbl.is_android) == "function" then
                local okA, resA = pcall(deltaTbl.is_android)
                if okA and resA == true then isMobileEnv = true end
            end
            if not isMobileEnv and type(deltaTbl.is_ios) == "function" then
                local okI, resI = pcall(deltaTbl.is_ios)
                if okI and resI == true then isMobileEnv = true end
            end
            if not isMobileEnv and type(deltaTbl.get_platform) == "function" then
                local okP, platStr = pcall(deltaTbl.get_platform)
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
    if type(Config.ClearTerrainVoxels) == "string" then
        Config.ClearTerrainVoxels = (string.lower(Config.ClearTerrainVoxels) == "auto") and (not isMobileEnv) or (string.lower(Config.ClearTerrainVoxels) == "true")
    else
        Config.ClearTerrainVoxels = (Config.ClearTerrainVoxels == true)
    end

    if Config.UltraLowRAM then
        if not userSet.ShowKaitunUI then
            Config.ShowKaitunUI = true
        end
        if not userSet.FarmLoopInterval then
            Config.FarmLoopInterval = math.max(tonumber(Config.FarmLoopInterval) or 0.10, 0.18)
        end
        if not userSet.TapInterval then
            Config.TapInterval = math.max(tonumber(Config.TapInterval) or 0.065, 0.085)
        end
        if not userSet.WebhookPollInterval then
            Config.WebhookPollInterval = math.max(tonumber(Config.WebhookPollInterval) or 1.0, 3.0)
        end
        if not userSet.OptimizeScanInterval then
            Config.OptimizeScanInterval = math.max(tonumber(Config.OptimizeScanInterval) or 15.0, 20.0)
        end
    end
end
if not Config.Enabled then return end

-- ============================================================================
-- 2. SERVICES & RUNTIME STATE
-- ============================================================================
if not game:IsLoaded() then
    pcall(function()
        game.Loaded:Wait()
    end)
end
while Config.Enabled and not game:IsLoaded() do
    task.wait(0.1)
end
if not Config.Enabled then return end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local VirtualInputManager: any = nil
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
while Config.Enabled and not LocalPlayer do
    task.wait(0.1)
    LocalPlayer = Players.LocalPlayer
end
if not Config.Enabled then return end

local SessionToken = HttpService:GenerateGUID(false)
local Connections = {}

local Runtime = {
    Token = SessionToken,
    Running = true,
    Stats = {
        StartTime = os.time(),
        Phase = "Initializing",
        EffectiveStrategy = tostring(Config.Strategy or "CELEBRITY_BOX5_FIRST"),
        Coins = 0,
        CoinsPerSec = 0,
        StoreLevel = 1,
        MaxStoreLevel = 5,
        TotalSales = 0,
        BoothCount = 0,
        BoothMax = 6,
        BoxCounts = { 0, 0, 0, 0, 0 },
        BoothBoxCounts = { 0, 0, 0, 0, 0 },
        BoxesCombined = 0,
        BoxesRecalled = 0,
        DecorPlacedCount = 0,
        DecorMaxPlinths = 4,
        DecorRarityPct = 0,
        DecorBought = 0,
        CustomerRarityPct = 0,
        GiftsOpened = 0,
        PassClaimed = 0,
        SalesRank = nil,
        SalesScore = 0,
        ActiveTargetUid = nil,
        ActiveTargetDesc = "None",
        StandingOnStockPad = false,
        BestStatPetDmg = 1,
        BestStatPetId = "None",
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
    },
    Cache = {
        IslandBox = nil,
        IslandBoxAt = 0,
        TrackedCoinsSpent = 0,
        CoinRateSamples = {},
        LastCoinRateSampleAt = 0,
        LastGrossCoins = nil,
        CumulativeCoinsEarned = 0,
        LastEquipBestAt = 0,
        BoostConsumeCooldown = {},
        FruitConsumeCooldown = {},
        FruitRejectBackoff = {},
        PotionConsumeCooldown = {},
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
        SafeFloorPart = nil,
        MapOptimizerInitialized = false,
        MapClutterClearedInEvent = false,
        Is3dRenderingEnabled = (Config.ShowKaitunUI == false),
        PrevFpsCap = nil,
        PrevTargetFramerate = nil,
        ActiveFpsCap = nil,
        PrevNotificationsGuiEnabled = nil,
        PrevEggOpenGuiEnabled = nil,
        EggOpenGuiConnBound = false,
        LowRamGuiWatched = nil,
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
        PlotSavePlot = nil,
        PlotSaveEntries = {},
        PlotSaveConnsBound = {},
        TargetsBufA = {},
        TapTargets = nil,
        ActiveTargetCopy = {},
        CachedOrbRemote = nil,
        OrbsCreateConnBound = false,
        ItemsUpdateConnBound = false,
        MerchantUpdateConnBound = false,
        DecorMerchantOfferCache = nil,
        DecorMerchantSenvRef = nil,
        DecorMerchantGcScanned = false,
        LastDecorBuyAt = 0,
        LastDecorBuyFailAt = 0,
        LastDecorPlaceAt = 0,
        TutorialDonePlot = nil,
        AllUpgradesMaxed = false,
        AllUpgradesMaxedAt = 0,
        GiftBagDirty = true,
        WebhookInvDirty = true,
        WebhookLastSnapshot = nil,
        WebhookLastContainer = nil,
        WebhookLastInvRef = nil,
        WebhookLastReadAt = 0,
        WebhookLastActivitySig = nil,
        LastJoinAttemptAt = 0,
        LastTutorialInvokeAt = 0,
        LastLevelStepAt = 0,
        LastUpgradesStepAt = 0,
        LastBoostsStepAt = 0,
        LastFruitsStepAt = 0,
        LastGiftAttemptAt = 0,
        LastAutoOpenItemsAt = 0,
        LastPotionsStepAt = 0,
        LastEnchantsStepAt = 0,
        LastPassCheckAt = 0,
        LastCombineStepAt = 0,
        LastLockSyncAt = 0,
        LastRecallAt = 0,
        LastCraftCheckAt = 0,
        CombineNeedsPad = false,
        UpgradeNeedsPad = false,
        LevelNeedsPad = false,
        WantStandOnStockPad = false,
        StockPadTargetPos = nil,
        WarnThrottle = {},
        MoveLockUntil = 0,
        MachineSessionDepth = 0,
        LastTeleportAt = 0,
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
    },
    Helpers = {},
}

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
        local g = getfenv() :: any
        local deltaTbl = g.Delta
        if type(deltaTbl) == "table" then
            if type(deltaTbl.is_android) == "function" then
                local okA, resA = pcall(deltaTbl.is_android)
                if okA and resA == true then isDeltaMobile = true end
            end
            if not isDeltaMobile and type(deltaTbl.is_ios) == "function" then
                local okI, resI = pcall(deltaTbl.is_ios)
                if okI and resI == true then isDeltaMobile = true end
            end
            if not isDeltaMobile and type(deltaTbl.get_platform) == "function" then
                local okP, platStr = pcall(deltaTbl.get_platform)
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

function Runtime.Helpers.ApplyFpsCap(targetFps)
    local cap = tonumber(targetFps)
    if not cap or cap <= 0 then return false end
    cap = math.clamp(math.floor(cap + 0.5), 5, 240)
    if Runtime.Cache.ActiveFpsCap == cap then return true end
    local genv = (type(getgenv) == "function" and getgenv()) or _G
    if Runtime.Cache.PrevFpsCap == nil then
        local getCapFn = genv.getfpscap or genv.get_fps_cap or (getfenv() :: any).getfpscap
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
        local ugs = userSettings and (userSettings:GetService("UserGameSettings") :: any)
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
        Runtime.Helpers.ApplyFpsCap(explicitCap)
        return
    end
    local envInfo = Runtime.Helpers.DetectMobileAntiAfk()
    if envInfo and envInfo.isMobile then
        local mobileCap = is3dOn
            and (tonumber(Config.MobileFPSCap3dOn) or 25)
            or (tonumber(Config.MobileFPSCap3dOff) or 15)
        if mobileCap > 0 then
            Runtime.Helpers.ApplyFpsCap(mobileCap)
        end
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
            local ugs = userSettings and (userSettings:GetService("UserGameSettings") :: any)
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
    Set3dRenderingSafe(true)
    if Runtime.Helpers and Runtime.Helpers.RestoreFpsCap then
        Runtime.Helpers.RestoreFpsCap()
    end
end

local function IsRunning()
    return Runtime.Running and Config.Enabled and Runtime.Token == SessionToken and getgenv()[EPOCH_KEY] == MyEpoch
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
end
getgenv()[GEN_KEY] = Runtime

local function Log(level, fmt, ...)
    if level == "DEBUG" and not Config.Debug then return end
    local ok, text = pcall(string.format, fmt, ...)
    print(string.format("[DuckkKaitun][%s] %s", level, ok and text or tostring(fmt)))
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
-- 3. MODULE RESOLUTION (AUTOEXEC BOOT WAIT + SAVED THREAD IDENTITY)
-- ============================================================================
local function requireModule(inst: Instance): any
    return (require :: any)(inst)
end

local function callWithSavedIdentity(fn: (...any) -> ...any, ...: any): (boolean, ...any)
    local env = getfenv() :: any
    local getId = env.getthreadidentity or env.getidentity or env.getthreadcontext
    local setId = env.setthreadidentity or env.setidentity or env.setthreadcontext
    local oldId = nil
    if type(getId) == "function" then
        local ok, id = pcall(getId)
        if ok then oldId = id end
    end
    local packed = table.pack(pcall(fn, ...))
    if oldId ~= nil and type(setId) == "function" then
        pcall(setId, oldId)
    end
    return table.unpack(packed, 1, packed.n)
end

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
    local okReq, saveMod = pcall(requireModule, saveInst)
    if not okReq or type(saveMod) ~= "table" or type(saveMod.Get) ~= "function" then return false, "SaveApi" end
    local okData, saveData = callWithSavedIdentity(saveMod.Get)
    if not okData or type(saveData) ~= "table" then return false, "SaveData" end
    return true, "Ready"
end

local function WaitBootReady()
    local startAt = os.clock()
    local lastLogAt = 0
    local didWait = false

    while IsRunning() do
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

local function SafeRequire(parent: Instance?, ...: string): any
    local cur: Instance? = parent
    for _, childName in ipairs({ ... }) do
        if not cur then return nil end
        cur = cur:FindFirstChild(childName) or cur:WaitForChild(childName, 8)
    end
    if not cur then return nil end
    local ok, mod = pcall(requireModule, cur)
    return ok and mod or nil
end

local function SafeRequireFast(parent: Instance?, ...: string): any
    local cur: Instance? = parent
    for _, childName in ipairs({ ... }) do
        if not cur then return nil end
        cur = cur:FindFirstChild(childName)
    end
    if not cur then return nil end
    local ok, mod = pcall(requireModule, cur)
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
    BuffCmds = SafeRequireFast(Library, "Client", "BuffCmds"),
    FlexibleFlagCmds = SafeRequireFast(Library, "Client", "FlexibleFlagCmds"),
    UltimateCmds = SafeRequireFast(Library, "Client", "UltimateCmds"),
    FruitCmds = SafeRequire(Library, "Client", "FruitCmds"),
    PotionCmds = SafeRequire(Library, "Client", "PotionCmds"),
    EnchantCmds = SafeRequire(Library, "Client", "EnchantCmds"),
    LootboxCmds = SafeRequire(Library, "Client", "LootboxCmds"),
    PresentCmds = SafeRequire(Library, "Client", "PresentCmds"),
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
    EventUpgradeCmds = SafeRequire(Library, "Client", "EventUpgradeCmds"),
    InventoryCmds = SafeRequire(Library, "Client", "InventoryCmds"),
    GlobalExistCmds = SafeRequire(Library, "Client", "GlobalExistCmds"),
    RAPCmds = SafeRequire(Library, "Client", "RAPCmds"),
    LeaderboardCmds = SafeRequire(Library, "Client", "LeaderboardCmds"),
    Directory = SafeRequire(Library, "Directory"),
    AbstractItem = SafeRequire(Library, "Items", "AbstractItem"),
    PetItem = SafeRequire(Library, "Items", "PetItem"),
    MiscItem = SafeRequire(Library, "Items", "MiscItem"),
    LootboxItem = SafeRequire(Library, "Items", "LootboxItem"),
    PetsTypes = SafeRequire(Library, "Types", "Pets"),
    OrbModule = SafeRequire(Library, "Client", "OrbCmds", "Orb"),
    BalancingConstants = SafeRequire(Library, "Balancing", "Constants"),
    MailboxTypes = SafeRequire(Library, "Types", "Mailbox"),

    -- MysteryStore (Update 104: Squishy Trading!) Types & Utils
    MysteryStore = SafeRequire(Library, "Types", "MysteryStore"),
    BoxesTypes = SafeRequire(Library, "Types", "MysteryStore", "Boxes"),
    ButtonsTypes = SafeRequire(Library, "Types", "MysteryStore", "Buttons"),
    ChaseTypes = SafeRequire(Library, "Types", "MysteryStore", "Chase"),
    DecorTypes = SafeRequire(Library, "Types", "MysteryStore", "Decor"),
    UpgradesTypes = SafeRequire(Library, "Types", "MysteryStore", "Upgrades"),

    MysteryButtonsUtil = SafeRequire(Library, "Util", "MysteryStoreButtons"),
    MysteryUpgradesUtil = SafeRequire(Library, "Util", "MysteryStoreUpgrades"),
    MysteryBoostsUtil = SafeRequire(Library, "Util", "MysteryStoreBoosts"),
    MysteryCombineUtil = SafeRequire(Library, "Util", "MysteryStoreCombine"),
    MysteryDecorUtil = SafeRequire(Library, "Util", "MysteryStoreDecor"),
    MysteryMerchantUtil = SafeRequire(Library, "Util", "MysteryStoreMerchant"),
    MysteryGiftUtil = SafeRequire(Library, "Util", "MysteryStoreGift"),
    MysteryBoardUtil = SafeRequire(Library, "Util", "MysteryStoreBoard"),
    MysteryOddsUtil = SafeRequire(Library, "Util", "MysteryStoreOdds"),
    MysteryOrderUtil = SafeRequire(Library, "Util", "MysteryStoreOrder"),
    MysteryRushUtil = SafeRequire(Library, "Util", "MysteryStoreRush"),
    MysteryRarityUtil = SafeRequire(Library, "Util", "MysteryStoreRarity"),
    MysteryScheduleUtil = SafeRequire(Library, "Util", "MysteryStoreSchedule"),
    MysteryDamageMod = SafeRequire(Library, "Modules", "InstanceDamageModules", "MysteryStore"),

    -- Event Pass (Fall 2026 Season Pass), ForeverPack & Cross-World Recovery
    EventPassTypes = SafeRequire(Library, "Types", "EventPass"),
    EventPassUtil = SafeRequire(Library, "Util", "EventPassUtil"),
    EventPassCmds = SafeRequireFast(Library, "Client", "EventPassCmds"),
    ForeverPacksTypes = SafeRequireFast(Library, "Types", "ForeverPacks"),
    ForeverPackConfig = SafeRequireFast(Library, "Modules", "ForeverPackConfig"),
    TradingPlazaCmds = SafeRequireFast(Library, "Client", "TradingPlazaCmds"),
    WorldsUtil = SafeRequireFast(Library, "Util", "WorldsUtil"),
    PlaceFile = SafeRequireFast(Library, "Modules", "PlaceFile"),
}

local MS_Cmds = SafeRequire(Library, "Client", "MysteryStoreCmds")
local MS_Base = MS_Cmds and SafeRequire(Library, "Client", "MysteryStoreCmds", "Base")
local MS_Booth = MS_Cmds and SafeRequire(Library, "Client", "MysteryStoreCmds", "Booth")
local MS_Pad = MS_Cmds and SafeRequire(Library, "Client", "MysteryStoreCmds", "Pad")
local MS_Panel = MS_Cmds and SafeRequire(Library, "Client", "MysteryStoreCmds", "Panel")

local CRITICAL_MODULE_PATHS: { [string]: { string } } = {
    Network = { "Client", "Network" },
    Save = { "Client", "Save" },
    FFlags = { "Client", "FFlags" },
    Directory = { "Directory" },
    InstancingCmds = { "Client", "InstancingCmds" },
    ClientPlot = { "Client", "PlotCmds", "ClientPlot" },
    PetCmds = { "Client", "PetCmds" },
    PetItem = { "Items", "PetItem" },
    MysteryStore = { "Types", "MysteryStore" },
    BoxesTypes = { "Types", "MysteryStore", "Boxes" },
    UpgradesTypes = { "Types", "MysteryStore", "Upgrades" },
    MysteryButtonsUtil = { "Util", "MysteryStoreButtons" },
    MysteryMerchantUtil = { "Util", "MysteryStoreMerchant" },
}

local function ResolveEventCmdsSubmodules()
    if not MS_Cmds then
        MS_Cmds = SafeRequire(Library, "Client", "MysteryStoreCmds")
    end
    if MS_Cmds and not MS_Base then
        MS_Base = SafeRequire(Library, "Client", "MysteryStoreCmds", "Base")
    end
    if MS_Cmds and not MS_Booth then
        MS_Booth = SafeRequire(Library, "Client", "MysteryStoreCmds", "Booth")
    end
    if MS_Cmds and not MS_Pad then
        MS_Pad = SafeRequire(Library, "Client", "MysteryStoreCmds", "Pad")
    end
    if MS_Cmds and not MS_Panel then
        MS_Panel = SafeRequire(Library, "Client", "MysteryStoreCmds", "Panel")
    end
end

local function WaitForFFlagsLoaded(timeoutSec)
    local ff = Modules.FFlags
    if not ff or type(ff.IsLoaded) ~= "function" then return end
    local deadline = os.clock() + (tonumber(timeoutSec) or 6.0)
    while IsRunning() and os.clock() < deadline do
        local ok, loaded = pcall(ff.IsLoaded)
        if ok and loaded == true then return end
        task.wait(0.15)
    end
end

local function EnsureCriticalModules()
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
    ResolveEventCmdsSubmodules()
    if #missing > 0 then
        table.sort(missing)
        Log("WARN", "Some modules failed to resolve on first pass: %s", table.concat(missing, ", "))
    end
    WaitForFFlagsLoaded(6.0)
end

EnsureCriticalModules()
if not IsRunning() then return end

-- ============================================================================
-- 3B. ANTI-AFK 2-LAYER & PET SPEED 999X HOOK
-- ============================================================================
local NET_FIRE_HOOK_KEY = "_DuckkKaitun_NetFireHookTarget"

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
    local env = getgenv()
    local restoreFn = (getfenv() :: any).restorefunction
    local isHookedFn = (getfenv() :: any).isfunctionhooked
    for _, key in ipairs({ NET_FIRE_HOOK_KEY, "_PumpkinTycoonKaitun_NetFireHookTarget" }) do
        local rec = env[key]
        if type(rec) == "table" then
            rec.enabled = false
            rec.runtime = nil
            rec.token = nil
            rec.config = nil
            rec.log = nil
            local hookedTarget = rec.target or Runtime.Cache.NetFireHookTarget
            if hookedTarget and type(restoreFn) == "function" then
                local shouldRestore = true
                if type(isHookedFn) == "function" then
                    local okH, hooked = pcall(isHookedFn, hookedTarget)
                    shouldRestore = okH and (hooked == true)
                end
                if shouldRestore then
                    pcall(restoreFn, hookedTarget)
                end
            end
            env[key] = nil
        end
    end
    Runtime.Cache.AntiAfkHookActive = false
    Runtime.Cache.NetFireHookTarget = nil
end

function Runtime.Helpers.DisableIdleScriptInstance(idleScript: Instance?)
    if not idleScript or not (idleScript:IsA("LocalScript") or idleScript:IsA("Script")) then return false end
    local ls = idleScript :: BaseScript
    pcall(function()
        ls.Disabled = true
    end)
    pcall(function()
        ls.Enabled = false
    end)
    local isDisabled = false
    local okCheck, resCheck = pcall(function()
        return ls.Disabled == true or ls.Enabled == false
    end)
    if okCheck then
        isDisabled = (resCheck == true)
    end
    if isDisabled then
        if Runtime.Cache.IdleTrackingScript ~= ls then
            Runtime.Cache.IdleTrackingScript = ls
            BindConn(ls:GetPropertyChangedSignal("Enabled"), function()
                if IsRunning() and Config.AntiAFK and Config.AntiAFKP99 and ls.Enabled then
                    pcall(function()
                        ls.Disabled = true
                        ls.Enabled = false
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
        local function attachCoreWatcher(core: Instance?)
            if not core then return end
            BindConn(core.ChildAdded, function(child)
                if IsRunning() and Config.AntiAFK and Config.AntiAFKP99 and child and child.Name == "Idle Tracking" then
                    if Runtime.Helpers.DisableIdleScriptInstance(child) then
                        Log("INFO", "Disabled late-loaded Idle Tracking script.")
                    end
                end
            end)
        end
        local function attachScriptsWatcher(scripts: Instance?)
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
        if ps then
            local s = ps:FindFirstChild("Scripts")
            if s then attachScriptsWatcher(s) end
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
                local fn = conn and conn.Function
                if fn and debug and (debug :: any).getinfo then
                    local okInfo, info = pcall((debug :: any).getinfo, fn)
                    local src = (okInfo and info and info.source) or ""
                    if string.find(src, "Idle Tracking", 1, true) then
                        if conn.Disable then
                            conn:Disable()
                        elseif conn.Disconnect then
                            conn:Disconnect()
                        end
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
        return
    end

    local isHookedFn = (getfenv() :: any).isfunctionhooked
    local restoreFn = (getfenv() :: any).restorefunction
    if type(isHookedFn) == "function" and type(restoreFn) == "function" then
        local okH, hooked = pcall(isHookedFn, net.Fire)
        if okH and hooked then
            pcall(restoreFn, net.Fire)
        end
    end

    local hookRec: any = {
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

    BindConn(LocalPlayer.Idled, function()
        if not IsRunning() or not Config.AntiAFK then return end
        if Config.AntiAFKRoblox then
            PulseRobloxAntiAfk()
        end
        if Config.AntiAFKP99 then
            Runtime.Helpers.PulseP99SafeIdleReset(envInfo.isMobile)
        end
    end)

    task.spawn(function()
        if Config.AntiAFKRoblox then
            PulseRobloxAntiAfk()
        end
        if Config.AntiAFKP99 then
            Runtime.Helpers.PulseP99SafeIdleReset(envInfo.isMobile)
            if useHookFallback then
                PulseP99AntiAfk()
            end
        end

        while IsRunning() do
            local _, curEnv, curHookFallback = Runtime.Helpers.GetEffectiveAntiAfkStrategy()
            task.wait(curHookFallback and 1 or 5)
            if not IsRunning() then break end
            if not Runtime.Cache.IdleTrackingDisabled then
                Runtime.Helpers.TryDisableIdleTracking()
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

local PET_HOLD_TAG = "MysteryStoreKaitun"

local function ReleaseHeldPets()
    if not Modules.PlayerPet or not Modules.PlayerPet.GetByPlayer then return end
    local releasedAny = false
    pcall(function()
        for _, pet in pairs(Modules.PlayerPet.GetByPlayer(LocalPlayer)) do
            if pet and (pet.AIHold == PET_HOLD_TAG or pet.AIHold == "PumpkinKaitun") then
                pet.AIHold = nil
                releasedAny = true
            end
        end
    end)
    if releasedAny and Modules.Signal and Modules.Signal.Fire then
        pcall(Modules.Signal.Fire, "PetAI_Reset")
    end
end

local ORIG_PET_SPEED_KEY = "_DuckkKaitun_OrigCalcPetSpeed"
local HOOK_PET_SPEED_KEY = "_DuckkKaitun_HookCalcPetSpeed"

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
                    local pIn = type(pet.cpet.parallelIn) == "table" and pet.cpet.parallelIn or nil
                    local curIn = pIn and pIn.petSpeedMult or nil
                    if curIn ~= mult then
                        pcall(pet.cpet.Broadcast, pet.cpet, "petSpeedMult", mult)
                    end
                    local targetBaseSpd = (not useOriginalCalc and Config.AutoBuffPetSpeed) and 999 or ((pIn and pIn.dir and tonumber(pIn.dir.speed)) or 0.45)
                    if (not pIn) or pIn.petSpeed ~= targetBaseSpd then
                        pcall(pet.cpet.Broadcast, pet.cpet, "petSpeed", targetBaseSpd)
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
    local orig = env[ORIG_PET_SPEED_KEY] or env["_PumpkinTycoonKaitun_OrigCalcPetSpeed"]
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
    local orig = env[ORIG_PET_SPEED_KEY] or env["_PumpkinTycoonKaitun_OrigCalcPetSpeed"]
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
    if Runtime.Cache.PetSpeedLastTargetMult ~= targetMult or (now - (Runtime.Cache.LastPetSpeedRefreshAt or 0)) >= 3.0 then
        Runtime.Cache.PetSpeedLastTargetMult = targetMult
        RefreshLocalPetSpeeds(false)
    end
end

-- ============================================================================
-- 3C. MAP & RENDER OPTIMIZER (MYSTERYSTORE ADAPTED)
-- ============================================================================
local SAFE_FLOOR_NAME = "_DuckkKaitun_SafeFloor"
local OPTIMIZER_EVENT_ID = "MysteryStore"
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
}
local DEBRIS_PRESERVE_NAMES = {
    PERSISTENT = true,
    TravelingMerchant = true,
    Currency = true,
    GREYBOX_WIP = true,
    Ragdolls = true,
    ASSETS = true,
    MysteryStoreSwap = true,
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
    BindConn(container.Destroying, function()
        TrackedContainers[container] = nil
        HookedContainers[container] = nil
    end)
end

local function DestroyClutterInstance(inst, defer)
    if not inst or not inst.Parent or inst.Name == SAFE_FLOOR_NAME or inst == Workspace then return end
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

local function StripVisualObject(obj: Instance?, stripCollision: boolean)
    if not obj or not obj.Parent or obj.Name == SAFE_FLOOR_NAME then return end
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
            if obj.CanCollide then obj.CanCollide = false end
            if obj.CanTouch then obj.CanTouch = false end
            if obj.CanQuery then obj.CanQuery = false end
        end
        if changed then
            Runtime.Stats.VisualsHiddenCount = (Runtime.Stats.VisualsHiddenCount or 0) + 1
        end
        return
    end

    if obj:IsA("SurfaceAppearance") then
        Runtime.Stats.VisualsHiddenCount = (Runtime.Stats.VisualsHiddenCount or 0) + 1
        DestroyClutterInstance(obj, false)
    elseif obj:IsA("Decal") or obj:IsA("Texture") then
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

local function StripLocalCharacterFx(charModel: Instance?)
    if not charModel then return end
    for _, d in ipairs(charModel:GetDescendants()) do
        if d:IsA("BasePart") then
            if d.CastShadow then d.CastShadow = false end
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
        if not IsRunning() or not Config.OptimizeMap or not Runtime.Cache.Is3dRenderingEnabled then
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

            if inst and inst.Parent and inst.Name ~= SAFE_FLOOR_NAME then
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
    if not IsRunning() or not Config.OptimizeMap or not Runtime.Cache.Is3dRenderingEnabled then return end
    if not inst or not inst.Parent or inst.Name == SAFE_FLOOR_NAME then return end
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
        if not IsRunning() or not Config.OptimizeMap or not Runtime.Cache.Is3dRenderingEnabled then return end
        Runtime.Helpers.EnqueueVisualStrip(child, stripCollision)
    end)
end

local function StripContainerTree(container, stripCollision, watchChildren, forceResweep)
    if not container or not container.Parent then return end
    if not Runtime.Cache.Is3dRenderingEnabled then return end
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
    for _, child in ipairs(folder:GetChildren()) do
        if not child:IsA("Folder") and not DEBRIS_PRESERVE_NAMES[child.Name] and child.Name ~= SAFE_FLOOR_NAME then
            DestroyClutterInstance(child, false)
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
            local entry: any = {}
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
            local ugs = userSettings and (userSettings:GetService("UserGameSettings") :: any)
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
                (terrain :: any).Decoration = false
            end)
            terrain.WaterWaveSize = 0
            terrain.WaterWaveSpeed = 0
            terrain.WaterReflectance = 0
            terrain.WaterTransparency = 1
            if Config.ClearTerrainVoxels == true then
                pcall(function()
                    local cells = terrain:CountCells()
                    if type(cells) == "number" and cells > 0 then
                        terrain:Clear()
                    end
                end)
            end
        end
    end

    if Lighting.GlobalShadows then Lighting.GlobalShadows = false end
    if Lighting.Brightness ~= 0 then Lighting.Brightness = 0 end
    if Lighting.FogEnd < 9e8 then Lighting.FogEnd = 9e9 end
    if Lighting.EnvironmentDiffuseScale ~= 0 then Lighting.EnvironmentDiffuseScale = 0 end
    if Lighting.EnvironmentSpecularScale ~= 0 then Lighting.EnvironmentSpecularScale = 0 end

    for _, child in ipairs(Lighting:GetChildren()) do
        if child:IsA("PostEffect") then
            if child.Enabled then child.Enabled = false end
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

local function CleanOtherPlayerCharacter(model: Instance?)
    if not Runtime.Cache.Is3dRenderingEnabled or not model or model == LocalPlayer.Character or not model:IsA("Model") then return end
    local plr = Players:GetPlayerFromCharacter(model)
    local isOtherChar = (plr ~= nil and plr ~= LocalPlayer)
        or (model.Name ~= LocalPlayer.Name and model:FindFirstChildOfClass("Humanoid") ~= nil)
    if isOtherChar then
        StripContainerTree(model, true, false, false)
    end
end

local function EnsureSafeFloor(plot)
    if not Config.OptimizeMap or not Config.SafeFloorEnabled then
        local existing = Runtime.Cache.SafeFloorPart or Workspace:FindFirstChild(SAFE_FLOOR_NAME)
        if existing and existing.Parent then
            pcall(existing.Destroy, existing)
        end
        Runtime.Cache.SafeFloorPart = nil
        return
    end
    if not plot then return end
    local okCf, cf = pcall(plot.GetCFrame, plot)
    if not okCf or typeof(cf) ~= "CFrame" then return end

    local floor = Runtime.Cache.SafeFloorPart
    if not floor or not floor.Parent then
        floor = Workspace:FindFirstChild(SAFE_FLOOR_NAME)
    end
    if not floor or not floor:IsA("Part") then
        local newFloor = Instance.new("Part")
        newFloor.Name = SAFE_FLOOR_NAME
        newFloor.Anchored = true
        newFloor.CanCollide = true
        newFloor.CanQuery = true
        newFloor.CanTouch = false
        newFloor.Transparency = 1
        newFloor.CastShadow = false
        newFloor.Material = Enum.Material.SmoothPlastic
        newFloor.Size = Vector3.new(2048, 4, 2048)
        newFloor.Parent = Workspace
        floor = newFloor
    end
    Runtime.Cache.SafeFloorPart = floor

    local targetPos = Vector3.new(cf.Position.X, cf.Position.Y - 12, cf.Position.Z)
    if (floor.Position - targetPos).Magnitude > 1 then
        floor.CFrame = CFrame.new(targetPos)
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
    local function suppressLowRamGui(child: Instance?)
        if not child or not child:IsA("ScreenGui") then return end
        local sg = child :: ScreenGui
        if sg.Name == "Notifications" then
            if Runtime.Cache.PrevNotificationsGuiEnabled == nil then
                Runtime.Cache.PrevNotificationsGuiEnabled = sg.Enabled
            end
            if sg.Enabled then
                pcall(function() sg.Enabled = false end)
            end
            if not watchedGuis[sg] then
                watchedGuis[sg] = true
                BindConn(sg:GetPropertyChangedSignal("Enabled"), function()
                    if IsRunning() and Config.UltraLowRAM and sg.Enabled then
                        pcall(function() sg.Enabled = false end)
                    end
                end)
            end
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
end

local function RunMapOptimizerPass(plot)
    if not Config.OptimizeMap then return end
    local inEvent = (plot ~= nil) or (Runtime.Helpers.IsInEventInstance and Runtime.Helpers.IsInEventInstance())
    if not inEvent then return end

    local is3dOn = (Runtime.Cache.Is3dRenderingEnabled == true)
    local things = Workspace:FindFirstChild("__THINGS")

    if Config.StripWorldClutter or (is3dOn and Config.HideEntityVisuals) then
        for _, child in ipairs(Workspace:GetChildren()) do
            if Config.StripWorldClutter and WORLD_CLUTTER_NAMES[child.Name] then
                DestroyClutterInstance(child, false)
            elseif is3dOn and Config.HideEntityVisuals and child:IsA("Model") and not TrackedContainers[child] then
                CleanOtherPlayerCharacter(child)
            end
        end
    end

    if Config.StripWorldClutter then
        Runtime.Helpers.SweepDebris(Workspace:FindFirstChild("__DEBRIS"))
        Runtime.Cache.LastDebrisSweepAt = os.clock()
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

    if is3dOn then
        if Config.HideIslandVisuals then
            if things then
                StripContainerTree(things:FindFirstChild("Plots"), false, true, false)
            end
            StripContainerTree(Workspace:FindFirstChild("MysteryStoreLevelPads"), false, true, false)
        end
        if Config.HideEntityVisuals and things then
            for _, entityFolderName in ipairs({ "Breakables", "Pets", "PetsHidden", "Orbs" }) do
                StripContainerTree(things:FindFirstChild(entityFolderName), false, true, false)
            end
        end
    end

    EnsureSafeFloor(plot)
    Runtime.Cache.MapClutterClearedInEvent = true
end

local function HookOtherPlayerEvents(plr: Player?)
    if not plr or plr == LocalPlayer then return end
    local charConns = Runtime.Cache.PlayerCharConns
    if charConns[plr] then
        pcall(charConns[plr].Disconnect, charConns[plr])
        charConns[plr] = nil
    end
    if plr.Character and Runtime.Cache.Is3dRenderingEnabled and Config.OptimizeMap and Config.HideEntityVisuals then
        CleanOtherPlayerCharacter(plr.Character)
    end
    charConns[plr] = BindConn(plr.CharacterAdded, function(char)
        if IsRunning() and Config.OptimizeMap and Config.HideEntityVisuals and Runtime.Cache.Is3dRenderingEnabled then
            Runtime.Helpers.EnqueueVisualStrip(char, true)
        end
    end)
end

local function SetupMapOptimizer()
    if not Config.OptimizeMap then return end
    if Config.UltraLowRAM then
        Runtime.Helpers.ApplyUltraLowRamSettings()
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
            local inEvent = Runtime.Helpers.IsInEventInstance and Runtime.Helpers.IsInEventInstance()
            if not inEvent then return end
            if Config.StripWorldClutter and WORLD_CLUTTER_NAMES[child.Name] then
                task.defer(DestroyClutterInstance, child, false)
                return
            end
            if not Runtime.Cache.Is3dRenderingEnabled then return end
            if Config.HideIslandVisuals and child.Name == "MysteryStoreLevelPads" then
                StripContainerTree(child, false, true, false)
            elseif Config.HideEntityVisuals and child:IsA("Model") then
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

    if Runtime.Helpers.IsInEventInstance and Runtime.Helpers.IsInEventInstance() then
        task.spawn(function()
            RunMapOptimizerPass(nil)
            Runtime.Cache.LastOptimizeScanAt = os.clock()
            Log("INFO", "Map optimizer active in %s (3dOn=%s, destroyed=%d, visualsHidden=%d).",
                OPTIMIZER_EVENT_ID,
                tostring(Runtime.Cache.Is3dRenderingEnabled == true),
                tonumber(Runtime.Stats.MapDestroyedCount) or 0,
                tonumber(Runtime.Stats.VisualsHiddenCount) or 0)
        end)
    end
end

function Runtime.Helpers.On3dRenderingChanged(active)
    if not IsRunning() then return end
    if not active then
        Runtime.Helpers.ClearVisualQueue()
        return
    end
    if Config.OptimizeMap and Runtime.Helpers.IsInEventInstance and Runtime.Helpers.IsInEventInstance() then
        table.clear(TrackedContainers)
        RunMapOptimizerPass(nil)
    end
end

local function StepMapOptimizer(plot)
    if not Config.OptimizeMap then return end
    EnsureSafeFloor(plot)

    local now = os.clock()
    if not Runtime.Cache.MapClutterClearedInEvent then
        Runtime.Cache.LastOptimizeScanAt = now
        RunMapOptimizerPass(plot)
        return
    end

    if Config.StripWorldClutter and (now - (Runtime.Cache.LastDebrisSweepAt or 0)) >= 2.5 then
        Runtime.Cache.LastDebrisSweepAt = now
        Runtime.Helpers.SweepDebris(Workspace:FindFirstChild("__DEBRIS"))
    end

    if (now - (Runtime.Cache.LastConnPruneAt or 0)) >= 15.0 then
        Runtime.Cache.LastConnPruneAt = now
        Runtime.Helpers.PruneConnections()
    end

    local interval = math.max(5.0, tonumber(Config.OptimizeScanInterval) or 15.0)
    if now - (Runtime.Cache.LastOptimizeScanAt or 0) >= interval then
        Runtime.Cache.LastOptimizeScanAt = now
        RunMapOptimizerPass(plot)
    end
end

local function RestoreMapOptimizer()
    Runtime.Helpers.ClearVisualQueue()
    if Runtime.Cache.PrevPotatoMode ~= nil and Modules.Variables then
        Modules.Variables.PotatoMode = Runtime.Cache.PrevPotatoMode
        Runtime.Cache.PrevPotatoMode = nil
    end
    local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
    if pg and Runtime.Cache.PrevNotificationsGuiEnabled ~= nil then
        local notifsGui = pg:FindFirstChild("Notifications")
        if notifsGui and notifsGui:IsA("ScreenGui") then
            pcall(function()
                notifsGui.Enabled = Runtime.Cache.PrevNotificationsGuiEnabled
            end)
        end
        Runtime.Cache.PrevNotificationsGuiEnabled = nil
    end
    Runtime.Cache.EggOpenGuiConnBound = false
    if type(Runtime.Cache.LowRamGuiWatched) == "table" then
        table.clear(Runtime.Cache.LowRamGuiWatched)
    end
    Runtime.Cache.UltraLowRamApplied = false
    Runtime.Cache.MapClutterClearedInEvent = false

    local charConns = Runtime.Cache.PlayerCharConns
    if type(charConns) == "table" then
        for _, c in pairs(charConns) do
            if c then pcall(c.Disconnect, c) end
        end
        table.clear(charConns)
    end

    local safeFloor = Runtime.Cache.SafeFloorPart or Workspace:FindFirstChild(SAFE_FLOOR_NAME)
    if safeFloor and safeFloor.Parent then
        pcall(safeFloor.Destroy, safeFloor)
    end
    Runtime.Cache.SafeFloorPart = nil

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
                if r then r.QualityLevel = saved.RenderQualityLevel end
            end)
        end
        if saved.SavedQualityLevel ~= nil then
            pcall(function()
                local userSettings = UserSettings()
                local ugs = userSettings and (userSettings:GetService("UserGameSettings") :: any)
                if ugs then ugs.SavedQualityLevel = saved.SavedQualityLevel end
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
    RestoreMapOptimizer()
    ReleaseHeldPets()
    Runtime.Cache.PlotSavePlot = nil
    table.clear(Runtime.Cache.PlotSaveEntries)
    table.clear(Runtime.Cache.PlotSaveConnsBound)
    Runtime.Cache.TapTargets = nil
    if type(Runtime.Cache.ActiveTargetCopy) == "table" then
        Runtime.Cache.ActiveTargetCopy.model = nil
    end
    Runtime.Cache.MachineSessionDepth = 0
    Runtime.Cache.MoveLockUntil = 0
    Runtime.Cache.WantStandOnStockPad = false
    Runtime.Cache.StockPadTargetPos = nil
    if type(Runtime.Cache.WarnThrottle) == "table" then
        table.clear(Runtime.Cache.WarnThrottle)
    end
    if type(Runtime.Cache.MailFailCooldownByKey) == "table" then
        table.clear(Runtime.Cache.MailFailCooldownByKey)
    end
    if type(Runtime.Cache.MailPetFirstSeen) == "table" then
        table.clear(Runtime.Cache.MailPetFirstSeen)
    end
    Log("INFO", "Previous session cleaned up.")
end
getgenv()[GEN_KEY] = Runtime

-- ============================================================================
-- 4. CORE HELPER UTILITIES
-- ============================================================================
local MS = Modules.MysteryStore
local INSTANCE_ID = (MS and MS.INSTANCE_ID) or "MysteryStore"
local PLOT_DIR = (MS and MS.PLOT_DIR) or "MysteryStore"
local COIN_ID = (MS and MS.COIN) or "MysteryStoreCoins"
local NET = (MS and MS.NET) or {
    BuyLevel = "GL_Ascend",
    PlaceDecor = "DP_Arrange",
    TutorialDone = "TN_Mark",
    BuyDecor = "MB_Acquire",
    CombineBoxes = "BX_Merge",
    LockBox = "BX_Hold",
    UnstockBox = "BX_Recall",
}
local VAR = (MS and MS.VAR) or {
    Version = "V",
    Level = "Level",
    Booth = "Booth",
    Plinths = "Plinths",
    Stats = "Stats",
    Tutorial = "Tutorial",
}

local function GetCharacter(): (Model?, BasePart?)
    local char = LocalPlayer.Character
    local hrp = char and (char.PrimaryPart or char:FindFirstChild("HumanoidRootPart"))
    if hrp and hrp:IsA("BasePart") then
        return char, hrp
    end
    return char, nil
end

local function WaitReady()
    local startAt = os.clock()
    local lastLogAt = 0

    while IsRunning() do
        local _, hrp = GetCharacter()
        local loadedAttr = LocalPlayer:GetAttribute("__LOADED") == true
        local hasGui = LocalPlayer:FindFirstChild("PlayerGui") ~= nil
        local saveOk, saveData = callWithSavedIdentity(function()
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

local function HorizontalDist(a: Vector3, b: Vector3): number
    local dx = a.X - b.X
    local dz = a.Z - b.Z
    return math.sqrt(dx * dx + dz * dz)
end

local function MoveNear(targetPos: Vector3?, minThreshold: number?)
    local _, hrp = GetCharacter()
    if not hrp or not targetPos then return false end
    local dist = HorizontalDist(hrp.Position, targetPos)
    if dist <= (minThreshold or 14) and math.abs(hrp.Position.Y - targetPos.Y) <= 10 then return true end
    pcall(function()
        hrp.AssemblyLinearVelocity = Vector3.zero
        hrp.AssemblyAngularVelocity = Vector3.zero
    end)
    hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 2.8, 3.5))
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

local function CloseMachineTab(machineName)
    local tc = Modules.TabController
    if not tc or type(machineName) ~= "string" then return end
    if type(tc.IsOpen) ~= "function" or type(tc.CloseTab) ~= "function" then return end
    local okOpen, isOpen = pcall(tc.IsOpen, machineName)
    if okOpen and isOpen == true then
        pcall(tc.CloseTab)
    end
end

local function WithMachineSession(callback)
    Runtime.Cache.MachineSessionDepth = (Runtime.Cache.MachineSessionDepth or 0) + 1
    AcquireMoveLock(4.0)
    local ok, err = pcall(callback)
    local depth = math.max(0, (Runtime.Cache.MachineSessionDepth or 1) - 1)
    Runtime.Cache.MachineSessionDepth = depth
    if depth == 0 then
        ReleaseMoveLock()
    end
    if not ok then
        Log("DEBUG", "Machine session error: %s", tostring(err))
        return false
    end
    return true
end

local function FindPlotMachinePad(plot, machineName): BasePart?
    if not plot or not machineName then return nil end
    local okM, plotModel = pcall(plot.GetModel, plot)
    if not okM or not plotModel then return nil end
    local interact = plotModel:FindFirstChild("Interactable")
    local machines = interact and interact:FindFirstChild("Machines")
    local machModel = (machines and machines:FindFirstChild(machineName)) or plotModel:FindFirstChild(machineName, true)
    if machModel then
        local pad = machModel:FindFirstChild("Pad")
        if pad and pad:IsA("BasePart") then return pad end
        if machModel:IsA("BasePart") then return machModel end
        local anyPart = machModel:FindFirstChildWhichIsA("BasePart", true)
        if anyPart then return anyPart end
    end
    return nil
end

local function WithPlotMachinePad(plot, machineName: string, callback, closeTabName: string?)
    local pad = FindPlotMachinePad(plot, machineName)
    if not pad then return false end
    return WithMachineSession(function()
        local _, hrp = GetCharacter()
        if hrp and (HorizontalDist(hrp.Position, pad.Position) > 6 or math.abs(hrp.Position.Y - pad.Position.Y) > 6) then
            pcall(function()
                hrp.AssemblyLinearVelocity = Vector3.zero
                hrp.AssemblyAngularVelocity = Vector3.zero
            end)
            hrp.CFrame = CFrame.new(pad.Position + Vector3.new(0, (pad.Size.Y * 0.5) + 2.8, 0))
            Runtime.Cache.LastTeleportAt = os.clock()
            task.wait(0.32)
        end
        if closeTabName then CloseMachineTab(closeTabName) end
        callback()
        if closeTabName then CloseMachineTab(closeTabName) end
    end)
end

local function GetCurrency(currencyId)
    if Modules.CurrencyCmds and Modules.CurrencyCmds.Get then
        local ok, val = callWithSavedIdentity(Modules.CurrencyCmds.Get, currencyId)
        if ok and type(val) == "number" then return val end
    end
    local saveData = Runtime.Helpers.GetSaveData and Runtime.Helpers.GetSaveData()
    local invCur = saveData and saveData.Inventory and saveData.Inventory.Currency
    if type(invCur) == "table" then
        for _, v in pairs(invCur) do
            if type(v) == "table" and v.id == currencyId then
                return math.max(0, tonumber(v._am) or 0)
            end
        end
    end
    return 0
end

Runtime.Helpers = Runtime.Helpers or {}
Runtime.Helpers.CallWithSavedIdentity = callWithSavedIdentity

function Runtime.Helpers.GetSaveData()
    if not Modules.Save or type(Modules.Save.Get) ~= "function" then return nil end
    local ok, saveData = callWithSavedIdentity(Modules.Save.Get)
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
        local ok, m = callWithSavedIdentity(Modules.PetCmds.GetMaxEquipped)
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

function Runtime.Helpers.GetGiftItemName()
    return (Modules.MysteryGiftUtil and Modules.MysteryGiftUtil.ID) or "Squishy Gift"
end

function Runtime.Helpers.ScanSquishyGiftBag(boxesOverride)
    local giftName = Runtime.Helpers.GetGiftItemName()
    local boxes = boxesOverride ~= nil and boxesOverride or Runtime.Helpers.GetSaveInventory("Lootbox")
    if type(boxes) ~= "table" or next(boxes) == nil then
        return giftName, nil, 0, 0
    end
    local firstUid, firstAmt, total = nil, 0, 0
    for uid, d in pairs(boxes) do
        if type(d) == "table" and (d.id == giftName or d._id == giftName) then
            local am = math.max(0, math.floor(tonumber(d._am) or 1))
            if am >= 1 then
                total = total + am
                if not firstUid then
                    firstUid = tostring(uid)
                    firstAmt = am
                end
            end
        end
    end
    return giftName, firstUid, firstAmt, total
end

function Runtime.Helpers.RecordCoinsSpent(amount)
    local amt = tonumber(amount)
    if amt and amt > 0 then
        Runtime.Cache.TrackedCoinsSpent = (Runtime.Cache.TrackedCoinsSpent or 0) + amt
    end
end

function Runtime.Helpers.GetWindowCps(lookbackSec)
    local samples = Runtime.Cache.CoinRateSamples
    if type(samples) ~= "table" or #samples < 2 then return 0, 0 end
    local latest = samples[#samples]
    local cutoff = latest.t - math.max(1, tonumber(lookbackSec) or 60)
    local base = samples[1]
    for i = #samples, 1, -1 do
        local s = samples[i]
        if s.t <= cutoff then
            base = s
            break
        end
        base = s
    end
    local dt = latest.t - base.t
    if dt < 1 then return 0, dt end
    return math.max(0, (latest.cum - base.cum) / dt), dt
end

function Runtime.Helpers.UpdateCoinRateSampler(coinsOverride)
    local now = os.clock()
    if Runtime.Cache.CoinRateSamples and #Runtime.Cache.CoinRateSamples > 0 and (now - (Runtime.Cache.LastCoinRateSampleAt or 0)) < 1.0 then
        return tonumber(Runtime.Stats.CoinsPerSec) or 0
    end
    Runtime.Cache.LastCoinRateSampleAt = now
    local coins = tonumber(coinsOverride) or GetCurrency(COIN_ID)
    local gross = coins + (Runtime.Cache.TrackedCoinsSpent or 0)
    if Runtime.Cache.LastGrossCoins == nil then
        Runtime.Cache.LastGrossCoins = gross
        Runtime.Cache.CumulativeCoinsEarned = 0
    else
        local delta = gross - Runtime.Cache.LastGrossCoins
        if delta > 0 then
            Runtime.Cache.CumulativeCoinsEarned = (Runtime.Cache.CumulativeCoinsEarned or 0) + delta
        end
        Runtime.Cache.LastGrossCoins = gross
    end
    local samples = Runtime.Cache.CoinRateSamples
    if type(samples) ~= "table" then
        samples = {}
        Runtime.Cache.CoinRateSamples = samples
    end
    table.insert(samples, { t = now, cum = Runtime.Cache.CumulativeCoinsEarned or 0 })
    while #samples > 2 and (now - samples[1].t) > 65 do
        table.remove(samples, 1)
    end
    local cps = select(1, Runtime.Helpers.GetWindowCps(60))
    Runtime.Stats.CoinsPerSec = cps
    return cps
end

function Runtime.Helpers.InvalidatePlotSave(plot, key)
    if not plot or (Runtime.Cache.PlotSavePlot ~= nil and Runtime.Cache.PlotSavePlot ~= plot) then
        Runtime.Cache.PlotSavePlot = nil
        table.clear(Runtime.Cache.PlotSaveEntries)
        table.clear(Runtime.Cache.PlotSaveConnsBound)
        return
    end
    local entries = Runtime.Cache.PlotSaveEntries
    if key ~= nil then
        local entry = entries[key]
        if entry then
            entry.dirty = true
            entry.at = 0
            entry.ver = (entry.ver or 0) + 1
        end
    else
        for _, entry in pairs(entries) do
            entry.dirty = true
            entry.at = 0
            entry.ver = (entry.ver or 0) + 1
        end
    end
end

function Runtime.Helpers.GetPlotSave(plot, key, forceRefresh)
    if not plot or type(key) ~= "string" then return nil, 0 end
    if Runtime.Cache.PlotSavePlot ~= plot then
        Runtime.Cache.PlotSavePlot = plot
        table.clear(Runtime.Cache.PlotSaveEntries)
        table.clear(Runtime.Cache.PlotSaveConnsBound)
        Runtime.Cache.TutorialDonePlot = nil
        if plot.Destroying and type(plot.Destroying.Connect) == "function" then
            BindConn(plot.Destroying, function()
                if Runtime.Cache.PlotSavePlot == plot then
                    Runtime.Cache.PlotSavePlot = nil
                    table.clear(Runtime.Cache.PlotSaveEntries)
                    table.clear(Runtime.Cache.PlotSaveConnsBound)
                end
            end)
        end
    end

    local entries = Runtime.Cache.PlotSaveEntries
    local entry = entries[key]
    if not entry then
        entry = { val = nil, hasVal = false, at = 0, dirty = true, ver = 0 }
        entries[key] = entry
    end

    if not Runtime.Cache.PlotSaveConnsBound[key] and type(plot.SaveChanged) == "function" then
        Runtime.Cache.PlotSaveConnsBound[key] = true
        local okSig, sig = pcall(plot.SaveChanged, plot, key)
        if okSig and sig and type(sig.Connect) == "function" then
            BindConn(sig, function()
                if Runtime.Cache.PlotSavePlot ~= plot then return end
                entry.dirty = true
                entry.at = 0
                entry.ver = (entry.ver or 0) + 1
                if key == VAR.Tutorial then
                    Runtime.Cache.TutorialDonePlot = nil
                end
            end)
        end
    end

    local now = os.clock()
    if not forceRefresh and entry.hasVal and not entry.dirty and (now - entry.at) < 0.8 then
        return entry.val, entry.ver
    end

    local okSave, res = pcall(plot.Save, plot, key)
    if okSave then
        entry.val = res
        entry.hasVal = true
        entry.at = now
        entry.dirty = false
        entry.ver = (entry.ver or 0) + 1
    end
    return entry.val, entry.ver
end

local function IsInEventInstance()
    if Modules.InstancingCmds and Modules.InstancingCmds.IsInInstance then
        local ok, inside = pcall(Modules.InstancingCmds.IsInInstance, INSTANCE_ID)
        if ok and inside == true then return true end
    end
    if Modules.InstancingCmds and Modules.InstancingCmds.Get then
        local ok, info = pcall(Modules.InstancingCmds.Get)
        if ok and type(info) == "table" and info.instanceID == INSTANCE_ID then return true end
    end
    local things = Workspace:FindFirstChild("__THINGS")
    local ic = things and things:FindFirstChild("__INSTANCE_CONTAINER")
    local active = ic and ic:FindFirstChild("Active")
    if active and active:FindFirstChild(INSTANCE_ID) ~= nil then
        return true
    end
    return LocalPlayer:GetAttribute("InstanceId") == INSTANCE_ID
end
Runtime.Helpers.IsInEventInstance = IsInEventInstance

local function GetMyPlot()
    if Modules.ClientPlot then
        if type(Modules.ClientPlot.GetLocal) == "function" then
            local okL, pL = pcall(Modules.ClientPlot.GetLocal, PLOT_DIR)
            if okL and pL and not pL:IsDestroyed() then return pL end
        end
        if type(Modules.ClientPlot.GetByPlayer) == "function" then
            local ok, plot = pcall(Modules.ClientPlot.GetByPlayer, LocalPlayer)
            if ok and plot and not plot:IsDestroyed() then
                local dir = plot:GetDirectory()
                local dirId = type(dir) == "table" and (dir._id or dir.SaveId) or dir
                if dirId == PLOT_DIR or dirId == INSTANCE_ID then return plot end
            end
        end
    end
    return nil
end

-- ============================================================================
-- 4B. GENERAL PS99 INVENTORY AUTOMATION (FRUITS, BUNDLES, LOOTBOXES, POTIONS, ENCHANTS)
-- ============================================================================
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

function Runtime.Helpers.GetActiveFruitCount(targetFruitId)
    local fCmds = Modules.FruitCmds
    if not fCmds or type(fCmds.GetActiveFruits) ~= "function" then return 0 end
    local ok, active = callWithSavedIdentity(fCmds.GetActiveFruits)
    if not ok or type(active) ~= "table" then return 0 end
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
    return total
end

function Runtime.Helpers.StepConsumeFruits()
    local fCmds = Modules.FruitCmds
    if not Config.AutoConsumeFruits or not fCmds or not Modules.Save or type(fCmds.Consume) ~= "function" then return end
    local now = os.clock()
    if (now - (Runtime.Cache.LastFruitsStepAt or 0)) < 1.5 then return end
    Runtime.Cache.LastFruitsStepAt = now

    local targetStack = math.clamp(math.floor(tonumber(Config.FruitTargetStack) or 20), 1, 20)
    if type(fCmds.ComputeFruitQueueLimit) == "function" then
        local okL, lim = callWithSavedIdentity(fCmds.ComputeFruitQueueLimit)
        if okL and type(lim) == "number" and lim >= 1 then
            targetStack = math.clamp(math.floor(tonumber(Config.FruitTargetStack) or 20), 1, math.floor(lim))
        end
    end
    local minMissing = math.max(1, math.floor(tonumber(Config.FruitMinRefillMissing) or 4))
    local cooldownSec = math.max(2, tonumber(Config.FruitConsumeCooldownSec) or 6)
    local allowed = Config.AllowedFruits

    local rejectBackoff = Runtime.Cache.FruitRejectBackoff
    if type(rejectBackoff) ~= "table" then
        rejectBackoff = {}
        Runtime.Cache.FruitRejectBackoff = rejectBackoff
    end

    if type(allowed) == "table" then
        local anyFruitNeedsEat = false
        for fruitId, isAllowed in pairs(allowed) do
            if isAllowed == true then
                local nextAt = Runtime.Cache.FruitConsumeCooldown[fruitId] or 0
                if now >= nextAt then
                    local activeCnt = Runtime.Helpers.GetActiveFruitCount(fruitId)
                    local missing = targetStack - activeCnt
                    if missing > 0 and (activeCnt == 0 or missing >= minMissing) then
                        anyFruitNeedsEat = true
                        break
                    end
                end
            end
        end
        if not anyFruitNeedsEat then return end
    end

    local invFruits = Runtime.Helpers.GetSaveInventory("Fruit")
    if not invFruits or next(invFruits) == nil then return end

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
    if #stacks == 0 then return end
    table.sort(stacks, function(a, b)
        local aRainbow = (a.id == "Rainbow")
        local bRainbow = (b.id == "Rainbow")
        if aRainbow ~= bRainbow then return aRainbow end
        if a.shiny ~= b.shiny then return a.shiny and not b.shiny end
        if a.id ~= b.id then return a.id < b.id end
        return a.uid < b.uid
    end)

    local function TryConsumeAndConfirm(uid, fruitId, amt, beforeCnt)
        local cOk = callWithSavedIdentity(fCmds.Consume, uid, amt)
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
                    local okM, lim = callWithSavedIdentity(fCmds.GetMaxConsume, st.uid)
                    if okM and type(lim) == "number" then
                        maxCan = math.min(maxCan, math.floor(lim))
                    end
                end
                local eatAmt = math.min(missing, maxCan, st.amt)
                if eatAmt >= 1 then
                    local afterCnt = TryConsumeAndConfirm(st.uid, st.id, eatAmt, activeCnt)
                    if afterCnt <= activeCnt and eatAmt > 1 then
                        afterCnt = TryConsumeAndConfirm(st.uid, st.id, 1, activeCnt)
                    end
                    if afterCnt > activeCnt then
                        rejectBackoff[st.id] = 0
                        Runtime.Cache.FruitConsumeCooldown[st.id] = os.clock() + cooldownSec
                        Log("INFO", "Consumed %dx %s (%d->%d/%d)",
                            afterCnt - activeCnt, st.id, activeCnt, afterCnt, targetStack)
                    else
                        local prevBo = tonumber(rejectBackoff[st.id]) or 0
                        local nextBo = (prevBo <= 0) and 30 or math.min(120, prevBo * 2)
                        rejectBackoff[st.id] = nextBo
                        Runtime.Cache.FruitConsumeCooldown[st.id] = os.clock() + nextBo
                    end
                end
            end
        end
    end
end

local function MakeLootboxObject(uid, giftName)
    local dirData = nil
    local dir = Modules.Directory
    if type(dir) == "table" and type(dir.Lootboxes) == "table" then
        dirData = SafeDirLookup(dir.Lootboxes, giftName)
        if not dirData then
            for id, data in pairs(dir.Lootboxes) do
                if string.lower(tostring(id)) == string.lower(tostring(giftName)) then
                    dirData = data
                    break
                end
            end
        end
    end
    if type(dirData) ~= "table" then
        dirData = { _id = giftName, Instant = false, IsCardPack = false }
    end
    local fakeItem = {
        _uid = uid,
        _id = giftName,
        id = giftName,
        uid = uid,
        _data = { id = giftName, _am = 8 },
        GetId = function() return giftName end,
        GetUID = function() return uid end,
        Directory = function() return dirData end,
        GetDirectory = function() return dirData end,
    }
    return setmetatable(fakeItem, {
        __index = function()
            return function() return dirData end
        end,
    })
end

local function OpenLootboxBatchSafe(uid: string, giftName: string, openQty: number): boolean
    if not Modules.LootboxCmds or type(Modules.LootboxCmds.Open) ~= "function" then
        return false
    end
    local itemObj = MakeLootboxObject(uid, giftName)
    if Modules.PresentCmds and type(Modules.PresentCmds.OpenCurrent) == "function" then
        callWithSavedIdentity(Modules.PresentCmds.OpenCurrent)
    end
    local okOpen = callWithSavedIdentity(Modules.LootboxCmds.Open, itemObj, openQty)
    task.wait(0.8)
    if Modules.PresentCmds and type(Modules.PresentCmds.OpenCurrent) == "function" then
        callWithSavedIdentity(Modules.PresentCmds.OpenCurrent)
    end
    if Modules.PresentCmds and type(Modules.PresentCmds.Current) == "function" then
        callWithSavedIdentity(function()
            local cur = Modules.PresentCmds.Current()
            if type(cur) == "table" then
                for k, p in pairs(cur) do
                    if type(p) == "table" then
                        p._destroyed = true
                    end
                    cur[k] = nil
                end
            end
        end)
    end
    return okOpen == true
end

local function StepAutoOpenItems()
    local now = os.clock()
    if (now - (Runtime.Cache.LastAutoOpenItemsAt or 0)) < 2.0 then return end
    Runtime.Cache.LastAutoOpenItemsAt = now

    local targetSet = {}
    local hasAny = false
    for _, list in ipairs({ Config.AutoOpen, Config.Lootbox }) do
        if type(list) == "table" then
            for k, v in pairs(list) do
                if type(k) == "number" and type(v) == "string" and v ~= "" then
                    targetSet[string.lower(v)] = v
                    hasAny = true
                elseif type(k) == "string" and v == true then
                    targetSet[string.lower(k)] = k
                    hasAny = true
                end
            end
        end
    end
    if not hasAny then return end

    -- 1. Misc bundles / gift bags (GiftBag_Open)
    local invMisc = Runtime.Helpers.GetSaveInventory("Misc")
    if type(invMisc) == "table" and Modules.Network then
        for _, itemData in pairs(invMisc) do
            if type(itemData) == "table" and type(itemData.id) == "string" then
                local idStr = itemData.id
                if targetSet[string.lower(idStr)] then
                    local amt = math.max(1, math.floor(tonumber(itemData._am) or 1))
                    local openQty = math.min(amt, 50)
                    local okOpen, resOpen = pcall(Modules.Network.Invoke, "GiftBag_Open", idStr, openQty)
                    if not okOpen or resOpen == false then
                        okOpen, resOpen = pcall(Modules.Network.Invoke, "GiftBag_Open", idStr, 1)
                        openQty = 1
                    end
                    if okOpen and resOpen ~= false then
                        Runtime.Stats.GiftsOpened = (Runtime.Stats.GiftsOpened or 0) + openQty
                        Log("INFO", "Opened %dx %s (Misc Bundle)", openQty, idStr)
                        task.wait(0.08)
                        break
                    end
                end
            end
        end
    end

    -- 2. Standard Lootboxes (excluding Squishy Gift handled by StepSquishyGifts & MysteryStore Box 1..5)
    local squishyLower = string.lower(tostring(Runtime.Helpers.GetGiftItemName()))
    local invLootbox = Runtime.Helpers.GetSaveInventory("Lootbox")
    if type(invLootbox) == "table" then
        for uid, itemData in pairs(invLootbox) do
            if type(itemData) == "table" and type(itemData.id) == "string" then
                local idStr = itemData.id
                local lowerId = string.lower(idStr)
                local isBoothBox = string.sub(idStr, 1, 17) == "MysteryStore Box "
                if targetSet[lowerId] and lowerId ~= squishyLower and not isBoothBox then
                    local amt = math.max(1, math.floor(tonumber(itemData._am) or 1))
                    local openQty = math.clamp(math.min(amt, Config.GiftBatchAmount or 8), 1, 8)
                    if OpenLootboxBatchSafe(tostring(uid), idStr, openQty) then
                        Runtime.Stats.GiftsOpened = (Runtime.Stats.GiftsOpened or 0) + openQty
                        Log("INFO", "Opened %dx %s (Lootbox)", openQty, idStr)
                        break
                    end
                end
            end
        end
    end
end

local function StepConsumePotions()
    if type(Config.Potions) ~= "table" or next(Config.Potions) == nil then return end
    local now = os.clock()
    if (now - (Runtime.Cache.LastPotionsStepAt or 0)) < 5.0 then return end
    Runtime.Cache.LastPotionsStepAt = now

    local invPotions = Runtime.Helpers.GetSaveInventory("Potion")
    if type(invPotions) ~= "table" or next(invPotions) == nil then return end

    local wanted = {}
    for k, v in pairs(Config.Potions) do
        if type(k) == "number" and type(v) == "string" and v ~= "" then
            wanted[string.lower(v)] = true
        elseif type(k) == "string" and v == true then
            wanted[string.lower(k)] = true
        end
    end
    if next(wanted) == nil then return end

    local activePotions = nil
    if Modules.PotionCmds and type(Modules.PotionCmds.GetActivePotions) == "function" then
        local okA, resA = callWithSavedIdentity(Modules.PotionCmds.GetActivePotions)
        if okA and type(resA) == "table" then
            activePotions = resA
        end
    end
    if not activePotions then
        local saveData = Runtime.Helpers.GetSaveData()
        activePotions = saveData and saveData.Potions or {}
    end

    local bestByPotionId = {}
    for uid, data in pairs(invPotions) do
        if type(data) == "table" and type(data.id) == "string" then
            local lowerId = string.lower(data.id)
            if wanted[lowerId] then
                local tier = math.max(1, math.floor(tonumber(data.tn or data.tier or 1) or 1))
                local prev = bestByPotionId[lowerId]
                if not prev or tier > prev.tier then
                    bestByPotionId[lowerId] = {
                        uid = tostring(uid),
                        id = data.id,
                        tier = tier,
                    }
                end
            end
        end
    end

    Runtime.Cache.PotionConsumeCooldown = Runtime.Cache.PotionConsumeCooldown or {}
    for lowerId, cand in pairs(bestByPotionId) do
        local nextAt = Runtime.Cache.PotionConsumeCooldown[lowerId] or 0
        if now >= nextAt then
            local isActive = false
            if type(activePotions) == "table" then
                local actEntry = activePotions[cand.id]
                if type(actEntry) == "table" then
                    for tKey, expData in pairs(actEntry) do
                        local actTier = tonumber(tKey) or cand.tier
                        local rem = (type(expData) == "table" and tonumber(expData.TimeLeft or expData.time)) or tonumber(expData) or 0
                        if actTier >= cand.tier and rem > 20 then
                            isActive = true
                            break
                        end
                    end
                end
            end
            if not isActive then
                local used = false
                if Modules.PotionCmds and type(Modules.PotionCmds.Consume) == "function" then
                    local okC, resC = callWithSavedIdentity(Modules.PotionCmds.Consume, cand.uid)
                    used = (okC and resC ~= false)
                elseif Modules.Network then
                    local okC, resC = pcall(Modules.Network.Invoke, "Potions_Consume", cand.uid, 1)
                    used = (okC and resC ~= false)
                end
                if used then
                    Runtime.Cache.PotionConsumeCooldown[lowerId] = now + 15.0
                    Log("INFO", "Consumed Potion [%s Tier %d]", cand.id, cand.tier)
                    task.wait(0.08)
                else
                    Runtime.Cache.PotionConsumeCooldown[lowerId] = now + 30.0
                end
            end
        end
    end
end

local AUTO_ENCHANT_WEIGHTS: { [string]: number } = {
    ["super lightning"] = 135,
    ["chest breaker"] = 130,
    ["treasure hunter"] = 120,
    ["happy pets"] = 115,
    ["strong pets"] = 110,
    ["criticals"] = 95,
    ["coins"] = 85,
    ["swift taps"] = 80,
    ["tap power"] = 75,
    ["diamonds"] = 60,
    ["speed"] = 40,
    ["lucky eggs"] = 10,
}

local function ScoreEnchantForMysteryStore(idStr: string, tier: number, copyRank: number): number
    local lower = string.lower(idStr)
    local base = AUTO_ENCHANT_WEIGHTS[lower] or 35
    -- Diminishing returns on 2nd/3rd duplicate copy so mixed Treasure Hunter + Strong Pets + Criticals + Coins wins
    local dupPenalty = (copyRank - 1) * 32
    return (base - dupPenalty) + (tier * 22)
end

local function EquipEnchantUidSafe(uidStr: string): boolean
    if Modules.EnchantCmds and type(Modules.EnchantCmds.Equip) == "function" then
        local okEq, resEq = callWithSavedIdentity(Modules.EnchantCmds.Equip, uidStr)
        return okEq and resEq ~= false
    elseif Modules.Network and type(Modules.Network.Fire) == "function" then
        local okF = pcall(Modules.Network.Fire, "Enchants_Equip", uidStr)
        return okF == true
    end
    return false
end

local function UnequipEnchantSlotSafe(slotNum: number): boolean
    if Modules.EnchantCmds and type(Modules.EnchantCmds.Unequip) == "function" then
        local okUn, resUn = callWithSavedIdentity(Modules.EnchantCmds.Unequip, slotNum)
        return okUn and resUn ~= false
    elseif Modules.Network and type(Modules.Network.Fire) == "function" then
        local okF = pcall(Modules.Network.Fire, "Enchants_ClearSlot", slotNum)
        return okF == true
    end
    return false
end

local function StepEquipEnchants()
    local now = os.clock()
    if (now - (Runtime.Cache.LastEnchantsStepAt or 0)) < 8.0 then return end
    Runtime.Cache.LastEnchantsStepAt = now

    local saveData = Runtime.Helpers.GetSaveData()
    local invEnchants = saveData and saveData.Inventory and saveData.Inventory.Enchant
    if type(invEnchants) ~= "table" or next(invEnchants) == nil then return end

    local maxSlots = 1
    if Modules.EnchantCmds and type(Modules.EnchantCmds.GetMaxEquippedEnchants) == "function" then
        local okM, m = callWithSavedIdentity(Modules.EnchantCmds.GetMaxEquippedEnchants)
        if okM and type(m) == "number" and m >= 1 then
            maxSlots = math.floor(m)
        end
    end

    local wantedCounts: { [string]: number } = {}
    local hasExplicitConfig = false
    if type(Config.Enchants) == "table" then
        for k, v in pairs(Config.Enchants) do
            if type(k) == "number" and type(v) == "string" and v ~= "" then
                local key = string.lower(v)
                wantedCounts[key] = (wantedCounts[key] or 0) + 1
                hasExplicitConfig = true
            elseif type(k) == "string" and type(v) == "number" and v > 0 then
                local key = string.lower(k)
                wantedCounts[key] = math.floor(v)
                hasExplicitConfig = true
            elseif type(k) == "string" and v == true then
                local key = string.lower(k)
                wantedCounts[key] = (wantedCounts[key] or 0) + 1
                hasExplicitConfig = true
            end
        end
    end

    local equippedMap = type(saveData.EquippedEnchants) == "table" and saveData.EquippedEnchants or {}
    local equippedCounts: { [string]: number } = {}
    local equippedUids: { [string]: number } = {}
    local equippedSlotsList = {}
    local occupiedCount = 0

    for slotKey, eqUid in pairs(equippedMap) do
        local slotNum = tonumber(slotKey)
        local uidStr = tostring(eqUid)
        if slotNum and uidStr ~= "" then
            occupiedCount = occupiedCount + 1
            equippedUids[uidStr] = (equippedUids[uidStr] or 0) + 1
            local item = invEnchants[uidStr] or invEnchants[eqUid]
            if type(item) == "table" and type(item.id) == "string" then
                local key = string.lower(item.id)
                local nextRank = (equippedCounts[key] or 0) + 1
                equippedCounts[key] = nextRank
                local tier = math.max(1, math.floor(tonumber(item.tn or item.tier or 1) or 1))
                table.insert(equippedSlotsList, {
                    slot = slotNum,
                    uid = uidStr,
                    id = item.id,
                    key = key,
                    tier = tier,
                    score = ScoreEnchantForMysteryStore(item.id, tier, nextRank),
                })
            else
                table.insert(equippedSlotsList, {
                    slot = slotNum,
                    uid = uidStr,
                    id = "Unknown",
                    key = "",
                    tier = 0,
                    score = -999,
                })
            end
        end
    end

    -- Mode A: Explicit user Config.Enchants (fill empty slots + upgrade lower-tier copies of configured enchants)
    if hasExplicitConfig then
        for wantKey, wantQty in pairs(wantedCounts) do
            local curQty = equippedCounts[wantKey] or 0
            local bestUid, bestTier, bestName = nil, -1, nil
            for uid, data in pairs(invEnchants) do
                local uidStr = tostring(uid)
                if type(data) == "table" and type(data.id) == "string" and string.lower(data.id) == wantKey then
                    local amt = math.max(1, math.floor(tonumber(data._am) or 1))
                    local availAmt = amt - (equippedUids[uidStr] or 0)
                    if availAmt >= 1 then
                        local tier = math.max(1, math.floor(tonumber(data.tn or data.tier or 1) or 1))
                        if tier > bestTier then
                            bestTier = tier
                            bestUid = uidStr
                            bestName = data.id
                        end
                    end
                end
            end
            if bestUid then
                if curQty < wantQty and occupiedCount < maxSlots then
                    if EquipEnchantUidSafe(bestUid) then
                        occupiedCount = occupiedCount + 1
                        Log("INFO", "Equipped Enchant [%s Tier %d]", tostring(bestName), bestTier)
                        task.wait(0.1)
                    end
                else
                    for _, eq in ipairs(equippedSlotsList) do
                        if eq.key == wantKey and bestTier > eq.tier then
                            if UnequipEnchantSlotSafe(eq.slot) then
                                task.wait(0.12)
                                if EquipEnchantUidSafe(bestUid) then
                                    Log("INFO", "Upgraded Enchant [%s T%d -> T%d]", tostring(bestName), eq.tier, bestTier)
                                end
                            end
                            return
                        end
                    end
                end
            end
        end
        return
    end

    -- Mode B: Auto-Best MysteryStore Enchants when Config.Enchants is empty {}
    if Config.AutoBestEnchantsWhenEmpty == false then return end

    local function findBestAvailableEnchant(simCounts: { [string]: number })
        local bestCand = nil
        for uid, data in pairs(invEnchants) do
            local uidStr = tostring(uid)
            if type(data) == "table" and type(data.id) == "string" and data._lk ~= true then
                local amt = math.max(1, math.floor(tonumber(data._am) or 1))
                local availAmt = amt - (equippedUids[uidStr] or 0)
                if availAmt >= 1 then
                    local key = string.lower(data.id)
                    local curCopies = simCounts[key] or 0
                    if curCopies < 3 then
                        local tier = math.max(1, math.floor(tonumber(data.tn or data.tier or 1) or 1))
                        local sc = ScoreEnchantForMysteryStore(data.id, tier, curCopies + 1)
                        if not bestCand or sc > bestCand.score then
                            bestCand = {
                                uid = uidStr,
                                id = data.id,
                                key = key,
                                tier = tier,
                                score = sc,
                            }
                        end
                    end
                end
            end
        end
        return bestCand
    end

    -- 1. Fill any empty unlocked enchant slots first
    while occupiedCount < maxSlots do
        local cand = findBestAvailableEnchant(equippedCounts)
        if not cand then break end
        if EquipEnchantUidSafe(cand.uid) then
            occupiedCount = occupiedCount + 1
            equippedUids[cand.uid] = (equippedUids[cand.uid] or 0) + 1
            equippedCounts[cand.key] = (equippedCounts[cand.key] or 0) + 1
            Log("INFO", "[DuckkEvent] Auto-Equipped Best Enchant [%s Tier %d]", cand.id, cand.tier)
            task.wait(0.12)
        else
            break
        end
    end

    -- 2. Swap out weakest equipped enchant if inventory holds a strictly stronger enchant (+15 score threshold)
    if #equippedSlotsList > 0 and occupiedCount >= maxSlots then
        table.sort(equippedSlotsList, function(a, b) return a.score < b.score end)
        local weakest = equippedSlotsList[1]
        local simCounts = table.clone(equippedCounts)
        if weakest.key ~= "" and (simCounts[weakest.key] or 0) > 0 then
            simCounts[weakest.key] = simCounts[weakest.key] - 1
        end
        local cand = findBestAvailableEnchant(simCounts)
        if cand and cand.score >= (weakest.score + 15) then
            if UnequipEnchantSlotSafe(weakest.slot) then
                task.wait(0.12)
                if EquipEnchantUidSafe(cand.uid) then
                    Log("INFO", "[DuckkEvent] Swapped Enchant Slot #%d: [%s T%d] -> [%s T%d]",
                        weakest.slot, weakest.id, weakest.tier, cand.id, cand.tier)
                end
            end
        end
    end
end

-- ============================================================================
-- 5. DUCKK CUSTOM EVENT ENGINE — UPDATE 104: SQUISHY TRADING! (MYSTERYSTORE)
-- ============================================================================
local DuckkEvent = {
    Onboarding = {},
    Levels = {},
    Upgrades = {},
    Decor = {},
    Boxes = {},
    Booth = {},
    Boosts = {},
    Combat = {},
    Fusion = {},
}

local activeFarmTarget: any = nil
local Craft = {}

local ROSTER_SLOT_DAMAGE: { [string]: number } = {}
do
    if MS and type(MS.ROSTER) == "table" and type(MS.SLOT_DAMAGE) == "table" then
        for _, entry in ipairs(MS.ROSTER) do
            if type(entry) == "table" and type(entry.Pet) == "string" and type(entry.Slot) == "number" then
                ROSTER_SLOT_DAMAGE[entry.Pet] = tonumber(MS.SLOT_DAMAGE[entry.Slot]) or 1
            end
        end
    else
        local fallbackRoster = {
            { "Butter Dooooog", 3 },
            { "Wax Platypus", 6 },
            { "Wax Narwhal", 12 },
            { "Dumpling Bear", 24 },
            { "Dumpling Elephant", 48 },
            { "Dumpling Dragon", 96 },
            { "Gel Bunny", 190 },
            { "Gel Ladybug", 380 },
            { "Gel Chameleon", 760 },
            { "Bead Jelly Shark", 1500 },
            { "Bead Jelly Agony", 3000 },
            { "Crystal Dumpling Monkey", 6000 },
        }
        for _, row in ipairs(fallbackRoster) do
            ROSTER_SLOT_DAMAGE[row[1]] = row[2]
        end
    end
end

function DuckkEvent.Onboarding.EnsureHoverboardHook()
    if Runtime.Cache.HoverboardPatched or not Modules.Signal or type(Modules.Signal.Invoked) ~= "function" then
        return
    end
    local okSig, sig = pcall(Modules.Signal.Invoked, "Hoverboard_IsEquipped")
    if not okSig or not sig then return end
    if type(sig) == "table" then
        if sig.OnInvoke == nil then
            sig.OnInvoke = function() return false end
        end
        Runtime.Cache.HoverboardPatched = true
        return
    end
    local ps = LocalPlayer:FindFirstChild("PlayerScripts")
    local scriptsFolder = ps and ps:FindFirstChild("Scripts")
    local gameFolder = scriptsFolder and scriptsFolder:FindFirstChild("Game")
    local hbScript = gameFolder and gameFolder:FindFirstChild("Hoverboard Manager")
    local hbAlive = (hbScript ~= nil) and hbScript:IsA("LocalScript") and hbScript.Enabled == true
    if not hbAlive then
        pcall(function()
            (sig :: any).OnInvoke = function() return false end
        end)
        Runtime.Cache.HoverboardPatched = true
    end
end

function DuckkEvent.Onboarding.EnsureMerchantHook()
    if not Modules.Network or type(Modules.Network.Fired) ~= "function" then
        return
    end

    if not Runtime.Cache.MerchantUpdateConnBound then
        local okSig, sig = pcall(Modules.Network.Fired, "Merchant_Updated")
        if okSig and sig and type(sig.Connect) == "function" then
            Runtime.Cache.MerchantUpdateConnBound = true
            BindConn(sig, function(payload, maybeData)
                if not IsRunning() then return end
                local mName = (Modules.MysteryMerchantUtil and Modules.MysteryMerchantUtil.MERCHANT) or "MysteryStoreDecorMerchant"
                local mData = nil
                if type(payload) == "table" then
                    mData = payload[mName] or ((payload.Offers or payload.Seed) and payload or nil)
                elseif payload == mName and type(maybeData) == "table" then
                    mData = maybeData
                end
                if type(mData) == "table" and type(mData.Seed) == "number" and type(mData.Offers) == "table" then
                    Runtime.Cache.DecorMerchantOfferCache = mData
                    local curLvl = tonumber(Runtime.Stats.StoreLevel) or 1
                    Runtime.Cache.DecorMerchantCachedFloor = (Modules.MysteryMerchantUtil and Modules.MysteryMerchantUtil.FloorTier)
                        and Modules.MysteryMerchantUtil.FloorTier(curLvl) or curLvl
                    Runtime.Cache.LastDecorBuyAt = 0
                end
            end)
        end
    end

    if not Runtime.Cache.ServerPushConnBound then
        local okPush, pushSig = pcall(Modules.Network.Fired, "Instancing_FireCustomFromServer")
        if okPush and pushSig and type(pushSig.Connect) == "function" then
            Runtime.Cache.ServerPushConnBound = true
            Runtime.Cache.LiveCustomers = Runtime.Cache.LiveCustomers or {}

            local function upsertCust(entry: any, ts: number)
                if type(entry) ~= "table" or type(entry.Id) ~= "string" then return end
                local liveMap = Runtime.Cache.LiveCustomers
                local prev = liveMap[entry.Id]
                liveMap[entry.Id] = {
                    Id = entry.Id,
                    Base = tonumber(entry.Base) or (prev and prev.Base),
                    Tier = tonumber(entry.Tier) or (prev and prev.Tier) or 1,
                    Want = tonumber(entry.Want) or (prev and prev.Want),
                    Slot = tonumber(entry.Slot) or (prev and prev.Slot),
                    QueueIndex = tonumber(entry.QueueIndex) or (prev and prev.QueueIndex),
                    WaitUntil = tonumber(entry.WaitUntil) or (prev and prev.WaitUntil),
                    At = ts,
                }
            end

            BindConn(pushSig, function(instId, pushName, payload)
                if not IsRunning() or instId ~= INSTANCE_ID or type(payload) ~= "table" then return end
                local liveMap = Runtime.Cache.LiveCustomers
                local nowTs = os.clock()

                if pushName == "MST_Customer" then
                    local kind = payload.Kind
                    if kind == "Snapshot" then
                        local list = type(payload.List) == "table" and payload.List or {}
                        local present: { [string]: boolean } = {}
                        for _, entry in ipairs(list) do
                            if type(entry) == "table" and type(entry.Id) == "string" then
                                present[entry.Id] = true
                                upsertCust(entry, nowTs)
                            end
                        end
                        for idKey in pairs(liveMap) do
                            if not present[idKey] then
                                liveMap[idKey] = nil
                            end
                        end
                    elseif kind == "Spawn" then
                        upsertCust(payload, nowTs)
                        if (tonumber(payload.Tier) or 1) >= 4 then
                            Runtime.Cache.LastCombineStepAt = 0
                            Runtime.Cache.LastLockSyncAt = 0
                        end
                    elseif kind == "Browse" then
                        local c = type(payload.Id) == "string" and liveMap[payload.Id] or nil
                        if c then
                            c.Slot = tonumber(payload.Slot)
                            c.WaitUntil = nil
                            c.At = nowTs
                        end
                    elseif kind == "Queue" then
                        local c = type(payload.Id) == "string" and liveMap[payload.Id] or nil
                        if c then
                            c.QueueIndex = tonumber(payload.Index)
                            c.At = nowTs
                        end
                    elseif kind == "Wait" then
                        local c = type(payload.Id) == "string" and liveMap[payload.Id] or nil
                        if c then
                            c.WaitUntil = tonumber(payload.Until)
                            c.At = nowTs
                            if (c.Tier or 1) >= 3 then
                                Runtime.Cache.LastRecallAt = 0
                                Runtime.Cache.LastLockSyncAt = 0
                            end
                        end
                    elseif kind == "Leave" then
                        if type(payload.Id) == "string" then
                            liveMap[payload.Id] = nil
                        end
                    elseif kind == "Clear" then
                        local targetBase = tonumber(payload.Base)
                        for k, v in pairs(liveMap) do
                            if targetBase == nil or v.Base == targetBase then
                                liveMap[k] = nil
                            end
                        end
                    end
                elseif pushName == "MST_Sale" then
                    local sIdx = tonumber(payload.Slot)
                    if sIdx then
                        for _, cust in pairs(liveMap) do
                            if cust.Slot == sIdx then
                                cust.Slot = nil
                            end
                        end
                    end
                    Runtime.Cache.LastEquipBestAt = 0
                    local curPlot = GetMyPlot()
                    if curPlot then
                        Runtime.Helpers.InvalidatePlotSave(curPlot, VAR.Booth)
                        Runtime.Helpers.InvalidatePlotSave(curPlot, VAR.Stats)
                    end
                elseif pushName == "MST_Order" then
                    Runtime.Cache.LastCombineStepAt = 0
                    Runtime.Cache.LastLockSyncAt = 0
                    Runtime.Cache.LastRecallAt = 0
                end
            end)
        end
    end
end

function DuckkEvent.Onboarding.EnsurePlot()
    ResolveEventCmdsSubmodules()
    local ic = Modules.InstancingCmds
    local isBusy = false
    if ic and type(ic.IsBusy) == "function" then
        local okB, b = pcall(ic.IsBusy)
        isBusy = (okB and b == true)
    end

    if IsInEventInstance() then
        if isBusy then
            Runtime.Stats.Phase = "Loading MysteryStore"
            return nil
        end
        local plot = GetMyPlot()
        if plot then
            Runtime.Cache.MissingPlotSince = 0
            return plot
        end
        local nowMissing = os.clock()
        if (Runtime.Cache.MissingPlotSince or 0) == 0 then
            Runtime.Cache.MissingPlotSince = nowMissing
        elseif (nowMissing - Runtime.Cache.MissingPlotSince) >= 15.0 and ic and type(ic.Leave) == "function" then
            Runtime.Cache.MissingPlotSince = 0
            Runtime.Cache.LastJoinAttemptAt = nowMissing + 3.0
            Log("WARN", "[DuckkEvent] Inside MysteryStore without bound plot for 15s; leaving to recover.")
            task.spawn(pcall, ic.Leave, true, true)
            return nil
        end
        Runtime.Stats.Phase = "Binding Store Plot"
        local waitUntil = os.clock() + 3.5
        while IsRunning() and IsInEventInstance() and os.clock() < waitUntil do
            plot = GetMyPlot()
            if plot then
                Runtime.Cache.MissingPlotSince = 0
                Log("INFO", "[DuckkEvent] Bound MysteryStore plot #%s", tostring(plot:GetId()))
                return plot
            end
            task.wait(0.15)
        end
        return nil
    end

    Runtime.Cache.MissingPlotSince = 0
    if not Config.AutoJoin then return nil end
    local now = os.clock()
    if isBusy or (now - (Runtime.Cache.LastJoinAttemptAt or 0)) < 3.0 then return nil end
    Runtime.Cache.LastJoinAttemptAt = now

    -- 1. Leave any other active PS99 instance before entering MysteryStore
    if ic and type(ic.IsInInstance) == "function" then
        local okAny, inOther = pcall(ic.IsInInstance)
        if okAny and inOther == true then
            local okCur, curId = pcall(ic.GetInstanceID)
            if not (okCur and curId == INSTANCE_ID) and type(ic.Leave) == "function" then
                Runtime.Stats.Phase = "Leaving Other Instance"
                Log("INFO", "[DuckkEvent] Leaving instance [%s] before MysteryStore entry", tostring(okCur and curId or "Unknown"))
                task.spawn(pcall, ic.Leave, true, true)
                return nil
            end
        end
    end

    -- 2. Auto-return to World 1 (8737899170) if spawned in Trading Plaza or an unstreamed World
    local w1PlaceId = (Modules.PlaceFile and Modules.PlaceFile.LocalPlaces and tonumber(Modules.PlaceFile.LocalPlaces.World1)) or 8737899170
    local tpCmds = Modules.TradingPlazaCmds
    if tpCmds and type(tpCmds.IsOnTradingPlaza) == "function" then
        local okTp, onTp = pcall(tpCmds.IsOnTradingPlaza)
        if okTp and onTp == true then
            Runtime.Stats.Phase = "Leaving Trading Plaza"
            if now >= (Runtime.Cache.NextWorldTeleportAt or 0) then
                Runtime.Cache.NextWorldTeleportAt = now + 20.0
                Log("INFO", "[DuckkEvent] Leaving Trading Plaza -> Main World (%d)", w1PlaceId)
                task.spawn(function()
                    local okReq = (type(tpCmds.RequestMainGame) == "function") and pcall(tpCmds.RequestMainGame) or false
                    if not okReq then
                        local ts = game:GetService("TeleportService")
                        pcall(ts.Teleport, ts, w1PlaceId, LocalPlayer)
                    end
                end)
            end
            return nil
        end
    end

    local things = Workspace:FindFirstChild("__THINGS")
    local instFolder = things and things:FindFirstChild("Instances")
    local msFolder = instFolder and instFolder:FindFirstChild(INSTANCE_ID)
    local instReady = (instFolder ~= nil) and (instFolder:GetAttribute("Ready") == true)
    local onMainWorld = true
    if Modules.WorldsUtil and type(Modules.WorldsUtil.GetWorld) == "function" then
        local okW, worldObj = pcall(Modules.WorldsUtil.GetWorld)
        if okW and worldObj == nil then onMainWorld = false end
    end
    if game.PlaceId ~= w1PlaceId and ((not onMainWorld and not msFolder) or (instReady and not msFolder)) then
        Runtime.Stats.Phase = "Teleporting to World 1"
        if now >= (Runtime.Cache.NextWorldTeleportAt or 0) then
            Runtime.Cache.NextWorldTeleportAt = now + 25.0
            Log("INFO", "[DuckkEvent] Teleporting from PlaceId=%s -> World 1 (%d)", tostring(game.PlaceId), w1PlaceId)
            local ts = game:GetService("TeleportService")
            pcall(ts.Teleport, ts, w1PlaceId, LocalPlayer)
        end
        return nil
    end

    DuckkEvent.Onboarding.EnsureHoverboardHook()
    Runtime.Stats.Phase = "Entering MysteryStore"
    Log("INFO", "[DuckkEvent] Entering %s instance...", tostring(INSTANCE_ID))

    if ic and type(ic.HeldModel) == "function" and Modules.Network and type(Modules.Network.Fire) == "function" then
        local okH, hm = pcall(ic.HeldModel, INSTANCE_ID)
        if not (okH and hm ~= nil) then
            pcall(Modules.Network.Fire, "Instancing_PrepareEnter", INSTANCE_ID)
        end
    end

    if ic and type(ic.Enter) == "function" then
        task.spawn(pcall, ic.Enter, INSTANCE_ID, true, true)
    elseif Modules.Network and type(Modules.Network.Invoke) == "function" then
        task.spawn(pcall, Modules.Network.Invoke, "Instancing_PlayerEnterInstance", INSTANCE_ID)
    end

    local deadline = os.clock() + 10.0
    while IsRunning() and os.clock() < deadline do
        local busyNow = false
        if ic and type(ic.IsBusy) == "function" then
            local okB2, b2 = pcall(ic.IsBusy)
            busyNow = (okB2 and b2 == true)
        end
        if IsInEventInstance() and not busyNow then
            local plot = GetMyPlot()
            if plot then
                if Runtime.Cache.LiveCustomers then
                    table.clear(Runtime.Cache.LiveCustomers)
                end
                Log("INFO", "[DuckkEvent] Entered MysteryStore plot #%s", tostring(plot:GetId()))
                return plot
            end
        end
        task.wait(0.2)
    end
    return nil
end

function DuckkEvent.Onboarding.StepTutorial(plot)
    if not Config.AutoTutorial or not plot then return end
    if Runtime.Cache.TutorialDonePlot == plot then return end
    if Runtime.Helpers.GetPlotSave(plot, VAR.Tutorial) == true then
        Runtime.Cache.TutorialDonePlot = plot
        return
    end
    local now = os.clock()
    if (now - (Runtime.Cache.LastTutorialInvokeAt or 0)) < 5.0 then return end
    Runtime.Cache.LastTutorialInvokeAt = now
    local ok, res = pcall(plot.Invoke, plot, NET.TutorialDone)
    if ok and res == true then
        Runtime.Cache.TutorialDonePlot = plot
        Runtime.Helpers.InvalidatePlotSave(plot, VAR.Tutorial)
    end
end

-- ============================================================================
-- 6. STORE ZONE LEVELS (LEVEL 1 -> 5) & WEIGHTED ROI UPGRADE REGISTER
-- ============================================================================
function DuckkEvent.Levels.GetLevel(plot): number
    local raw = plot and Runtime.Helpers.GetPlotSave(plot, VAR.Level) or 1
    if Modules.MysteryButtonsUtil and type(Modules.MysteryButtonsUtil.Level) == "function" then
        local ok, lvl = pcall(Modules.MysteryButtonsUtil.Level, raw)
        if ok and type(lvl) == "number" then return lvl end
    end
    local n = math.floor(tonumber(raw) or 1)
    return math.clamp(n, 1, 5)
end

function DuckkEvent.Levels.GetMaxLevel(): number
    return (MS and type(MS.LEVELS) == "table" and #MS.LEVELS > 0) and #MS.LEVELS or 5
end

function DuckkEvent.Levels.GetNextOffer(curLevel: number): (number?, number?)
    local maxLvl = DuckkEvent.Levels.GetMaxLevel()
    if curLevel >= maxLvl then return nil, nil end
    local nextLvl = curLevel + 1
    if Modules.MysteryButtonsUtil and type(Modules.MysteryButtonsUtil.CanBuy) == "function" then
        local ok, canBuy, _, _, price = pcall(Modules.MysteryButtonsUtil.CanBuy, curLevel, nextLvl)
        if ok and canBuy == true and type(price) == "number" then
            return nextLvl, price
        end
    elseif Modules.MysteryButtonsUtil and type(Modules.MysteryButtonsUtil.Price) == "function" then
        local okP, p = pcall(Modules.MysteryButtonsUtil.Price, nextLvl)
        if okP and type(p) == "number" then
            return nextLvl, p
        end
    end
    local fallbackPrices = { 0, 6000, 160000, 4300000, 115000000 }
    return nextLvl, fallbackPrices[nextLvl]
end

function DuckkEvent.Levels.Step(plot): (number, number?)
    local curLevel = DuckkEvent.Levels.GetLevel(plot)
    local maxLvl = DuckkEvent.Levels.GetMaxLevel()
    Runtime.Stats.StoreLevel = curLevel
    Runtime.Stats.MaxStoreLevel = maxLvl

    local nextLvl, nextPrice = DuckkEvent.Levels.GetNextOffer(curLevel)
    if not Config.AutoBuyLevels or not plot or not nextLvl or not nextPrice then
        return curLevel, nextPrice
    end

    local now = os.clock()
    if (now - (Runtime.Cache.LastLevelStepAt or 0)) < 0.10 then
        return curLevel, nextPrice
    end

    local coins = GetCurrency(COIN_ID)
    Runtime.Stats.Coins = coins
    if coins < nextPrice then
        return curLevel, nextPrice
    end

    Runtime.Cache.LastLevelStepAt = now
    while IsRunning() and nextLvl and nextPrice do
        coins = GetCurrency(COIN_ID)
        Runtime.Stats.Coins = coins
        if coins < nextPrice then break end

        local bought = false
        if not Runtime.Cache.LevelNeedsPad then
            local ok, res, reason = pcall(plot.Invoke, plot, NET.BuyLevel, nextLvl)
            if ok and res == true then
                bought = true
            elseif type(reason) == "string" and (string.find(string.lower(reason), "far") or string.find(string.lower(reason), "close")) then
                Runtime.Cache.LevelNeedsPad = true
            end
        end

        if not bought and Runtime.Cache.LevelNeedsPad and Modules.MysteryButtonsUtil then
            local okM, model = pcall(plot.GetModel, plot)
            local spot = (okM and model and Modules.MysteryButtonsUtil.ResolvedSpot) and Modules.MysteryButtonsUtil.ResolvedSpot(model, nextLvl) or nil
            if typeof(spot) == "CFrame" then
                WithMachineSession(function()
                    MoveNear(spot.Position, 3)
                    task.wait(0.18)
                    local ok2, res2 = pcall(plot.Invoke, plot, NET.BuyLevel, nextLvl)
                    bought = (ok2 and res2 == true)
                end)
            end
        end

        if not bought then break end
        Runtime.Helpers.RecordCoinsSpent(nextPrice)
        Runtime.Helpers.InvalidatePlotSave(plot, VAR.Level)
        Runtime.Helpers.InvalidatePlotSave(plot, VAR.Plinths)
        curLevel = nextLvl
        Runtime.Stats.StoreLevel = curLevel
        -- Immediately refresh Merchant FloorTier & Plinth/Upgrade timers on Store Level-Up!
        Runtime.Cache.DecorMerchantOfferCache = nil
        Runtime.Cache.DecorMerchantFetchedSeed = nil
        Runtime.Cache.LastDecorBuyAt = 0
        Runtime.Cache.LastDecorPlaceAt = 0
        Runtime.Cache.LastUpgradesStepAt = 0
        Runtime.Cache.AllUpgradesMaxed = false
        Log("INFO", "[DuckkEvent] Store Upgraded -> Level %d/%d (%s Store Coins)",
            curLevel, maxLvl, Runtime.Helpers.FormatCommas(nextPrice))
        nextLvl, nextPrice = DuckkEvent.Levels.GetNextOffer(curLevel)
        task.wait(0.02)
    end

    return curLevel, nextPrice
end

local UPGRADE_TRACKS = { "BoxDrops", "CustomerFlow", "BoothSlots", "PadSpeed", "CoinYield" }

local RUSH_UPGRADE_WEIGHTS: { [string]: number } = {
    BoxDrops = 4.0,
    CustomerFlow = 3.6,
    CoinYield = 3.3,
    PadSpeed = 2.9,
    BoothSlots = 2.5,
}

local ENDGAME_UPGRADE_WEIGHTS: { [string]: number } = {
    BoxDrops = 4.8,
    CustomerFlow = 4.5,
    PadSpeed = 3.1,
    BoothSlots = 2.9,
    CoinYield = 1.1,
}

function DuckkEvent.Upgrades.GetTier(trackKey: string): number
    if not Modules.EventUpgradeCmds or type(Modules.EventUpgradeCmds.GetTier) ~= "function" then
        return 0
    end
    local upgId = (Modules.UpgradesTypes and Modules.UpgradesTypes.Id and Modules.UpgradesTypes.Id(trackKey))
        or ("MysteryStore" .. trackKey)
    local ok, t = callWithSavedIdentity(Modules.EventUpgradeCmds.GetTier, upgId)
    return (ok and type(t) == "number") and math.max(0, math.floor(t)) or 0
end

function DuckkEvent.Upgrades.NextTrackOffer(trackKey: string, weights: { [string]: number })
    local upgTypes = Modules.UpgradesTypes
    local row = upgTypes and upgTypes.ROWS and upgTypes.ROWS[trackKey]
    if not row then return nil end

    local maxCaps = Config.UpgradeMaxTiers
    local capLimit = #row.Powers
    if type(maxCaps) == "table" then
        local c = maxCaps[trackKey] or maxCaps["MysteryStore" .. trackKey]
        if type(c) == "number" then
            if c <= 0 then return nil end
            capLimit = math.min(capLimit, c)
        end
    end

    local tier = DuckkEvent.Upgrades.GetTier(trackKey)
    if tier >= capLimit then return nil end

    local liveCost = (upgTypes.Price and upgTypes.Price(trackKey, tier + 1)) or row.Costs[tier + 1]
    if type(liveCost) ~= "number" or liveCost <= 0 then return nil end

    local prevPower = (tier >= 1 and tonumber(row.Powers[tier])) or 0
    local nextPower = tonumber(row.Powers[tier + 1]) or (prevPower + 5)
    local rawDelta = math.max(1, nextPower - prevPower)
    local normDelta = (trackKey == "BoothSlots") and (rawDelta * 12) or rawDelta
    local gainMult = math.clamp(normDelta / 10, 0.5, 4.0)

    local w = ((weights and weights[trackKey]) or 1.0) * gainMult
    if liveCost <= 15000 then
        w = w * 5.0
    end
    return {
        track = trackKey,
        upgId = (upgTypes.Id and upgTypes.Id(trackKey)) or ("MysteryStore" .. trackKey),
        nextTier = tier + 1,
        cost = liveCost,
        weightedCost = liveCost / w,
    }
end

function DuckkEvent.Upgrades.ComputeDecorReserve(plot, curLevel: number, coins: number): number
    if Config.DecorReserveCoins == false or curLevel < 4 then return 0 end
    local _, _, tierTotals, _, decorPct = DuckkEvent.Decor.ScanOwned(plot)
    local cap = (Modules.MysteryRarityUtil and Modules.MysteryRarityUtil.Cap and Modules.MysteryRarityUtil.Cap()) or 300
    if decorPct >= cap or (tierTotals[5] or 0) >= 8 then
        return 0
    end

    local refreshIn = 600
    if Modules.MysteryMerchantUtil and type(Modules.MysteryMerchantUtil.RefreshIn) == "function" then
        local okR, r = pcall(Modules.MysteryMerchantUtil.RefreshIn, Workspace:GetServerTimeNow())
        if okR and type(r) == "number" then refreshIn = r end
    end

    -- Check if current merchant shelf right now has an affordable high-tier decor waiting to be bought
    local liveOffers = DuckkEvent.Decor.GetLiveMerchantOffers(curLevel)
    for _, off in ipairs(liveOffers) do
        if off.stock > 0 and off.tier >= 3 and DuckkEvent.Decor.WantsTier(off.tier, tierTotals, curLevel) then
            if coins >= off.price * 0.5 then
                return off.price
            end
        end
    end

    if curLevel >= 5 then
        local epicPlus = (tierTotals[3] or 0) + (tierTotals[4] or 0) + (tierTotals[5] or 0)
        if epicPlus < 8 then
            return 20000000
        end
        if refreshIn <= 180 then
            if coins >= 350000000 then return 500000000 end
            if (tierTotals[4] or 0) + (tierTotals[5] or 0) < 8 then return 150000000 end
        end
    elseif curLevel == 4 and refreshIn <= 120 then
        return 20000000
    end
    return 0
end

function DuckkEvent.Upgrades.Step(plot, curLevel: number, nextLevelPrice: number?)
    if not Config.AutoUpgrades or not plot or not Modules.UpgradesTypes or not Modules.EventUpgradeCmds then return end
    local now = os.clock()
    if (now - (Runtime.Cache.LastUpgradesStepAt or 0)) < 0.12 then return end
    Runtime.Cache.LastUpgradesStepAt = now

    if Runtime.Cache.AllUpgradesMaxed and (now - (Runtime.Cache.AllUpgradesMaxedAt or 0)) < 15.0 then return end

    local maxLvl = DuckkEvent.Levels.GetMaxLevel()
    local weights = (curLevel >= maxLvl) and ENDGAME_UPGRADE_WEIGHTS or RUSH_UPGRADE_WEIGHTS

    for _ = 1, 30 do
        if not IsRunning() then break end
        local coins = GetCurrency(COIN_ID)
        Runtime.Stats.Coins = coins
        if coins <= 0 then break end

        local offers = {}
        for _, key in ipairs(UPGRADE_TRACKS) do
            local off = DuckkEvent.Upgrades.NextTrackOffer(key, weights)
            if off then table.insert(offers, off) end
        end
        if #offers == 0 then
            Runtime.Cache.AllUpgradesMaxed = true
            Runtime.Cache.AllUpgradesMaxedAt = os.clock()
            break
        end
        Runtime.Cache.AllUpgradesMaxed = false

        table.sort(offers, function(a, b)
            if a.weightedCost ~= b.weightedCost then return a.weightedCost < b.weightedCost end
            return a.cost < b.cost
        end)

        local decorReserve = DuckkEvent.Upgrades.ComputeDecorReserve(plot, curLevel, coins)
        local spendable = math.max(0, coins - decorReserve)

        -- Hold coins for next Store Level when >= 45% there (Level 5 gives +56% Box1-equiv drop rate & 8 Plinths)
        if nextLevelPrice and curLevel < maxLvl and coins >= (nextLevelPrice * 0.45) then
            local tinyFloor = math.min(15000, math.floor(nextLevelPrice * 0.06))
            spendable = math.min(spendable, math.max(tinyFloor, coins - nextLevelPrice))
        end

        local best = offers[1]
        local pick = nil
        if spendable >= best.cost then
            pick = best
        else
            for i = 2, #offers do
                local alt = offers[i]
                if spendable >= alt.cost and (alt.cost <= 15000 or alt.cost <= (best.cost * 0.35)) then
                    pick = alt
                    break
                end
            end
        end
        if not pick then break end

        local purchased = false
        if not Runtime.Cache.UpgradeNeedsPad then
            local okP, resP, errP = callWithSavedIdentity(Modules.EventUpgradeCmds.Purchase, pick.upgId)
            if okP and resP == true then
                purchased = true
            elseif type(errP) == "string" and (string.find(string.lower(errP), "far") or string.find(string.lower(errP), "machine")) then
                Runtime.Cache.UpgradeNeedsPad = true
            end
        end

        if not purchased and Runtime.Cache.UpgradeNeedsPad then
            WithPlotMachinePad(plot, (Modules.UpgradesTypes.MACHINE or "MysteryStoreUpgradeMachine"), function()
                local ok2, res2 = callWithSavedIdentity(Modules.EventUpgradeCmds.Purchase, pick.upgId)
                purchased = (ok2 and res2 == true)
            end, "MysteryStoreUpgradeMachine")
        end

        if not purchased then break end
        Runtime.Helpers.RecordCoinsSpent(pick.cost)
        Log("INFO", "[DuckkEvent] Upgrade Register [%s -> T%d] (%s Store Coins)",
            pick.track, pick.nextTier, Runtime.Helpers.FormatCommas(pick.cost))
        task.wait(0.01)
    end
end

-- ============================================================================
-- 7. DECOR MERCHANT 10-MIN SNIPER & AUTO PLINTH OPTIMIZER (+300% CAP)
-- ============================================================================
function DuckkEvent.Decor.GetTier(itemId: string): number
    if Modules.DecorTypes and type(Modules.DecorTypes.Piece) == "function" then
        local p = Modules.DecorTypes.Piece(itemId)
        if type(p) == "table" and type(p.Tier) == "number" then return p.Tier end
    end
    if Modules.MysteryMerchantUtil and type(Modules.MysteryMerchantUtil.TierOf) == "function" then
        local t = Modules.MysteryMerchantUtil.TierOf(itemId)
        if type(t) == "number" then return t end
    end
    return 0
end

function DuckkEvent.Decor.ScanOwned(plot)
    local curLevel = DuckkEvent.Levels.GetLevel(plot)
    local plinthCount = (Modules.DecorTypes and Modules.DecorTypes.PlinthCount and Modules.DecorTypes.PlinthCount(curLevel))
        or (3 + math.max(1, curLevel))

    local placedMap: { [number]: string } = {}
    local placedCount = 0
    local tierTotals = { 0, 0, 0, 0, 0 }

    local rawPlinths = plot and Runtime.Helpers.GetPlotSave(plot, VAR.Plinths)
    if type(rawPlinths) == "table" then
        for k, id in pairs(rawPlinths) do
            local slotIdx = tonumber(k)
            if slotIdx and slotIdx >= 1 and slotIdx <= plinthCount and type(id) == "string" then
                local t = DuckkEvent.Decor.GetTier(id)
                if t >= 1 then
                    placedMap[slotIdx] = id
                    placedCount = placedCount + 1
                    tierTotals[t] = (tierTotals[t] or 0) + 1
                end
            end
        end
    end

    local invList = {}
    local invMisc = Runtime.Helpers.GetSaveInventory("Misc")
    if type(invMisc) == "table" then
        for uid, d in pairs(invMisc) do
            if type(d) == "table" and type(d.id) == "string" and d._lk ~= true then
                local t = DuckkEvent.Decor.GetTier(d.id)
                if t >= 1 then
                    local amt = math.max(1, math.floor(tonumber(d._am) or 1))
                    tierTotals[t] = (tierTotals[t] or 0) + amt
                    table.insert(invList, {
                        uid = tostring(uid),
                        id = d.id,
                        tier = t,
                        amt = amt,
                    })
                end
            end
        end
    end
    table.sort(invList, function(a, b)
        if a.tier ~= b.tier then return a.tier > b.tier end
        return a.id < b.id
    end)

    local decorPct = 0
    if Modules.MysteryDecorUtil and type(Modules.MysteryDecorUtil.TierValues) == "function" then
        local okV, vals = pcall(Modules.MysteryDecorUtil.TierValues)
        if okV and type(vals) == "table" then
            for _, id in pairs(placedMap) do
                local t = DuckkEvent.Decor.GetTier(id)
                decorPct = decorPct + (tonumber(vals[t]) or 0)
            end
        end
    end

    Runtime.Stats.DecorPlacedCount = placedCount
    Runtime.Stats.DecorMaxPlinths = plinthCount
    Runtime.Stats.DecorRarityPct = decorPct
    return placedMap, invList, tierTotals, plinthCount, decorPct
end

function DuckkEvent.Decor.WantsTier(tier: number, tierTotals: { [number]: number }, curLevel: number): boolean
    if tier < 1 then return false end
    local maxPlinthsEver = 8
    local countAtOrAbove = 0
    for t = tier, 5 do
        countAtOrAbove = countAtOrAbove + (tierTotals[t] or 0)
    end
    if countAtOrAbove >= maxPlinthsEver then
        return false
    end
    -- Always want Mythical (5), Legendary (4), Epic (3) until 8 plinths are covered by >= that tier
    if tier >= 3 then
        return true
    end
    -- Rare (2) or Basic (1) only early if unlocked plinths are not even full yet
    local curPlinths = 3 + math.max(1, curLevel)
    local totalAll = 0
    for t = 1, 5 do totalAll = totalAll + (tierTotals[t] or 0) end
    return totalAll < curPlinths
end

function DuckkEvent.Decor.TryReadLiveSenvOffers()
    local merchantId = (Modules.MysteryMerchantUtil and Modules.MysteryMerchantUtil.MERCHANT) or "MysteryStoreDecorMerchant"
    local cachedTbl = Runtime.Cache.DecorMerchantSenvRef
    if type(cachedTbl) == "table" and type(cachedTbl[merchantId]) == "table" then
        return cachedTbl[merchantId]
    end
    if Runtime.Cache.DecorMerchantGcScanned then return nil end
    Runtime.Cache.DecorMerchantGcScanned = true

    local g = getfenv() :: any
    if type(g.filtergc) == "function" then
        pcall(function()
            local matches = g.filtergc("table", { Keys = { merchantId } }, false)
            if type(matches) == "table" then
                for _, tbl in ipairs(matches) do
                    local entry = type(tbl) == "table" and rawget(tbl, merchantId) or nil
                    if type(entry) == "table" and entry.Seed ~= nil and type(entry.Offers) == "table" then
                        Runtime.Cache.DecorMerchantSenvRef = tbl
                        return
                    end
                end
            end
        end)
    end
    return Runtime.Cache.DecorMerchantSenvRef and Runtime.Cache.DecorMerchantSenvRef[merchantId] or nil
end

function DuckkEvent.Decor.GetLiveMerchantOffers(curLevel: number)
    local mUtil = Modules.MysteryMerchantUtil
    if not mUtil or not mUtil.Cycle then return {}, nil end
    local nowSrv = Workspace:GetServerTimeNow()
    local expectedSeed = mUtil.Cycle(nowSrv)
    local curFloor = (mUtil.FloorTier and mUtil.FloorTier(curLevel)) or curLevel

    local rawState = Runtime.Cache.DecorMerchantOfferCache
    local floorChanged = (Runtime.Cache.DecorMerchantCachedFloor ~= nil) and (Runtime.Cache.DecorMerchantCachedFloor ~= curFloor)
    if not rawState or rawState.Seed ~= expectedSeed or floorChanged then
        local senvState = (not floorChanged) and DuckkEvent.Decor.TryReadLiveSenvOffers() or nil
        if type(senvState) == "table" and senvState.Seed == expectedSeed then
            rawState = senvState
            Runtime.Cache.DecorMerchantOfferCache = senvState
            Runtime.Cache.DecorMerchantCachedFloor = curFloor
        elseif Modules.Network and type(Modules.Network.Invoke) == "function"
            and (Runtime.Cache.DecorMerchantFetchedSeed ~= expectedSeed or Runtime.Cache.DecorMerchantFetchedFloor ~= curFloor)
        then
            Runtime.Cache.DecorMerchantFetchedSeed = expectedSeed
            Runtime.Cache.DecorMerchantFetchedFloor = curFloor
            local mName = mUtil.MERCHANT or "MysteryStoreDecorMerchant"
            local okM, allOffers = pcall(Modules.Network.Invoke, "Merchant_GetOffers")
            local mData = (okM and type(allOffers) == "table") and allOffers[mName] or nil
            if type(mData) == "table" and type(mData.Offers) == "table" then
                rawState = mData
                Runtime.Cache.DecorMerchantOfferCache = mData
                Runtime.Cache.DecorMerchantCachedFloor = curFloor
            end
        end
    end

    local discount = 1
    if Modules.MasteryCmds and type(Modules.MasteryCmds.GetPerkPower) == "function" then
        local okP, perk = callWithSavedIdentity(Modules.MasteryCmds.GetPerkPower, "Economy", "CheaperMerchants")
        if okP and type(perk) == "number" and perk > 0 and perk < 100 then
            discount = 1 - (perk / 100)
        end
    end

    local list = {}
    if type(rawState) == "table" and rawState.Seed == expectedSeed and type(rawState.Offers) == "table" then
        for slotKey, off in pairs(rawState.Offers) do
            local slotNum = tonumber(slotKey)
            local itemD = type(off) == "table" and off.ItemData and off.ItemData.data
            local priceD = type(off) == "table" and off.PriceData and off.PriceData.data
            local stock = type(off) == "table" and (tonumber(off.Stock) or 0) or 0
            local idStr = itemD and tostring(itemD.id or "") or ""
            local tier = DuckkEvent.Decor.GetTier(idStr)
            local rawPrice = (priceD and tonumber(priceD._am)) or (tier >= 1 and mUtil.Price and mUtil.Price(tier)) or 0
            if slotNum and tier >= 1 and stock > 0 and rawPrice > 0 then
                table.insert(list, {
                    slot = slotNum,
                    id = idStr,
                    tier = tier,
                    price = math.max(1, math.ceil(rawPrice * discount)),
                    stock = stock,
                    offerRef = off,
                })
            end
        end
    elseif mUtil.Shelf then
        local okS, shelf = pcall(mUtil.Shelf, expectedSeed, curLevel)
        if okS and type(shelf) == "table" then
            for idx, entry in ipairs(shelf) do
                if type(entry) == "table" and type(entry.id) == "string" and (tonumber(entry.tier) or 0) >= 1 then
                    local rawPrice = tonumber(entry.price) or 0
                    table.insert(list, {
                        slot = idx,
                        id = entry.id,
                        tier = entry.tier,
                        price = math.max(1, math.ceil(rawPrice * discount)),
                        stock = 1,
                        offerRef = nil,
                    })
                end
            end
        end
    end

    table.sort(list, function(a, b)
        if a.tier ~= b.tier then return a.tier > b.tier end
        return a.slot < b.slot
    end)
    return list, expectedSeed
end

function DuckkEvent.Decor.StepMerchant(plot, curLevel: number)
    if not Config.AutoBuyDecorMerchant or not plot or not Modules.Network or not Modules.MysteryMerchantUtil then return end
    local now = os.clock()
    if (now - (Runtime.Cache.LastDecorBuyAt or 0)) < 0.35 or (now - (Runtime.Cache.LastDecorBuyFailAt or 0)) < 3.0 then
        return
    end
    Runtime.Cache.LastDecorBuyAt = now

    local _, _, tierTotals = DuckkEvent.Decor.ScanOwned(plot)
    if (tierTotals[5] or 0) >= 8 then return end

    local offers, seed = DuckkEvent.Decor.GetLiveMerchantOffers(curLevel)
    if not seed or #offers == 0 then return end

    local merchantId = Modules.MysteryMerchantUtil.MERCHANT or "MysteryStoreDecorMerchant"
    Runtime.Cache.BoughtDecorSlots = Runtime.Cache.BoughtDecorSlots or {}
    if Runtime.Cache.BoughtDecorSeed ~= seed then
        Runtime.Cache.BoughtDecorSeed = seed
        table.clear(Runtime.Cache.BoughtDecorSlots)
    end

    local coins = GetCurrency(COIN_ID)
    for _, off in ipairs(offers) do
        if not IsRunning() then break end
        if not Runtime.Cache.BoughtDecorSlots[off.slot] and DuckkEvent.Decor.WantsTier(off.tier, tierTotals, curLevel) then
            local allowBudget = (off.tier >= 3 and coins >= off.price)
                or (off.tier < 3 and coins >= off.price and ((curLevel >= 3 and coins >= off.price * 1.6) or off.price <= (coins * 0.25)))
            if allowBudget then
                local qtyToBuy = math.min(off.stock, 8)
                for _ = 1, qtyToBuy do
                    if not DuckkEvent.Decor.WantsTier(off.tier, tierTotals, curLevel) then break end
                    coins = GetCurrency(COIN_ID)
                    if coins < off.price then break end

                    local okB, resB = pcall(Modules.Network.Invoke, "Merchant_RequestPurchase", merchantId, off.slot, false, seed)
                    if okB and resB == true then
                        Runtime.Helpers.RecordCoinsSpent(off.price)
                        Runtime.Stats.DecorBought = (Runtime.Stats.DecorBought or 0) + 1
                        tierTotals[off.tier] = (tierTotals[off.tier] or 0) + 1
                        if off.offerRef and type(off.offerRef.Stock) == "number" then
                            off.offerRef.Stock = math.max(0, off.offerRef.Stock - 1)
                        end
                        Log("INFO", "[DuckkEvent] Bought Decor [%s] (Tier %d, %s Coins)",
                            off.id, off.tier, Runtime.Helpers.FormatCommas(off.price))
                        task.wait(0.10)
                    else
                        Runtime.Cache.BoughtDecorSlots[off.slot] = true
                        Runtime.Cache.LastDecorBuyFailAt = os.clock()
                        break
                    end
                end
            end
        end
    end
end

function DuckkEvent.Decor.StepPlinths(plot)
    if not Config.AutoPlaceDecor or not plot then return end
    local now = os.clock()
    if (now - (Runtime.Cache.LastDecorPlaceAt or 0)) < 0.25 then return end
    Runtime.Cache.LastDecorPlaceAt = now

    local placedMap, invList, _, plinthCount = DuckkEvent.Decor.ScanOwned(plot)
    if #invList == 0 then return end

    -- 1. Fill any empty unlocked plinth first with highest-tier inventory Decor
    local invIdx = 1
    local function popBestInv()
        while invIdx <= #invList do
            local item = invList[invIdx]
            if item.amt > 0 then
                item.amt = item.amt - 1
                return item
            end
            invIdx = invIdx + 1
        end
        return nil
    end

    local changed = false
    for slot = 1, plinthCount do
        if placedMap[slot] == nil then
            local best = popBestInv()
            if not best then break end
            local okP, resP = pcall(plot.Invoke, plot, NET.PlaceDecor, slot, best.id)
            if okP and resP == true then
                placedMap[slot] = best.id
                changed = true
                Log("INFO", "[DuckkEvent] Placed Decor [%s] -> Plinth #%d", best.id, slot)
                task.wait(0.08)
            end
        end
    end

    -- 2. Upgrade any occupied plinth that holds a strictly weaker Decor than our best remaining inventory Decor
    while invIdx <= #invList do
        local best = invList[invIdx]
        if best.amt <= 0 then
            invIdx = invIdx + 1
        else
            local weakestSlot, weakestTier = nil, 99
            for slot = 1, plinthCount do
                local curId = placedMap[slot]
                if curId then
                    local t = DuckkEvent.Decor.GetTier(curId)
                    if t < weakestTier then
                        weakestTier = t
                        weakestSlot = slot
                    end
                end
            end
            if not weakestSlot or weakestTier >= best.tier then
                break
            end
            best.amt = best.amt - 1
            local okRem, resRem = pcall(plot.Invoke, plot, NET.PlaceDecor, weakestSlot, nil)
            if okRem and resRem == true then
                task.wait(0.06)
                local okPut, resPut = pcall(plot.Invoke, plot, NET.PlaceDecor, weakestSlot, best.id)
                if okPut and resPut == true then
                    placedMap[weakestSlot] = best.id
                    changed = true
                    Log("INFO", "[DuckkEvent] Swapped Plinth #%d -> [%s] (T%d -> T%d)",
                        weakestSlot, best.id, weakestTier, best.tier)
                    task.wait(0.08)
                end
            else
                break
            end
        end
    end

    if changed then
        Runtime.Helpers.InvalidatePlotSave(plot, VAR.Plinths)
        DuckkEvent.Decor.ScanOwned(plot)
    end
end

-- ============================================================================
-- 8. MAX-PROFIT BOX COMBINER, BOOTH LOCKS, ANTI-LEAK RECALL & JIT STOCK PAD
-- ============================================================================
function DuckkEvent.Boxes.GetBestStatPetAnchor()
    local invPets = Runtime.Helpers.GetSaveInventory("Pet")
    local bestUid: string? = nil
    local bestDmg = 1
    local bestId = "None"
    local usableTeamPets = 0

    if type(invPets) == "table" then
        local petsDir = Modules.Directory and Modules.Directory.Pets
        for uid, d in pairs(invPets) do
            if type(d) == "table" and type(d.id) == "string" then
                local amt = math.max(1, math.floor(tonumber(d._am) or 1))
                local pd = SafeDirLookup(petsDir, d.id)
                local chaseCat = Runtime.Helpers.GetChaseCategory(d.id, pd)
                local baseDmg = ROSTER_SLOT_DAMAGE[d.id]
                if chaseCat ~= nil then
                    usableTeamPets = usableTeamPets + amt
                elseif baseDmg then
                    usableTeamPets = usableTeamPets + amt
                    local mult = 1.0
                    local ptVal = tonumber(d.pt) or 0
                    if ptVal == 1 then
                        mult = 1.5
                    elseif ptVal == 2 then
                        mult = 2.0
                    end
                    if d.sh == true then
                        mult = mult * 1.75
                    end
                    local dmg = math.ceil(baseDmg * mult - 1e-6)
                    if dmg > bestDmg then
                        bestDmg = dmg
                        bestUid = tostring(uid)
                        bestId = d.id
                    end
                end
            end
        end
    end

    local maxEquipped = Runtime.Helpers.GetMaxEquippedPets()
    Runtime.Stats.BestStatPetDmg = bestDmg
    Runtime.Stats.BestStatPetId = bestId
    Runtime.Stats.UsableTeamPets = usableTeamPets
    Runtime.Stats.MaxEquippedPets = maxEquipped
    return bestUid, bestDmg, bestId, usableTeamPets, maxEquipped
end

function DuckkEvent.Boxes.GetMinSellRung(bestDmg: number, usableTeamPets: number, maxEquipped: number, mode: string, total5: number, basket4: number): number
    -- Progressive Power Bootstrap: fill equipped team slots & climb stat-pet ladder (3 -> 12 -> 96 -> 380+) before hoarding
    local targetTeam = math.min(maxEquipped, 15)
    if usableTeamPets < targetTeam or bestDmg < 12 then
        return 1
    elseif bestDmg < 96 then
        return 2
    elseif bestDmg < 380 or mode == "MAX_HUGE" then
        return 3
    end
    -- In TITANIC_HUGE_FAST & TITANIC_FIRST, Box 4 is ALWAYS unlocked (5x Box 4 gives 2.07x-2.50x more Titanics & 3.3x more Huges than 1x Box 5!)
    if mode == "TITANIC_HUGE_FAST" or mode == "TITANIC_FIRST" then
        return 4
    end
    local minBox5Before4 = math.max(0, math.floor(tonumber(Config.MinBox5BeforeBox4) or 1))
    local allowBox4 = (mode ~= "CELEBRITY_BOX5_FIRST") or (total5 >= minBox5Before4) or (basket4 > 0)
    return allowBox4 and 4 or 5
end

function DuckkEvent.Boxes.GetBoxRung(boxId: string): number?
    if type(boxId) ~= "string" then return nil end
    if Modules.BoxesTypes and type(Modules.BoxesTypes.Index) == "function" then
        local idx = Modules.BoxesTypes.Index(boxId)
        if type(idx) == "number" then return idx end
    end
    local n = tonumber(string.match(boxId, "^MysteryStore Box (%d+)$"))
    if n and n >= 1 and n <= 5 then return n end
    return nil
end

function DuckkEvent.Boxes.ScanState(plot)
    local invCounts = { 0, 0, 0, 0, 0 }
    local invStacks: { [number]: { { uid: string, amt: number } } } = { {}, {}, {}, {}, {} }

    local invLootbox = Runtime.Helpers.GetSaveInventory("Lootbox")
    if type(invLootbox) == "table" then
        for uid, d in pairs(invLootbox) do
            if type(d) == "table" and type(d.id) == "string" then
                local r = DuckkEvent.Boxes.GetBoxRung(d.id)
                if r and r >= 1 and r <= 5 then
                    local amt = math.max(1, math.floor(tonumber(d._am) or 1))
                    invCounts[r] = invCounts[r] + amt
                    table.insert(invStacks[r], { uid = tostring(uid), amt = amt })
                end
            end
        end
    end
    for r = 1, 5 do
        table.sort(invStacks[r], function(a, b) return a.amt > b.amt end)
    end

    local boothCounts = { 0, 0, 0, 0, 0 }
    local boothEntries = {}
    local totalBooth = 0
    local rawBooth = plot and Runtime.Helpers.GetPlotSave(plot, VAR.Booth)
    if type(rawBooth) == "table" then
        for k, entry in pairs(rawBooth) do
            local slotIdx = tonumber(k)
            if slotIdx and type(entry) == "table" and type(entry.Id) == "string" then
                local r = DuckkEvent.Boxes.GetBoxRung(entry.Id)
                if r and r >= 1 and r <= 5 then
                    boothCounts[r] = boothCounts[r] + 1
                    totalBooth = totalBooth + 1
                    table.insert(boothEntries, {
                        slot = slotIdx,
                        rung = r,
                        id = entry.Id,
                        uid = tostring(entry.Uid or ""),
                    })
                end
            end
        end
    end

    local boothBase = (Modules.UpgradesTypes and Modules.UpgradesTypes.BoothBase and Modules.UpgradesTypes.BoothBase()) or 6
    local boothBonus = (Modules.MysteryUpgradesUtil and Modules.MysteryUpgradesUtil.Power and Modules.MysteryUpgradesUtil.Power(LocalPlayer, "BoothSlots")) or 0
    local maxSlots = math.clamp(boothBase + math.floor(tonumber(boothBonus) or 0), boothBase, 12)

    local statsTbl = plot and Runtime.Helpers.GetPlotSave(plot, VAR.Stats)
    local sales = (type(statsTbl) == "table" and tonumber(statsTbl.Sales)) or 0

    Runtime.Stats.BoxCounts = invCounts
    Runtime.Stats.BoothBoxCounts = boothCounts
    Runtime.Stats.BoothCount = totalBooth
    Runtime.Stats.BoothMax = maxSlots
    Runtime.Stats.TotalSales = sales

    return invCounts, invStacks, boothCounts, boothEntries, totalBooth, maxSlots, sales
end

function DuckkEvent.Boxes.ResolveEffectiveStrategy(): string
    local baseStrat = string.upper(tostring(Config.Strategy or "TITANIC_HUGE_FAST"))
    if baseStrat ~= "TITANIC_HUGE_FAST"
        and baseStrat ~= "CELEBRITY_BOX5_FIRST"
        and baseStrat ~= "TITANIC_FIRST"
        and baseStrat ~= "MAX_HUGE"
    then
        baseStrat = "TITANIC_HUGE_FAST"
    end

    if Config.AutoPivotOnSoldOut == true and baseStrat ~= "MAX_HUGE" then
        local gargSold = (Workspace:GetAttribute("MysteryStoreSoldOut_GargStore") == true)
            or (LocalPlayer:GetAttribute("MysteryStoreLimit_GargStore") == true)
        local titanicSold = (Workspace:GetAttribute("MysteryStoreSoldOut_TitanicStore") == true)
            or (LocalPlayer:GetAttribute("MysteryStoreLimit_TitanicStore") == true)
        local hugeSold = (Workspace:GetAttribute("MysteryStoreSoldOut_HugeStore") == true)
            or (LocalPlayer:GetAttribute("MysteryStoreLimit_HugeStore") == true)
        if gargSold and titanicSold and not hugeSold then
            baseStrat = "MAX_HUGE"
        end
    end

    Runtime.Stats.EffectiveStrategy = baseStrat
    return baseStrat
end

function DuckkEvent.Booth.IsRushWindow(): boolean
    if Config.AutoStoreRush == false then return false end
    local rUtil = Modules.MysteryRushUtil
    if rUtil and type(rUtil.State) == "function" then
        local okR, st = pcall(rUtil.State)
        if okR and type(st) == "table" then
            if st.active == true then return true end
            if type(st.clock) == "number" and st.clock > 0 and type(st.now) == "number" then
                local nextIn = st.clock - (st.now % st.clock)
                if nextIn <= 35 then return true end
            end
        end
    else
        local endsAt = tonumber(Workspace:GetAttribute("MysteryStoreRushEnds")) or 0
        local nowSrv = Workspace:GetServerTimeNow()
        if nowSrv < endsAt then return true end
        local clk = tonumber(Workspace:GetAttribute("MysteryStoreRushClock")) or 0
        if clk > 0 and (clk - (nowSrv % clk)) <= 35 then return true end
    end
    return false
end

function DuckkEvent.Booth.GetActiveDemand(plot)
    ResolveEventCmdsSubmodules()
    local wantedCounts = { 0, 0, 0, 0, 0 }
    local basketCounts = { 0, 0, 0, 0, 0 }
    local waitingByRung = { 0, 0, 0, 0, 0 }
    local browsingSlots: { [number]: boolean } = {}

    -- 1. Active Celebrity Order basket (60s window — 1st Place guarantees a Celebrity spawn!)
    if Config.AutoCelebrityOrder ~= false and Modules.MysteryOrderUtil and type(Modules.MysteryOrderUtil.State) == "function" then
        local okO, ordState = pcall(Modules.MysteryOrderUtil.State)
        if okO and type(ordState) == "table" and ordState.active == true then
            local rawBasket = LocalPlayer:GetAttribute("MysteryStoreOrderBasket")
            local decoded = (type(rawBasket) == "string" and Modules.MysteryOrderUtil.Decode)
                and Modules.MysteryOrderUtil.Decode(rawBasket) or nil
            if type(decoded) == "table" then
                for _, r in ipairs(decoded) do
                    if type(r) == "number" and r >= 1 and r <= 5 then
                        basketCounts[r] = basketCounts[r] + 1
                        wantedCounts[r] = wantedCounts[r] + 1
                    end
                end
            end
        end
    end

    -- 2. Authoritative Server-Push MST_Customer Tracker (works 100% even when 3D Rigs are hidden/unstreamed)
    local sched = Modules.MysteryScheduleUtil
    local liveMap = Runtime.Cache.LiveCustomers
    local myPlotId = plot and tonumber(plot:GetId()) or nil
    if type(liveMap) == "table" and myPlotId ~= nil then
        local nowClk = os.clock()
        local nowSrv = Workspace:GetServerTimeNow()
        local pushWants = { 0, 0, 0, 0, 0 }
        for idKey, cust in pairs(liveMap) do
            local freshByAt = (nowClk - (cust.At or 0)) <= 120
            local freshByWait = (cust.WaitUntil ~= nil) and (cust.WaitUntil > (nowSrv - 2))
            if not freshByAt and not freshByWait then
                liveMap[idKey] = nil
            elseif cust.Base == myPlotId then
                local slotIdx = tonumber(cust.Slot)
                if slotIdx and slotIdx >= 1 then
                    browsingSlots[slotIdx] = true
                end
                local tier = tonumber(cust.Tier) or 1
                local r = (sched and sched.WantRung and sched.WantRung(tier, cust.Want))
                    or (tonumber(cust.Want))
                    or (tier >= 3 and tier or nil)
                if type(r) == "number" and r >= 2 and r <= 5 then
                    pushWants[r] = pushWants[r] + 1
                    if cust.WaitUntil ~= nil and cust.WaitUntil > nowSrv then
                        waitingByRung[r] = waitingByRung[r] + 1
                    end
                end
            end
        end
        for r = 2, 5 do
            if (basketCounts[r] + pushWants[r]) > wantedCounts[r] then
                wantedCounts[r] = basketCounts[r] + pushWants[r]
            end
        end
    end

    -- 3. Incoming / waiting customers from Panel.Incoming()
    if MS_Panel and type(MS_Panel.Incoming) == "function" then
        local okI, incoming = pcall(MS_Panel.Incoming)
        if okI and type(incoming) == "table" then
            local laneWants = { 0, 0, 0, 0, 0 }
            local hereWants = { 0, 0, 0, 0, 0 }
            for _, cust in ipairs(incoming) do
                if type(cust) == "table" and type(cust.Tier) == "number" then
                    local r = (sched and sched.WantRung and sched.WantRung(cust.Tier, cust.Want))
                        or (cust.Tier >= 3 and cust.Tier or nil)
                    if type(r) == "number" and r >= 2 and r <= 5 then
                        laneWants[r] = laneWants[r] + 1
                        if cust.Here == true then
                            hereWants[r] = hereWants[r] + 1
                        end
                    end
                end
            end
            for r = 2, 5 do
                if (basketCounts[r] + laneWants[r]) > wantedCounts[r] then
                    wantedCounts[r] = basketCounts[r] + laneWants[r]
                end
                if hereWants[r] > waitingByRung[r] then
                    waitingByRung[r] = hereWants[r]
                end
            end
        end
    end

    -- 4. Fallback Booth.WantedRungs(plot) & Booth.BrowsingTier(plot, slot)
    if plot and MS_Booth then
        if type(MS_Booth.WantedRungs) == "function" then
            local okW, map = pcall(MS_Booth.WantedRungs, plot)
            if okW and type(map) == "table" then
                for r, flagOn in pairs(map) do
                    local rn = tonumber(r)
                    if flagOn == true and rn and rn >= 2 and rn <= 5 and wantedCounts[rn] < 1 then
                        wantedCounts[rn] = 1
                    end
                end
            end
        end
        if type(MS_Booth.BrowsingTier) == "function" then
            for s = 1, 12 do
                if not browsingSlots[s] then
                    local okB, bt = pcall(MS_Booth.BrowsingTier, plot, s)
                    if okB and bt ~= nil then
                        browsingSlots[s] = true
                    end
                end
            end
        end
    end

    return wantedCounts, basketCounts, waitingByRung, browsingSlots
end

function DuckkEvent.Boxes.GetRatio(rung: number): number
    if Modules.MysteryCombineUtil and type(Modules.MysteryCombineUtil.Ratio) == "function" then
        local ok, r = pcall(Modules.MysteryCombineUtil.Ratio, rung)
        if ok and type(r) == "number" and r >= 2 then return math.floor(r) end
    end
    return 5
end

function DuckkEvent.Boxes.InvokeMerge(plot, uid: string, sets: number): boolean
    if sets <= 0 then return false end
    sets = math.min(sets, 1000)
    if not Runtime.Cache.CombineNeedsPad then
        local ok, res, why = pcall(plot.Invoke, plot, NET.CombineBoxes, uid, sets)
        if ok and res == true then
            return true
        elseif type(why) == "string" and (string.find(string.lower(why), "far") or string.find(string.lower(why), "machine")) then
            Runtime.Cache.CombineNeedsPad = true
        else
            return false
        end
    end
    local merged = false
    WithPlotMachinePad(plot, "MysteryStoreCombineMachine", function()
        local ok2, res2 = pcall(plot.Invoke, plot, NET.CombineBoxes, uid, sets)
        merged = (ok2 and res2 == true)
    end, "MysteryStoreCombineMachine")
    return merged
end

function DuckkEvent.Boxes.StepCombine(plot)
    if not Config.AutoCombine or not plot then return end
    local now = os.clock()
    if (now - (Runtime.Cache.LastCombineStepAt or 0)) < 0.12 then return end
    Runtime.Cache.LastCombineStepAt = now

    local _, bestStatDmg, _, usableTeamPets, maxEquipped = DuckkEvent.Boxes.GetBestStatPetAnchor()
    local invCounts, invStacks, boothCounts, _, totalBooth = DuckkEvent.Boxes.ScanState(plot)
    local mode = DuckkEvent.Boxes.ResolveEffectiveStrategy()
    local wantedCounts, basketCounts = DuckkEvent.Booth.GetActiveDemand(plot)
    local total5 = (invCounts[5] or 0) + (boothCounts[5] or 0)
    local minSellRung = DuckkEvent.Boxes.GetMinSellRung(bestStatDmg, usableTeamPets, maxEquipped, mode, total5, basketCounts[4] or 0)
    local basketActive = ((basketCounts[1] + basketCounts[2] + basketCounts[3] + basketCounts[4] + basketCounts[5]) > 0)

    -- Stage 1 Team Fill: do not merge Box 1 until full pet team is equipped & base stat pet >= 12
    local targetTeam = math.min(maxEquipped, 15)
    if minSellRung == 1 and usableTeamPets < targetTeam then
        return
    end

    for r = 1, 4 do
        if not IsRunning() then break end
        if mode == "MAX_HUGE" and r >= 3 then
            break
        end

        local ratio = DuckkEvent.Boxes.GetRatio(r)
        local keepInRung = basketCounts[r] or 0

        -- CRITICAL SERVER RULE: If Booth is empty (totalBooth == 0), server spawns 0 customers & blocks Box 2..5 on StockPad.
        -- Always keep 1x Box 1 ready as the Store-Open anchor whenever totalBooth == 0!
        if r == 1 then
            if minSellRung == 1 then
                keepInRung = math.max(keepInRung, math.max(0, 3 - (boothCounts[1] or 0)))
            elseif totalBooth == 0 then
                keepInRung = math.max(keepInRung, 1)
            end
        elseif r == 2 then
            if minSellRung == 2 then
                keepInRung = math.max(keepInRung, math.max(0, 2 - (boothCounts[2] or 0)))
            elseif minSellRung >= 4 and Config.OrderReserveEnable ~= false and not basketActive then
                -- Instant Celebrity Order 1st-place reserve (1x Box 2)
                keepInRung = math.max(keepInRung, 1)
            end
        elseif r == 3 then
            if minSellRung == 3 then
                keepInRung = math.max(keepInRung, math.max(0, 2 - (boothCounts[3] or 0)))
            elseif minSellRung >= 4 and Config.OrderReserveEnable ~= false and not basketActive then
                -- Instant Celebrity Order 1st-place + 35% BigSpender multi-basket reserve (2x Box 3)
                keepInRung = math.max(keepInRung, 2)
            end
        elseif r == 4 then
            total5 = (invCounts[5] or 0) + (boothCounts[5] or 0)
            local wantPowerSpike5 = (Config.FirstBox5PowerSpike ~= false) and (bestStatDmg < 1500) and (minSellRung >= 4) and (total5 < 1)
            local needCelebrityBox5 = (minSellRung >= 4) and ((total5 < 1) or ((wantedCounts[5] or 0) > total5))

            if minSellRung <= 3 and (boothCounts[4] or 0) == 0 and total5 == 0 then
                keepInRung = math.max(keepInRung, 1)
            elseif mode == "TITANIC_HUGE_FAST" then
                if wantPowerSpike5 or needCelebrityBox5 then
                    -- Celebrity (PickyFrom=3) CANNOT buy Box 4 unless rolling a 35% {5,4,4} basket!
                    -- Always keep >= 1x Box 5 ready so ZERO Celebrities ever walk away after 10s patience, while keeping 1x Box 4 for Pity BigSpender!
                    keepInRung = math.max(keepInRung, math.max(0, 1 - (boothCounts[4] or 0)))
                else
                    -- Once >= 1x Box 5 is secured, hold up to Box4PrimaryCap (default 8) Box 4s (2.0x more Titanics & 3.2x more Huges per Box1 than Box 5!)
                    local max5Wanted = math.max(2, wantedCounts[5] or 0)
                    if total5 >= max5Wanted then
                        break
                    end
                    local cap4 = math.max(2, math.floor(tonumber(Config.Box4PrimaryCap) or 8))
                    keepInRung = math.max(keepInRung, math.max(0, cap4 - (boothCounts[4] or 0)))
                end
            elseif mode == "TITANIC_FIRST" then
                local buf5 = math.max(1, math.floor(tonumber(Config.TitanicFirstBox5Buffer) or 2), wantedCounts[5] or 0)
                if total5 >= buf5 then
                    break
                end
            else
                -- CELEBRITY_BOX5_FIRST
                local target5 = math.max(1, math.floor(tonumber(Config.TargetBox5Buffer) or 4), wantedCounts[5] or 0)
                if total5 >= target5 then
                    local overflowKeep4 = math.max(0, math.floor(tonumber(Config.Box4OverflowKeep) or 2))
                    keepInRung = math.max(keepInRung, math.max(0, overflowKeep4 - (boothCounts[4] or 0)))
                end
            end
        end

        local mergeableTotal = math.max(0, (invCounts[r] or 0) - keepInRung)
        local maxSetsWanted = math.floor(mergeableTotal / ratio)
        if r == 4 then
            total5 = (invCounts[5] or 0) + (boothCounts[5] or 0)
            if mode == "TITANIC_HUGE_FAST" then
                local wantPowerSpike5 = (Config.FirstBox5PowerSpike ~= false) and (bestStatDmg < 1500) and (minSellRung >= 4) and (total5 < 1)
                local needImmediate5 = (total5 < 1) or ((wantedCounts[5] or 0) > total5)
                local max5Cap = (wantPowerSpike5 and (wantedCounts[5] or 0) <= 1)
                    and 1
                    or (needImmediate5 and math.max(1, wantedCounts[5] or 0) or math.max(2, wantedCounts[5] or 0))
                maxSetsWanted = math.min(maxSetsWanted, math.max(0, max5Cap - total5))
            else
                local target5 = (mode == "TITANIC_FIRST")
                    and math.max(1, math.floor(tonumber(Config.TitanicFirstBox5Buffer) or 2))
                    or math.max(1, math.floor(tonumber(Config.TargetBox5Buffer) or 4))
                if total5 < target5 then
                    local deficit5 = target5 - total5
                    local overflowKeep4 = (mode == "TITANIC_FIRST") and 999999 or math.max(0, math.floor(tonumber(Config.Box4OverflowKeep) or 2))
                    local afterDeficitAvail4 = mergeableTotal - (deficit5 * ratio)
                    local extraSets = (afterDeficitAvail4 > overflowKeep4) and math.floor((afterDeficitAvail4 - overflowKeep4) / ratio) or 0
                    maxSetsWanted = math.min(maxSetsWanted, deficit5 + extraSets)
                end
            end
        end

        if maxSetsWanted >= 1 then
            local mergedAny = false
            for _, st in ipairs(invStacks[r]) do
                if maxSetsWanted <= 0 then break end
                local stSets = math.min(maxSetsWanted, math.floor(st.amt / ratio))
                if stSets >= 1 then
                    if DuckkEvent.Boxes.InvokeMerge(plot, st.uid, stSets) then
                        maxSetsWanted = maxSetsWanted - stSets
                        Runtime.Stats.BoxesCombined = (Runtime.Stats.BoxesCombined or 0) + stSets
                        mergedAny = true
                        Log("INFO", "[DuckkEvent] Combined %dx Box %d -> %dx Box %d (%s)",
                            stSets * ratio, r, stSets, r + 1, mode)
                        task.wait(0.06)
                    else
                        break
                    end
                end
            end
            if mergedAny then
                invCounts, invStacks, boothCounts, _, totalBooth = DuckkEvent.Boxes.ScanState(plot)
            end
        end
    end
end

function DuckkEvent.Booth.ReadBoxLocks()
    if MS_Cmds and type(MS_Cmds.Instance) == "function" then
        local okI, inst = pcall(MS_Cmds.Instance)
        if okI and inst and type(inst.GetSavedValue) == "function" then
            local okV, locks = pcall(inst.GetSavedValue, inst, "BoxLocks")
            if okV and type(locks) == "table" then return locks end
        end
    end
    local saveData = Runtime.Helpers.GetSaveData()
    local iv = saveData and saveData.InstanceVars and saveData.InstanceVars.MysteryStore
    if type(iv) == "table" and type(iv.BoxLocks) == "table" then
        return iv.BoxLocks
    end
    return {}
end

function DuckkEvent.Booth.IsBoxLocked(locksTbl, rung: number): boolean
    if rung < 2 then return false end
    if MS and type(MS.BoxLocked) == "function" then
        local ok, res = pcall(MS.BoxLocked, locksTbl, rung)
        if ok and type(res) == "boolean" then return res end
    end
    local v = type(locksTbl) == "table" and locksTbl[tostring(rung)] or nil
    if v == nil then return rung >= 3 end
    return v == true
end

function DuckkEvent.Booth.FindStockPad(plot): BasePart?
    if not plot then return nil end
    local okM, model = pcall(plot.GetModel, plot)
    if not okM or not model then return nil end
    local sp = model:FindFirstChild("StockPad")
    if sp and sp:IsA("BasePart") then return sp end
    return nil
end

function DuckkEvent.Booth.Step(plot)
    if not plot then
        Runtime.Cache.WantStandOnStockPad = false
        return
    end

    local _, bestStatDmg, _, usableTeamPets, maxEquipped = DuckkEvent.Boxes.GetBestStatPetAnchor()
    local prevSales = tonumber(Runtime.Cache.LastObservedSales) or 0
    local invCounts, _, boothCounts, boothEntries, totalBooth, maxSlots, sales = DuckkEvent.Boxes.ScanState(plot)
    if sales > prevSales then
        Runtime.Cache.LastObservedSales = sales
        Runtime.Cache.LastEquipBestAt = 0
    end

    local mode = DuckkEvent.Boxes.ResolveEffectiveStrategy()
    local wantedCounts, basketCounts, waitingByRung, browsingSlots = DuckkEvent.Booth.GetActiveDemand(plot)
    local inRushWindow = DuckkEvent.Booth.IsRushWindow()

    local total4 = (invCounts[4] or 0) + (boothCounts[4] or 0)
    local total5 = (invCounts[5] or 0) + (boothCounts[5] or 0)
    local cap4 = math.max(2, math.floor(tonumber(Config.Box4PrimaryCap) or 8))
    local minSellRung = DuckkEvent.Boxes.GetMinSellRung(bestStatDmg, usableTeamPets, maxEquipped, mode, total5, basketCounts[4] or 0)
    Runtime.Stats.MinSellRung = minSellRung

    -- Unlock any rung >= minSellRung + Celebrity Order basket + Store Rush + Queue Anti-Clog (3+ Collectors clogging QueueMax=4) + Surplus Huge Overflow
    local forceUnlock4 = (minSellRung == 5) and ((boothCounts[5] or 0) == 0) and ((invCounts[5] or 0) == 0) and ((invCounts[4] or 0) > 0)
    local rushUnlock3 = inRushWindow and ((boothCounts[4] or 0) + (boothCounts[5] or 0) == 0) and ((invCounts[3] or 0) > 0)
    local queueUnclog3 = (mode == "TITANIC_HUGE_FAST") and ((waitingByRung[3] or 0) >= 3) and (total4 >= 3) and ((invCounts[3] or 0) >= 2)
    local surplusHugeUnlock3 = (mode == "TITANIC_HUGE_FAST") and (total5 >= 2) and (total4 >= cap4) and ((invCounts[3] or 0) >= 6)
    local unlockBox3Special = rushUnlock3 or queueUnclog3 or surplusHugeUnlock3

    local desiredLocks: { [number]: boolean } = {
        [2] = (minSellRung > 2) and ((basketCounts[2] or 0) <= 0),
        [3] = (minSellRung > 3) and (not unlockBox3Special) and ((basketCounts[3] or 0) <= 0),
        [4] = (minSellRung > 4) and (not forceUnlock4) and ((basketCounts[4] or 0) <= 0),
        [5] = false,
    }

    -- 1. Sync BoxLocks (BX_Hold)
    local now = os.clock()
    local curLocks = DuckkEvent.Booth.ReadBoxLocks()
    if (now - (Runtime.Cache.LastLockSyncAt or 0)) >= 0.5 then
        for r = 2, 5 do
            local wantLocked = desiredLocks[r]
            local isLocked = DuckkEvent.Booth.IsBoxLocked(curLocks, r)
            if isLocked ~= wantLocked then
                Runtime.Cache.LastLockSyncAt = now
                local okL, resL = pcall(plot.Invoke, plot, NET.LockBox, r, wantLocked)
                if okL and resL == true then
                    curLocks[tostring(r)] = wantLocked
                    Log("INFO", "[DuckkEvent] Box %d %s (minSell=B%d, %s)", r, wantLocked and "LOCKED" or "UNLOCKED", minSellRung, mode)
                    task.wait(0.06)
                end
            end
        end
    end

    -- Count desired boxes currently sitting on Booth
    local goodOnBooth = 0
    for r = 1, 5 do
        if r >= minSellRung or (basketCounts[r] or 0) > 0 or (r == 4 and forceUnlock4) or (r == 3 and unlockBox3Special) then
            goodOnBooth = goodOnBooth + (boothCounts[r] or 0)
        end
    end

    local padPart = DuckkEvent.Booth.FindStockPad(plot)
    local canStockAttr = padPart and padPart:GetAttribute("CanStock")
    local serverAllowsStock = (padPart ~= nil) and (canStockAttr ~= false)

    -- 2A. Emergency Non-Browsed Slot 1 Free: ONLY when CanStock==false (meaning Slots 2..N have no lower box for server auto-evict, leaving Slot 1!),
    -- free Slot 1 once (4s cooldown) and immediately latch StockingBatchActive so Box 4/5 lands cleanly on the Booth!
    local recalledThisTick = false
    local batchReadyForUrgent = (Runtime.Cache.StockingBatchActive == true) or ((now - (Runtime.Cache.LastStockBatchDoneAt or 0)) >= 2.0)
    if totalBooth >= maxSlots and canStockAttr == false and batchReadyForUrgent and #boothEntries > 1 and (now - (Runtime.Cache.LastRecallAt or 0)) >= 4.0 then
        local urgentRung: number? = nil
        local isPreseedOnly = false
        for r = 5, 2, -1 do
            if not desiredLocks[r] and (invCounts[r] or 0) > 0 then
                if (wantedCounts[r] or 0) > (boothCounts[r] or 0) then
                    urgentRung = r
                    isPreseedOnly = false
                    break
                elseif r >= 4 and r >= minSellRung and (boothCounts[r] or 0) == 0 and (now - (Runtime.Cache.LastPreseedRecallAt or 0)) >= 12.0 then
                    urgentRung = r
                    isPreseedOnly = true
                    break
                end
            end
        end
        if urgentRung ~= nil then
            local bestSlot: number? = nil
            local bestScore = 9999
            for _, bEntry in ipairs(boothEntries) do
                if bEntry.rung < urgentRung and bEntry.rung <= 2 and not browsingSlots[bEntry.slot] and (basketCounts[bEntry.rung] or 0) <= 0 then
                    local slotBias = (bEntry.slot == 1) and -50 or bEntry.slot
                    local score = (bEntry.rung * 100) + slotBias
                    if score < bestScore then
                        bestScore = score
                        bestSlot = bEntry.slot
                    end
                end
            end
            if bestSlot ~= nil then
                local recallTs = os.clock()
                Runtime.Cache.LastRecallAt = recallTs
                if isPreseedOnly then
                    Runtime.Cache.LastPreseedRecallAt = recallTs
                end
                local okUrg, resUrg = pcall(plot.Invoke, plot, NET.UnstockBox, bestSlot)
                if okUrg and resUrg == true then
                    recalledThisTick = true
                    Runtime.Cache.StockingBatchActive = true
                    Runtime.Cache.StockBatchStartedAt = recallTs
                    Runtime.Stats.BoxesRecalled = (Runtime.Stats.BoxesRecalled or 0) + 1
                    Runtime.Helpers.InvalidatePlotSave(plot, VAR.Booth)
                    Log("INFO", "[DuckkEvent] Freed Booth slot #%d for VIP/Order Box %d", bestSlot, urgentRung)
                end
            end
        end
    end

    -- 2B. Recall leaked unwanted Box 2/3 ONLY when off StockPad and server lock is already active (prevents re-stock ping-pong!)
    if not recalledThisTick
        and not Runtime.Cache.StockingBatchActive
        and Config.AutoUnstockLeak ~= false
        and not inRushWindow
        and minSellRung >= 2
        and goodOnBooth >= 1
        and #boothEntries > 1
        and (now - (Runtime.Cache.LastRecallAt or 0)) >= 2.0
    then
        for _, bEntry in ipairs(boothEntries) do
            if not browsingSlots[bEntry.slot] then
                local r = bEntry.rung
                local isWantedRung = (r == 1) or (r >= minSellRung) or ((basketCounts[r] or 0) > 0) or (r == 4 and forceUnlock4) or (r == 3 and unlockBox3Special)
                if not isWantedRung and DuckkEvent.Booth.IsBoxLocked(curLocks, r) == true then
                    Runtime.Cache.LastRecallAt = os.clock()
                    local okU, resU = pcall(plot.Invoke, plot, NET.UnstockBox, bEntry.slot)
                    if okU and resU == true then
                        Runtime.Stats.BoxesRecalled = (Runtime.Stats.BoxesRecalled or 0) + 1
                        Runtime.Helpers.InvalidatePlotSave(plot, VAR.Booth)
                        Log("INFO", "[DuckkEvent] Recalled leaked Box %d from Booth slot #%d (goodOnBooth=%d)", r, bEntry.slot, goodOnBooth)
                        break
                    end
                end
            end
        end
    end

    -- 3. BreakZone-Center Primary Anchor + Hysteresis Batch StockPad Trips:
    -- Standing on StockPad 24/7 is 65.5-102.8 studs from BreakZone, losing >55% Coins & rejecting back-row Orbs (>80 studs).
    -- Default anchor is BreakZone Center (<=57.2 studs to all 4 corners = 100% Orb/Pet/Tap capture); step onto StockPad ONLY in calm batches!
    local canStockNow = serverAllowsStock or recalledThisTick
    local anyUnlockedInv = (invCounts[1] or 0)
    local hasUnlockedUpperInv = false
    local hasActiveCustomerUrgent = false
    local hasSeed45Pending = false
    local boothCanAcceptUpper = (totalBooth < maxSlots) or ((boothCounts[1] or 0) > 0) or ((boothCounts[2] or 0) > 0) or recalledThisTick

    for r = 5, 2, -1 do
        if not desiredLocks[r] then
            local cnt = invCounts[r] or 0
            if cnt > 0 then
                anyUnlockedInv = anyUnlockedInv + cnt
                hasUnlockedUpperInv = true
                if boothCanAcceptUpper and canStockNow then
                    if (wantedCounts[r] or 0) > (boothCounts[r] or 0) then
                        hasActiveCustomerUrgent = true
                    elseif r >= 4 and r >= minSellRung and (boothCounts[r] or 0) == 0 then
                        hasSeed45Pending = true
                    end
                end
            end
        end
    end

    local lowWatermark = (maxSlots <= 4) and 1 or (inRushWindow and math.min(3, math.max(1, maxSlots - 1)) or 2)
    local minBatchBox1 = math.min(3, math.max(1, maxSlots - totalBooth))
    local cdElapsed = now - (Runtime.Cache.LastStockBatchDoneAt or 0)

    if Config.AutoStockBooth == false or padPart == nil then
        Runtime.Cache.StockingBatchActive = false
    elseif Config.PrimaryBreakZoneAnchor == false and Config.StandStillFastFarm ~= false then
        Runtime.Cache.StockingBatchActive = true
    elseif Runtime.Cache.StockingBatchActive then
        local batchAge = now - (Runtime.Cache.StockBatchStartedAt or now)
        local stillNeedFill = canStockNow and (
            hasActiveCustomerUrgent
            or hasSeed45Pending
            or (totalBooth < maxSlots and anyUnlockedInv > 0)
        )
        if not stillNeedFill or batchAge >= 3.0 then
            Runtime.Cache.StockingBatchActive = false
            Runtime.Cache.LastStockBatchDoneAt = now
        end
    else
        local startBatch = false
        if hasActiveCustomerUrgent and cdElapsed >= 2.0 then
            startBatch = true
        elseif totalBooth == 0 and anyUnlockedInv >= 1 and canStockNow and cdElapsed >= 2.0 then
            startBatch = true
        elseif hasSeed45Pending and cdElapsed >= 8.0 then
            startBatch = true
        elseif totalBooth <= lowWatermark and canStockNow and cdElapsed >= 8.0 then
            if hasUnlockedUpperInv or (invCounts[1] or 0) >= minBatchBox1 then
                startBatch = true
            end
        end
        if startBatch then
            Runtime.Cache.StockingBatchActive = true
            Runtime.Cache.StockBatchStartedAt = now
        end
    end

    local wantPad = (Runtime.Cache.StockingBatchActive == true)
    Runtime.Cache.WantStandOnStockPad = (wantPad and padPart ~= nil)
    Runtime.Cache.StockPadTargetPos = padPart and (padPart.Position + Vector3.new(0, (padPart.Size.Y * 0.5) + 2.8, 0)) or nil
    Runtime.Stats.StandingOnStockPad = Runtime.Cache.WantStandOnStockPad
end

-- ============================================================================
-- 9. ECONOMIC BOOST FILTER, SQUISHY GIFT OPENER & FALL SEASON PASS
-- ============================================================================
local function GetBoostTimerSeconds(boostId: string): number
    if not Modules.BoostCmds or type(Modules.BoostCmds.GetTimer) ~= "function" then return 0 end
    local ok, sec = callWithSavedIdentity(Modules.BoostCmds.GetTimer, boostId)
    return (ok and type(sec) == "number") and sec or 0
end

function DuckkEvent.Boosts.IsBoostAllowed(itemName: string, tier: number): boolean
    local cfg = Config.AllowedConsumableBoosts
    if type(cfg) ~= "table" then return false end
    local rule = cfg[itemName]
    if rule == nil or rule == false then return false end
    if rule == true then return true end
    if type(rule) == "table" then
        local t = math.floor(tonumber(tier) or 1)
        if type(rule[t]) == "boolean" then return rule[t] end
        if type(rule["Tier" .. tostring(t)]) == "boolean" then return rule["Tier" .. tostring(t)] end
    end
    return false
end

function DuckkEvent.Boosts.StepConsumables(plot)
    if not Config.AutoConsumeBoosts or not Modules.MysteryBoostsUtil or not Modules.Network then return end
    local now = os.clock()
    if (now - (Runtime.Cache.LastBoostsStepAt or 0)) < 3.0 then return end
    Runtime.Cache.LastBoostsStepAt = now

    if Config.BoostRequireSetup ~= false and plot then
        local placedCnt = tonumber(Runtime.Stats.DecorPlacedCount) or 0
        local box45 = (Runtime.Stats.BoxCounts[4] or 0) + (Runtime.Stats.BoxCounts[5] or 0)
            + (Runtime.Stats.BoothBoxCounts[4] or 0) + (Runtime.Stats.BoothBoxCounts[5] or 0)
        if placedCnt < 1 and (tonumber(Runtime.Stats.StoreLevel) or 1) < 3 and box45 < 1 then
            return
        end
    end

    local itemsMap = Modules.MysteryBoostsUtil.ITEMS or {
        CustomerRarity = "Customer Rarity Boost",
        BoxDrops = "Box Drops Boost",
    }
    local inv = Runtime.Helpers.GetSaveInventory("Consumable")
    if not inv or next(inv) == nil then return end

    local pauseLower = false
    local ff = Modules.FFlags
    if ff and type(ff.Get) == "function" and type(ff.Keys) == "table" and ff.Keys.Boosts_PauseLowerTiers ~= nil then
        local okF, valF = pcall(ff.Get, ff.Keys.Boosts_PauseLowerTiers)
        pauseLower = (okF and valF == true)
    end

    for axis, itemName in pairs(itemsMap) do
        local bId2 = Modules.MysteryBoostsUtil.Id and Modules.MysteryBoostsUtil.Id(axis, 2) or (itemName .. "2")
        local bId1 = Modules.MysteryBoostsUtil.Id and Modules.MysteryBoostsUtil.Id(axis, 1) or (itemName .. "1")
        local rem2 = GetBoostTimerSeconds(bId2)
        local rem1 = GetBoostTimerSeconds(bId1)
        local allow2 = DuckkEvent.Boosts.IsBoostAllowed(itemName, 2)
        local allow1 = DuckkEvent.Boosts.IsBoostAllowed(itemName, 1)

        local wantTier: number? = nil
        local wantBoostId: string? = nil
        if allow2 and rem2 <= 25 and (pauseLower or rem1 <= 25) then
            wantTier = 2
            wantBoostId = bId2
        end

        local chosenUid: string? = nil
        if wantTier == 2 then
            for uid, d in pairs(inv) do
                if type(d) == "table" and d._lk ~= true and tostring(d.id or d._id or "") == itemName then
                    local t = math.clamp(math.floor(tonumber(d.tn or d.tier or 1) or 1), 1, 2)
                    if t == 2 and (tonumber(d._am) or 1) >= 1 then
                        chosenUid = tostring(uid)
                        break
                    end
                end
            end
        end

        if not chosenUid and allow1 and rem2 <= 0 and rem1 <= 25 then
            wantTier = 1
            wantBoostId = bId1
            for uid, d in pairs(inv) do
                if type(d) == "table" and d._lk ~= true and tostring(d.id or d._id or "") == itemName then
                    local t = math.clamp(math.floor(tonumber(d.tn or d.tier or 1) or 1), 1, 2)
                    if t == 1 and (tonumber(d._am) or 1) >= 1 then
                        chosenUid = tostring(uid)
                        break
                    end
                end
            end
        end

        if chosenUid and wantBoostId and wantTier and (now - (Runtime.Cache.BoostConsumeCooldown[wantBoostId] or 0)) >= 5.0 then
            local okC, resC = pcall(Modules.Network.Invoke, "Consumables_Consume", chosenUid, 1)
            if okC and resC ~= false then
                Runtime.Cache.BoostConsumeCooldown[wantBoostId] = now
                Log("INFO", "[DuckkEvent] Activated Economic Boost [%s Tier %d]", itemName, wantTier)
                task.wait(0.08)
            end
        end
    end
end

function DuckkEvent.Boosts.StepSquishyGifts()
    if not Config.AutoOpenGifts then return end
    local now = os.clock()
    if (now - (Runtime.Cache.LastGiftAttemptAt or 0)) < 1.2 then return end

    local giftName, giftUid, giftAmt = Runtime.Helpers.ScanSquishyGiftBag()
    if not giftUid or giftAmt < 1 then return end

    Runtime.Cache.LastGiftAttemptAt = now
    local openQty = math.clamp(math.min(giftAmt, tonumber(Config.GiftBatchAmount) or 8), 1, 8)

    local opened = false
    if Modules.Signal and type(Modules.Signal.Invoke) == "function" then
        local okS, resS = callWithSavedIdentity(Modules.Signal.Invoke, "Lootbox_RequestOpen", giftName, openQty)
        if okS and resS == true then
            opened = true
            if Modules.PresentCmds and type(Modules.PresentCmds.Current) == "function" then
                task.delay(0.75, function()
                    if not IsRunning() then return end
                    callWithSavedIdentity(function()
                        if Modules.PresentCmds.OpenCurrent then
                            Modules.PresentCmds.OpenCurrent()
                        end
                        local cur = Modules.PresentCmds.Current()
                        if type(cur) == "table" then
                            for k, p in pairs(cur) do
                                if type(p) == "table" then p._destroyed = true end
                                cur[k] = nil
                            end
                        end
                    end)
                end)
            end
        end
    end

    if not opened then
        opened = OpenLootboxBatchSafe(giftUid, giftName, openQty)
    end

    if opened then
        Runtime.Stats.GiftsOpened = (Runtime.Stats.GiftsOpened or 0) + openQty
        Log("INFO", "[DuckkEvent] Opened %dx %s (Huge Wax Narwhal & Tradable Boosts)", openQty, giftName)
    else
        Runtime.Cache.LastGiftAttemptAt = now + 2.5
    end
end

function DuckkEvent.Boosts.StepForeverPackFree()
    if Config.AutoClaimForeverPackFree == false or not Modules.Network or type(Modules.Network.Invoke) ~= "function" then
        return
    end
    local now = os.clock()
    if (now - (Runtime.Cache.LastForeverPackCheckAt or 0)) < 20.0 then return end
    Runtime.Cache.LastForeverPackCheckAt = now

    local fpCfg = Modules.ForeverPackConfig
    local fpTypes = Modules.ForeverPacksTypes
    local loadedMap = fpCfg and type(fpCfg.Loaded) == "table" and fpCfg.Loaded or nil
    if not loadedMap then return end

    local saveData = Runtime.Helpers.GetSaveData()
    if not saveData then return end

    Runtime.Cache.ForeverPackFailUntil = Runtime.Cache.ForeverPackFailUntil or {}
    local nowSrv = Workspace:GetServerTimeNow()

    for packId, cfg in pairs(loadedMap) do
        local packStr = tostring(packId)
        if now >= (Runtime.Cache.ForeverPackFailUntil[packStr] or 0) and type(cfg) == "table" and type(cfg.saveKey) == "string" then
            local state = saveData[cfg.saveKey]
            local validTime = true
            if type(state) == "table" and fpTypes and type(fpTypes.ComputeEndTime) == "function" then
                if fpTypes.VersionNumber ~= nil and state.VersionNumber ~= fpTypes.VersionNumber then
                    validTime = false
                else
                    local okEnd, endTs = pcall(fpTypes.ComputeEndTime, state, nowSrv)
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
                    Runtime.Stats.ForeverPacksClaimed = (Runtime.Stats.ForeverPacksClaimed or 0) + 1
                    Runtime.Cache.LastEquipBestAt = 0
                    Log("INFO", "[DuckkEvent] Claimed FREE ForeverPack / Squishy Pack Slot #%d [%s]", nextIdx or 1, packStr)
                    task.wait(0.15)
                else
                    Runtime.Cache.ForeverPackFailUntil[packStr] = os.clock() + 60.0
                end
            end
        end
    end
end

function DuckkEvent.Boosts.StepEventPass()
    if not Config.AutoEventPass or not Modules.Network or not Modules.EventPassUtil or not Modules.EventPassTypes then return end
    local now = os.clock()
    if (now - (Runtime.Cache.LastPassCheckAt or 0)) < 15.0 then return end
    Runtime.Cache.LastPassCheckAt = now

    local passId = Modules.EventPassUtil.Current and Modules.EventPassUtil.Current() or ""
    if passId == "" then return end
    local ok, state = pcall(Modules.Network.Invoke, Modules.EventPassTypes.NET.Get, passId)
    if not ok or type(state) ~= "table" or state.Buying == false then return end
    if Modules.EventPassCmds and type(Modules.EventPassCmds.Apply) == "function" then
        callWithSavedIdentity(Modules.EventPassCmds.Apply, state)
    end
    local passCfg = Modules.EventPassUtil.Get and Modules.EventPassUtil.Get(passId)
    local weekSet = passCfg and Modules.EventPassUtil.WeekSet and Modules.EventPassUtil.WeekSet(passCfg, state.Week or 1)
    if not weekSet or type(weekSet.Tiers) ~= "table" then return end

    local stars = tonumber(state.Stars) or 0
    local spent = tonumber(state.Spent) or 0
    local owned = type(state.Owned) == "table" and state.Owned or {}
    local unlocks = type(state.TierUnlock) == "table" and state.TierUnlock or {}

    -- Iterate from highest unlocked tier downward so Tier 4 Huge Dumpling Bear is claimed immediately once unlocked
    for pass = 1, 2 do
        local tierStart = (pass == 1) and #weekSet.Tiers or 1
        local tierEnd = (pass == 1) and 1 or #weekSet.Tiers
        local tierStep = (pass == 1) and -1 or 1

        for tIdx = tierStart, tierEnd, tierStep do
            local cards = weekSet.Tiers[tIdx]
            if type(cards) == "table" and unlocks[tIdx] ~= nil and spent >= unlocks[tIdx] then
                for _, card in ipairs(cards) do
                    local soon = Modules.EventPassUtil.ComingSoon and Modules.EventPassUtil.ComingSoon(card)
                    local soldOut = Modules.EventPassUtil.SoldOut and Modules.EventPassUtil.SoldOut(card)
                    local gateOk = (not card.Gate) or (Modules.InstancingCmds and Modules.InstancingCmds.IsInInstance and Modules.InstancingCmds.IsInInstance(card.Gate) == true)
                    local premOk = (not card.Premium) or (state.Premium == true)
                    if not soon and not soldOut and gateOk and premOk and card.Key and not owned[card.Key] and type(card.Cost) == "number" and stars >= card.Cost then
                        local isChaseCard = false
                        if type(card.Item) == "function" then
                            local okIt, itemObj = pcall(card.Item)
                            local idStr = (okIt and itemObj and type(itemObj.GetId) == "function") and itemObj:GetId() or ""
                            if string.sub(tostring(idStr), 1, 5) == "Huge " or string.sub(tostring(idStr), 1, 8) == "Titanic " then
                                isChaseCard = true
                            end
                        end
                        if (pass == 1 and isChaseCard) or (pass == 2) then
                            local bOk, bRes = pcall(Modules.Network.Invoke, Modules.EventPassTypes.NET.Buy, passId, card.Key)
                            if bOk and bRes == true then
                                stars = stars - card.Cost
                                spent = spent + card.Cost
                                owned[card.Key] = true
                                Runtime.Stats.PassClaimed = (Runtime.Stats.PassClaimed or 0) + 1
                                Log("INFO", "[DuckkEvent] Claimed %s Pass [%s]", passId, tostring(card.Key))
                                task.wait(0.10)
                            end
                        end
                    end
                end
            end
        end
    end
end

-- ============================================================================
-- 10. MULTI-PET 1-1 SPREAD BREAKABLE FARMER, 15HZ TAP & 0MS ORBS
-- ============================================================================
function DuckkEvent.Combat.EquipBest()
    if not Config.AutoEquipBestPets or not Modules.PetCmds or type(Modules.PetCmds.EquipBest) ~= "function" then return end
    local now = os.clock()
    if (now - (Runtime.Cache.LastEquipBestAt or 0)) < 2.5 then return end
    Runtime.Cache.LastEquipBestAt = now
    callWithSavedIdentity(Modules.PetCmds.EquipBest)
end

function DuckkEvent.Combat.GetPets()
    if not Config.AutoPetFocus or not Modules.PlayerPet or not Modules.PlayerPet.GetByPlayer then return nil end
    local ok, pets = pcall(Modules.PlayerPet.GetByPlayer, LocalPlayer)
    if not ok or type(pets) ~= "table" then return nil end
    local list = {}
    for _, pet in pairs(pets) do
        if pet and not pet.destroyed and (pet.AIHold == nil or pet.AIHold == PET_HOLD_TAG or pet.AIHold == "PumpkinKaitun") then
            table.insert(list, pet)
        end
    end
    return list
end

function DuckkEvent.Combat.DirectPet(pet, model)
    if not pet or not model or not model.Parent then return end
    local okT, tType = pcall(pet.GetTargetType, pet)
    local okG, cur = pcall(pet.GetTarget, pet)
    if not okT or not okG or tType ~= "Breakable" or cur ~= model then
        pcall(pet.SetAnchored, pet, false)
        pcall(pet.SetTarget, pet, model)
    end
    pet.AIHold = PET_HOLD_TAG
end

function DuckkEvent.Combat.DispatchServerBulkJoin(assignments)
    if Config.InstantPetBulkJoin == false or not Modules.Network or type(Modules.Network.Fire) ~= "function" then
        return
    end
    Runtime.Cache.LastPetJoinedUid = Runtime.Cache.LastPetJoinedUid or {}
    Runtime.Cache.LastPetJoinedAt = Runtime.Cache.LastPetJoinedAt or {}
    local joinedUidMap = Runtime.Cache.LastPetJoinedUid
    local joinedAtMap = Runtime.Cache.LastPetJoinedAt
    local targetTypeId = (Modules.PetsTypes and Modules.PetsTypes.TargetTypeId and Modules.PetsTypes.TargetTypeId.Breakable) or 2

    local now = os.clock()
    local steerPayload: { [string]: any } = {}
    local latchPayload: { [string]: boolean } = {}
    local joinPayload: { [string]: string } = {}
    local anyChanged = false
    local anyUnlatched = false
    Runtime.Cache.UnlatchedPets = Runtime.Cache.UnlatchedPets or {}
    local unlatchedMap = Runtime.Cache.UnlatchedPets

    for _, item in ipairs(assignments) do
        local pet = item.pet
        local euid = pet and tostring(pet.euid or "") or ""
        local bUid = tostring(item.uid or "")
        if euid ~= "" and bUid ~= "" then
            if not unlatchedMap[euid] then
                unlatchedMap[euid] = true
                latchPayload[euid] = false
                anyUnlatched = true
            end
            if joinedUidMap[euid] ~= bUid or (now - (joinedAtMap[euid] or 0)) >= 4.5 then
                joinedUidMap[euid] = bUid
                joinedAtMap[euid] = now
                steerPayload[euid] = { t = targetTypeId, v = bUid }
                joinPayload[euid] = bUid
                anyChanged = true
            end
        end
    end

    if anyUnlatched then
        pcall(Modules.Network.Fire, "SW_Latch", latchPayload)
    end
    if anyChanged then
        pcall(Modules.Network.Fire, "SW_Steer", steerPayload)
        pcall(Modules.Network.Fire, "Breakables_JoinPetBulk", joinPayload)
    end
end

function DuckkEvent.Combat.FocusAllPets(model, targetUid: string?)
    local pets = DuckkEvent.Combat.GetPets()
    if not pets or #pets == 0 then return end
    Runtime.Cache.StickyPetTargets = Runtime.Cache.StickyPetTargets or {}
    local sticky = Runtime.Cache.StickyPetTargets
    Runtime.Cache.PetEngagedUids = Runtime.Cache.PetEngagedUids or {}
    local engaged = Runtime.Cache.PetEngagedUids
    table.clear(engaged)
    if targetUid then
        engaged[targetUid] = #pets
    end

    local assignments = {}
    for _, p in ipairs(pets) do
        DuckkEvent.Combat.DirectPet(p, model)
        if targetUid then
            local euid = tostring(p.euid or "")
            if euid ~= "" then
                sticky[euid] = targetUid
            end
            table.insert(assignments, { pet = p, uid = targetUid })
        end
    end
    if #assignments > 0 then
        DuckkEvent.Combat.DispatchServerBulkJoin(assignments)
    end
end

function DuckkEvent.Combat.SpreadPetsAcrossZone(zoneTargets)
    local pets = DuckkEvent.Combat.GetPets()
    if not pets or #pets == 0 or #zoneTargets == 0 then return end

    Runtime.Cache.StickyPetTargets = Runtime.Cache.StickyPetTargets or {}
    local sticky = Runtime.Cache.StickyPetTargets
    Runtime.Cache.PetEngagedUids = Runtime.Cache.PetEngagedUids or {}
    local engaged = Runtime.Cache.PetEngagedUids
    table.clear(engaged)

    local byUid: { [string]: any } = {}
    for _, entry in ipairs(zoneTargets) do
        if entry and entry.uid and entry.model and entry.model.Parent then
            byUid[entry.uid] = entry
        end
    end

    local maxPerTarget = math.max(1, math.ceil(#pets / math.max(1, #zoneTargets)))
    local assignments = {}
    local unassignedPets = {}

    -- Pass 1: Keep each pet glued to its current alive breakable (prevents mid-swing target resets when other breakables die!)
    for _, pet in ipairs(pets) do
        local euid = tostring(pet.euid or "")
        local curUid = (euid ~= "") and sticky[euid] or nil
        local entry = curUid and byUid[curUid] or nil
        if entry and (engaged[curUid] or 0) < maxPerTarget then
            engaged[curUid] = (engaged[curUid] or 0) + 1
            DuckkEvent.Combat.DirectPet(pet, entry.model)
            table.insert(assignments, { pet = pet, uid = entry.uid })
        else
            table.insert(unassignedPets, pet)
        end
    end

    -- Pass 2: Assign only newly freed pets to the highest-score breakable with the fewest pets currently attacking it
    for _, pet in ipairs(unassignedPets) do
        local bestEntry = nil
        local bestLoad = math.huge
        for _, entry in ipairs(zoneTargets) do
            if entry and entry.model and entry.model.Parent then
                local load = engaged[entry.uid] or 0
                if load < bestLoad then
                    bestLoad = load
                    bestEntry = entry
                    if load == 0 then
                        break
                    end
                end
            end
        end
        if bestEntry then
            local euid = tostring(pet.euid or "")
            if euid ~= "" then
                sticky[euid] = bestEntry.uid
            end
            engaged[bestEntry.uid] = (engaged[bestEntry.uid] or 0) + 1
            DuckkEvent.Combat.DirectPet(pet, bestEntry.model)
            table.insert(assignments, { pet = pet, uid = bestEntry.uid })
        end
    end

    if #assignments > 0 then
        DuckkEvent.Combat.DispatchServerBulkJoin(assignments)
    end
end

function Runtime.Helpers.EnsureBreakablesWakeHook()
    if Runtime.Cache.BreakablesWakeBound then return end
    local things = Workspace:FindFirstChild("__THINGS")
    local brkFolder = things and things:FindFirstChild("Breakables")
    if not brkFolder then return end
    Runtime.Cache.BreakablesWakeBound = true
    local function markDirty()
        Runtime.Cache.BreakablesDirty = true
    end
    BindConn(brkFolder.ChildRemoved, markDirty)
    BindConn(brkFolder.ChildAdded, markDirty)
end

function DuckkEvent.Combat.GetBreakZoneBounds(plot)
    local okM, model = pcall(plot.GetModel, plot)
    if not okM or not model then return nil end
    local ba = model:FindFirstChild("BreakArea")
    local bz = ba and ba:FindFirstChild("BREAK_ZONES")
    local part = bz and bz:FindFirstChildWhichIsA("BasePart")
    if part then
        return part.CFrame, part.Size
    end
    return nil
end

function DuckkEvent.Combat.BelongsToMyStore(model: Instance, attrs: any, plotId: any, areaTag: string, bzCf: CFrame?, bzSize: Vector3?): boolean
    if type(attrs) == "table" and attrs.Plot ~= nil then
        return tostring(attrs.Plot) == tostring(plotId)
    end
    local areaId = model:GetAttribute("AreaID")
    if type(areaId) == "string" then
        if areaId == areaTag or string.sub(areaId, -(#"_" .. #tostring(plotId))) == ("_" .. tostring(plotId)) then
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

local BREAKABLE_SCAN_CLASSES = { "Chest", "Comet", "Pinata", "LuckyBlock", "Coin", "Present", "Normal" }

function DuckkEvent.Combat.ScoreBreakable(breakableId: string, isChest: boolean, dist: number): number
    local lower = string.lower(breakableId)
    local tierBonus = 1000
    if isChest or string.find(lower, "vault", 1, true) or string.find(lower, "safe", 1, true) or string.find(lower, "chest", 1, true)
        or string.find(lower, "comet", 1, true) or string.find(lower, "pinata", 1, true) or string.find(lower, "jar", 1, true)
    then
        tierBonus = 9500
    elseif string.find(lower, "large", 1, true) or string.find(lower, "crate", 1, true) then
        tierBonus = 4000
    elseif string.find(lower, "medium", 1, true) then
        tierBonus = 2500
    end
    return tierBonus - (dist * 0.15)
end

function DuckkEvent.Combat.StepFarmTargeter(plot)
    if not Config.AutoFarm or not plot or not Modules.BreakableFrontend then
        activeFarmTarget = nil
        Runtime.Stats.ActiveTargetDesc = "Idle"
        ReleaseHeldPets()
        return
    end

    Runtime.Helpers.EnsureBreakablesWakeHook()
    local plotId = plot:GetId()
    local areaTag = "MysteryStoreZone_" .. tostring(plotId)
    local bzCf, bzSize = DuckkEvent.Combat.GetBreakZoneBounds(plot)
    local _, hrp = GetCharacter()
    local myPos = hrp and hrp.Position

    local targets = Runtime.Cache.TargetsBufA
    table.clear(targets)

    local function pushBreakableEntry(uid: any, data: any, fallbackClass: string)
        local m = data and data.model
        local attrs = data and data.clientAttributes
        if m and m.Parent and m:IsA("Model") and DuckkEvent.Combat.BelongsToMyStore(m, attrs, plotId, areaTag, bzCf, bzSize) then
            local clsName = tostring((data and data.class) or m:GetAttribute("BreakableClass") or fallbackClass)
            local isSpecial = (clsName ~= "Normal")
            local pos = m:GetPivot().Position
            local dist = myPos and HorizontalDist(myPos, pos) or 0
            local bId = tostring((data and (data.breakableId or data.id)) or m:GetAttribute("BreakableID") or clsName)
            local score = DuckkEvent.Combat.ScoreBreakable(bId, isSpecial, dist)
            table.insert(targets, {
                uid = tostring(uid),
                model = m,
                pos = pos,
                id = bId,
                isChest = isSpecial,
                dist = dist,
                score = score,
            })
        end
    end

    if type(Modules.BreakableFrontend.AllByInstanceAndClasses) == "function" then
        local okAll, mergedMap = pcall(Modules.BreakableFrontend.AllByInstanceAndClasses, table.unpack(BREAKABLE_SCAN_CLASSES))
        if okAll and type(mergedMap) == "table" then
            for uid, data in pairs(mergedMap) do
                pushBreakableEntry(uid, data, "Normal")
            end
        end
    else
        for _, cls in ipairs(BREAKABLE_SCAN_CLASSES) do
            local ok, map = pcall(Modules.BreakableFrontend.AllByInstanceAndClass, cls)
            if ok and type(map) == "table" then
                for uid, data in pairs(map) do
                    pushBreakableEntry(uid, data, cls)
                end
            end
        end
    end

    Runtime.Cache.TapTargets = targets

    -- Stand-Still Fast Farm: lock character motionless at BreakZone center (<=57.2 studs to all 4 corners = 100% server orb/breakable range),
    -- stepping onto StockPad ONLY during brief batch refills!
    if Config.AutoTeleportToTarget and not IsMoveLocked() and hrp then
        if Runtime.Cache.WantStandOnStockPad and typeof(Runtime.Cache.StockPadTargetPos) == "Vector3" then
            Runtime.Cache.WasAtStockPad = true
            local spPos = Runtime.Cache.StockPadTargetPos
            if HorizontalDist(hrp.Position, spPos) > 3.2 or math.abs(hrp.Position.Y - spPos.Y) > 6 then
                pcall(function()
                    hrp.AssemblyLinearVelocity = Vector3.zero
                    hrp.AssemblyAngularVelocity = Vector3.zero
                end)
                hrp.CFrame = CFrame.new(spPos)
            end
        elseif Config.StandStillFastFarm ~= false and bzCf then
            local anchorPos = bzCf.Position + Vector3.new(0, 3.0, 0)
            local movedFromPad = (Runtime.Cache.WasAtStockPad == true)
            if HorizontalDist(hrp.Position, anchorPos) > 4.0 or math.abs(hrp.Position.Y - anchorPos.Y) > 6 then
                pcall(function()
                    hrp.AssemblyLinearVelocity = Vector3.zero
                    hrp.AssemblyAngularVelocity = Vector3.zero
                end)
                hrp.CFrame = CFrame.new(anchorPos)
            end
            if movedFromPad then
                Runtime.Cache.WasAtStockPad = false
                if Runtime.Helpers.RequeueRecentOrbsAfterReturn then
                    pcall(Runtime.Helpers.RequeueRecentOrbsAfterReturn)
                end
            end
        elseif #targets > 0 then
            Runtime.Cache.WasAtStockPad = false
            table.sort(targets, function(a, b) return a.score > b.score end)
            local chosenMove = targets[1]
            if chosenMove.dist > 15 then
                MoveNear(chosenMove.pos, 13)
            end
        end
    end

    if #targets == 0 then
        activeFarmTarget = nil
        Runtime.Stats.ActiveTargetDesc = Runtime.Cache.WantStandOnStockPad and "Restocking Booth" or "Waiting Breakables"
        return
    end

    table.sort(targets, function(a, b) return a.score > b.score end)
    local chosen = targets[1]
    activeFarmTarget = chosen
    Runtime.Stats.ActiveTargetUid = chosen.uid
    Runtime.Stats.ActiveTargetDesc = Runtime.Cache.WantStandOnStockPad
        and ("Restocking + " .. chosen.id)
        or chosen.id

    if chosen.isChest or Config.AutoSpreadZoneBreakables == false or #targets <= 1 then
        DuckkEvent.Combat.FocusAllPets(chosen.model, chosen.uid)
    else
        DuckkEvent.Combat.SpreadPetsAcrossZone(targets)
    end
end

function DuckkEvent.Boosts.StepAccountProgression()
    if not Modules.Network then return end
    local now = os.clock()

    -- 1. Playtime Free Gifts (1..12 via "Redeem Free Gift")
    if Config.AutoClaimFreePlaytimeGifts ~= false and type(Modules.Network.Invoke) == "function" and (now - (Runtime.Cache.LastFreeGiftStepAt or 0)) >= 12.0 then
        Runtime.Cache.LastFreeGiftStepAt = now
        local saveData = Runtime.Helpers.GetSaveData()
        local fgDir = Modules.Directory and Modules.Directory.FreeGifts
        if type(saveData) == "table" and type(fgDir) == "table" then
            Runtime.Cache.FreeGiftFailUntil = Runtime.Cache.FreeGiftFailUntil or {}
            local redeemedSet: { [number]: boolean } = {}
            if type(saveData.FreeGiftsRedeemed) == "table" then
                for k, v in pairs(saveData.FreeGiftsRedeemed) do
                    local nVal = tonumber(v)
                    local nKey = tonumber(k)
                    if v == true and nKey then
                        redeemedSet[nKey] = true
                    elseif nVal then
                        redeemedSet[nVal] = true
                    end
                end
            end
            local baseTime = tonumber(saveData.FreeGiftsTime) or 0
            local sessionSec = math.max(0, os.time() - (tonumber(Runtime.Stats.StartTime) or os.time()))
            local estPlaytime = baseTime + sessionSec

            for giftId = 1, 12 do
                if not redeemedSet[giftId] and now >= (Runtime.Cache.FreeGiftFailUntil[giftId] or 0) then
                    local entry = SafeDirLookup(fgDir, tostring(giftId)) or SafeDirLookup(fgDir, giftId)
                    local reqSec = (type(entry) == "table" and tonumber(entry.waitTime or entry.WaitTime or entry.Seconds))
                        or ((giftId == 1) and 0 or 999999)
                    if estPlaytime >= reqSec then
                        local okG, resG = pcall(Modules.Network.Invoke, "Redeem Free Gift", giftId)
                        if okG and resG ~= false then
                            Runtime.Stats.FreeGiftsClaimed = (Runtime.Stats.FreeGiftsClaimed or 0) + 1
                            Log("INFO", "[DuckkEvent] Claimed Playtime Free Gift #%d", giftId)
                            task.wait(0.10)
                        else
                            Runtime.Cache.FreeGiftFailUntil[giftId] = os.clock() + 45.0
                        end
                        break
                    end
                end
            end
        end
    end

    -- 2. Rank Rewards, Rank-Up & Pet Equip Slots Unlocker ("EquipSlotsMachine_RequestPurchase")
    if Config.AutoRankAndPetSlots ~= false and (now - (Runtime.Cache.LastRankSlotsStepAt or 0)) >= 20.0 then
        Runtime.Cache.LastRankSlotsStepAt = now
        local saveData = Runtime.Helpers.GetSaveData()
        if type(saveData) == "table" then
            local curRank = math.max(1, math.floor(tonumber(saveData.Rank) or 1))
            local curStars = math.max(0, math.floor(tonumber(saveData.RankStars) or 0))
            local ranksDir = Modules.Directory and Modules.Directory.Ranks
            local rankEntry = nil
            if type(ranksDir) == "table" then
                for _, rData in pairs(ranksDir) do
                    if type(rData) == "table" and tonumber(rData.rankNumber) == curRank then
                        rankEntry = rData
                        break
                    end
                end
            end

            if curStars > (Runtime.Cache.LastClaimedRankStars or 0) and type(Modules.Network.Fire) == "function" then
                Runtime.Cache.LastClaimedRankStars = curStars
                pcall(Modules.Network.Fire, "Ranks_ClaimAll")
                task.wait(0.08)
                pcall(Modules.Network.Fire, "Ranks_RankUp")
            end

            local diamonds = GetCurrency("Diamonds")
            local curPurchased = math.max(0, math.floor(tonumber(saveData.PetSlotsPurchased) or 0))
            local maxPurchasable = (type(rankEntry) == "table" and tonumber(rankEntry.maxSlotsPurchasable or rankEntry.MaxSlotsPurchasable)) or nil
            local slotTryKey = tostring(curRank) .. ":" .. tostring(curPurchased)
            Runtime.Cache.PetSlotFailUntil = Runtime.Cache.PetSlotFailUntil or {}

            if diamonds >= 2500
                and (maxPurchasable == nil or curPurchased < maxPurchasable)
                and now >= (Runtime.Cache.PetSlotFailUntil[slotTryKey] or 0)
                and type(Modules.Network.Invoke) == "function"
            then
                local nextSlot = curPurchased + 1
                local okS, resS = pcall(Modules.Network.Invoke, "EquipSlotsMachine_RequestPurchase", nextSlot)
                if okS and resS == true then
                    Runtime.Cache.LastEquipBestAt = 0
                    Log("INFO", "[DuckkEvent] Purchased Pet Equip Slot #%d (Team Size Increased!)", nextSlot)
                    task.wait(0.10)
                    DuckkEvent.Combat.EquipBest()
                else
                    Runtime.Cache.PetSlotFailUntil[slotTryKey] = os.clock() + 90.0
                end
            end
        end
    end

    -- 3. Auto Consume Pet Toys (Toy Bone = +Pet Dmg, Squeaky Toy = +Pet Attack Speed, Toy Ball = +200% Pet Speed)
    if Config.AutoConsumeToys ~= false
        and IsInEventInstance()
        and type(Modules.Network.Invoke) == "function"
        and (now - (Runtime.Cache.LastToysStepAt or 0)) >= 12.0
    then
        Runtime.Cache.LastToysStepAt = now
        local invMisc = Runtime.Helpers.GetSaveInventory("Misc")
        local buffsDir = Modules.Directory and Modules.Directory.Buffs
        if type(invMisc) == "table" then
            Runtime.Cache.ToyCooldown = Runtime.Cache.ToyCooldown or {}
            local toySpecs = {
                { id = "Squeaky Toy", remote = "SqueakyToy_Consume" },
                { id = "Toy Bone", remote = "ToyBone_Consume" },
                { id = "Toy Ball", remote = "ToyBall_Consume" },
            }
            for _, spec in ipairs(toySpecs) do
                if now >= (Runtime.Cache.ToyCooldown[spec.id] or 0) then
                    local hasItem = false
                    for _, d in pairs(invMisc) do
                        if type(d) == "table" and d._lk ~= true and d.id == spec.id and (tonumber(d._am) or 1) >= 1 then
                            hasItem = true
                            break
                        end
                    end
                    if hasItem then
                        local activeNow = false
                        if Modules.BuffCmds and type(Modules.BuffCmds.IsActive) == "function" and type(buffsDir) == "table" and buffsDir[spec.id] ~= nil then
                            local okB, isAct = callWithSavedIdentity(Modules.BuffCmds.IsActive, buffsDir[spec.id])
                            activeNow = (okB and isAct == true)
                        end
                        if not activeNow then
                            local okToy, resToy = pcall(Modules.Network.Invoke, spec.remote)
                            Runtime.Cache.ToyCooldown[spec.id] = os.clock() + ((okToy and resToy ~= false) and 45.0 or 180.0)
                            if okToy and resToy ~= false then
                                Log("INFO", "[DuckkEvent] Activated Pet Buff [%s]", spec.id)
                                task.wait(0.08)
                            end
                        else
                            Runtime.Cache.ToyCooldown[spec.id] = now + 20.0
                        end
                    end
                end
            end
        end
    end

    -- 4. Auto Place Zone Flags & Breakable Sprinkler inside MysteryStore BreakZone (only when anchored in BreakZone!)
    local atBreakZone = IsInEventInstance() and (activeFarmTarget ~= nil) and (not Runtime.Cache.WantStandOnStockPad) and (not IsMoveLocked())

    if Config.AutoZoneFlags ~= false
        and atBreakZone
        and Modules.FlexibleFlagCmds
        and type(Modules.FlexibleFlagCmds.GetMaxPlaceAutomaticContext) == "function"
        and type(Modules.FlexibleFlagCmds.Consume) == "function"
        and now >= (Runtime.Cache.ZoneFlagsRetryAt or 0)
        and (now - (Runtime.Cache.LastZoneFlagStepAt or 0)) >= 15.0
    then
        Runtime.Cache.LastZoneFlagStepAt = now
        local invMisc = Runtime.Helpers.GetSaveInventory("Misc")
        if type(invMisc) == "table" then
            local flagPriority: { [string]: number } = {
                ["Fortune Flag"] = 100,
                ["Hasty Flag"] = 90,
                ["Strength Flag"] = 85,
                ["Coins Flag"] = 80,
                ["Treasure Flag"] = 75,
                ["Magnet Flag"] = 50,
            }
            local bestFlag = nil
            for uid, d in pairs(invMisc) do
                if type(d) == "table" and d._lk ~= true and type(d.id) == "string" then
                    local prio = flagPriority[d.id]
                    local amt = math.floor(tonumber(d._am) or 1)
                    if prio and amt >= 1 and (not bestFlag or prio > bestFlag.prio) then
                        bestFlag = { uid = tostring(uid), id = d.id, amt = amt, prio = prio }
                    end
                end
            end
            if bestFlag then
                local okMax, maxPlace = callWithSavedIdentity(Modules.FlexibleFlagCmds.GetMaxPlaceAutomaticContext, bestFlag.id)
                if okMax and type(maxPlace) == "number" and maxPlace >= 23 then
                    local placeQty = math.min(bestFlag.amt, 3, maxPlace)
                    local okFl, resFl = callWithSavedIdentity(Modules.FlexibleFlagCmds.Consume, bestFlag.id, bestFlag.uid, placeQty)
                    if okFl and resFl ~= false then
                        Log("INFO", "[DuckkEvent] Placed %dx [%s] in MysteryStore BreakZone", placeQty, bestFlag.id)
                    else
                        Runtime.Cache.ZoneFlagsRetryAt = os.clock() + 300.0
                    end
                end
            end
        end
    end

    if Config.AutoZoneSprinklers ~= false
        and atBreakZone
        and type(Modules.Network.Invoke) == "function"
        and now >= (Runtime.Cache.ZoneSprinklerRetryAt or 0)
    then
        local invMisc = Runtime.Helpers.GetSaveInventory("Misc")
        if type(invMisc) == "table" then
            for uid, d in pairs(invMisc) do
                if type(d) == "table" and d._lk ~= true and d.id == "Breakable Sprinkler" and (tonumber(d._am) or 1) >= 1 then
                    local okSp, resSp = pcall(Modules.Network.Invoke, "Sprinklers: Consume", tostring(uid))
                    Runtime.Cache.ZoneSprinklerRetryAt = os.clock() + ((okSp and resSp ~= false) and 302.0 or 300.0)
                    if okSp and resSp ~= false then
                        Log("INFO", "[DuckkEvent] Placed [Breakable Sprinkler] in MysteryStore BreakZone")
                    end
                    break
                end
            end
        end
    end

    -- 5. Auto Drop TNT / TNT Crate / Coin Jar / Comet / Mini Pinata / Mini Lucky Block strictly inside BreakZone
    if Config.AutoDropBreakZoneItems ~= false
        and atBreakZone
        and type(Modules.Network.Invoke) == "function"
        and (now - (Runtime.Cache.LastBreakZoneItemDropAt or 0)) >= 14.0
    then
        Runtime.Cache.LastBreakZoneItemDropAt = now
        local invMisc = Runtime.Helpers.GetSaveInventory("Misc")
        if type(invMisc) == "table" then
            Runtime.Cache.MiscDropCooldown = Runtime.Cache.MiscDropCooldown or {}
            for uid, d in pairs(invMisc) do
                if type(d) == "table" and d._lk ~= true and type(d.id) == "string" and (tonumber(d._am) or 1) >= 1 then
                    local idStr = d.id
                    local uidStr = tostring(uid)
                    if now >= (Runtime.Cache.MiscDropCooldown[idStr] or 0) then
                        if idStr == "TNT" then
                            local okT, resT = pcall(Modules.Network.Invoke, "TNT_Consume")
                            Runtime.Cache.MiscDropCooldown[idStr] = os.clock() + ((okT and resT ~= false) and 8.0 or 60.0)
                            if okT and resT ~= false then
                                Log("INFO", "[DuckkEvent] Dropped TNT in MysteryStore BreakZone")
                            end
                            break
                        elseif idStr == "TNT Crate" then
                            local okTC, resTC = pcall(Modules.Network.Invoke, "TNT_Crate_Consume")
                            Runtime.Cache.MiscDropCooldown[idStr] = os.clock() + ((okTC and resTC ~= false) and 12.0 or 60.0)
                            if okTC and resTC ~= false then
                                Log("INFO", "[DuckkEvent] Dropped TNT Crate in MysteryStore BreakZone")
                            end
                            break
                        elseif idStr == "Basic Coin Jar" or idStr == "Giant Coin Jar" then
                            local okJ, resJ = pcall(Modules.Network.Invoke, "CoinJar_Spawn", uidStr)
                            Runtime.Cache.MiscDropCooldown[idStr] = os.clock() + ((okJ and resJ ~= false) and 45.0 or 120.0)
                            if okJ and resJ ~= false then
                                Log("INFO", "[DuckkEvent] Spawned %s in MysteryStore BreakZone", idStr)
                            end
                            break
                        elseif idStr == "Comet" then
                            local okC, resC = pcall(Modules.Network.Invoke, "Comet_Spawn", uidStr)
                            Runtime.Cache.MiscDropCooldown[idStr] = os.clock() + ((okC and resC ~= false) and 45.0 or 180.0)
                            if okC and resC ~= false then
                                Log("INFO", "[DuckkEvent] Spawned Comet in MysteryStore BreakZone")
                            end
                            break
                        elseif idStr == "Mini Pinata" then
                            local okP, resP = pcall(Modules.Network.Invoke, "MiniPinata_Consume", uidStr)
                            Runtime.Cache.MiscDropCooldown[idStr] = os.clock() + ((okP and resP ~= false) and 35.0 or 180.0)
                            if okP and resP ~= false then
                                Log("INFO", "[DuckkEvent] Spawned Mini Pinata in MysteryStore BreakZone")
                            end
                            break
                        elseif idStr == "Mini Lucky Block" then
                            local okL, resL = pcall(Modules.Network.Invoke, "MiniLuckyBlock_Consume", uidStr)
                            Runtime.Cache.MiscDropCooldown[idStr] = os.clock() + ((okL and resL ~= false) and 25.0 or 180.0)
                            if okL and resL ~= false then
                                Log("INFO", "[DuckkEvent] Spawned Mini Lucky Block in MysteryStore BreakZone")
                            end
                            break
                        end
                    end
                end
            end
        end
    end

    -- 6. Auto Equip & Activate Charged Ultimates (Rebirth 4+: Pet Surge / Tsunami / TNT Shower / Chest Spell / Ground Pound)
    if Config.AutoUltimates ~= false
        and atBreakZone
        and Modules.UltimateCmds
        and type(Modules.UltimateCmds.UltimatesUnlocked) == "function"
        and (now - (Runtime.Cache.LastUltimateStepAt or 0)) >= 2.5
    then
        Runtime.Cache.LastUltimateStepAt = now
        local okUnl, unlocked = callWithSavedIdentity(Modules.UltimateCmds.UltimatesUnlocked)
        if okUnl and unlocked == true then
            local saveData = Runtime.Helpers.GetSaveData()
            local eqRaw = saveData and saveData.EquippedUltimate
            local eqId = (type(eqRaw) == "table" and eqRaw.id) or (type(eqRaw) == "string" and eqRaw) or nil
            if (not eqId or eqId == "") and saveData and type(saveData.Inventory) == "table" and type(saveData.Inventory.Ultimate) == "table" then
                local ultPriority: { [string]: number } = {
                    ["Pet Surge"] = 100,
                    ["Tsunami"] = 95,
                    ["TNT Shower"] = 90,
                    ["Chest Spell"] = 85,
                    ["Lightning Storm"] = 80,
                    ["Tornado"] = 75,
                    ["Ground Pound"] = 70,
                }
                local bestUltId, bestPrio = nil, -1
                for _, uData in pairs(saveData.Inventory.Ultimate) do
                    if type(uData) == "table" and type(uData.id) == "string" then
                        local p = ultPriority[uData.id] or 50
                        if p > bestPrio then
                            bestPrio = p
                            bestUltId = uData.id
                        end
                    end
                end
                if bestUltId and Modules.Network and type(Modules.Network.Invoke) == "function" then
                    local okEq, resEq = pcall(Modules.Network.Invoke, "Ultimates: Equip", bestUltId)
                    if okEq and resEq ~= false then
                        eqId = bestUltId
                        Log("INFO", "[DuckkEvent] Auto-Equipped Ultimate [%s]", bestUltId)
                    end
                end
            end
            if eqId and eqId ~= "" and type(Modules.UltimateCmds.IsCharged) == "function" and type(Modules.UltimateCmds.Activate) == "function" then
                local okChg, isChg = callWithSavedIdentity(Modules.UltimateCmds.IsCharged, eqId)
                if okChg and isChg == true then
                    local okAct, resAct = callWithSavedIdentity(Modules.UltimateCmds.Activate, eqId)
                    if okAct and resAct ~= false then
                        Log("INFO", "[DuckkEvent] Activated Charged Ultimate [%s]", eqId)
                    end
                end
            end
        end
    end
end

local function StepRapidTap()
    if not Config.AutoTap or not Modules.Network or not Modules.Network.UnreliableFire then return end
    local _, hrp = GetCharacter()
    if not hrp then return end
    local maxRange = tonumber(Config.TapMaxRange) or 125

    -- Focus 100% of taps on Special / Chest / CoinJar / Comet / Vault / Safe when one is alive
    if activeFarmTarget and activeFarmTarget.isChest and activeFarmTarget.model and activeFarmTarget.model.Parent then
        if HorizontalDist(hrp.Position, activeFarmTarget.model:GetPivot().Position) <= maxRange then
            pcall(Modules.Network.UnreliableFire, "Breakables_PlayerDealDamage", activeFarmTarget.uid)
            return
        end
    end

    -- Prefer breakables currently engaged by pets (finishing kills faster so pets rotate cleanly), then fallback to any in-range target
    local pool = Runtime.Cache.TapTargets
    if type(pool) == "table" and #pool > 0 then
        local engaged = Runtime.Cache.PetEngagedUids
        local n = #pool
        local startIdx = ((tonumber(Runtime.Cache.TapRoundRobinIdx) or 0) % n) + 1
        for pass = 1, 2 do
            for offset = 0, n - 1 do
                local idx = ((startIdx - 1 + offset) % n) + 1
                local e = pool[idx]
                if e and e.model and e.model.Parent then
                    local hasPet = (type(engaged) == "table") and ((engaged[e.uid] or 0) > 0)
                    if (pass == 2 or hasPet) and HorizontalDist(hrp.Position, e.model:GetPivot().Position) <= maxRange then
                        Runtime.Cache.TapRoundRobinIdx = idx
                        pcall(Modules.Network.UnreliableFire, "Breakables_PlayerDealDamage", e.uid)
                        return
                    end
                end
            end
        end
    end

    if activeFarmTarget and activeFarmTarget.model and activeFarmTarget.model.Parent then
        if HorizontalDist(hrp.Position, activeFarmTarget.model:GetPivot().Position) <= maxRange then
            pcall(Modules.Network.UnreliableFire, "Breakables_PlayerDealDamage", activeFarmTarget.uid)
        end
    end
end

-- ============================================================================
-- 10B. 5-WAVE PICKUP-DELAY-AWARE ORB & LOOTBAG COLLECTOR (ZERO COIN LOSS)
-- Server OrbCmds enforces PickupDelay: 0..0.65s for Currency Orbs, 1.5..2.5s for Chests & Lootbags!
-- Firing only at 0ms/0.15s fails ~80% of Coin Orbs & 100% of Chests/Lootbags when RenderStepped is off.
-- ============================================================================
local ORB_WAVE_THRESHOLDS = { 0.00, 0.72, 1.65, 2.65, 4.50 }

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
            local orbRemote = Runtime.Cache.CachedOrbRemote
            if not orbRemote or not orbRemote.Parent then
                local netFolder = ReplicatedStorage:FindFirstChild("Network")
                orbRemote = netFolder and netFolder:FindFirstChild("Orbs: Collect")
                Runtime.Cache.CachedOrbRemote = orbRemote
            end
            if orbRemote and orbRemote:IsA("RemoteEvent") then
                pcall(orbRemote.FireServer, orbRemote, chunk)
            end
        end
        startIdx = endIdx + 1
    end
end

local function ApplyNativeSuperMagnet()
    if not Config.AutoCollectOrbs then return end
    -- Server validates Orbs: Collect within ~75-82 studs when Super Magnet Enchant is not owned!
    -- Setting CollectDistance=75 (instead of 9999 + spoofed SuperMagnet=true) collects 100% of BreakZone orbs from BreakZone Center (max 57.2 studs)
    -- AND prevents client OrbCmds from prematurely destroying back-row orbs (>80 studs) during 1.2s StockPad refills before returning to BreakZone!
    if type(Modules.OrbModule) == "table" then
        Modules.OrbModule.DefaultPickupDistance = 75
        Modules.OrbModule.CollectDistance = 75
        Modules.OrbModule.CombineDistance = 16
    end
end

function Runtime.Helpers.RequeueRecentOrbsAfterReturn()
    if not Config.AutoCollectOrbs then return end
    local highId = tonumber(Runtime.Cache.HighestEnqueuedOrbId)
    if not highId or highId < 1 then return end
    Runtime.Cache.PendingOrbs = Runtime.Cache.PendingOrbs or {}
    local pending = Runtime.Cache.PendingOrbs
    local now = os.clock()
    local startId = math.max(1, highId - 85)
    local immediateBatch = {}
    for id = startId, highId do
        local rec = pending[id]
        if rec == nil then
            pending[id] = { born = now - 2.7, stage = 3, slow = false }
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

local function IngestOrbsCreateBatch(data: any)
    if not IsRunning() or not Config.AutoCollectOrbs or type(data) ~= "table" then return end
    Runtime.Cache.PendingOrbs = Runtime.Cache.PendingOrbs or {}
    local pending = Runtime.Cache.PendingOrbs
    local now = os.clock()
    local instantBatch = {}

    for _, orb in ipairs(data) do
        local id = type(orb) == "table" and tonumber(orb.id) or nil
        if id and id >= 1 then
            id = math.floor(id)

            -- On very first orb packet after script start/reload, backfill last 220 sequential IDs so pre-existing ground coins/lootbags are swept immediately!
            local prevHigh = tonumber(Runtime.Cache.HighestEnqueuedOrbId)
            if prevHigh == nil then
                local backfillStart = math.max(1, id - 220)
                for oldId = backfillStart, id - 1 do
                    if pending[oldId] == nil then
                        pending[oldId] = { born = now - 3.0, stage = 3, slow = false }
                    end
                end
                Runtime.Cache.HighestEnqueuedOrbId = id
            elseif id > prevHigh then
                local gap = id - prevHigh - 1
                if gap >= 1 and gap <= 60 then
                    for midId = prevHigh + 1, id - 1 do
                        if pending[midId] == nil then
                            pending[midId] = { born = now, stage = 0, slow = false }
                        end
                    end
                end
                Runtime.Cache.HighestEnqueuedOrbId = id
            end

            if pending[id] == nil then
                local cfg = type(orb.config) == "table" and orb.config or nil
                local explicitDelay = cfg and tonumber(cfg.PickupDelay) or nil
                local isSlow = (cfg ~= nil and (cfg.Chest == true or cfg.Type == 2))
                    or (explicitDelay ~= nil and explicitDelay >= 1.0)
                pending[id] = {
                    born = now,
                    stage = isSlow and 1 or 1,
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

function Runtime.Helpers.EnsureOrbsCreateHook()
    ApplyNativeSuperMagnet()
    if Runtime.Cache.OrbsCreateConnBound then return end
    local boundAny = false

    if Modules.Network and type(Modules.Network.Fired) == "function" then
        local okSig, sig = pcall(Modules.Network.Fired, "Orbs: Create")
        if okSig and sig and type(sig.Connect) == "function" then
            BindConn(sig, IngestOrbsCreateBatch)
            boundAny = true
        end
        local okClr, clrSig = pcall(Modules.Network.Fired, "Orbs: Clear")
        if okClr and clrSig and type(clrSig.Connect) == "function" then
            BindConn(clrSig, function()
                if type(Runtime.Cache.PendingOrbs) == "table" then
                    table.clear(Runtime.Cache.PendingOrbs)
                end
            end)
        end
    end

    local netFolder = ReplicatedStorage:FindFirstChild("Network")
    local rawCreate = netFolder and netFolder:FindFirstChild("Orbs: Create")
    if rawCreate and rawCreate:IsA("RemoteEvent") then
        BindConn(rawCreate.OnClientEvent, IngestOrbsCreateBatch)
        boundAny = true
    end

    if boundAny then
        Runtime.Cache.OrbsCreateConnBound = true
    end
end

local function SweepDrops()
    if not Config.AutoCollectOrbs then return end
    ApplyNativeSuperMagnet()

    -- 1. Process 5-Wave PickupDelay-Aware PendingOrbs Queue (0.00s -> 0.72s -> 1.65s -> 2.65s -> 4.50s)
    local pending = Runtime.Cache.PendingOrbs
    local now = os.clock()
    local dueBatch = {}
    if type(pending) == "table" then
        for id, rec in pairs(pending) do
            local age = now - (rec.born or now)
            local nextStage = (rec.stage or 0) + 1
            -- Slow Chest/Lootbag orbs (PickupDelay 1.5..2.5s) skip Stage 2 (0.72s) and jump straight to Stage 3 (1.65s) -> Stage 4 (2.65s) -> Stage 5 (4.50s)
            if rec.slow and nextStage == 2 then
                nextStage = 3
            end
            local reqAge = ORB_WAVE_THRESHOLDS[nextStage]
            if not reqAge then
                pending[id] = nil
            elseif age >= reqAge then
                table.insert(dueBatch, id)
                if nextStage >= #ORB_WAVE_THRESHOLDS then
                    pending[id] = nil
                else
                    rec.stage = nextStage
                end
            end
        end
    end

    local things = Workspace:FindFirstChild("__THINGS")
    if things then
        -- 2. Sweep any physical Lootbags folder items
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

        -- 3. Fallback sweep for any physical named Orbs & prune stale frozen-RenderStepped Orb parts
        local orbs = things:FindFirstChild("Orbs")
        if orbs then
            local highId = tonumber(Runtime.Cache.HighestEnqueuedOrbId) or 0
            local is3dOff = (Runtime.Cache.Is3dRenderingEnabled == false)
            for _, ch in ipairs(orbs:GetChildren()) do
                local id = tonumber(ch.Name) or tonumber(ch:GetAttribute("OrbID") or ch:GetAttribute("id"))
                if id then
                    if is3dOff and highId > 0 and id < (highId - 80) then
                        pcall(ch.Destroy, ch)
                    elseif not (type(pending) == "table" and pending[id] ~= nil) then
                        table.insert(dueBatch, id)
                    end
                end
            end
        end
    end

    if #dueBatch > 0 then
        FireOrbsCollect(dueBatch)
    end
end

-- ============================================================================
-- 11. DAYCARE UID HELPER & STAT PET CRAFT PROTECTION GUARD
-- ============================================================================
function Craft.CollectDaycareUIDs(cmdModule, daycareUids)
    if not cmdModule or type(cmdModule.GetActive) ~= "function" then return end
    local ok, active = callWithSavedIdentity(cmdModule.GetActive)
    if not ok or type(active) ~= "table" then return end
    for slotKey, entry in pairs(active) do
        if type(slotKey) == "string" and slotKey ~= "" then daycareUids[slotKey] = true end
        if type(entry) == "table" then
            if type(entry.uid) == "string" then daycareUids[entry.uid] = true end
            if type(entry._uid) == "string" then daycareUids[entry._uid] = true end
            if type(entry.Pet) == "table" and type(entry.Pet.uid) == "string" then
                daycareUids[entry.Pet.uid] = true
            end
        end
    end
end

local BOX5_HIGH_RAP_PETS: { [string]: boolean } = {
    ["Crystal Dumpling Monkey"] = true,
    ["Bead Jelly Agony"] = true,
    ["Bead Jelly Shark"] = true,
}

local function GetCraftPetCost(perkName: string): number
    local cost = 10
    local mastery = Modules.MasteryCmds
    if mastery and type(mastery.HasPerk) == "function" and type(mastery.GetPerkPower) == "function" then
        local okH, hasPerk = callWithSavedIdentity(mastery.HasPerk, "Pets", perkName)
        if okH and hasPerk == true then
            local okP, pow = callWithSavedIdentity(mastery.GetPerkPower, "Pets", perkName)
            if okP and type(pow) == "number" then
                cost = math.max(1, 10 - math.floor(pow))
            end
        end
    end
    return cost
end

function DuckkEvent.Fusion.Step()
    if not Config.AutoMakeGold and not Config.AutoMakeRainbow then return end
    local now = os.clock()
    if (now - (Runtime.Cache.LastCraftCheckAt or 0)) < 8.0 then return end
    Runtime.Cache.LastCraftCheckAt = now

    local invPets = Runtime.Helpers.GetSaveInventory("Pet")
    if not invPets or not Modules.Network then return end

    local daycare = {}
    Craft.CollectDaycareUIDs(Modules.DaycareCmds, daycare)
    Craft.CollectDaycareUIDs(Modules.ExclusiveDaycareCmds, daycare)

    local equipped = {}
    if Config.CraftProtectEquipped ~= false and Modules.PetCmds and type(Modules.PetCmds.GetEquipped) == "function" then
        local okEq, eqList = callWithSavedIdentity(Modules.PetCmds.GetEquipped)
        if okEq and type(eqList) == "table" then
            for _, eq in pairs(eqList) do
                local u = type(eq) == "table" and (eq.uid or eq._uid) or (type(eq) == "string" and eq or nil)
                if u then equipped[tostring(u)] = (equipped[tostring(u)] or 0) + 1 end
            end
        end
    end

    local totalOwnedPets = 0
    for _, d in pairs(invPets) do
        if type(d) == "table" and type(d.id) == "string" then
            totalOwnedPets = totalOwnedPets + math.max(1, math.floor(tonumber(d._am) or 1))
        end
    end

    local anchorUid, bestStatDmg, _, _, maxEquipped = DuckkEvent.Boxes.GetBestStatPetAnchor()
    local spareTeamPets = math.max(0, totalOwnedPets - math.max(4, maxEquipped))
    local protectBox5Rap = (Config.ProtectStatPetsFromCraft ~= false)
    local petsDir = Modules.Directory and Modules.Directory.Pets

    local machines = {
        { on = Config.AutoMakeGold, remote = "GoldMachine_Activate", perk = "GoldReduction", ptMatch = 0, outMult = 1.5, stat = "GoldCrafted", label = "Gold" },
        { on = Config.AutoMakeRainbow, remote = "RainbowMachine_Activate", perk = "RainbowReduction", ptMatch = 1, outMult = 2.0, stat = "RainbowCrafted", label = "Rainbow" },
    }

    Runtime.Cache.CraftMachineBlockedUntil = Runtime.Cache.CraftMachineBlockedUntil or {}
    local craftedAny = false
    for _, m in ipairs(machines) do
        if m.on == true and now >= (Runtime.Cache.CraftMachineBlockedUntil[m.remote] or 0) then
            local cost = GetCraftPetCost(m.perk)
            local candidates = {}
            for uid, d in pairs(invPets) do
                local uStr = tostring(uid)
                local ptVal = tonumber(d.pt) or 0
                local baseDmg = type(d) == "table" and type(d.id) == "string" and ROSTER_SLOT_DAMAGE[d.id] or nil
                if baseDmg ~= nil
                    and ptVal == m.ptMatch
                    and not daycare[uStr]
                    and (Config.CraftProtectLocked == false or d._lk ~= true)
                    and (Config.CraftProtectShiny == false or d.sh ~= true)
                then
                    local pd = SafeDirLookup(petsDir, d.id)
                    if not Runtime.Helpers.GetChaseCategory(d.id, pd) then
                        local rawAmt = math.max(1, math.floor(tonumber(d._am) or 1))
                        local keepAnchor = (uStr == anchorUid) and 1 or 0
                        local avail = rawAmt - math.max(equipped[uStr] or 0, keepAnchor)
                        if avail >= cost then
                            local isHighRapBox5 = BOX5_HIGH_RAP_PETS[d.id] == true
                            local projectedDmg = math.ceil(baseDmg * m.outMult - 1e-6)
                            if not isHighRapBox5 or not protectBox5Rap then
                                table.insert(candidates, {
                                    uid = uid,
                                    id = d.id,
                                    avail = avail,
                                    baseDmg = baseDmg,
                                    projectedDmg = projectedDmg,
                                    singleAnchorOnly = false,
                                })
                            elseif avail >= (cost + 1) and projectedDmg > bestStatDmg then
                                -- Forge strictly 1 stronger Gold/Rainbow Anchor from surplus Box 5 pets while preserving RAP stack!
                                table.insert(candidates, {
                                    uid = uid,
                                    id = d.id,
                                    avail = avail,
                                    baseDmg = baseDmg,
                                    projectedDmg = projectedDmg,
                                    singleAnchorOnly = true,
                                })
                            end
                        end
                    end
                end
            end

            table.sort(candidates, function(a, b)
                if a.projectedDmg ~= b.projectedDmg then return a.projectedDmg > b.projectedDmg end
                return a.avail > b.avail
            end)

            for _, cand in ipairs(candidates) do
                if cost > 1 and spareTeamPets < (cost - 1) then break end
                if cand.singleAnchorOnly and cand.projectedDmg <= bestStatDmg then
                    continue
                end
                local maxByTeam = (cost > 1) and math.floor(spareTeamPets / (cost - 1)) or math.floor(cand.avail / cost)
                local crafts = math.min(math.floor(cand.avail / cost), maxByTeam)
                if cand.singleAnchorOnly then
                    crafts = math.min(crafts, 1)
                end
                if crafts >= 1 then
                    local batch = math.min(crafts, 25)
                    local okC, resC, errC, shinyCnt = pcall(Modules.Network.Invoke, m.remote, cand.uid, batch)
                    if okC and resC == true then
                        Runtime.Cache.CraftMachineBlockedUntil[m.remote] = nil
                        craftedAny = true
                        spareTeamPets = math.max(0, spareTeamPets - (batch * (cost - 1)))
                        local sMade = math.max(0, math.floor(tonumber(shinyCnt) or 0))
                        Runtime.Stats[m.stat] = (Runtime.Stats[m.stat] or 0) + batch
                        Runtime.Stats.ShinyCrafted = (Runtime.Stats.ShinyCrafted or 0) + sMade
                        local gainedDmg = sMade > 0 and math.ceil(cand.projectedDmg * 1.75 - 1e-6) or cand.projectedDmg
                        if gainedDmg > bestStatDmg then
                            bestStatDmg = gainedDmg
                        end
                        Log("INFO", "[DuckkEvent] Crafted %dx %s [%s]%s (Dmg -> %s)",
                            batch, m.label, cand.id, sMade > 0 and string.format(" (%dx Shiny!)", sMade) or "",
                            Runtime.Helpers.FormatCommas(gainedDmg))
                        task.wait(0.08)
                    else
                        local errLower = string.lower(tostring(errC or resC or ""))
                        if string.find(errLower, "own", 1, true) or string.find(errLower, "far", 1, true) then
                            Runtime.Cache.CraftMachineBlockedUntil[m.remote] = os.clock() + 180.0
                        end
                        break
                    end
                end
            end

            if craftedAny and m.ptMatch == 0 and Config.AutoMakeRainbow then
                task.wait(0.15)
                invPets = Runtime.Helpers.GetSaveInventory("Pet") or invPets
                anchorUid, bestStatDmg = DuckkEvent.Boxes.GetBestStatPetAnchor()
            end
        end
    end

    if craftedAny then
        Runtime.Cache.LastEquipBestAt = 0
        DuckkEvent.Combat.EquipBest()
    end
end


-- ============================================================================
-- 12B. KAITUN NATIVE DASHBOARD UI (PLAYERGUI, DISPLAYORDER 999999, UPDATE 104)
-- ============================================================================
local UI = {
    COMPACT_UNITS = {
        { 1e15, "Qa" },
        { 1e12, "T" },
        { 1e9,  "B" },
        { 1e6,  "M" },
        { 1e3,  "K" },
    },
    BOOST_IDS_FALLBACK = {
        CustomerRarity = { "MysteryStoreCustomerRarity1", "MysteryStoreCustomerRarity2" },
        BoxDrops       = { "MysteryStoreBoxDrops1", "MysteryStoreBoxDrops2" },
    },
}

function UI.FormatTime(seconds: number): string
    local total = math.max(0, math.floor(tonumber(seconds) or 0))
    local h = math.floor(total / 3600)
    local m = math.floor((total % 3600) / 60)
    local s = total % 60
    return string.format("%02d:%02d:%02d", h, m, s)
end

function UI.FormatCompactNumber(val: any): string
    local n = tonumber(val) or 0
    if n ~= n or n == math.huge or n == -math.huge then return "0" end
    local sign = n < 0 and "-" or ""
    n = math.abs(n)
    for _, entry in ipairs(UI.COMPACT_UNITS) do
        local threshold = entry[1] :: number
        local suffix = entry[2] :: string
        if n >= threshold then
            local scaled = n / threshold
            local fmt = (scaled >= 100 and "%.0f") or (scaled >= 10 and "%.1f") or "%.2f"
            local text = string.format(fmt, scaled):gsub("%.0+$", ""):gsub("(%.%d-)0+$", "%1")
            return sign .. text .. suffix
        end
    end
    return sign .. tostring(math.floor(n))
end

function UI.FormatShortTimer(sec: any): string
    local v = tonumber(sec) or 0
    if v ~= v or v <= 0 or v == math.huge then return "Off" end
    local s = math.max(1, math.floor(v))
    if s < 60 then return string.format("%ds", s) end
    if s < 3600 then return string.format("%dm%02ds", math.floor(s / 60), s % 60) end
    return string.format("%dh%02dm", math.floor(s / 3600), math.floor((s % 3600) / 60))
end

function Runtime.Helpers.GetAxisBoostSeconds(axis: string): number
    local ids = (Modules.MysteryBoostsUtil and Modules.MysteryBoostsUtil.IDS and Modules.MysteryBoostsUtil.IDS[axis])
        or UI.BOOST_IDS_FALLBACK[axis]
    if type(ids) ~= "table" then return 0 end
    local pausedSum, activeMax = 0, 0
    for tier = 1, #ids do
        local boostId = ids[tier]
        local sec = boostId and GetBoostTimerSeconds(boostId) or 0
        if sec > 0 then
            local isPaused = false
            if Modules.BoostCmds and type(Modules.BoostCmds.IsTierPaused) == "function" then
                local okP, paused = callWithSavedIdentity(Modules.BoostCmds.IsTierPaused, boostId)
                isPaused = okP and paused == true
            end
            if isPaused then
                pausedSum = pausedSum + sec
            elseif sec > activeMax then
                activeMax = sec
            end
        end
    end
    return pausedSum + activeMax
end

function UI.ReadTopSellersStatus(): string
    local now = os.clock()
    if Runtime.Cache.TopSellersText and (now - (Runtime.Cache.TopSellersReadAt or 0)) < 12.0 then
        return Runtime.Cache.TopSellersText
    end
    Runtime.Cache.TopSellersReadAt = now

    local boardId = (Modules.MysteryBoardUtil and Modules.MysteryBoardUtil.BOARD_ID) or "MysteryStoreSales"
    local lbCmds = Modules.LeaderboardCmds
    if not lbCmds and Library then
        local clientFolder = Library:FindFirstChild("Client")
        local lbInst = clientFolder and clientFolder:FindFirstChild("LeaderboardCmds")
        if lbInst then
            local okReq, mod = pcall(requireModule, lbInst)
            if okReq and type(mod) == "table" then
                Modules.LeaderboardCmds = mod
                lbCmds = mod
            end
        end
    end

    local rank: number? = nil
    local score = 0
    if lbCmds and type(lbCmds.Get) == "function" then
        local okGet, state = callWithSavedIdentity(lbCmds.Get, boardId)
        local myData = (okGet and type(state) == "table" and type(state.LocalPlayer) == "table") and state.LocalPlayer or nil
        if myData then
            local r = tonumber(myData.GlobalRank)
            if r and r >= 1 and r == r and r < math.huge then
                rank = math.floor(r)
            end
            local s = tonumber(myData.Score)
            if s and s >= 0 and s == s and s < math.huge then
                score = math.floor(s)
            end
        end
    end

    Runtime.Stats.SalesRank = rank
    Runtime.Stats.SalesScore = score

    local modeStr = tostring(Runtime.Stats.EffectiveStrategy or Config.Strategy or "CELEBRITY_BOX5_FIRST")
    local text: string
    if rank then
        text = string.format("Top Sellers: #%s (%s pts)  |  Mode: %s",
            Runtime.Helpers.FormatCommas(rank),
            Runtime.Helpers.FormatCommas(score),
            modeStr)
    else
        text = string.format("Top Sellers: Unranked (%s pts)  |  Mode: %s",
            Runtime.Helpers.FormatCommas(score),
            modeStr)
    end
    Runtime.Cache.TopSellersText = text
    return text
end

local function makeDraggable(dragHandle: GuiObject, targetFrame: GuiObject)
    local dragging = false
    local dragStart: Vector3? = nil
    local startPos: UDim2? = nil

    BindConn(dragHandle.InputBegan, function(input: InputObject)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = targetFrame.Position
        end
    end)

    BindConn(UserInputService.InputChanged, function(input: InputObject)
        if dragging and dragStart and startPos and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            targetFrame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)

    BindConn(UserInputService.InputEnded, function(input: InputObject)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
end

function UI.FindDashboardParent(): PlayerGui?
    local pg = LocalPlayer and (LocalPlayer:FindFirstChild("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 5))
    if pg and pg:IsA("PlayerGui") then
        DestroyExistingKaitunGui(pg)
        return pg
    end
    return nil
end

local function InitKaitunDashboard()
    if Config.ShowKaitunUI == false then return end

    local okInit, initErr = pcall(function()
        local parent = UI.FindDashboardParent()
        if not parent or not IsRunning() then return end

        local C_GOLD   = Color3.fromRGB(255, 175, 25)
        local C_DIM    = Color3.fromRGB(200, 208, 224)
        local C_WHITE  = Color3.new(1, 1, 1)
        local C_GREEN  = Color3.fromRGB(80, 225, 130)
        local C_PURPLE = Color3.fromRGB(185, 150, 255)
        local C_CYAN   = Color3.fromRGB(90, 215, 255)
        local C_PINK   = Color3.fromRGB(255, 115, 185)

        local sg = Instance.new("ScreenGui")
        sg.Name = KAITUN_GUI_NAME
        sg.DisplayOrder = 999999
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
        bg.BackgroundColor3 = Color3.fromRGB(6, 7, 10)
        bg.BackgroundTransparency = 0
        bg.BorderSizePixel = 0
        bg.ZIndex = 999
        bg.Parent = sg

        local container = Instance.new("Frame")
        container.Name = "ContentContainer"
        container.Size = UDim2.new(0, 760, 0, 460)
        container.AnchorPoint = Vector2.new(0.5, 0.5)
        container.Position = UDim2.new(0.5, 0, 0.5, 0)
        container.BackgroundColor3 = Color3.fromRGB(12, 14, 20)
        container.BackgroundTransparency = 0.15
        container.BorderSizePixel = 0
        container.ZIndex = 1000
        container.Parent = sg

        local cardCorner = Instance.new("UICorner")
        cardCorner.CornerRadius = UDim.new(0, 12)
        cardCorner.Parent = container

        local cardStroke = Instance.new("UIStroke")
        cardStroke.Color = Color3.fromRGB(45, 52, 72)
        cardStroke.Thickness = 1
        cardStroke.Parent = container

        makeDraggable(container, container)

        local function MkText(name: string, parentObj: Instance, text: string, size: number, color: Color3, bold: boolean, yPos: number, h: number?)
            local l = Instance.new("TextLabel")
            l.Name = name
            l.Size = UDim2.new(1, -24, 0, h or (size + 6))
            l.Position = UDim2.new(0, 12, 0, yPos)
            l.BackgroundTransparency = 1
            l.Text = text
            l.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
            l.TextSize = size
            l.TextColor3 = color
            l.TextXAlignment = Enum.TextXAlignment.Center
            l.TextYAlignment = Enum.TextYAlignment.Center
            l.ZIndex = 1001
            l.Parent = parentObj
            return l
        end

        local function MkSep(parentObj: Instance, yPos: number)
            local s = Instance.new("Frame")
            s.Size = UDim2.new(0, 480, 0, 2)
            s.Position = UDim2.new(0.5, -240, 0, yPos)
            s.BackgroundColor3 = C_GOLD
            s.BackgroundTransparency = 0.45
            s.BorderSizePixel = 0
            s.ZIndex = 1001
            s.Parent = parentObj
            return s
        end

        MkText("lblName", container, LocalPlayer and LocalPlayer.Name or "Player", 40, C_GOLD, true, 12, 46)
        MkSep(container, 66)
        local lblTime     = MkText("lblTime", container, "Session Time: 00:00:00", 22, C_WHITE, true, 80, 28)
        local lblCoins    = MkText("lblCoins", container, "Store Coins: 0 (+0/s)  |  Level: 1/5  |  Sales: 0", 20, C_GOLD, true, 116, 28)
        local lblBoxes    = MkText("lblBoxes", container, "Boxes Inv [B1:0 B2:0 B3:0 B4:0 B5:0]  |  Booth: 0/6", 19, C_PINK, true, 152, 28)
        local lblGifts    = MkText("lblGifts", container, "Squishy Gifts: 0 (Bag: 0)  |  Decor: 0/4 (+0% Rarity)", 19, C_GREEN, true, 188, 28)
        local lblUpgrades = MkText("lblUpgrades", container, "Upgrades: Drops T0 | Flow T0 | Booth T0 | Pad T0 | Coin T0", 17, C_DIM, false, 224, 26)
        local lblBoosts   = MkText("lblBoosts", container, "Boosts: CustRarity Off | BoxDrops Off | Apple 0x  |  Anchor: 1", 17, C_PURPLE, false, 256, 26)
        local lblBoard    = MkText("lblBoard", container, "Top Sellers: Unranked (0 pts)  |  Mode: CELEBRITY_BOX5_FIRST", 17, C_CYAN, true, 288, 26)
        local lblStatus   = MkText("lblStatus", container, "Status: Initializing  |  Target: None", 17, C_DIM, false, 320, 26)
        MkSep(container, 358)
        MkText("lblRunning", container, "Running: Duckk Kaitun — U104 Squishy Trading! [RightCtrl]", 20, C_WHITE, true, 374, 30)
        local lblSub = MkText("lblSub", container, "Merged: 0  |  Recalled: 0  |  Decor Bought: 0  |  Pass: 0", 15, C_DIM, false, 410, 24)

        -- Floating pill button (always visible & draggable when minimized)
        local floatBar = Instance.new("Frame")
        floatBar.Name = "ControlBar"
        floatBar.Size = UDim2.new(0, 134, 0, 36)
        floatBar.Position = UDim2.new(1, -148, 0, 12)
        floatBar.BackgroundColor3 = Color3.fromRGB(22, 25, 38)
        floatBar.BorderSizePixel = 0
        floatBar.ZIndex = 1005
        floatBar.Parent = sg

        local barCorner = Instance.new("UICorner")
        barCorner.CornerRadius = UDim.new(0, 8)
        barCorner.Parent = floatBar

        local barStroke = Instance.new("UIStroke")
        barStroke.Color = Color3.fromRGB(65, 75, 105)
        barStroke.Thickness = 1
        barStroke.Parent = floatBar

        makeDraggable(floatBar, floatBar)

        local dragTag = Instance.new("TextLabel")
        dragTag.Name = "Tag"
        dragTag.Size = UDim2.new(0, 54, 1, 0)
        dragTag.Position = UDim2.new(0, 8, 0, 0)
        dragTag.BackgroundTransparency = 1
        dragTag.Text = "DUCKK"
        dragTag.Font = Enum.Font.GothamBold
        dragTag.TextSize = 13
        dragTag.TextColor3 = C_GOLD
        dragTag.TextXAlignment = Enum.TextXAlignment.Left
        dragTag.ZIndex = 1006
        dragTag.Parent = floatBar

        local minBtn = Instance.new("TextButton")
        minBtn.Name = "MinimizeBtn"
        minBtn.Size = UDim2.new(0, 32, 0, 28)
        minBtn.Position = UDim2.new(1, -70, 0, 4)
        minBtn.BackgroundColor3 = Color3.fromRGB(38, 44, 66)
        minBtn.BorderSizePixel = 0
        minBtn.Text = "[-]"
        minBtn.TextSize = 14
        minBtn.Font = Enum.Font.GothamBold
        minBtn.TextColor3 = C_WHITE
        minBtn.ZIndex = 1006
        minBtn.Parent = floatBar

        local minCorner = Instance.new("UICorner")
        minCorner.CornerRadius = UDim.new(0, 6)
        minCorner.Parent = minBtn

        local closeBtn = Instance.new("TextButton")
        closeBtn.Name = "CloseBtn"
        closeBtn.Size = UDim2.new(0, 32, 0, 28)
        closeBtn.Position = UDim2.new(1, -34, 0, 4)
        closeBtn.BackgroundColor3 = Color3.fromRGB(95, 32, 42)
        closeBtn.BorderSizePixel = 0
        closeBtn.Text = "[x]"
        closeBtn.TextSize = 14
        closeBtn.Font = Enum.Font.GothamBold
        closeBtn.TextColor3 = C_WHITE
        closeBtn.ZIndex = 1006
        closeBtn.Parent = floatBar

        local closeCorner = Instance.new("UICorner")
        closeCorner.CornerRadius = UDim.new(0, 6)
        closeCorner.Parent = closeBtn

        local isMinimized = false
        local isClosed = false
        container.Visible = true
        bg.Visible = true
        Set3dRenderingSafe(false)

        local function ApplyUiVisibility()
            local showFull = (not isMinimized) and (not isClosed)
            container.Visible = showFull
            bg.Visible = showFull
            floatBar.Visible = not isClosed
            minBtn.Text = isMinimized and "[+]" or "[-]"
            Set3dRenderingSafe(not showFull)
        end

        BindConn(minBtn.MouseButton1Click, function()
            isClosed = false
            isMinimized = not isMinimized
            ApplyUiVisibility()
        end)

        BindConn(closeBtn.MouseButton1Click, function()
            isClosed = true
            ApplyUiVisibility()
        end)

        BindConn(UserInputService.InputBegan, function(input: InputObject, gameProcessed: boolean)
            if gameProcessed then return end
            if input.KeyCode == Enum.KeyCode.RightControl then
                if isClosed then
                    isClosed = false
                    isMinimized = false
                else
                    isMinimized = not isMinimized
                end
                ApplyUiVisibility()
            end
        end)

        local prevTexts: { [TextLabel]: string } = {}
        local function SetTextIfChanged(lbl: TextLabel, newText: string)
            if prevTexts[lbl] ~= newText then
                prevTexts[lbl] = newText
                lbl.Text = newText
            end
        end

        local function RefreshLabels()
            local elapsed = os.time() - (tonumber(Runtime.Stats.StartTime) or os.time())
            SetTextIfChanged(lblTime, "Session Time: " .. UI.FormatTime(elapsed))

            local coins = GetCurrency(COIN_ID)
            Runtime.Stats.Coins = coins
            local cps = Runtime.Helpers.UpdateCoinRateSampler(coins)
            local lvl = tonumber(Runtime.Stats.StoreLevel) or 1
            local maxLvl = tonumber(Runtime.Stats.MaxStoreLevel) or 5
            local sales = tonumber(Runtime.Stats.TotalSales) or 0
            SetTextIfChanged(lblCoins, string.format("Store Coins: %s (+%s/s)  |  Level: %d/%d  |  Sales: %s",
                UI.FormatCompactNumber(coins),
                UI.FormatCompactNumber(cps),
                lvl,
                maxLvl,
                Runtime.Helpers.FormatCommas(sales)))

            local bc = Runtime.Stats.BoxCounts or { 0, 0, 0, 0, 0 }
            local bth = Runtime.Stats.BoothBoxCounts or { 0, 0, 0, 0, 0 }
            SetTextIfChanged(lblBoxes, string.format(
                "Boxes Inv [B1:%d B2:%d B3:%d B4:%d B5:%d]  |  Booth: %d/%d (B4:%d B5:%d)",
                bc[1] or 0, bc[2] or 0, bc[3] or 0, bc[4] or 0, bc[5] or 0,
                tonumber(Runtime.Stats.BoothCount) or 0,
                tonumber(Runtime.Stats.BoothMax) or 6,
                bth[4] or 0, bth[5] or 0
            ))

            local openedGifts = tonumber(Runtime.Stats.GiftsOpened) or 0
            local _, _, _, bagGifts = Runtime.Helpers.ScanSquishyGiftBag()
            local decorPlaced = tonumber(Runtime.Stats.DecorPlacedCount) or 0
            local decorMax = tonumber(Runtime.Stats.DecorMaxPlinths) or 4
            local decorPct = tonumber(Runtime.Stats.DecorRarityPct) or 0
            SetTextIfChanged(lblGifts, string.format(
                "Squishy Gifts: %s (Bag: %s)  |  Decor: %d/%d (+%.1f%% Rarity)",
                UI.FormatCompactNumber(openedGifts),
                UI.FormatCompactNumber(bagGifts),
                decorPlaced,
                decorMax,
                decorPct
            ))

            SetTextIfChanged(lblUpgrades, string.format(
                "Upgrades: Drops T%d | Flow T%d | Booth T%d | Pad T%d | Coin T%d",
                DuckkEvent.Upgrades.GetTier("BoxDrops"),
                DuckkEvent.Upgrades.GetTier("CustomerFlow"),
                DuckkEvent.Upgrades.GetTier("BoothSlots"),
                DuckkEvent.Upgrades.GetTier("PadSpeed"),
                DuckkEvent.Upgrades.GetTier("CoinYield")
            ))

            SetTextIfChanged(lblBoosts, string.format(
                "Boosts: CustRarity %s | BoxDrops %s | Apple %dx  |  Anchor: %s",
                UI.FormatShortTimer(Runtime.Helpers.GetAxisBoostSeconds("CustomerRarity")),
                UI.FormatShortTimer(Runtime.Helpers.GetAxisBoostSeconds("BoxDrops")),
                Runtime.Helpers.GetActiveFruitCount("Apple"),
                UI.FormatCompactNumber(tonumber(Runtime.Stats.BestStatPetDmg) or 1)
            ))

            SetTextIfChanged(lblBoard, UI.ReadTopSellersStatus())

            SetTextIfChanged(lblStatus, string.format("Status: %s  |  Target: %s",
                tostring(Runtime.Stats.Phase or "Initializing"),
                tostring(Runtime.Stats.ActiveTargetDesc or "None")))

            SetTextIfChanged(lblSub, string.format(
                "Merged: %s  |  Recalled: %s  |  Decor Bought: %d  |  Pass: %d  |  Mail: %d",
                UI.FormatCompactNumber(tonumber(Runtime.Stats.BoxesCombined) or 0),
                UI.FormatCompactNumber(tonumber(Runtime.Stats.BoxesRecalled) or 0),
                tonumber(Runtime.Stats.DecorBought) or 0,
                tonumber(Runtime.Stats.PassClaimed) or 0,
                tonumber(Runtime.Stats.MailSentCount) or 0
            ))
        end

        pcall(RefreshLabels)

        local lastErrLogAt = 0
        task.spawn(function()
            while IsRunning() and sg and sg.Parent and Runtime.Cache.KaitunUiToken == uiToken do
                task.wait(Config.UltraLowRAM and 1.5 or 0.5)
                if not (IsRunning() and sg and sg.Parent and Runtime.Cache.KaitunUiToken == uiToken) then break end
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

        Log("INFO", "Kaitun Dashboard UI initialized in PlayerGui (3D rendering disabled, RightControl toggle).")
    end)

    if not okInit then
        CleanupKaitunDashboard()
        Log("DEBUG", "Failed to initialize Kaitun Dashboard UI: %s", tostring(initErr))
    end
end

-- ============================================================================
-- 12C. DISCORD PET DROP WEBHOOK (HUGE / TITANIC / GARGANTUAN)
-- ============================================================================
Runtime.Webhook = Runtime.Webhook or {}

function Runtime.Webhook.NormalizeUrl(raw: any): (string?, string?)
    local cleaned = type(raw) == "string" and (raw:match("^%s*(.-)%s*$") or "") or ""
    if cleaned == "" then return nil, "empty" end
    local base = (cleaned:match("^(.-)%?.*$") or cleaned):gsub("/+$", "")
    if base:match("^https://[%w%-]+%.discord%.com/api/webhooks/%d+/[%w%-_]+$")
        or base:match("^https://discord%.com/api/webhooks/%d+/[%w%-_]+$")
        or base:match("^https://discordapp%.com/api/webhooks/%d+/[%w%-_]+$")
    then
        return base, nil
    end
    return nil, "invalid_format"
end

function Runtime.Webhook.GetHttpSender(): any
    local g = (type(getgenv) == "function" and getgenv()) or (getfenv() :: any)
    if type(g.request) == "function" then return g.request end
    if type(g.http_request) == "function" then return g.http_request end
    if type(g.syn) == "table" and type(g.syn.request) == "function" then return g.syn.request end
    if type(g.http) == "table" and type(g.http.request) == "function" then return g.http.request end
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
                Runtime.Cache.LastEquipBestAt = 0
            end
        end)
    end
end

function Runtime.Webhook.ReadSnapshot(forceRefresh: boolean?)
    if not (Modules.Save and Modules.InventoryCmds and Modules.Directory) then return nil, nil end
    local invPets = Runtime.Helpers.GetSaveInventory("Pet")
    if not invPets then return nil, nil end
    local okCont, container = callWithSavedIdentity(Modules.InventoryCmds.Container)
    if not okCont or not container then return nil, nil end

    local now = os.clock()
    local activitySig = tostring(Runtime.Stats.TotalSales or 0)
        .. "|" .. tostring(Runtime.Stats.BoxesCombined or 0)
        .. "|" .. tostring(Runtime.Stats.GiftsOpened or 0)
        .. "|" .. tostring(Runtime.Stats.PassClaimed or 0)
        .. "|" .. tostring(Runtime.Stats.GoldCrafted or 0)
        .. "|" .. tostring(Runtime.Stats.RainbowCrafted or 0)
    if Runtime.Cache.WebhookLastActivitySig ~= activitySig then
        Runtime.Cache.WebhookLastActivitySig = activitySig
        Runtime.Cache.WebhookInvDirty = true
    end

    if not forceRefresh
        and not Runtime.Cache.WebhookInvDirty
        and Runtime.Cache.WebhookLastSnapshot ~= nil
        and container == Runtime.Cache.WebhookLastContainer
        and invPets == Runtime.Cache.WebhookLastInvRef
        and (now - (Runtime.Cache.WebhookLastReadAt or 0)) < 10.0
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

function Runtime.Webhook.ResolveThumbnail(icon: any): string?
    local assetId = type(icon) == "string" and icon:match("(%d+)$") or nil
    if not assetId then return nil end
    local cached = Runtime.Cache.WebhookThumbnails[assetId]
    if cached then return cached end
    local ok, imageUrl = pcall(function()
        local raw = (game :: any):HttpGet(
            "https://thumbnails.roblox.com/v1/assets?assetIds=" .. assetId .. "&size=150x150&format=Png&isCircular=false"
        )
        local decoded = HttpService:JSONDecode(raw)
        local row = decoded and decoded.data and decoded.data[1]
        if row and row.state == "Completed" and type(row.imageUrl) == "string" and row.imageUrl:match("^https://") then
            return row.imageUrl
        end
        return nil
    end)
    if ok and imageUrl then
        Runtime.Cache.WebhookThumbnails[assetId] = imageUrl
        return imageUrl
    end
    return "https://biggamesapi.io/image/" .. assetId
end

local WEBHOOK_CATEGORY_COLOR: { [string]: number } = {
    Huge = 16769288,
    Titanic = 16729344,
    Gargantuan = 11731199,
}

function Runtime.Webhook.BuildDropPayload(record, gained: number)
    local item = Modules.PetItem(record.id):SetType(tonumber(record.petType) or 0):SetShiny(record.shiny == true)
    local petName = tostring(item:GetName() or record.id)
    local okEx, existVal = false, nil
    if Modules.GlobalExistCmds and type(Modules.GlobalExistCmds.Get) == "function" then
        okEx, existVal = callWithSavedIdentity(Modules.GlobalExistCmds.Get, item)
    end
    local okRap, rapVal = false, nil
    if Modules.RAPCmds and type(Modules.RAPCmds.Get) == "function" then
        okRap, rapVal = callWithSavedIdentity(Modules.RAPCmds.Get, item)
    end

    local amountLine = (type(gained) == "number" and gained > 1) and string.format("**Amount: +%d**\n", gained) or ""
    local embed: { [string]: any } = {
        title = string.upper(tostring(record.category)) .. " DROP (SQUISHY TRADING!)",
        description = string.format(
            "**Name Pet: %s**\n%s**Exist: %s**\n**Rap: %s**\n**Sales: %s**\n**Account:**\n||%s||",
            petName,
            amountLine,
            Runtime.Helpers.FormatCommas(okEx and existVal or nil, "No data"),
            Runtime.Helpers.FormatCommas(okRap and rapVal or nil, "No data"),
            Runtime.Helpers.FormatCommas(tonumber(Runtime.Stats.TotalSales) or 0),
            LocalPlayer and LocalPlayer.Name or "Unknown"
        ),
        color = WEBHOOK_CATEGORY_COLOR[record.category] or 16769288,
        timestamp = DateTime.now():ToIsoDate(),
    }
    local thumbUrl = Runtime.Webhook.ResolveThumbnail(item:GetIcon())
    if thumbUrl then embed.thumbnail = { url = thumbUrl } end
    local rawDiscordId = type(Config.DiscordID) == "string" and Config.DiscordID:match("(%d+)") or nil
    if rawDiscordId and rawDiscordId ~= "" then
        return {
            content = "<@" .. rawDiscordId .. ">",
            embeds = { embed },
            allowed_mentions = { parse = {}, users = { rawDiscordId } },
        }
    end
    return { embeds = { embed }, allowed_mentions = { parse = {} } }
end

function Runtime.Webhook.PostJson(url: string, payload: any): (boolean, string?)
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

function Runtime.Webhook.ResolveCategoryUrl(category: string): (string?, string?)
    if not Config.WebhookEnabled then return nil, "disabled" end
    local rawUrl = Config.WebhookUrl
    if category == "Gargantuan" then
        if type(Config.GargantuanWebhookURL) == "string" and Config.GargantuanWebhookURL ~= "" then
            rawUrl = Config.GargantuanWebhookURL
        elseif type(Config.TitanicWebhookURL) == "string" and Config.TitanicWebhookURL ~= "" then
            rawUrl = Config.TitanicWebhookURL
        elseif type(Config.HugeWebhookURL) == "string" and Config.HugeWebhookURL ~= "" then
            rawUrl = Config.HugeWebhookURL
        end
    elseif category == "Titanic" then
        if type(Config.TitanicWebhookURL) == "string" and Config.TitanicWebhookURL ~= "" then
            rawUrl = Config.TitanicWebhookURL
        elseif type(Config.HugeWebhookURL) == "string" and Config.HugeWebhookURL ~= "" then
            rawUrl = Config.HugeWebhookURL
        end
    elseif category == "Huge" then
        if type(Config.HugeWebhookURL) == "string" and Config.HugeWebhookURL ~= "" then
            rawUrl = Config.HugeWebhookURL
        end
    end
    return Runtime.Webhook.NormalizeUrl(rawUrl)
end

function Runtime.Webhook.ResolveTargets(): (nil, string?, string?)
    if not Config.WebhookEnabled then return nil, nil, "disabled" end
    local hugeUrl, hugeErr = Runtime.Webhook.ResolveCategoryUrl("Huge")
    local titanicUrl, titanicErr = Runtime.Webhook.ResolveCategoryUrl("Titanic")
    local gargUrl, gargErr = Runtime.Webhook.ResolveCategoryUrl("Gargantuan")
    local anyUrl = hugeUrl or titanicUrl or gargUrl
    local anyErr = (not anyUrl) and (hugeErr == "invalid_format" or titanicErr == "invalid_format" or gargErr == "invalid_format") and "invalid_format" or nil
    return nil, anyUrl, anyErr
end

function Runtime.Webhook.RunLoop()
    Log("INFO", "Pet drop webhook watcher loop started.")
    local previous = nil
    local previousContainer = nil

    while IsRunning() do
        local _, anyUserUrl, userErr = Runtime.Webhook.ResolveTargets()
        if not anyUserUrl then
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
            Runtime.Cache.WebhookWarnedState = nil

            local current, container = Runtime.Webhook.ReadSnapshot(false)
            if current then
                if current ~= previous or container ~= previousContainer then
                    local baseline = (container == previousContainer) and previous or nil
                    previous, previousContainer = current, container
                    if baseline then
                        local categories = type(Config.WebhookCategories) == "table" and Config.WebhookCategories or {}
                        for key, record in pairs(current) do
                            local gained = record.amount - (baseline[key] and baseline[key].amount or 0)
                            if gained > 0 and categories[record.category] ~= false then
                                local targetUrl = Runtime.Webhook.ResolveCategoryUrl(record.category)
                                if targetUrl then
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
                                        local okPost, reason = Runtime.Webhook.PostJson(targetUrl, payload)
                                        if okPost then
                                            Runtime.Stats.WebhookSent = (Runtime.Stats.WebhookSent or 0) + 1
                                            Log("INFO", "Webhook[%s] sent for %s x%d", tostring(dropCopy.category), tostring(dropCopy.id), gained)
                                        else
                                            Log("DEBUG", "Webhook[%s] send failed: %s", tostring(dropCopy.category), tostring(reason))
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

-- ============================================================================
-- 12D. AUTO MAIL MANAGER (TIER-AWARE + BEST STAT ANCHOR GUARD + EF_RELAY)
-- ============================================================================
Runtime.Mail = Runtime.Mail or {}

function Runtime.Mail.GetDiamonds(): number
    if Modules.CurrencyCmds and type(Modules.CurrencyCmds.Get) == "function" then
        local ok, amt = callWithSavedIdentity(Modules.CurrencyCmds.Get, "Diamonds")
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

function Runtime.Mail.ComputeSendCost(): number
    local feeMult = 1
    if Modules.FFlags and type(Modules.FFlags.Get) == "function" and type(Modules.FFlags.Keys) == "table" then
        local key = Modules.FFlags.Keys.DiamondSink_MailboxFee_Mult
        if key ~= nil then
            local okM, val = callWithSavedIdentity(Modules.FFlags.Get, key)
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

function Runtime.Mail.ParseAmount(raw: any): number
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

local ROMAN_TIER_MAP: { [string]: number } = {
    i = 1, ii = 2, iii = 3, iv = 4, v = 5,
    vi = 6, vii = 7, viii = 8, ix = 9, x = 10,
}

function Runtime.Mail.SplitNameAndTrailingTier(rawName: string): (string, number?)
    local baseNum, numStr = rawName:match("^(.-)%s+(%d+)$")
    if baseNum and numStr then
        local n = tonumber(numStr)
        if n and n >= 1 and n <= 12 then
            return baseNum, math.floor(n)
        end
    end
    local baseRom, romStr = rawName:match("^(.-)%s+([iIvVxX]+)$")
    if baseRom and romStr then
        local r = ROMAN_TIER_MAP[string.lower(romStr)]
        if r then
            return baseRom, r
        end
    end
    return rawName, nil
end

function Runtime.Mail.ExtractRuleSpec(rawVal: any)
    local specifiedClass: string? = nil
    local rawAmount = rawVal
    local minAmount = 1
    local keepAmount = 0
    local specifiedTier: number? = nil
    if type(rawVal) == "table" then
        local rc = rawVal.Class or rawVal.class or rawVal.Category or rawVal.category
        if type(rc) == "string" and rc ~= "" then
            specifiedClass = rc
        end
        rawAmount = rawVal.Amount or rawVal.amount or rawVal.Count or rawVal.count or rawVal[1]
        if rawAmount == nil then rawAmount = math.huge end
        minAmount = math.max(1, math.floor(tonumber(rawVal.MinAmount or rawVal.minAmount) or 1))
        keepAmount = math.max(0, math.floor(tonumber(rawVal.Keep or rawVal.keep) or 0))
        local rt = tonumber(rawVal.Tier or rawVal.tier)
        if rt and rt >= 1 then
            specifiedTier = math.floor(rt)
        end
    end
    local amount = Runtime.Mail.ParseAmount(rawAmount)
    return {
        class = specifiedClass,
        amount = amount,
        minAmount = minAmount,
        keep = keepAmount,
        tier = specifiedTier,
    }
end

function Runtime.Mail.GetRecipients(): { string }
    local list = {}
    local seen: { [string]: boolean } = {}
    local selfLower = LocalPlayer and LocalPlayer.Name and LocalPlayer.Name:lower() or ""

    local function pushName(raw: any)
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
        pushName(rawUsers)
    end
    return list
end

function Runtime.Mail.PickRecipient(recipients: { string }): string?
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
    local daycareUids: { [string]: boolean } = {}
    Craft.CollectDaycareUIDs(Modules.DaycareCmds, daycareUids)
    Craft.CollectDaycareUIDs(Modules.ExclusiveDaycareCmds, daycareUids)

    local equippedCounts: { [string]: number } = {}
    if Config.MailSkipEquippedPets ~= false and Modules.PetCmds and type(Modules.PetCmds.GetEquipped) == "function" then
        local okEq, equipped = callWithSavedIdentity(Modules.PetCmds.GetEquipped)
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

function Runtime.Mail.InspectItem(categoryName: string, uid: any, itemData: any)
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
        local okObj, obj = callWithSavedIdentity(absMod.Get, absMod, uid)
        if okObj and type(obj) == "table" then
            if type(obj.Class) == "table" and type(obj.Class.Name) == "string" and obj.Class.Name ~= "" then
                sendClass = obj.Class.Name
            end
            if Config.MailSkipLocked ~= false and type(obj.IsLocked) == "function" then
                local okL, isLocked = callWithSavedIdentity(obj.IsLocked, obj)
                if okL and isLocked == true then
                    return false, "locked", sendClass, obj
                end
            end
            if type(obj.IsTradable) == "function" then
                local okT, isTradable = callWithSavedIdentity(obj.IsTradable, obj)
                if okT and isTradable == false then
                    return false, "untradable", sendClass, obj
                end
            end
            return true, nil, sendClass, obj
        end
    end

    if Modules.Directory then
        local dirMap: { [string]: string } = {
            Lootbox = "Lootboxes",
            Misc = "MiscItems",
            Fruit = "Fruits",
            Potion = "Potions",
            Enchant = "Enchants",
            Consumable = "Consumables",
            Pet = "Pets",
            Currency = "Currency",
            Charm = "Charms",
            Egg = "Eggs",
            Hoverboard = "Hoverboards",
            Booth = "Booths",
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

function Runtime.Mail.DoesKeyMatchItemAndTier(rawTargetName: string, lowerId: string, categoryName: string, itemData: any, specTier: number?): (boolean, number?)
    local targetLower = rawTargetName:lower()
    local itemTier = math.max(1, math.floor(tonumber(itemData.tn or itemData.tier or 1) or 1))

    if targetLower == lowerId
        or (categoryName == "Currency" and lowerId == "diamonds"
            and (targetLower == "diamond" or targetLower == "gems"))
    then
        if specTier ~= nil and itemTier ~= specTier then
            return false, nil
        end
        return true, specTier
    end

    -- Support trailing tier suffix in rule key (e.g. "Customer Rarity Boost 2" or "Customer Rarity Boost II")
    if categoryName == "Consumable" or categoryName == "Potion" or categoryName == "Enchant" then
        local strippedName, suffixTier = Runtime.Mail.SplitNameAndTrailingTier(rawTargetName)
        if suffixTier ~= nil and strippedName:lower() == lowerId then
            local reqTier = specTier or suffixTier
            if itemTier == reqTier then
                return true, reqTier
            end
        end
    end

    return false, nil
end

function Runtime.Mail.MatchItemRule(categoryName: string, itemData: any, mailItems: any)
    if type(mailItems) ~= "table" then return nil, nil end
    local itemId = itemData.id or (type(itemData.data) == "table" and itemData.data.id) or ""
    if type(itemId) ~= "string" or itemId == "" then return nil, nil end
    local lowerId = itemId:lower()
    local lowerCat = tostring(categoryName):lower()

    -- 1. Exact Name / Class-scoped / Tier-scoped Rules
    for rawKey, rawVal in pairs(mailItems) do
        local keyStr = tostring(rawKey)
        local keyClass, keyName = keyStr:match("^([^:]+):(.+)$")
        local spec = Runtime.Mail.ExtractRuleSpec(rawVal)
        local matched = false
        local matchedTier: number? = nil
        local reason: string? = nil

        if spec.class then
            if lowerCat == spec.class:lower() then
                matched, matchedTier = Runtime.Mail.DoesKeyMatchItemAndTier(keyName or keyStr, lowerId, categoryName, itemData, spec.tier)
                if matched then
                    reason = matchedTier
                        and string.format("[%s] %s T%d", categoryName, itemId, matchedTier)
                        or string.format("[%s] %s", categoryName, itemId)
                end
            end
        elseif keyClass and keyName then
            if lowerCat == keyClass:lower() then
                matched, matchedTier = Runtime.Mail.DoesKeyMatchItemAndTier(keyName, lowerId, categoryName, itemData, spec.tier)
                if matched then
                    reason = matchedTier
                        and string.format("[%s] %s T%d", categoryName, itemId, matchedTier)
                        or string.format("[%s] %s", categoryName, itemId)
                end
            end
        else
            local lowerKey = keyStr:lower()
            if lowerKey == "diamonds" or lowerKey == "diamond" or lowerKey == "gems" then
                if categoryName == "Currency" and lowerId == "diamonds" then
                    matched = true
                    reason = "Diamonds Currency"
                end
            elseif lowerKey ~= "keys" and lowerKey ~= "key"
                and lowerKey ~= "huge pets" and lowerKey ~= "huge" and lowerKey ~= "huges"
                and lowerKey ~= "titanic pets" and lowerKey ~= "titanic" and lowerKey ~= "titanics"
                and lowerKey ~= "gargantuan pets" and lowerKey ~= "gargantuan" and lowerKey ~= "gargantuans"
                and lowerKey ~= "exclusive pets" and lowerKey ~= "exclusive" and lowerKey ~= "exclusives"
            then
                matched, matchedTier = Runtime.Mail.DoesKeyMatchItemAndTier(keyStr, lowerId, categoryName, itemData, spec.tier)
                if matched then
                    reason = matchedTier
                        and string.format("[%s] %s T%d", categoryName, itemId, matchedTier)
                        or string.format("[%s] %s", categoryName, itemId)
                end
            end
        end

        if matched then
            if spec.amount > 0 then
                return spec, reason
            end
            return nil, nil
        end
    end

    -- 2. Pet Category Aliases (Gargantuan, Titanic, Huge, Exclusive)
    if categoryName == "Pet" then
        local petsDir = Modules.Directory and Modules.Directory.Pets or nil
        local pd = petsDir and SafeDirLookup(petsDir, itemId) or nil
        local chaseCat = Runtime.Helpers.GetChaseCategory(itemId, pd)

        local function pickAlias(aliases: { string })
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

function Runtime.Mail.BuildSanitizedMessage(): string
    local raw = tostring(Config.MailMessage or "")
    if raw == "" then return "" end
    local clean = raw:gsub("[^\32-\126]", "")
    if #clean > 100 then
        clean = clean:sub(1, 100)
    end
    if not clean:match("%S") then
        return ""
    end
    return clean
end

function Runtime.Mail.NotifyWebhook(recipient: string, sendClass: string, itemId: string, amountSent: number, fee: number, reason: string?)
    if Config.MailWebhookEnabled ~= true then return end
    local rawUrl = (type(Config.MailWebhookUrl) == "string" and Config.MailWebhookUrl ~= "")
        and Config.MailWebhookUrl
        or Config.WebhookUrl
    local url = Runtime.Webhook.NormalizeUrl(rawUrl)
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
            Log("DEBUG", "Mail webhook send failed: %s", tostring(err))
        end
    end)
end

function Runtime.Mail.CollectCandidates(save: any, mailItems: any)
    local candidates = {}
    if type(save) ~= "table" or type(save.Inventory) ~= "table" or type(mailItems) ~= "table" then
        return candidates
    end

    local now = os.clock()
    local failCooldowns = Runtime.Cache.MailFailCooldownByKey
    local daycareUids, equippedCounts = Runtime.Mail.GetProtectedPetSets()
    local chaseGraceSec = math.max(2.0, (tonumber(Config.WebhookPollInterval) or 1.0) + 1.5)
    local petsDir = Modules.Directory and Modules.Directory.Pets or nil
    local anchorUid = (Config.MailKeepBestStatPet ~= false) and select(1, DuckkEvent.Boxes.GetBestStatPetAnchor()) or nil

    -- 1. Non-Currency Inventory Items
    for categoryName, categoryItems in pairs(save.Inventory) do
        if categoryName ~= "Currency" and type(categoryItems) == "table" then
            for uid, itemData in pairs(categoryItems) do
                if type(itemData) == "table" then
                    local uidStr = tostring(uid)
                    local spec, reason = Runtime.Mail.MatchItemRule(tostring(categoryName), itemData, mailItems)
                    if spec and spec.amount > 0 then
                        local failKey = tostring(categoryName) .. ":" .. uidStr
                        if now >= (failCooldowns[failKey] or 0) then
                            local okItem, _, sendClass = Runtime.Mail.InspectItem(tostring(categoryName), uid, itemData)
                            if okItem then
                                local rawAmount = math.max(1, math.floor(tonumber(itemData._am) or 1))
                                local available = rawAmount
                                local effectiveKeep = spec.keep or 0
                                local petBlocked = false

                                local eqCount = 0
                                if categoryName == "Pet" then
                                    eqCount = equippedCounts[uidStr] or 0
                                    if daycareUids[uidStr] then
                                        petBlocked = true
                                    elseif Config.MailSkipEquippedPets == true then
                                        available = math.max(0, rawAmount - eqCount)
                                    end
                                    -- Reserve 1 copy of the single strongest MysteryStore roster pet so Huge/Titanic damage stays maxed
                                    if anchorUid ~= nil and uidStr == anchorUid then
                                        effectiveKeep = math.max(effectiveKeep, 1)
                                    end
                                    -- Let Pet Drop Webhook snapshot newly acquired Chase pets before shipping them out
                                    if not petBlocked and available > 0 then
                                        local pd = petsDir and SafeDirLookup(petsDir, itemData.id) or nil
                                        if Runtime.Helpers.GetChaseCategory(itemData.id, pd) ~= nil then
                                            local seenAt = Runtime.Cache.MailPetFirstSeen[uidStr]
                                            if not seenAt then
                                                Runtime.Cache.MailPetFirstSeen[uidStr] = now
                                                petBlocked = true
                                            elseif (now - seenAt) < chaseGraceSec then
                                                petBlocked = true
                                            end
                                        end
                                    end
                                end

                                if not petBlocked and available > 0 then
                                    local sendable = math.max(0, available - effectiveKeep)
                                    if sendable >= spec.minAmount then
                                        local amountToSend = math.min(sendable, spec.amount)
                                        if amountToSend > 0 then
                                            table.insert(candidates, {
                                                isCurrency = false,
                                                category = tostring(categoryName),
                                                sendClass = sendClass,
                                                uid = uid,
                                                uidStr = uidStr,
                                                id = itemData.id,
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
                local spec, reason = Runtime.Mail.MatchItemRule("Currency", itemData, mailItems)
                if spec and spec.amount > 0 then
                    local failKey = "Currency:" .. tostring(uid)
                    if now >= (failCooldowns[failKey] or 0) then
                        local okItem, _, sendClass = Runtime.Mail.InspectItem("Currency", uid, itemData)
                        if okItem then
                            table.insert(candidates, {
                                isCurrency = true,
                                category = "Currency",
                                sendClass = sendClass,
                                uid = uid,
                                uidStr = tostring(uid),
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

    return candidates
end

function Runtime.Mail.StepSend(): number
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

    local candidates = Runtime.Mail.CollectCandidates(save, mailItems)
    if #candidates == 0 then return 0 end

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

            if not (okInvoke and okSent == true)
                and cand.category == "Pet"
                and (cand.equippedCount or 0) > 0
                and Modules.PetCmds and type(Modules.PetCmds.UnequipAllByUID) == "function"
            then
                local firstErr = tostring((not okInvoke and okSent) or errMsg or ""):lower()
                if firstErr:find("equip") then
                    callWithSavedIdentity(Modules.PetCmds.UnequipAllByUID, cand.uid)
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
                    Runtime.Cache.LastEquipBestAt = 0
                end
            end

            if okInvoke and okSent == true then
                sentCount = sentCount + 1
                Runtime.Stats.MailSentCount = (Runtime.Stats.MailSentCount or 0) + 1
                Runtime.Cache.MailFailCooldownByKey[cand.failKey] = nil
                Runtime.Cache.MailPetFirstSeen[cand.uidStr] = nil
                Runtime.Cache.MailInvDirty = true
                if msg ~= "" then
                    Runtime.Cache.MailMessageCooldownUntil = Workspace:GetServerTimeNow() + 60
                end
                Log("INFO", "Mail sent: [%s] %s x%s -> @%s (fee=%s)",
                    tostring(cand.sendClass),
                    tostring(cand.id),
                    Runtime.Helpers.FormatCommas(amountToSend),
                    tostring(recipient),
                    Runtime.Helpers.FormatCommas(fee))
                Runtime.Mail.NotifyWebhook(recipient, cand.sendClass, cand.id, amountToSend, fee, cand.reason)
                task.wait(sendDelay)
            else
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
                Log("DEBUG", "Mail send failed [%s] %s x%s -> @%s: %s",
                    tostring(cand.sendClass),
                    tostring(cand.id),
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
    Log("INFO", "Auto mail sender loop started (AutoMail=%s, KeepBestStatAnchor=%s).",
        tostring(Config.AutoMail == true),
        tostring(Config.MailKeepBestStatPet ~= false))
    while IsRunning() do
        if Config.AutoMail == true then
            local ok, res = pcall(Runtime.Mail.StepSend)
            if not ok then
                Log("DEBUG", "Auto mail loop error: %s", tostring(res))
            end
        end
        task.wait(math.max(1.0, tonumber(Config.MailScanInterval) or 10.0))
    end
end

-- ============================================================================
-- 13. DUCKK CONCURRENT ORCHESTRATOR & ENTRYPOINT (UPDATE 104: MYSTERYSTORE)
-- ============================================================================
function Runtime.Helpers.RunManagerTick(): boolean
    local plot = DuckkEvent.Onboarding.EnsurePlot()
    if not plot then return false end

    DuckkEvent.Onboarding.EnsureMerchantHook()
    DuckkEvent.Onboarding.StepTutorial(plot)

    local curLevel, nextLevelPrice = DuckkEvent.Levels.Step(plot)
    local maxLvl = DuckkEvent.Levels.GetMaxLevel()

    DuckkEvent.Decor.StepMerchant(plot, curLevel)
    DuckkEvent.Decor.StepPlinths(plot)
    DuckkEvent.Upgrades.Step(plot, curLevel, nextLevelPrice)
    DuckkEvent.Boxes.StepCombine(plot)
    DuckkEvent.Booth.Step(plot)

    local mode = DuckkEvent.Boxes.ResolveEffectiveStrategy()
    local inv5 = (Runtime.Stats.BoxCounts and Runtime.Stats.BoxCounts[5]) or 0
    local bth5 = (Runtime.Stats.BoothBoxCounts and Runtime.Stats.BoothBoxCounts[5]) or 0
    local minSell = tonumber(Runtime.Stats.MinSellRung) or 4
    if minSell <= 3 and mode ~= "MAX_HUGE" then
        Runtime.Stats.Phase = string.format("Pet Ladder -> B%d+ (%d/%d Pets | Dmg %s)",
            minSell,
            tonumber(Runtime.Stats.UsableTeamPets) or 0,
            math.min(tonumber(Runtime.Stats.MaxEquippedPets) or 4, 15),
            UI.FormatCompactNumber(tonumber(Runtime.Stats.BestStatPetDmg) or 1))
    elseif curLevel < maxLvl then
        Runtime.Stats.Phase = string.format("Zone-Center Rush L%d/%d (%s)", curLevel, maxLvl, mode)
    else
        Runtime.Stats.Phase = string.format("Zone-Center %s (Box5: %d+%d)", mode, inv5, bth5)
    end

    DuckkEvent.Boosts.StepConsumables(plot)
    Runtime.Helpers.StepConsumeFruits()
    Runtime.Helpers.UpdateCoinRateSampler()

    StepPetSpeedBuff()
    StepMapOptimizer(plot)
    DuckkEvent.Boosts.StepSquishyGifts()
    DuckkEvent.Boosts.StepForeverPackFree()
    DuckkEvent.Boosts.StepAccountProgression()
    StepAutoOpenItems()
    StepConsumePotions()
    StepEquipEnchants()
    DuckkEvent.Combat.EquipBest()
    DuckkEvent.Boosts.StepEventPass()
    DuckkEvent.Fusion.Step()
    return true
end

function Runtime.Helpers.StepFarmLoopTick()
    if IsInEventInstance() then
        local plot = GetMyPlot()
        if plot then
            DuckkEvent.Combat.StepFarmTargeter(plot)
        end
    end
end

local function StartDuckkLoops()
    Runtime.Helpers.EnsureOrbsCreateHook()
    Runtime.Helpers.EnsureItemsUpdateHook()
    DuckkEvent.Onboarding.EnsureMerchantHook()

    -- Worker 1: MysteryStore FastBuy Economy, Levels, Decor, Combiner & Booth Lock Manager (10Hz)
    task.spawn(function()
        while IsRunning() do
            local ok, res = pcall(Runtime.Helpers.RunManagerTick)
            task.wait((ok and res == false) and 0.40 or 0.10)
        end
    end)

    -- Worker 2: Stand-Still Breakable Targeter, Sticky 1-1 Pet Lock & 0ms Event-Driven Retargeting
    task.spawn(function()
        Runtime.Helpers.EnsureBreakablesWakeHook()
        local lastScan = 0
        while IsRunning() do
            local now = os.clock()
            local dead = (activeFarmTarget == nil) or (not activeFarmTarget.model) or (not activeFarmTarget.model.Parent)
            local dirty = (Runtime.Cache.BreakablesDirty == true)
            local interval = Config.FarmLoopInterval or 0.05
            if dead or dirty or (now - lastScan) >= interval then
                Runtime.Cache.BreakablesDirty = false
                lastScan = now
                pcall(Runtime.Helpers.StepFarmLoopTick)
            end
            task.wait(Config.UltraLowRAM and 0.03 or 0.016)
        end
    end)

    -- Worker 3: 30Hz Full-Zone Unreliable Tap Engine (125-stud range)
    task.spawn(function()
        while IsRunning() do
            pcall(StepRapidTap)
            task.wait(tonumber(Config.TapInterval) or 0.033)
        end
    end)

    -- Worker 4: SuperMagnet & Lootbags Sweeper
    task.spawn(function()
        while IsRunning() do
            pcall(SweepDrops)
            task.wait(tonumber(Config.OrbSweepInterval) or 0.25)
        end
    end)

    -- Worker 5: 3-Tier Discord Drop Webhook Watcher (Huge / Titanic / Gargantuan)
    task.spawn(Runtime.Webhook.RunLoop)

    -- Worker 6: Tier-Aware & Anchor-Safe Auto Mail Sender
    task.spawn(Runtime.Mail.RunLoop)
end

if WaitReady() and IsRunning() then
    SetupAntiAfk()
    DisableNativeAutoFarmOnce()
    StepPetSpeedBuff()
    Runtime.Helpers.EnsureOrbsCreateHook()
    Runtime.Helpers.EnsureItemsUpdateHook()
    DuckkEvent.Onboarding.EnsureMerchantHook()
    InitKaitunDashboard()
    if Config.ShowKaitunUI == false then
        Set3dRenderingSafe(true)
    end
    SetupMapOptimizer()
    Log("INFO", "[DuckkKaitun] Initialized U104 Squishy Trading Engine (Strategy=%s, TargetBox5=%d, DecorMerchant=%s, FPSCap=%s).",
        tostring(Config.Strategy),
        math.floor(tonumber(Config.TargetBox5Buffer) or 4),
        tostring(Config.AutoBuyDecorMerchant),
        tostring(Runtime.Cache.ActiveFpsCap or "uncapped")
    )
    StartDuckkLoops()
end
