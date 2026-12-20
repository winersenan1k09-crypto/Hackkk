if not game then return end
local src=[====[-- Fisch auto-fishing core, based on the supplied 2026-12-03 client snapshot.
-- Fixed Lv1..1000 route; native cash shops/dialogues; full bar + fast reel retained.
-- No GUI or boats. Direct verified dry-bank travel. F8 / FischAutoFish:Stop() stops.
local Planner = {}
function Planner.Target(fish, bar, half, lo, hi, hazards)
    lo, hi = lo + half, hi - half
    if lo > hi then return (lo + hi) / 2, false end
    local candidates = {math.clamp(fish, lo, hi), math.clamp(bar, lo, hi), lo, hi}
    for _, h in ipairs(hazards) do
        table.insert(candidates, math.clamp(h[1] - half - 0.012, lo, hi))
        table.insert(candidates, math.clamp(h[2] + half + 0.012, lo, hi))
    end
    local best, score = nil, math.huge
    for _, x in ipairs(candidates) do
        local safe = true
        for _, h in ipairs(hazards) do
            if x + half >= h[1] and x - half <= h[2] then safe = false; break end
        end
        local cost = math.abs(x - fish) + math.abs(x - bar) * 0.08
        if safe and cost < score then best, score = x, cost end
    end
    -- Report an impossible dodge; never claim that merely choosing a direction avoided damage.
    return best or math.clamp(fish, lo, hi), best ~= nil
end
function Planner.Direction(target, position, velocity, accel)
    local error = target - (position + velocity * 0.13)
    return (error >= 0 and 1 or -1) * (accel < 0 and -1 or 1)
end
function Planner.SelfTest()
    local n = 0
    local function check(ok, name) assert(ok, name); n += 1; print('PASS ' .. name) end
    local x, safe = Planner.Target(0.6, 0.5, 0.1, 0, 1, {})
    check(safe and math.abs(x - 0.6) < 1e-6, 'follow fish')
    x, safe = Planner.Target(0.5, 0.2, 0.1, 0, 1, {{0.4, 0.6}})
    check(safe and (x + 0.1 < 0.4 or x - 0.1 > 0.6), 'avoid middle slash with whole bar')
    x, safe = Planner.Target(0.9, 0.8, 0.1, 0, 1, {{0.6, 1}})
    check(safe and x + 0.1 < 0.6, 'dodge right-side slash')
    x, safe = Planner.Target(0.1, 0.2, 0.1, 0, 1, {{0, 0.4}})
    check(safe and x - 0.1 > 0.4, 'dodge left-side slash')
    x, safe = Planner.Target(0.5, 0.5, 0.1, 0, 1, {{0, 1}})
    check(not safe, 'impossible dodge is reported')
    check(Planner.Direction(0.6, 0.5, 0, 1) == 1, 'hold moves right')
    check(Planner.Direction(0.6, 0.5, 2, 1) == -1, 'brake before overshoot')
    check(Planner.Direction(0.6, 0.5, 0, -1) == -1, 'inverted input')
    print('SELFTEST ' .. n .. '/8 PASS')
    return n
end
if not game then Planner.SelfTest(); return Planner end

local env = getgenv and getgenv() or _G
if env.FischAutoFish then env.FischAutoFish:Stop() end
local R = game:GetService('ReplicatedStorage')
local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local UIS = game:GetService('UserInputService')
local VIM = game:GetService('VirtualInputManager')
local player = Players.LocalPlayer
local gui = player:WaitForChild('PlayerGui')
local Reel = require(R.client.legacyControllers.ReelController)
local RodState = require(R.shared.modules.fishing.BiteTypes).RodState
local Settings = require(R.client.legacyControllers.SettingsController)
local rods = require(R.shared.modules.library.rods)
local data = require(R.client.modules.legacyLocalPlayerData)
local function catchCounter()
 local d=data.fetch();local stats=d and d:FindFirstChild('Stats')
 local counter=stats and stats:FindFirstChild('tracker_fishcaught')
 return counter and counter.Value or player:GetAttribute('FishCaughtInSession')or 0
end
local C = {
    Enabled = env.FischAutoFishStartPaused ~= true, AutoCast = true, AutoShake = true, AutoSkills = true, Dodge = true, FullBar = true,
    CastHold = 0.85, CastInterval = .40, ShakeInterval = 0.015, StallTimeout = 20, PauseUnfocused = false,
}
local S = {State = 'STARTING', Casts = 0, ReelWins = 0, ReelLosses = 0,
    SessionCatchDelta = 0, SkillInputs = 0, DodgeDecisions = 0, ImpossibleDodgeFrames = 0,
    LastError = '', LastAction = '', KnownPassives = {}, Money = 0, Rod = '', Level = 0,
    UpgradeCandidates = {}, QuestAutomation = 'NOT_IMPLEMENTED', PurchaseAutomation = 'NOT_IMPLEMENTED'}
local bot = {Config = C, Status = S, Planner = Planner}
env.FischAutoFish = bot
local Cleanup = {Global = {}, PerCharacter = {}, PerPlayer = {}, Callbacks = {}}
bot.Cleanup = Cleanup
-- CONC-01: Exclusive TaskLock + CastSessionId so fishing, crate, bait, UI, and FSM tasks never collide.
bot.TaskLock = nil
bot.CastSessionId = 0
function bot:IsTaskLocked()
    return self.TaskLock ~= nil or self.AutomationBusy == true
end
function bot:AcquireTaskLock(owner)
    if self.TaskLock and self.TaskLock ~= owner then return false end
    self.TaskLock = owner or 'TASK'
    self.AutomationBusy = true
    self.CastSessionId = (self.CastSessionId or 0) + 1
    return true
end
function bot:ReleaseTaskLock(owner)
    if not owner or self.TaskLock == owner then
        self.TaskLock = nil
        self.AutomationBusy = false
    end
end
function bot:OnStop(fn)
    if type(fn) == 'function' then table.insert(Cleanup.Callbacks, fn) end
end
bot:OnStop(function()
    bot.TaskLock = nil
    bot.AutomationBusy = false
    bot.CastSessionId = (bot.CastSessionId or 0) + 1
end)
local function safeFireSignal(sig)
    if sig and type(firesignal) == 'function' then
        local elevate = type(setthreadidentity) == 'function' and setthreadidentity or (type(setidentity) == 'function' and setidentity)
        if elevate then pcall(elevate, 8) end
        return pcall(firesignal, sig)
    end
    return false
end
local sessionCatchBaseline = catchCounter()
local heldKeys = {}
local observedUI = setmetatable({}, {__mode = 'k'})
local keyTimes = setmetatable({}, {__mode = 'k'})
local alive, holding, lastCast, lastCastRelease, lastShake, lastPlanner = true, false, -math.huge, -math.huge, 0, 0
local activeMobileBtn = nil
local currentReel, currentRod, stateSince, previousState, reelStartedAt = nil, nil, os.clock(), nil, nil
local fullBarModifier, fullBarReel
local fastReel, fastModifiers, clearFastReel = nil, {}, nil
local questDone
local function clearFullBar()
 if fullBarModifier then pcall(function()fullBarModifier:Destroy()end)end
 fullBarModifier,fullBarReel=nil,nil
end
local function state(name) S.State = name end
local function mousePoint()
    local camera = workspace.CurrentCamera
    local size = camera and camera.ViewportSize or Vector2.new(800, 600)
    if size.X < 100 or size.Y < 100 then size = Vector2.new(800, 600) end
    return size.X * 0.5, size.Y * 0.25
end
local function mouse(down)
    local elevate=setthreadidentity or setidentity;if type(elevate)=='function'then elevate(8)end
    -- V2-03: Properly release active Mobile FishButtonMobile on mouse(false)
    if not down and activeMobileBtn then
        local btn = activeMobileBtn
        activeMobileBtn = nil
        safeFireSignal(btn.MouseButton1Up)
        holding = false
        lastCastRelease = os.clock()
        return
    end
    if holding == down then return end
    local x, y = mousePoint()
    VIM:SendMouseButtonEvent(x, y, 0, down, game, 0)
    holding = down
    if not down then lastCastRelease = os.clock() end
end
local function release()
    pcall(mouse, false)
    if currentReel and currentReel.core and currentReel.core.rod then
        pcall(currentReel.core.rod.InputEnded, currentReel.core.rod)
    end
    for key in pairs(heldKeys) do
        pcall(function() VIM:SendKeyEvent(false, key, false, game) end)
        heldKeys[key] = nil
    end
end
function bot:Stop()
    if not alive then return end
    alive = false; C.Enabled = false
    clearFullBar()
    release()
    for i = #Cleanup.Callbacks, 1, -1 do pcall(Cleanup.Callbacks[i]) end
    table.clear(Cleanup.Callbacks)
    for _, connection in ipairs(Cleanup.Global) do pcall(function() connection:Disconnect() end) end
    table.clear(Cleanup.Global)
    for _, connection in ipairs(Cleanup.PerCharacter) do pcall(function() connection:Disconnect() end) end
    table.clear(Cleanup.PerCharacter)
    for p, rec in pairs(Cleanup.PerPlayer) do
        if rec.anim then pcall(function() rec.anim:Disconnect() end) end
        if rec.char then pcall(function() rec.char:Disconnect() end) end
        Cleanup.PerPlayer[p] = nil
    end
    -- BUG-07 & Pillar 2: Always restore character anchor/rotate, 3D rendering, and clear global handle.
    local ch = player.Character
    local root = ch and ch:FindFirstChild('HumanoidRootPart')
    local hum = ch and ch:FindFirstChildOfClass('Humanoid')
    if root and hum and hum.Health > 0 then root.Anchored = false end
    if hum then hum.AutoRotate = true end
    pcall(function() RunService:Set3dRenderingEnabled(true) end)
    if self.Gui then pcall(function() self.Gui:Destroy() end); self.Gui = nil end
    if env.FischAutoFish == self then env.FischAutoFish = nil end
    state('STOPPED')
    print('[FischAutoFish] STOPPED; input released')
end
function bot:Snapshot() return S end
local function connect(signal, callback, group)
    local connection = signal:Connect(callback)
    if group == 'PerCharacter' then
        table.insert(Cleanup.PerCharacter, connection)
    else
        table.insert(Cleanup.Global, connection)
    end
    return connection
end
-- DEEP-01: Single catch counter source (duplicate FishCaughtInSession listener removed).
connect(player.CharacterAdded, function()
    for _, c in ipairs(Cleanup.PerCharacter) do pcall(function() c:Disconnect() end) end
    table.clear(Cleanup.PerCharacter)
    release(); currentReel = nil; currentRod = nil; reelStartedAt = nil
end)
local function visible(x)
    if not x or not x:IsA('GuiObject') then return false end
    local p = x
    while p and p ~= gui do
        if p:IsA('GuiObject') and not p.Visible then return false end
        if p:IsA('ScreenGui') and not p.Enabled then return false end
        p = p.Parent
    end
    return x.AbsoluteSize.X > 0 and x.AbsoluteSize.Y > 0
end
local function inputSkill(passive)
    if os.clock() - (keyTimes[passive] or -math.huge) < 0.2 then return end
    keyTimes[passive] = os.clock()
    local key = Settings:GetSettingValue('miguRodMasteryKeybind')
    local keys = {Shift = Enum.KeyCode.LeftShift, Ctrl = Enum.KeyCode.LeftControl,
        Alt = Enum.KeyCode.LeftAlt, Space = Enum.KeyCode.Space, Meta = Enum.KeyCode.LeftMeta, F = Enum.KeyCode.F}
    local code = keys[key]
    if not code then S.LastError = 'Unsupported skill keybind: ' .. tostring(key); return end
    heldKeys[code] = true
    VIM:SendKeyEvent(true, code, false, game)
    task.delay(0.025, function()
        pcall(function() VIM:SendKeyEvent(false, code, false, game) end)
        heldKeys[code] = nil
    end)
    S.SkillInputs += 1
end
local emptyHazards = {}
local function hazardsAndSkills(reel)
    if not reel.ActivePassives or next(reel.ActivePassives) == nil then return emptyHazards, nil end
    local hazards = {}
    local targetOverride
    local function zone(a, b) table.insert(hazards, {math.max(0, a), math.min(1, b)}) end
    for _, p in pairs(reel.ActivePassives or {}) do
        local name = p.env and p.env.PassiveName or ''
        S.KnownPassives[name] = true
        if C.Dodge and name == 'SkolopendraBehavior' and p.darkreel then
            for _, x in ipairs(p.darkreel:GetChildren()) do
                if x.Name == 'warnright' or x.Name == 'warnleft' then
                    observedUI[x] = observedUI[x] or os.clock()
                    if os.clock() - observedUI[x] <= (p.config.SlashWarnTime or 1) + 0.18 then
                        if x.Name == 'warnright' then zone(0.6, 1) else zone(0, 0.4) end
                    end
                end
            end
        elseif C.Dodge and name == 'WyvernBehavior' and p.container then
            for _, x in ipairs(p.container:GetChildren()) do
                if x:IsA('GuiObject') and x.Name == 'warning' then
                    zone(x.Position.X.Scale - p.config.AttackWidth * 0.65,
                        x.Position.X.Scale + p.config.AttackWidth * 0.65)
                end
            end
        elseif C.Dodge and name == 'FlameslasherBehavior' and p.container then
            for _, x in ipairs(p.container:GetChildren()) do
                if x:IsA('GuiObject') and x.Name == 'fireball' and x:FindFirstChild('falling') then
                    zone(x.Position.X.Scale - p.config.FireballSize, x.Position.X.Scale + p.config.FireballSize)
                end
            end
        elseif name == 'MiguRodClient' then
            if C.Dodge and p.container then
                for _, x in ipairs(p.container:GetChildren()) do
                    if x:IsA('GuiObject') and (x.Name == 'slashWarning' or x.Name == 'slashFlipbook') then
                        zone(x.Position.X.Scale - 0.012, x.Position.X.Scale + 0.012)
                    end
                end
            end
            local q = reel.reel:FindFirstChild('counterAttack')
            local marker = q and q:FindFirstChild('playerbar')
            if C.AutoSkills and p.isCounterAttacking and marker and math.abs(marker.Position.X.Scale - 0.5) <= 0.035 then
                inputSkill(p)
            end
        elseif name == 'OppressorParry' and p.inFlight then
            targetOverride = p.targetX
            if C.AutoSkills and p.windowOpen and p.pressResult == nil and reel:IsInBar(p.targetX, 0.06) then inputSkill(p) end
        elseif name == 'BlackFairyJudgmentClient' and C.AutoSkills and p.checking and not p.pressed then
            local q = p.reel and p.reel:FindFirstChild('skillcheck')
            local indicator = q and q:FindFirstChild('Indicator')
            if indicator and math.abs(indicator.Position.X.Scale - 0.5) <= math.min(p.config.PerfectWindow or 0.025, 0.025) then inputSkill(p) end
        end
    end
    return hazards, targetOverride
end
-- Exposed for deterministic fixture verification. These do not report a real encounter.
bot.CollectThreats = hazardsAndSkills
local tutorialReelInput=setmetatable({}, {__mode='k'})
local function reelTick(reel)
    -- Full-bar mode still needs a native input edge; never return before it.
    if C.AutoTutorial and (not S.Tutorial or S.Tutorial.State ~= 'DONE') and reel.loaded and reel.core and reel.core.rod and not tutorialReelInput[reel] then
        local o=require(R.client.legacyControllers.DataController).PlayerDataReplicator:TryIndex({'Onboarding'})
        if o and not o.Done and (o.Step=='fish' or o.Step=='fish_more') then
            reel.core.rod:InputBegan()
            tutorialReelInput[reel]=true
            S.TutorialReelInputCount=(S.TutorialReelInputCount or 0)+1
        end
    end
    if not reel.active or not reel.loaded or reel.isPaused or not reel.core or not reel.core.rod then return end
    -- DEEP-02: Evaluate hazards & skills BEFORE FullBar; temporarily drop FullBar to dodge active hazards!
    local hazards, override = hazardsAndSkills(reel)
    if C.FullBar and not (C.Dodge and #hazards > 0) then
        if fullBarReel ~= reel then clearFullBar() end
        if not fullBarModifier then fullBarModifier=reel:CreateModifier('barSize','force_final');fullBarReel=reel end
        fullBarModifier.Value=math.max(0,(reel.maxBarPosition or 1)-(reel.minBarPosition or 0))
        S.FullBarRequestedWidth=fullBarModifier.Value
        state('FULL_BAR')
        return
    end
    if fullBarModifier then clearFullBar() end
    local target, safe = Planner.Target(override or reel.fishPosition, reel.barPosition, reel.barSize / 2,
        reel.minBarPosition or 0, reel.maxBarPosition or 1, hazards)
    if #hazards > 0 then
        state(safe and 'DODGING' or 'DODGE_IMPOSSIBLE')
        if safe then S.DodgeDecisions += 1 else S.ImpossibleDodgeFrames += 1 end
    else state('REELING') end
    local rod = reel.core.rod
    local direction = Planner.Direction(target, reel.barPosition, rod.CurrentVelocity or 0, reel.accel or 1)
    -- Only the actual input handlers: never overwrite position, progress, locks, damage or snapshots.
    if direction > 0 then rod:InputBegan() else rod:InputEnded() end
end
local function safeStats()
    local d = data.fetch()
    local st = d and d:FindFirstChild('Stats')
    if not st then return nil end
    local coins = st:FindFirstChild('coins')
    local rod = st:FindFirstChild('rod')
    local level = st:FindFirstChild('realLevel')
    if not coins or not rod or not level then return nil end
    return st
end
local function baitQuantity(name)
    if type(name) ~= 'string' or name == '' then return 0 end
    local st = safeStats()
    local folder = st and st:FindFirstChild('bait')
    if not folder then return 0 end
    local v = folder:FindFirstChild('bait_' .. name) or folder:FindFirstChild('bait_' .. name:gsub(' ', '_'))
    return v and tonumber(v.Value) or 0
end
local function getRod()
    local character = player.Character
    if not character then return nil end
    local st = safeStats(); local name = st and st.rod.Value
    local selected = name and (character:FindFirstChild(name) or player.Backpack:FindFirstChild(name))
    if selected and selected:IsA('Tool') and selected:FindFirstChild('values') then return selected end
    for _, root in ipairs({character, player.Backpack}) do
        for _, x in ipairs(root:GetChildren()) do
            if x:IsA('Tool') and x:FindFirstChild('values') and x.values:FindFirstChild('state') then return x end
        end
    end
end
local function inspectUpgrade()
 local st = safeStats()
 if st then S.Money = st.coins.Value; S.Level = st.realLevel.Value; S.Rod = st.rod.Value end
end
local FixedRoute=(function()
-- Pure fixed-route policy. No game, clock, network, or side effects.
local Route={}
Route.CONFIG={
 Version='Fisch-Boost-1mBait-50Relics-2000-11',Tick=.35,StopLevel=2000,SellAfterFish=150,
 OscarMinLevel=250,OscarCashTarget=2500000,CashReserve=0,InventorySafetyStacks=30000,PostOscarSpendAll=true,
 Transition='Steady Rod',TargetRod='Champions Rod',RelicReserve=5000,
 StuckSeconds=30,RetryLimit=3,RetryBackoff=60,EnchantRetrySeconds=600,
 QUEST_ITEMS={Amulet=true,['Great Rod of Oscar']=true,['Champions Rod']=true,
  ['Steady Rod']=true,['Magma Rod']=true,['Enchant Relic']=true},
 PROGRESSION_TABLE={
  {stage=0,minLevel=1,maxLevel=1999,location='Moosewood',rodName='Carbon Rod',specialAction='2000 cash, then Roslit Steady 7000; no boats'},
  {stage=1,minLevel=1,maxLevel=1999,location='Desolate Pocket',rodName='Champions Rod',specialAction='Steady farms Desolate Pocket dry bank; save 90000 for Atlantis shop'},
  {stage=3,minLevel=1,maxLevel=1999,location='Desolate Pocket',rodName='Champions Rod',specialAction='Champions farms Desolate; at 2500000 do quest; purchase requires native level 250'},
  {stage=4,minLevel=250,maxLevel=1999,location="Oscar's Locker",rodName='Great Rod of Oscar',specialAction='Dead Mans Tale, equip Amulet, purchase 2500000'},
  {stage=5,minLevel=250,maxLevel=1999,location='Desolate Pocket',rodName='Great Rod of Oscar',specialAction='Clever at night; resume fishing when no relics/daytime; stop at 2000'},
 },
 LOCATIONS={
  Moosewood={at={372,134,231},look={300,134,231},shop={460,135,225}},
  Roslit={at={-1458,133,672},look={-1460,133,640},shop={-1510,139,765}},
  ['Desolate Pocket']={at={-1640,-231.07135,-2880},look={-1660,-240,-2880},safe={-1630,-231.07135,-2900}},
  Atlantis={at={-4249.1938,-601.235,1873.119},look={-4253,-602,1873}},
  Joe={at={-2949.052,184.676,1625.260},tag='DeadManJoe'},
  Amulet={at={-3557.815,140.606,478.557},tag='Amulet'},
  Altar={at={1310,-805,-83}},
 },
 PRICES={['Carbon Rod']=2000,['Steady Rod']=7000,['Arctic Rod']=25000,
  ['Champions Rod']=90000,['Great Rod of Oscar']=2500000},
}
local ranks={['Flimsy Rod']=0,['Carbon Rod']=1,['Magma Rod']=2,['Steady Rod']=2,
 ['Arctic Rod']=3,['Trident Rod']=3,['Champions Rod']=4,['Great Rod of Oscar']=5}
local function isRodOwned(rodsMap,name)
 if type(rodsMap)~='table'or type(name)~='string'or name==''then return false end
 local entry=rodsMap[name]
 if entry==nil or entry==false then return false end
 if type(entry)=='table'and entry.Owned==false then return false end
 return true
end
Route.isOwned=isRodOwned
local function rodRank(name,rodLib)
 if type(name)~='string'or name==''then return 0 end
 if ranks[name]~=nil then return ranks[name]end
 local info=rodLib and rodLib[name]
 if info then
  local rawPrice=tonumber(info.Price)
  local price=(rawPrice and rawPrice==rawPrice and rawPrice>0 and rawPrice<1e8)and rawPrice or 0
  local lvReq=tonumber(info.LevelRequirement)or 0
  if price>=90000 or lvReq>=100 then return 4 end
  if price>=25000 then return 3 end
  if price>=7000 then return 2 end
  if price>=2000 then return 1 end
 end
 return 0
end
function Route.best(ownedMap,current,rodLib)
 ownedMap=type(ownedMap)=='table'and ownedMap or{}
 local curValid=type(current)=='string'and current~=''and(next(ownedMap)==nil or isRodOwned(ownedMap,current))
 local name,rank=curValid and current or'Flimsy Rod',curValid and rodRank(current,rodLib)or 0
 for _,n in ipairs({'Carbon Rod','Magma Rod','Steady Rod','Arctic Rod','Trident Rod','Champions Rod','Great Rod of Oscar'})do
  if isRodOwned(ownedMap,n)and ranks[n]>rank then name,rank=n,ranks[n]end
 end
 for n in pairs(ownedMap)do
  if isRodOwned(ownedMap,n)then
   local r=rodRank(n,rodLib)
   if r>rank then name,rank=n,r end
  end
 end
 return name,rank
end
function Route.stage(x,cfg)
 cfg=cfg or Route.CONFIG
 local level=tonumber(x.level)or 0
 local coins=tonumber(x.coins)or 0
 local ownedMap=type(x.owned)=='table'and x.owned or{}
 if level>=cfg.StopLevel then return 5,'COMPLETE'end
 -- Stage 5 strictly requires owning Great Rod of Oscar (never rank>=6 bypass on Lv < 250).
 if isRodOwned(ownedMap,'Great Rod of Oscar')then return 5 end
 local _,rank=Route.best(ownedMap,x.rod,x.rodLib)
 if rank<2 then return 0 end
 if not isRodOwned(ownedMap,cfg.TargetRod)and rank<4 then return 1 end
 -- Direct dry-bank route does not force a diving-gear purchase.
 if level<cfg.OscarMinLevel or coins<cfg.OscarCashTarget then return 3 end
 return 4
end
function Route.decide(x,cfg)
 cfg=cfg or Route.CONFIG
 local stage,done=Route.stage(x,cfg)
 if done then return {state='FARMING',action='STOP',stage=stage}end
 -- Never interrupt a server-active fishing minigame with shopping or teleport.
 if x.fishing then return{state='FARMING',action='FINISH_CAST',stage=stage}end
 -- ENC-01: Prioritize night enchanting (WAIT_ENCHANT / CLEVER) BEFORE buffActive and normal saleDue when ownsOscar & relics > 0!
 local canEnchantNow=(stage==5 and x.ownsOscar~=false and not x.clever and x.night and (x.relics or 0)>0)
 if canEnchantNow then
  if x.enchantPending and not x.enchantReady then return{state='ENCHANTING',action='WAIT_ENCHANT',stage=5}end
  if x.enchantReady then return{state='ENCHANTING',action='CLEVER',stage=5}end
 end
 if stage==5 and x.buffActive and not x.inventoryFull and(x.inventoryStacks or 0)<cfg.InventorySafetyStacks then
  return{state=x.location=='Desolate Pocket'and'FARMING'or'TRAVELING',action=x.location=='Desolate Pocket'and'FISH'or'TRAVEL',location='Desolate Pocket',stage=5}
 end
 if not x.noSell and Route.saleDue(x,cfg,stage)then
  return{state='SELLING',action='SELL_LOCAL',stage=stage}
 end
 local function farm(place)
  return{state=x.location==place and'FARMING'or'TRAVELING',action=x.location==place and'FISH'or'TRAVEL',location=place,stage=stage}
 end
 if stage==0 then
  -- BUG-3C: Always pass x.rodLib to Route.best so non-route rods are ranked properly.
  local _,rank=Route.best(x.owned or{},x.rod,x.rodLib)
  if rank<1 then
   if x.coins>=2000 then return{state='SHOPPING',action='BUY',item='Carbon Rod',stage=0}end
   return farm('Moosewood')
  end
  if x.coins>=7000 then return{state='SHOPPING',action='BUY',item='Steady Rod',stage=0}end
  return farm('Roslit')
 elseif stage==1 then
  local price=cfg.PRICES[cfg.TargetRod]
  if x.coins>=price then return{state='SHOPPING',action='BUY',item=cfg.TargetRod,stage=1}end
  return farm('Desolate Pocket')
 elseif stage==3 then
  if x.coins>=cfg.OscarCashTarget and not x.questComplete and x.questReady~=false then
   return{state='SHOPPING',action='OSCAR_QUEST',stage=3}
  end
  return farm('Desolate Pocket')
 elseif stage==4 then
  if not x.questComplete then return{state='SHOPPING',action='OSCAR_QUEST',stage=4}end
  return{state='SHOPPING',action='BUY',item='Great Rod of Oscar',stage=4}
 else
  -- AUD-02, V2-08 & ENC-01: Night enchant / Merlin relic refill when owning Oscar.
  if x.ownsOscar~=false and not x.clever and x.night and x.enchantReady then
   if x.relics>0 then return{state='ENCHANTING',action='CLEVER',stage=5}end
   if x.autoBuyMerlinRelics and x.availableCoins>=(cfg.RelicReserve or 5000)+11000 then return{state='SHOPPING',action='RELIC',stage=5}end
  end
  if x.ownsOscar~=false and not x.clever and x.enchantRefilling then return farm('Desolate Pocket')end
  -- BUG-3A: Non-Oscar endgame rods (rank >= 6) are not blocked from Post Support; cash bait-buying removed!
  local enchantDone=(x.ownsOscar==false)or x.clever
  local avail=x.availableCoins~=nil and x.availableCoins or math.max(0,(x.coins or 0)-(cfg.CashReserve or 0))
  if enchantDone and x.supportReady and avail>0 then return{state='SHOPPING',action='POST_SUPPORT',stage=5}end
  return farm('Desolate Pocket')
 end
end
function Route.refillRelics(refilling,count,clever,limit)
 if clever then return false end
 if count<=0 then return true end
 return refilling==true and count<(limit or 50)
end
function Route.nextCashTarget(x,cfg,stage)
 cfg=cfg or Route.CONFIG
 if stage==0 then
  local _,rank=Route.best(x.owned or{},x.rod,x.rodLib)
  return rank<1 and cfg.PRICES['Carbon Rod']or cfg.PRICES['Steady Rod']
 elseif stage==1 then return cfg.PRICES[cfg.TargetRod]end
end
function Route.saleDue(x,cfg,stage)
 cfg=cfg or Route.CONFIG
 if x.noSell==true or x.sellMode=='NO_SELL'then return false end
 if (x.sellable or 0)<=0 then return false end
 if x.inventoryFull==true then return true end
 local capacity=tonumber(x.inventoryCapacity)
 if capacity and capacity>0 and(x.inventoryStacks or 0)>=capacity then return true end
 if(x.inventoryStacks or 0)>=cfg.InventorySafetyStacks then return true end
 if stage==5 then
  if x.buffActive then return false end
  return x.pendingSale==true or(x.catches or 0)>=cfg.SellAfterFish or(x.sellable or 0)>=cfg.SellAfterFish
 end
 local target=Route.nextCashTarget(x,cfg,stage)
 if stage==3 or stage==4 then target=cfg.OscarCashTarget end
 if target and x.coins<target and x.coins+(x.inventoryValue or 0)>=target then return true end
 -- BUG-01: SellAfterFish is no longer shadowed by the target cash check.
 return x.pendingSale==true or(x.catches or 0)>=cfg.SellAfterFish or(x.sellable or 0)>=cfg.SellAfterFish
end
function Route.sellable(item,fish,cfg)
 return fish[item.name]~=nil and not fish[item.name].IsCrate and not fish[item.name].RelicGroup and not(cfg or Route.CONFIG).QUEST_ITEMS[item.name]
  and not(item.sub and item.sub.Favourited)
end
function Route.retry(limit,fn)
 local why
 for i=1,limit do
  local ok,result,detail=pcall(fn,i)
  if ok and result then return true,detail,i end
  why=ok and detail or result
 end
 return false,tostring(why),limit
end
function Route.perfectRelease(power,previous)
 if type(power)~='number'or power~=power or power>1 then return false end
 -- Native perfect threshold is90..93%. Release on the first upward crossing,
 -- with one native power-step still possible before the input-ended callback.
 return power>=.94 and (previous==nil or power>=previous)or power>=.97
end
function Route.canStartCast(equipped,enabled,holding,elapsed,interval)
 return equipped and enabled and not holding and elapsed>=interval
end
function Route.previewQuote(item,fish,mutations,attributes,boost)
 local f=fish[item.name];if not f or type(f.Price)~='number'or not f.WeightPool then return nil end
 local s=item.sub or{}
 local weight=type(s.Weight)=='number'and s.Weight or f.WeightPool[1]/10
 local price=math.ceil(weight/(f.WeightPool[2]/10)*f.Price)
 if s.Shiny then price*=1.85 end
 if s.Sparkling then price*=1.85 end
 if s.Alpha then price*=attributes.byName.Alpha.PriceMultiply end
 if s.Glitched then price=0 end
 if s.Possessed then price*=attributes.byName.Possessed.PriceMultiply end
 if s.Mutation and mutations[s.Mutation]then
  if s.Mutation=='Seasonal'then
   local season=s.Season
   if type(season)~='string'and season~=nil then season=season.Value end
   price*=({Spring=4.5,Winter=2.5,Autumn=4})[season]or 1
  else price*=mutations[s.Mutation].PriceMultiply end
 end
 if not f.BuyMult then price*=boost or 1 end
 return price
end
return Route

end)()
-- Fixed 0..5 route only. No Depths unlock, bosses, boat, event scan, crafting or optional quest sweeps.
local CFG=FixedRoute.CONFIG
CFG.OscarMinLevel=(rods['Great Rod of Oscar']and rods['Great Rod of Oscar'].LevelRequirement)or 250
bot.KaitunConfig=CFG
C.AutoTP,C.AutoSell,C.AutoQuest=true,true,false
C.FreeFarmMode=false
C.SellMode='SELL_ALL_SAFE' -- 'NO_SELL' | 'SELL_ALL_SAFE' | 'SELL_SINGLE_FAST'
C.RemoteSellFirst=true
C.AllowMerchantDialogFallback=true
C.NoSellFish=false
C.AutoBuyMerlinRelics=false
C.ProtectExistingInventory=false
C.SellRareAndMythic=true -- true = sell ALL fish including Rare/Mythic/Exotic/Secret/Shiny/Mutated (keeps Relics/Crates/Quest items)
C.ProtectedRarities={Mythical=true,Exotic=true,Secret=true,Limited=true,Relic=true,Event=true,Apex=true,Gemstone=true}
C.ProtectShinySparkling=true
C.ProtectMutations=false
C.ProtectedMutations={}
C.AutoUnlockSellableFish=true
C.SellAfterFish,C.StallTimeout=CFG.SellAfterFish,30
C.PauseUnfocused=false
local Collection=game:GetService('CollectionService')
local Teleports=game:GetService('TeleportService')
local Http=game:GetService('HttpService')
local Net=require(R.packages.Net)
local DC=require(R.client.legacyControllers.DataController)
local Fish=require(R.shared.modules.library.fish)
local BackpackUI=require(R.client.modules.ui.Backpack)
local Navigation=require(R.client.legacyControllers.NavigationController)
local QuestShared=require(R.shared.modules.QuestShared)
local automation={Log={},CycleBaseline=catchCounter(),PendingSale=false}
bot.Automation=automation
local Actions={}
bot.Actions=Actions
local machine={State='TRAVELING',Stage=0,Failures={},Backoff={},NextEnchant=0,LastProgress=os.clock(),LastFish=catchCounter()}
bot.Machine=machine
local function note(kind,detail)
 table.insert(automation.Log,{Time=os.time(),Kind=kind,Detail=tostring(detail)})
 if #automation.Log>80 then table.remove(automation.Log,1)end
 S.LastAction=kind..': '..tostring(detail)
end
local function stats()local d=data.fetch();return d and d:FindFirstChild('Stats')end
local function inventory()return DC.InventoryReplicator:TryIndex({'Inventory'})or{}end
function bot:GetOwnedRods()
 local rep=DC and DC.PlayerDataReplicator
 local d=rep and rep.Data
 return(type(d)=='table'and type(d.Rods)=='table')and d.Rods or nil
end
local function owned(name)return FixedRoute.isOwned(bot:GetOwnedRods(),name)end
local function findItem(name)
 for id,item in pairs(inventory())do if item.name==name then return id,item end end
end
local function waiting(seconds,fn)
 local stop=os.clock()+seconds
 repeat if not alive or not C.Enabled then return false,'STOPPED_OR_PAUSED'end
  if fn()then return true end;task.wait(.03)
 until os.clock()>=stop
 return false,'TIMEOUT'
end
local function invoke(remote,...)
 if not remote then return false,'REMOTE_NOT_LOADED'end
 local args=table.pack(...);local done,ok,result=false,false,nil
 local thread=task.spawn(function()ok,result=pcall(function()return remote:InvokeServer(table.unpack(args,1,args.n))end);done=true end)
 if not waiting(8,function()return done end)then pcall(task.cancel,thread);return false,'REMOTE_TIMEOUT'end
 return ok,result
end
local boundedInvoke=invoke
local function stream(at)
 local done=false
 local thread=task.spawn(function()pcall(function()player:RequestStreamAroundAsync(at,2)end);done=true end)
 waiting(3,function()return done end)
 if not done then pcall(task.cancel,thread)end
end
local function charParts()
 local ch=player.Character
 return ch,ch and ch:FindFirstChild('HumanoidRootPart'),ch and ch:FindFirstChildOfClass('Humanoid')
end
local function params()
 local p=RaycastParams.new();p.FilterType=Enum.RaycastFilterType.Exclude
 local list={player.Character}
 for _,n in ipairs({'zones','active'})do local v=workspace:FindFirstChild(n);if v then table.insert(list,v)end end
 p.FilterDescendantsInstances=list;p.RespectCanCollide=true
 return p
end
local function vector(t)return Vector3.new(table.unpack(t))end
local function point(obj)
 if obj:IsA('Model')then return obj:GetPivot().Position end
 if obj:IsA('BasePart')then return obj.Position end
 if obj:IsA('Attachment')then return obj.WorldPosition end
 return obj.Parent and point(obj.Parent)
end
local navigationSafeCF
local function supportAt(stand)
 local ray=params();local center;local low,high=math.huge,-math.huge
 for _,offset in ipairs({Vector3.zero,Vector3.new(.65,0,.65),Vector3.new(-.65,0,.65),Vector3.new(.65,0,-.65),Vector3.new(-.65,0,-.65)})do
  local hit=workspace:Raycast(stand+offset+Vector3.new(0,.5,0),Vector3.new(0,-7,0),ray)
  if not hit or hit.Material==Enum.Material.Water or hit.Normal.Y<.65 then return false,'UNSUPPORTED_FOOTPRINT'end
  if stand.Y-hit.Position.Y>4.5 or stand.Y-hit.Position.Y<1 then return false,'FLOOR_HEIGHT_MISMATCH'end
  low=math.min(low,hit.Position.Y);high=math.max(high,hit.Position.Y);center=center or hit
 end
 if high-low>1.1 then return false,'EDGE_OR_UNEVEN_FOOTPRINT'end
 return true,center
end
local function returnToSafe(origin)
 local _,root=charParts();if not root then return false end
 local target=origin
 if not target or not supportAt(target.Position)then target=navigationSafeCF end
 if not target or not supportAt(target.Position)then root.Anchored=true;S.TravelSafety='NO_SAFE_RETURN_HOLD';return false end
 root.Anchored=true;root.CFrame=target;root.AssemblyLinearVelocity=Vector3.zero;root.AssemblyAngularVelocity=Vector3.zero
 root.Anchored=false;return true
end

local function landingClear(stand,coveredAllowed,wallRadius)
 local supported,why=supportAt(stand);if not supported then return false,why end
 local ray=params()
 -- DEEP-04: Zero-allocation spatial query (no Instance.new('Part') / DescendantAdded spam).
 local overlap=OverlapParams.new();overlap.FilterType=Enum.RaycastFilterType.Exclude
 overlap.FilterDescendantsInstances={player.Character,workspace:FindFirstChild('zones')}
 overlap.RespectCanCollide=true;overlap.MaxParts=24
 local parts=workspace:GetPartBoundsInBox(CFrame.new(stand),Vector3.new(3,5,3),overlap)
 for _,part in ipairs(parts)do
  if part.CanCollide then return false,'BODY_OBSTRUCTED:'..part.Name end
 end
 if not coveredAllowed and workspace:Raycast(stand,Vector3.new(0,100,0),ray)then return false,'COVERED_OR_LOW_CEILING'end
 local wr=tonumber(wallRadius)or 2.5
 for i=0,7 do
  local dir=Vector3.new(math.cos(i*math.pi/4),0,math.sin(i*math.pi/4))*wr
  for _,height in ipairs({-1,1.5})do
   if workspace:Raycast(stand+Vector3.new(0,height,0),dir,ray)then return false,'WALL_OR_TERRAIN'end
  end
 end
 return true,'BODY_AND_HEAD_CLEAR'
end
bot.CheckLandingClear=landingClear
local function land(at,label,waterRequired,look,wallRadius)
 local ch,root,h=charParts()
 if not root or not h or h.Health<=0 then return false,'NO_LIVING_CHARACTER'end
 -- Detach the native seat weld before any character travel.
 if h.SeatPart or h.Sit then
  S.BoatExit={State='EXITING',Before=h.SeatPart and h.SeatPart:GetFullName()}
  h.Sit=false;h.Jump=true
  local deadline=os.clock()+3
  repeat task.wait(.1);h.Sit=false until not h.SeatPart or os.clock()>=deadline or not alive
  if h.SeatPart then S.BoatExit.State='SEAT_DETACH_TIMEOUT';return false,'SEAT_DETACH_TIMEOUT'end
  S.BoatExit.State='DETACHED';S.BoatExit.Confirmed=true
 end
 local origin,anchored=root.CFrame,root.Anchored
 local accepted=false
 local ok,why=pcall(function()
  release();h:UnequipTools();root.Anchored=true;root.AssemblyLinearVelocity=Vector3.zero
  stream(at)
  if not alive or not C.Enabled then error('LANDING_CANCELLED')end
  local ray=params()
  local floor=workspace:Raycast(at+Vector3.new(0,waterRequired and 8 or 2,0),Vector3.new(0,-25,0),ray)
  if not floor or floor.Material==Enum.Material.Water or floor.Normal.Y<.65 then error('UNSAFE_DRY_LANDING')end
  local stand=floor.Position+Vector3.new(0,3,0)
  local clear,blocked=landingClear(stand,not waterRequired,wallRadius);if not clear then error(blocked)end
  local water,run= nil,0
  if waterRequired then
   -- Choose the widest contiguous run of clear water rays within20 horizontal studs.
   local hits={};local longest,best=0,nil
   for i=0,23 do
    local dir=Vector3.new(math.cos(i*math.pi/12),0,math.sin(i*math.pi/12))
    local hit=workspace:Raycast(stand+dir*16+Vector3.new(0,4,0),Vector3.new(0,-65,0),ray)
    local wall=workspace:Raycast(stand,dir*12,ray)
    local st=safeStats()
    local range=(st and rods[st.rod.Value]or{}).LineDistance or 20
    hits[i]=hit and hit.Material==Enum.Material.Water and not wall and(hit.Position-stand).Magnitude<=range and hit or nil
   end
   for i=0,47 do
    local hit=hits[i%24]
    run=hit and math.min(run+1,24)or 0
    if run>longest then longest=run;best=hits[(i-math.floor(run/2))%24]end
   end
   water=best
   if not water then error('NO_CLEAR_WATER_WITHIN20')end
  end
  local target=water and water.Position or look or stand+Vector3.new(0,0,-10)
  local face=Vector3.new(target.X,stand.Y,target.Z)
  if(face-stand).Magnitude<.1 then face=stand+Vector3.new(0,0,-10)end
  root.CFrame=CFrame.lookAt(stand,face)
  if water and workspace.CurrentCamera then
   local cameraAt=stand-root.CFrame.LookVector*10+Vector3.new(0,6,0)
   workspace.CurrentCamera.CFrame=CFrame.lookAt(cameraAt,water.Position)
  end
  root.Anchored=false;accepted=true
  if water then automation.CastWaterPoint=water.Position end
  for i=1,3 do
   task.wait(.15)
   if player.Character~=ch or h.Health<=0 then error('CHARACTER_CHANGED_DURING_TRAVEL')end
   if(root.Position-stand).Magnitude>6 then error('SERVER_POSITION_CORRECTION')end
   local supported,reason=supportAt(root.Position);if not supported then error(reason)end
   if root.AssemblyLinearVelocity.Y< -15 then error('FALLING_AFTER_TRAVEL')end
  end
  navigationSafeCF=root.CFrame;S.TravelSafety='FOOTPRINT_BODY_AND_POSTCHECK_OK'
  S.LastTeleport={Destination=label,Position=tostring(root.Position),Floor=floor.Material.Name,Water=water and tostring(water.Position),Health=h.Health}
 end)
 if not ok then returnToSafe(origin);return false,tostring(why)end
 root.Anchored=false
 S.ActiveFarmZone=waterRequired and label or nil
 return true,'SAFE_DRY_LANDING'
end
bot.TrySafeLanding=land
local function navAt(tag)
 for _,t in pairs(Navigation.globalData:Get('targets')or{})do if t.tag==tag and typeof(t.at)=='Vector3' then return t.at end end
end
local function trigger(object)
 local prompt=object and(object:IsA('ProximityPrompt')and object or object:FindFirstChildWhichIsA('ProximityPrompt',true))
 if not prompt or not prompt.Enabled then return false,'NO_ENABLED_NATIVE_PROMPT'end
 fireproximityprompt(prompt);return true
end
local function approach(object)
 local at=point(object);if not at then return false,'NO_POSITION'end
 for _,offset in ipairs({Vector3.new(6,0,0),Vector3.new(0,0,-6),Vector3.new(-6,0,0),Vector3.new(0,0,6),Vector3.new(8,0,0),Vector3.new(0,0,-8),Vector3.new(-8,0,0),Vector3.new(0,0,8)})do
  local ok=land(at+offset,object.Name,false,at)
  if ok then task.wait(.5);return true end
 end
 return false,'NO_SAFE_APPROACH'
end
-- V2-06: Persist protectedClientItems per UserId (FischProtected_<UserId>.json) and wait for InventoryReplicator if not yet loaded.
local protectedClientItems={}
local function getProtectedFile()return 'FischProtected_'..tostring(player.UserId)..'.json'end
local function saveProtectedSnapshot(idList)
 if type(writefile)=='function'then
  pcall(writefile,getProtectedFile(),Http:JSONEncode({UserId=player.UserId,Ids=idList,CapturedAt=os.time()}))
 end
end
local function captureExistingProtected()
 local inv=inventory()
 if next(inv)==nil then return false,0 end
 local idList={}
 for id in pairs(inv)do protectedClientItems[id]=true;idList[#idList+1]=id end
 saveProtectedSnapshot(idList)
 return true,#idList
end
function bot:ResetProtectedSnapshot()
 table.clear(protectedClientItems)
 if type(delfile)=='function'and type(isfile)=='function'then
  for _,f in ipairs({getProtectedFile(),'FischClientProtected_'..tostring(player.UserId)..'.json'})do
   if isfile(f)then pcall(delfile,f)end
  end
 end
 local ok,count=captureExistingProtected()
 note('PROTECTED_SNAPSHOT_RESET',ok and('Captured '..tostring(count)..' items')or'INVENTORY_EMPTY')
 return ok,count
end
if C.ProtectExistingInventory then
 local protFile=getProtectedFile()
 local legacyFile='FischClientProtected_'..tostring(player.UserId)..'.json'
 local loadedFromDisk=false
 if type(isfile)=='function'and type(readfile)=='function'then
  local srcFile=isfile(protFile)and protFile or(isfile(legacyFile)and legacyFile or nil)
  if srcFile then
   local ok,saved=pcall(function()return Http:JSONDecode(readfile(srcFile))end)
   if ok and type(saved)=='table'and saved.UserId==player.UserId and type(saved.Ids)=='table'then
    for _,id in ipairs(saved.Ids)do protectedClientItems[id]=true end
    if srcFile==legacyFile then saveProtectedSnapshot(saved.Ids)end
    loadedFromDisk=true
   end
  end
 end
 if not loadedFromDisk and not captureExistingProtected()then
  task.spawn(function()
   local stop=os.clock()+5
   while alive and os.clock()<stop do
    if captureExistingProtected()then break end
    task.wait(.25)
   end
  end)
 end
end
local function isProtectedItem(id,item)
 if not item or not item.name then return false end
 if C.ProtectExistingInventory and id and protectedClientItems[id]then return true end
 local name=tostring(item.name)
 if CFG.QUEST_ITEMS[name]then return true end
 if name:find('Crate',1,true)or name:find('Geode',1,true)or name:find('Relic',1,true)or name:find('Barrel',1,true)then return true end
 local f=Fish[name]
 if f and(f.IsCrate or f.RelicGroup)then return true end
 -- Kaitun Full-Sell mode: sell ALL fish including Rare/Mythic/Exotic/Secret/Shiny/Mutated (only Quest/Crate/Relic kept).
 if C.SellRareAndMythic then return false end
 if f and C.ProtectedRarities and f.Rarity and C.ProtectedRarities[f.Rarity]then return true end
 local sub=item.sub
 if sub then
  if C.ProtectShinySparkling and(sub.Shiny or sub.Sparkling)then return true end
  local mut=sub.Mutation
  if mut~=nil and mut~=''then
   if C.ProtectedMutations and C.ProtectedMutations[mut]then return true end
   if C.ProtectMutations and mut~='Oscar'then return true end
  end
 end
 return false
end
function automation:InventoryQuantities(force)
 local now,caught=os.clock(),catchCounter()
 if not force and self.LastInvQty and self.LastInvQty.Caught==caught and now-self.LastInvQty.Time<1 then
  return self.LastInvQty.Data
 end
 local totals,required={},{};local result={Total=0,Sellable=0,Relics=0,NonFavouriteByName=totals,RequiredByName=required}
 for name in pairs(CFG.QUEST_ITEMS)do required[name]=math.huge end
 for id,item in pairs(inventory())do
  local count=item.sub and item.sub.Stack or 1
  if item.name=='Enchant Relic'then result.Relics+=count end
  if Fish[item.name]then
   result.Total+=count
   local f=Fish[item.name]
   local isSellableFish=not isProtectedItem(id,item)and not f.IsCrate and not f.RelicGroup and not CFG.QUEST_ITEMS[item.name]
    and(C.AutoUnlockSellableFish or not(item.sub and item.sub.Favourited))
   if isSellableFish then
    result.Sellable+=count;totals[item.name]=(totals[item.name]or 0)+count
   elseif CFG.QUEST_ITEMS[item.name]or f.IsCrate or f.RelicGroup then
    required[item.name]=math.huge
   end
  end
 end
 self.LastInvQty={Time=now,Caught=caught,Data=result}
 return result
end
function automation:SaleDue()
 local catches=math.max(0,(catchCounter())-self.CycleBaseline)
 S.CycleCatches=catches;local quantity=self:InventoryQuantities().Sellable
 S.SellableInventoryQuantity=quantity
 if C.NoSellFish or C.SellMode=='NO_SELL'or not C.AutoSell then self.PendingSale=false;return false end
 local s=safeStats();if not s then return false end
 local wealth=self.WealthSnapshot and self:WealthSnapshot()or{}
 local ownedRods=bot:GetOwnedRods()or{}
 local phase=FixedRoute.stage({level=s.realLevel.Value,coins=s.coins.Value,owned=ownedRods,rod=s.rod.Value,rodLib=rods},CFG)
 if FixedRoute.saleDue({noSell=C.NoSellFish or not C.AutoSell,sellMode=C.SellMode,coins=s.coins.Value,rod=s.rod.Value,rodLib=rods,owned=ownedRods,inventoryFull=self.InventoryFullObserved,inventoryCapacity=CFG.InventoryCapacity,inventoryValue=wealth.SellableValue or 0,unpriced=wealth.Unpriced or 0,inventoryStacks=wealth.Stacks or 0,
  sellable=quantity,catches=catches,pendingSale=self.PendingSale},CFG,phase)then self.PendingSale=true end
 return self.PendingSale
end
local function protect(requireConfirm)
 local lockIds,unlockIds={},{}
 for id,item in pairs(inventory())do
  -- Only send & await Backpack/Favourite for actual Fish items (non-fish system/quest/crate items cannot be favourited and cause false 4s timeouts!).
  local f=item and item.name and Fish[item.name]
  local isFavouritableFish=f~=nil and not f.IsCrate and not f.RelicGroup and not CFG.QUEST_ITEMS[item.name]
  if isFavouritableFish then
   local isVip=isProtectedItem(id,item)
   local isFav=item.sub and item.sub.Favourited==true
   if isVip and not isFav then
    Net:RemoteEvent('Backpack/Favourite'):FireServer(id,true)
    lockIds[#lockIds+1]=id
    if #lockIds%25==0 then task.wait(.03)end
   elseif C.AutoUnlockSellableFish and not isVip and isFav then
    -- Auto-unlock non-VIP fish (including Rare/Common/Uncommon/Unusual/Legendary with mutations) so SellAll sells them cleanly!
    Net:RemoteEvent('Backpack/Favourite'):FireServer(id,false)
    unlockIds[#unlockIds+1]=id
    if #unlockIds%25==0 then task.wait(.03)end
   end
  end
 end
 if #unlockIds>0 then automation.LastInvQty=nil end
 if not requireConfirm or(#lockIds==0 and #unlockIds==0)then return true,'PROTECT_CONFIRMED'end
 local okLock=true
 if #lockIds>0 then
  okLock=waiting(4,function()
   local inv=inventory()
   for _,id in ipairs(lockIds)do
    local it=inv[id]
    if it and not(it.sub and it.sub.Favourited)then return false end
   end
   return true
  end)
 end
 if not okLock then return false,'PROTECT_FAVOURITE_UNCONFIRMED'end
 if #unlockIds>0 then
  waiting(5,function()
   local inv=inventory()
   for _,id in ipairs(unlockIds)do
    local it=inv[id]
    if it and it.sub and it.sub.Favourited then return false end
   end
   return true
  end)
  automation.LastInvQty=nil
 end
 return true,'PROTECT_CONFIRMED'
end
local function held(id)
 local ch=player.Character;if not ch then return end
 for _,t in ipairs(ch:GetChildren())do local link=t:IsA('Tool')and t:FindFirstChild('link');if link and link.Value==id then return t end end
end
local function equipItem(id)
 local _,_,h=charParts();if not h then return false,'NO_HUMANOID'end
 if held(id)then return true end
 h:UnequipTools()
 local existing
 for _,t in ipairs(player.Backpack:GetChildren())do local link=t:IsA('Tool')and t:FindFirstChild('link');if link and link.Value==id then existing=t;break end end
 if existing then h:EquipTool(existing)else Net:RemoteEvent('Backpack/Equip'):FireServer(id)end
 return waiting(4,function()
  if held(id)then return true end
  for _,tool in ipairs(player.Backpack:GetChildren())do
   local link=tool:IsA('Tool')and tool:FindFirstChild('link')
   if link and link.Value==id then h:EquipTool(tool);break end
  end
  return held(id)~=nil
 end)
end
local function accessoryOn(name,attribute)
 local ch=player.Character
 if(ch and ch:GetAttribute(attribute))or DC.PlayerDataReplicator:TryIndex({'EquippedAccessories',name})~=nil then return true end
 if not findItem(name)then return false,'ACCESSORY_NOT_OWNED'end
 local ok,why=invoke(Net:RemoteFunction('AccessoryService/ToggleAccessory',-1),name)
 if not ok then return false,why end
 return waiting(4,function()return DC.PlayerDataReplicator:TryIndex({'EquippedAccessories',name})~=nil or(player.Character and player.Character:GetAttribute(attribute))end)
end
-- Stream on a temporary anchored pose; commit only after finding a real clear floor (with STAGE4 tight-room fallback).
local function stagedApproach(anchor,label,getObject,tightRoom)
 local ch,root,h=charParts()
 if not root or not h or h.Health<=0 then return false,'NO_LIVING_CHARACTER'end
 local origin=root.CFrame
 stream(anchor)
 local object=getObject()
 local staged,anchoredFallback=false,false
 local ok,result,detail=pcall(function()
  if not object or(point(object)-root.Position).Magnitude>96 then
   release();h:UnequipTools();root.Anchored=true;staged=true
   root.AssemblyLinearVelocity=Vector3.zero;root.AssemblyAngularVelocity=Vector3.zero
   root.CFrame=CFrame.new(anchor+Vector3.new(0,8,0));stream(anchor)
   if not waiting(4,function()object=getObject();return object~=nil end)then return false,'OBJECT_NOT_STREAMED:'..label end
  end
  local at=point(object);if not at then return false,'OBJECT_NO_POSITION'end
  local prompt=object:FindFirstChildWhichIsA('ProximityPrompt',true)
  local range=prompt and prompt.MaxActivationDistance or 7
  local ray=params();local excluded=ray.FilterDescendantsInstances
  table.insert(excluded,object);ray.FilterDescendantsInstances=excluded
  local maxDist=math.max(3,math.floor(range-.5))
  local distances=tightRoom and{2.5,3.5,4.5,5.5,maxDist}or{3,4,5,6,maxDist}
  local wr=tightRoom and 1.0 or 1.35
  local bestFallbackStand,bestFallbackDist=nil,math.huge
  for _,distance in ipairs(distances)do
   for angle=0,11 do
    local offset=Vector3.new(math.cos(angle*math.pi/6)*distance,0,math.sin(angle*math.pi/6)*distance)
    local hit=workspace:Raycast(at+offset+Vector3.new(0,3,0),Vector3.new(0,-16,0),ray)
    if hit and hit.Material~=Enum.Material.Water and hit.Normal.Y>.65 then
     local stand=hit.Position+Vector3.new(0,3,0)
     local d=(stand-at).Magnitude
     if d<=range then
      if landingClear(stand,true,wr)then
       local arrived=land(stand,label,false,at,wr)
       if arrived then return true,object end
      elseif tightRoom and d<=math.max(2.5,range-1)and d<bestFallbackDist then
       -- Check direct body obstruction only (ignore tight walls/ceiling for Oscar's Locker pedestal)
       local ov=OverlapParams.new();ov.FilterType=Enum.RaycastFilterType.Exclude
       ov.FilterDescendantsInstances={player.Character,workspace:FindFirstChild('zones'),object}
       ov.RespectCanCollide=true;ov.MaxParts=8
       local blocked=false
       for _,p in ipairs(workspace:GetPartBoundsInBox(CFrame.new(stand),Vector3.new(2.2,4.2,2.2),ov))do
        if p.CanCollide then blocked=true;break end
       end
       if not blocked then bestFallbackStand,bestFallbackDist=stand,d end
      end
     end
    end
   end
  end
  -- STAGE4-FIX: Temporary anchored stand fallback when pedestal sits flush against a tight cave wall.
  if tightRoom then
   local stand=bestFallbackStand
   if not stand then
    local fHit=workspace:Raycast(at+Vector3.new(0,3,0),Vector3.new(0,-16,0),ray)
    local baseY=fHit and(fHit.Position.Y+3)or at.Y
    stand=Vector3.new(at.X,baseY,at.Z)+Vector3.new(0,0,math.min(3,math.max(2,range-1.5)))
   end
   release();h:UnequipTools();root.Anchored=true;anchoredFallback=true
   root.AssemblyLinearVelocity=Vector3.zero;root.AssemblyAngularVelocity=Vector3.zero
   local face=Vector3.new(at.X,stand.Y,at.Z)
   if(face-stand).Magnitude<.1 then face=stand+Vector3.new(0,0,-4)end
   root.CFrame=CFrame.lookAt(stand,face)
   task.wait(.15)
   return true,object
  end
  return false,'NO_CLEAR_FLOOR_IN_PROMPT_RANGE:'..label
 end)
 if not ok or not result then
  if staged then returnToSafe(origin)else root.Anchored=not supportAt(root.Position)end
  return false,ok and detail or tostring(result)
 end
 if not anchoredFallback then root.Anchored=false end
 return true,detail,anchoredFallback
end
C.AutoAmulet=true
C.AutoSupportPurchases=false -- Optional cash buffs must not spend the remaining cash by default.
function bot:EnsureAmulet()
 -- Q-02: Only equip Amulet after DeadMansTale quest is completed (never block turning it in to Joe).
 if not C.AutoAmulet or not findItem('Amulet')or not questDone()then return true,'NO_AMULET_OR_QUEST_INCOMPLETE'end
 local ok,why=accessoryOn('Amulet','BlockDeterioration')
 S.Amulet={Confirmed=player.Character and player.Character:GetAttribute('BlockDeterioration')==true,Result=tostring(why)}
 return ok,why
end

function Actions.EquipRod(name)
 local s=safeStats();if not s then return false,'STATS_NOT_READY'end
 if not name then
  if owned('Great Rod of Oscar')then
   name='Great Rod of Oscar'
  elseif type(s.rod.Value)=='string'and s.rod.Value~=''and owned(s.rod.Value)then
   -- Keep using the currently equipped rod until Great Rod of Oscar is owned.
   name=s.rod.Value
  else
   name=FixedRoute.best(bot:GetOwnedRods()or{},s.rod.Value,rods)
  end
 end
 if not owned(name)then return false,'ROD_NOT_OWNED'end
 if s.rod.Value~=name then
  local ok,why=invoke(Net:RemoteFunction('Rod/Equip',-1),name);if not ok then return false,why end
 end
 if not waiting(4,function()local st=safeStats();return st and st.rod.Value==name end)then return false,'EQUIP_NOT_REPLICATED'end
 local ch,_,h=charParts();if not h then return false,'NO_CHARACTER'end
 local tool
 if not waiting(4,function()tool=ch:FindFirstChild(name)or player.Backpack:FindFirstChild(name);return tool~=nil end)then return false,'ROD_TOOL_NOT_LOADED'end
 if tool.Parent~=ch then h:EquipTool(tool)end
 return tool.Parent==ch,'ROD_EQUIPPED'
end
function Actions.SmartTeleport(name)
 local row=CFG.LOCATIONS[name];if not row then return false,'NO_ROUTE'end
 local at=(row.tag and navAt(row.tag))or vector(row.at)
 local ch,root,h=charParts();if not root or not h or h.Health<=0 then return false,'NO_LIVING_CHARACTER'end
 local origin=root.CFrame;local staged=false
 local function findBank()
  local ray=params();local checked=0
  local bestStand,bestWater,bestScore=nil,nil,math.huge
  for radius=0,48,8 do
   for angle=0,15 do
    checked+=1
    if checked%16==0 then task.wait()end
    if not alive then return nil end
    local spot=at+Vector3.new(math.cos(angle*math.pi/8)*radius,0,math.sin(angle*math.pi/8)*radius)
    -- Cast from near bank level (+6 studs) instead of +20 so we never land on high cliffs/ledges above water.
    local floor=workspace:Raycast(spot+Vector3.new(0,6,0),Vector3.new(0,-24,0),ray)
    if floor and floor.Material~=Enum.Material.Water and floor.Normal.Y>.65 and math.abs(floor.Position.Y-at.Y)<=10 and landingClear(floor.Position+Vector3.new(0,3,0),true)then
     local stand=floor.Position+Vector3.new(0,3,0)
     for heading=0,15 do
      local dir=Vector3.new(math.cos(heading*math.pi/8),0,math.sin(heading*math.pi/8))
      local clear=not workspace:Raycast(stand,dir*12,ray)
      local waterY,waterHit=nil,nil
      if clear then
       for _,distance in ipairs({8,12,16,24,32})do
        local hit=workspace:Raycast(stand+dir*distance+Vector3.new(0,4,0),Vector3.new(0,-22,0),ray)
        -- Require water to be within 0..12 studs vertically below stand (never a 20-60 stud high cliff!).
        if not hit or hit.Material~=Enum.Material.Water then clear=false;break end
        local drop=stand.Y-hit.Position.Y
        if drop<-1 or drop>12 then clear=false;break end
        if distance==12 then
         -- Verify unobstructed diagonal cast trajectory to the water surface (no cliff lip blocking cast).
         local aim=hit.Position+Vector3.new(0,1.2,0)-stand
         if workspace:Raycast(stand,aim*0.92,ray)then clear=false;break end
         waterY=hit.Position.Y;waterHit=hit.Position
        end
       end
      end
      if clear and waterHit then
       local heightAboveWater=math.max(0,stand.Y-waterY)
       local score=heightAboveWater*3+radius*0.25
       if score<bestScore then
        bestScore=score;bestStand=stand;bestWater=waterHit
        if heightAboveWater<=6 and radius<=16 then return bestStand,bestWater end
       end
      end
     end
    end
   end
  end
  return bestStand,bestWater
 end
 local ok,success,detail=pcall(function()
  stream(at)
  local candidate,water=findBank()
  if not candidate then
   release();h:UnequipTools();root.Anchored=true;staged=true
   root.AssemblyLinearVelocity=Vector3.zero;root.AssemblyAngularVelocity=Vector3.zero
   root.CFrame=CFrame.new(at+Vector3.new(0,8,0));stream(at)
   local ray=params()
   waiting(4,function()return workspace:Raycast(at+Vector3.new(0,20,0),Vector3.new(0,-65,0),ray)~=nil end)
   candidate,water=findBank()
  end
  if not candidate then return false,'NO_SAFE_BANK_RESTORE_ORIGIN'end
  S.TravelPreflight='BANK_AND_BODY_VERIFIED'
  local arrived,why=land(candidate,name,false,water)
  if arrived then S.ActiveFarmZone=name;automation.CastWaterPoint=water end
  return arrived,why
 end)
 if not ok or not success then
  if staged then returnToSafe(origin)else root.Anchored=not supportAt(root.Position)end
  return false,ok and detail or tostring(success)
 end
 root.Anchored=false;return true,detail
end

local function parseCashAmount(text)
 if type(text)~='string'then return nil end
 local low=text:lower()
 if low:find('robux',1,true)or low:find('r$',1,true)or text:find('R$',1,true)then return nil end
 local raw=text:match('([%d,%.]+)%s*C%$')or text:match('C%$%s*([%d,%.]+)')
 if not raw then return nil end
 local digits=raw:gsub('[,%.%s]','')
 return tonumber(digits)
end
local shopRoutes={['Carbon Rod']='Moosewood',['Steady Rod']='Roslit',['Champions Rod']='Atlantis',
 ['Great Rod of Oscar']='Oscar'}
local function findShop(name)
 local world=workspace:FindFirstChild('world');local map=world and world:FindFirstChild('map')
 local mapped=map and map:FindFirstChild(name,true)
 if mapped and mapped:FindFirstChildWhichIsA('ProximityPrompt',true)then return mapped end
 local folder=world and world:FindFirstChild('interactables')
 local obj=folder and folder:FindFirstChild(name,true)
 if obj and obj:FindFirstChildWhichIsA('ProximityPrompt',true)then return obj end
 local nameLow=tostring(name or''):lower()
 local isOscar=nameLow:find('oscar',1,true)~=nil
 local fuzzyMatch
 for _,prompt in ipairs(workspace:GetDescendants())do
  if prompt:IsA('ProximityPrompt')then
   local objText=tostring(prompt.ObjectText or'')
   if objText==name then return prompt.Parent end
   if not fuzzyMatch then
    local objLow=objText:lower()
    local actLow=tostring(prompt.ActionText or''):lower()
    local parLow=prompt.Parent and prompt.Parent.Name:lower()or''
    if objLow:find(nameLow,1,true)or actLow:find(nameLow,1,true)or parLow:find(nameLow,1,true)then
     fuzzyMatch=prompt.Parent
    elseif isOscar and((objLow:find('oscar',1,true)and objLow:find('rod',1,true))
     or(actLow:find('oscar',1,true)and actLow:find('rod',1,true))
     or(parLow:find('oscar',1,true)and parLow:find('rod',1,true)))then
     fuzzyMatch=prompt.Parent
    end
   end
  end
 end
 return fuzzyMatch
end
local function itemOwned(name)return rods[name]and owned(name)or findItem(name)~=nil end
function Actions.BuyItem(name)
 local st=safeStats();if not st then return false,'STATS_NOT_READY'end
 local required=rods[name]and rods[name].LevelRequirement
 if required and st.realLevel.Value<required then return false,'NATIVE_LEVEL_REQUIREMENT:'..required end
 if itemOwned(name)then return true,'ALREADY_OWNED'end
 local price=CFG.PRICES[name];if not price or st.coins.Value<price then return false,'INSUFFICIENT_CASH'end
 local isOscar=(name=='Great Rod of Oscar')
 if isOscar then
  -- STAGE4-FIX: Retry Amulet equip up to 2 times; do not hard-block if quest is done and Amulet was consumed/bound.
  local okAmulet,whyAmulet=false,'ACCESSORY_NOT_OWNED'
  for _=1,2 do
   okAmulet,whyAmulet=accessoryOn('Amulet','BlockDeterioration')
   if okAmulet then break end
   task.wait(.3)
  end
  if not okAmulet then
   if questDone()and not findItem('Amulet')then
    note('OSCAR_AMULET_POST_QUEST_PROCEED','Quest complete without bag Amulet; proceeding to Oscar shop')
   else
    return false,whyAmulet
   end
  end
 end
 local anchor
 local key=shopRoutes[name];local row=key and CFG.LOCATIONS[key]
 if key=='Oscar'then anchor=Vector3.new(272.2269,-388.6567,3405.408)
 elseif row then anchor=row.shop and vector(row.shop)or vector(row.at)end
 if anchor then stream(anchor)end
 local object=findShop(name)
 if not anchor and object then anchor=point(object)end
 if not anchor then return false,'SHOP_ROUTE_NOT_DISCOVERED'end
 local positioned,shopObj,usedAnchored=stagedApproach(anchor,'Shop '..name,function()return findShop(name)end,isOscar)
 if not positioned then return false,shopObj end
 local function releaseAnchored()
  if usedAnchored then
   local _,root=charParts()
   if root then root.Anchored=false end
  end
 end
 local buyOK,buyRes,buyWhy=pcall(function()
  local ch,_,h=charParts();if h then h:UnequipTools()end
  if not trigger(shopObj)then return false,'SHOP_PROMPT_DISABLED'end
  local panel
  local confirmed=waiting(5,function()
   local over=gui:FindFirstChild('over');panel=over and over:FindFirstChild('prompt')
   return panel and panel:FindFirstChild('question')and visible(panel.question)
    and panel.question.Text:lower():find(name:lower(),1,true)and parseCashAmount(panel.question.Text)~=nil
  end)
  if not confirmed then return false,'NO_MATCHING_CASH_CONFIRM'end
  local displayed=parseCashAmount(panel.question.Text)
  if not displayed or displayed~=price then return false,'SHOP_CASH_PRICE_CHANGED'end
  st=safeStats();if not st or st.coins.Value<price then return false,'CASH_CHANGED'end
  local before=st.coins.Value
  local function fireConfirm()
   if panel and panel:FindFirstChild('confirm')then
    safeFireSignal(panel.confirm.Activated)
    safeFireSignal(panel.confirm.MouseButton1Click)
   end
  end
  fireConfirm()
  task.delay(.4,function()
   if alive and panel and panel.Parent and panel.Visible and not itemOwned(name)then fireConfirm()end
  end)
  if not waiting(8,function()return itemOwned(name)end)then return false,'OWNERSHIP_NOT_CONFIRMED'end
  local stAfter=safeStats()
  S.LastPurchase={Name=name,Before=before,After=stAfter and stAfter.coins.Value or before,Owned=true}
  note('PURCHASE_CONFIRMED',name)
  return true,'ITEM_OWNERSHIP_CONFIRMED'
 end)
 releaseAnchored()
 if not buyOK then return false,tostring(buyRes)end
 if not buyRes then return false,buyWhy end
 if rods[name]then return Actions.EquipRod(name)end
 return true,buyWhy
end
function automation:SellFish()
    if C.NoSellFish or C.SellMode=='NO_SELL' or not C.AutoSell then return true, 'NO_SELL_FISH_ACTIVE' end
    local merchant=self.SelectedMerchant
    if not merchant then return false, 'MERCHANT_NOT_PRESENT' end
    -- Mandatory protection confirmation before ANY sale!
    local protectedOK, protectReason = protect(true)
    if not protectedOK then
        S.LastSale = {QuantitySold = 0, Reason = protectReason, Method = 'ABORTED_PROTECT_UNCONFIRMED'}
        note('SALE_ABORTED_SAFETY', protectReason)
        return false, protectReason
    end
    local description = merchant:FindFirstChild('description')
    local voice = description and description:FindFirstChild('voice')
    local idle = description and description:FindFirstChild('idle')
    if not voice or not idle then return false, 'MERCHANT_CONTEXT_NOT_LOADED' end
    local context = {npc = merchant, uid = merchant:GetAttribute('UID'),
        attr = {NpcType = merchant:GetAttribute('NpcType'), UID = merchant:GetAttribute('UID')},
        tags = merchant:GetTags(), voice = voice.Value, idle = idle}
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass('Humanoid')
    if not humanoid then return false, 'NO_CHARACTER' end
    local s = safeStats()
    if not s then return false, 'STATS_NOT_READY' end
    local previousRod, beforeCoins = s.rod.Value, s.coins.Value
    local beforeSellable = self:InventoryQuantities(true).Sellable
    if beforeSellable <= 0 then
        self.PendingSale = false
        return true, 'NOTHING_SELLABLE'
    end

    local sold, attempts, reason, method = 0, 0, nil, 'NATIVE_MERCHANT_SELL_ALL'
    local function completeIfClear(usedMethod)
        local remaining = self:InventoryQuantities(true).Sellable
        if remaining == 0 then
            sold = math.max(sold, beforeSellable)
            method = usedMethod
            return true
        end
        return false
    end

    if C.SellMode ~= 'SELL_SINGLE_FAST' then
        -- Path 1: Native Merchant SellAll remote (with fallback remote discovery; non-Robux, respects Favourited items)
        local sellAllRemote = R.events:FindFirstChild('SellAll') or R.events:FindFirstChild('sellall') or R.events:FindFirstChild('Sell_All')
        if not sellAllRemote then
            local okNet, netRem = pcall(function() return Net:RemoteFunction('Merchant/SellAll', -1) end)
            if okNet and netRem then sellAllRemote = netRem end
        end
        if sellAllRemote and (sellAllRemote:IsA('RemoteFunction') or sellAllRemote:IsA('RemoteEvent')) then
            attempts += 1
            local called = false
            if sellAllRemote:IsA('RemoteFunction') then
                called = boundedInvoke(sellAllRemote, context)
            else
                called = pcall(function() sellAllRemote:FireServer(context) end)
            end
            if called then
                waiting(4, function() return self:InventoryQuantities(true).Sellable < beforeSellable or s.coins.Value > beforeCoins end)
                if completeIfClear('NATIVE_REMOTE_SELL_ALL') then
                    S.LastSale = {QuantitySold = sold, Attempts = attempts, RemainingSellable = 0,
                        CoinsBefore = beforeCoins, CoinsAfter = s.coins.Value, RestoredRod = true,
                        Reason = nil, Method = method}
                    self.CycleBaseline = catchCounter(); self.PendingSale = false
                    self.InventoryFullObserved = false; S.InventoryCapacity.State = 'SPACE_FREED_BY_SALE'
                    S.CycleCatches = 0; S.CompletedSaleCycles = (S.CompletedSaleCycles or 0) + 1
                    S.SellAutomation = 'SMART_SELL_ALL_CONFIRMED'
                    note('SALE_CYCLE_COMPLETE', tostring(sold) .. ' fish (' .. method .. ')')
                    return true
                end
            end
        end

        -- Path 2: Native Merchant dialogue "sell my inventory" (ONLY when C.AllowMerchantDialogFallback is enabled; strictly rejecting Robux/gamepass)
        local remAfterRemote = self:InventoryQuantities(true).Sellable
        if C.AllowMerchantDialogFallback and remAfterRemote > 0 and trigger(merchant) then
            local clicked = waiting(4, function()
                for _, b in ipairs(gui:GetDescendants()) do
                    if b:IsA('TextButton') and b.Name:lower():find('option') and visible(b) then
                        local t = b.Text:lower()
                        local hasRobux = t:find('robux', 1, true) or t:find('r$', 1, true) or b.Text:find('R$', 1, true) or t:find('gamepass', 1, true)
                        local isSellAll = t:find('sell my inventory', 1, true) or t:find('sell all', 1, true) or t:find('bán toàn bộ', 1, true) or t:find('bán hết', 1, true)
                        if isSellAll and not hasRobux then
                            safeFireSignal(b.MouseButton1Click)
                            safeFireSignal(b.Activated)
                            return true
                        end
                    end
                end
            end)
            if clicked then
                attempts += 1
                waiting(4, function() return self:InventoryQuantities(true).Sellable < remAfterRemote or s.coins.Value > beforeCoins end)
                if completeIfClear('NATIVE_MERCHANT_DIALOG_SELL_ALL') then
                    S.LastSale = {QuantitySold = sold, Attempts = attempts, RemainingSellable = 0,
                        CoinsBefore = beforeCoins, CoinsAfter = s.coins.Value, RestoredRod = true,
                        Reason = nil, Method = method}
                    self.CycleBaseline = catchCounter(); self.PendingSale = false
                    self.InventoryFullObserved = false; S.InventoryCapacity.State = 'SPACE_FREED_BY_SALE'
                    S.CycleCatches = 0; S.CompletedSaleCycles = (S.CompletedSaleCycles or 0) + 1
                    S.SellAutomation = 'SMART_SELL_ALL_DIALOG_CONFIRMED'
                    note('SALE_CYCLE_COMPLETE', tostring(sold) .. ' fish (' .. method .. ')')
                    return true
                end
            end
        end
    end

    -- Path 3: Optimized single-fish mode / fallback (no 0.2s hard sleep, no 60s backoff on >250 stacks)
    method = C.SellMode == 'SELL_SINGLE_FAST' and 'SELL_SINGLE_FAST' or 'SINGLE_FISH_FALLBACK'
    local remote = R.events:FindFirstChild('Sell')
    if not remote or not remote:IsA('RemoteFunction') then return false, 'NO_SELL_REMOTE' end
    local function selectFish()
        local summary = self:InventoryQuantities()
        local protected = summary.RequiredByName
        for id, item in pairs(inventory()) do
            if Fish[item.name] and not isProtectedItem(id, item) and not (item.sub and item.sub.Favourited)
                and (summary.NonFavouriteByName[item.name] or 0) > (protected[item.name] or 0) then return id, item end
        end
    end
    local function quantity(id)
        local x = inventory()[id]
        return x and (x.sub and x.sub.Stack or 1) or 0
    end
    local function held(id)
        for _, tool in ipairs(character:GetChildren()) do
            local link = tool:IsA('Tool') and tool:FindFirstChild('link')
            if link and link.Value == id then return tool end
        end
    end
    local backpack = gui:FindFirstChild('backpack')
    local panel = backpack and backpack:FindFirstChild('inventory')
    local openedByBot = panel and not panel.Visible
    local UI = BackpackUI
    if openedByBot then UI.toggleInventory() end
    S.InventoryOpenedForSale = panel and panel.Visible or false
    local saleDeadline = os.clock() + 90
    local ok, err = pcall(function()
        while alive and C.Enabled and not C.NoSellFish and attempts < 250 and os.clock() < saleDeadline do
            local id, item = selectFish()
            if not id then break end
            local oldQuantity, coins = quantity(id), s.coins.Value
            if not held(id) then
                humanoid:UnequipTools()
                local existing
                for _, tool in ipairs(player.Backpack:GetChildren()) do
                    local link = tool:IsA('Tool') and tool:FindFirstChild('link')
                    if link and link.Value == id then existing = tool; break end
                end
                if existing then humanoid:EquipTool(existing)
                else Net:RemoteEvent('Backpack/Equip'):FireServer(id) end
            end
            local equipped = waiting(4, function()
                if held(id)then return true end
                for _,tool in ipairs(player.Backpack:GetChildren())do
                    local link=tool:IsA('Tool')and tool:FindFirstChild('link')
                    if link and link.Value==id then humanoid:EquipTool(tool);break end
                end
                return held(id)~=nil
            end)
            if not equipped then reason = 'FISH_TOOL_NOT_EQUIPPED: ' .. id; break end
            for _, tool in ipairs(character:GetChildren()) do
                if tool:IsA('Tool') and rods[tool.Name] then reason = 'ROD_STILL_EQUIPPED'; break end
            end
            if reason then break end
            attempts += 1
            local called, result = boundedInvoke(remote, context)
            if not called then reason = 'SINGLE_SELL_' .. tostring(result); break end
            local confirmed = waiting(4, function()
                return quantity(id) < oldQuantity and s.coins.Value >= coins
            end)
            if not confirmed then reason = 'SINGLE_SELL_NOT_CONFIRMED: ' .. id .. '/' .. tostring(result); break end
            local delta = oldQuantity - quantity(id)
            sold += delta
            S.LastSingleSale = {Id = id, Name = item.name, Quantity = delta,
                CoinsBefore = coins, CoinsAfter = s.coins.Value, Result = tostring(result)}
            note('SINGLE_FISH_SOLD', item.name .. ' x' .. delta)
            task.wait()
        end
    end)
    if not ok then reason = tostring(err) end
    local remaining = self:InventoryQuantities(true).Sellable
    humanoid:UnequipTools()
    if alive and C.Enabled then
        boundedInvoke(Net:RemoteFunction('Rod/Equip', -1), previousRod)
        local rod = player.Backpack:FindFirstChild(previousRod)
        if rod then humanoid:EquipTool(rod) end
    end
    if openedByBot and panel and panel.Visible then UI.toggleInventory() end
    local restored = character:FindFirstChild(previousRod) ~= nil
    S.LastSale = {QuantitySold = sold, Attempts = attempts, RemainingSellable = remaining,
        CoinsBefore = beforeCoins, CoinsAfter = s.coins.Value, RestoredRod = restored,
        Reason = reason, Method = method}
    if not reason and remaining == 0 then
        self.CycleBaseline = catchCounter()
        self.PendingSale = false
        self.InventoryFullObserved=false;S.InventoryCapacity.State='SPACE_FREED_BY_SALE'
        S.CycleCatches = 0
        S.CompletedSaleCycles = (S.CompletedSaleCycles or 0) + 1
        S.SellAutomation = 'SINGLE_FISH_BATCH_CONFIRMED'
        note('SALE_CYCLE_COMPLETE', tostring(sold) .. ' fish; rod restored=' .. tostring(restored))
        return true
    end
    self.PendingSale = true
    -- BUG-01: If we sold a partial batch cleanly (e.g., >250 stacks), return true to continue without 60s backoff!
    if not reason and sold > 0 then
        note('SALE_PARTIAL_CONTINUE', tostring(sold) .. ' sold; remaining=' .. tostring(remaining))
        return true, 'PARTIAL_SALE_CONTINUE'
    end
    return false, reason or ('REMAINING_SELLABLE: ' .. remaining)
end


local function nearestMerchant(maxDist)
 local _,root=charParts();if not root then return end
 local found,dist=nil,maxDist or 500
 local models={}
 local folder=workspace:FindFirstChild('world')and workspace.world:FindFirstChild('npcs')
 folder=folder and folder:FindFirstChild('Merchants')
 if folder then for _,m in ipairs(folder:GetChildren())do table.insert(models,m)end end
 for _,tag in ipairs({'npc','NewNpc','LegacyNpc'})do for _,m in ipairs(Collection:GetTagged(tag))do table.insert(models,m)end end
 for _,m in ipairs(models)do
  if m:IsA('Model')and m:IsDescendantOf(workspace)and(m.Name:lower():find('merchant')or m:GetAttribute('NpcType')=='Merchant')then
   local d=(m:GetPivot().Position-root.Position).Magnitude;if d<dist then found,dist=m,d end
  end
 end
 if found then automation.CachedMerchant=found end
 return found
end
function Actions.SafeSellAll()
 if C.NoSellFish or C.SellMode=='NO_SELL'or not C.AutoSell then return true,'NO_SELL_FISH_ACTIVE'end
 -- Mandatory 3-layer Favourite protection before ANY remote or local sale!
 local protOK,protWhy=protect(true)
 if not protOK then return false,protWhy end
 local beforeSellable=automation:InventoryQuantities(true).Sellable
 if beforeSellable<=0 then
  automation.PendingSale=false
  return true,'NOTHING_SELLABLE'
 end
 local st0=safeStats()
 local beforeCoins=st0 and st0.coins.Value or 0
 local prevRod=(currentRod and currentRod.Name)or(st0 and st0.rod.Value)or nil

 -- Step 1: Remote-First Zero-Move, Zero-Talk SellAll using cached/loaded Merchant context.
 -- BUG-3B: Skip remote attempt for 600s after the first failed attempt so we never waste 3s waiting on server distance block.
 if C.RemoteSellFirst and C.SellMode~='SELL_SINGLE_FAST'and os.clock()>=(automation.RemoteSellBlockedUntil or 0)then
  local sellAllRemote=R.events:FindFirstChild('SellAll')or R.events:FindFirstChild('sellall')or R.events:FindFirstChild('Sell_All')
  if not sellAllRemote then
   local okNet,netRem=pcall(function()return Net:RemoteFunction('Merchant/SellAll',-1)end)
   if okNet and netRem then sellAllRemote=netRem end
  end
  if sellAllRemote and(sellAllRemote:IsA('RemoteFunction')or sellAllRemote:IsA('RemoteEvent'))then
   local cached=automation.CachedMerchant
   if not cached or not cached:IsDescendantOf(workspace)then cached=nearestMerchant(math.huge)end
   local context=nil
   if cached then
    local desc=cached:FindFirstChild('description')
    local voice=desc and desc:FindFirstChild('voice')
    local idle=desc and desc:FindFirstChild('idle')
    if voice and idle then
     context={npc=cached,uid=cached:GetAttribute('UID'),
      attr={NpcType=cached:GetAttribute('NpcType'),UID=cached:GetAttribute('UID')},
      tags=cached:GetTags(),voice=voice.Value,idle=idle}
    end
   end
   local called=false
   if sellAllRemote:IsA('RemoteFunction')then
    if context then called=boundedInvoke(sellAllRemote,context) else called=boundedInvoke(sellAllRemote) end
   else
    if context then called=pcall(function()sellAllRemote:FireServer(context)end)
    else called=pcall(function()sellAllRemote:FireServer()end) end
   end
   if called then
    waiting(3,function()
     local stNow=safeStats()
     return automation:InventoryQuantities(true).Sellable<beforeSellable or(stNow and stNow.coins.Value>beforeCoins)
    end)
    if automation:InventoryQuantities(true).Sellable==0 then
     local stAfter=safeStats()
     S.LastSale={QuantitySold=beforeSellable,Attempts=1,RemainingSellable=0,
      CoinsBefore=beforeCoins,CoinsAfter=stAfter and stAfter.coins.Value or beforeCoins,
      RestoredRod=true,Reason=nil,Method='REMOTE_SELL_ALL_ZERO_MOVE'}
     automation.CycleBaseline=catchCounter();automation.PendingSale=false
     automation.InventoryFullObserved=false;S.InventoryCapacity.State='SPACE_FREED_BY_SALE'
     S.CycleCatches=0;S.CompletedSaleCycles=(S.CompletedSaleCycles or 0)+1
     S.SellAutomation='REMOTE_SELL_ALL_ZERO_MOVE'
     note('SALE_CYCLE_COMPLETE',tostring(beforeSellable)..' fish (REMOTE_ZERO_MOVE)')
     return true,'REMOTE_SELL_ALL_ZERO_MOVE'
    end
   end
   automation.RemoteSellBlockedUntil=os.clock()+600
   note('REMOTE_SELL_BLOCKED','Skipping remote sell for 600s; using fast snap-sell')
  end
 end

 -- Step 2: Fast Snap-Sell + Instant Snap-Back to exact fishing spot (zero findBank rescan!).
 local _,root0=charParts()
 local snap=root0 and{
  cf=root0.CFrame,
  zone=S.ActiveFarmZone,
  castPt=automation.CastWaterPoint,
  nearPt=automation.NearWaterPoint,
 }or nil
 local place=S.ActiveFarmZone
 local merchant=nearestMerchant(500)
 if not merchant and place and CFG.LOCATIONS[place]then stream(vector(CFG.LOCATIONS[place].at));merchant=nearestMerchant(500)end
 -- BUG-08: Fallback to Moosewood Merchant if no merchant is found within 500 studs.
 if not merchant then
  Actions.SmartTeleport('Moosewood')
  merchant=nearestMerchant(500)
 end
 if not merchant then return false,'NO_LOCAL_MERCHANT_WITHIN500'end
 if not approach(merchant)then return false,'LOCAL_MERCHANT_APPROACH_FAILED'end
 automation.CachedMerchant=merchant
 automation.SelectedMerchant=merchant
 local ok,why=automation:SellFish()
 automation.SelectedMerchant=nil

 -- Instant Snap-Back to original fishing spot & restore zone/water points immediately.
 local snappedBack=false
 if snap and snap.cf then
  local _,rootNow,hNow=charParts()
  if rootNow and hNow and hNow.Health>0 then
   release();hNow:UnequipTools()
   rootNow.Anchored=true
   rootNow.AssemblyLinearVelocity=Vector3.zero;rootNow.AssemblyAngularVelocity=Vector3.zero
   stream(snap.cf.Position)
   rootNow.CFrame=snap.cf
   waiting(1.2,function()return supportAt(snap.cf.Position)end)
   rootNow.CFrame=snap.cf
   rootNow.AssemblyLinearVelocity=Vector3.zero;rootNow.AssemblyAngularVelocity=Vector3.zero
   rootNow.Anchored=false
   task.wait(.1)
   if supportAt(rootNow.Position)and(rootNow.Position-snap.cf.Position).Magnitude<=8 then
    S.ActiveFarmZone=snap.zone
    automation.CastWaterPoint=snap.castPt
    automation.NearWaterPoint=snap.nearPt
    snappedBack=true
    pcall(function()Actions.EquipRod(C.FreeFarmMode and prevRod or nil)end)
    note('SNAP_BACK_OK',tostring(snap.zone or'FREE_FARM'))
   end
  end
 end
 if not snappedBack then S.ActiveFarmZone=nil end
 return ok,why
end
Actions.SellAll=Actions.SafeSellAll -- Smart Sell All with mandatory Favourite protection; never paid Robux gamepass.

-- Opt-in utility: Unlock ALL non-VIP favourited fish (Common/Uncommon/Unusual/Rare/Legendary, with or without mutations; never touches VIP fish/items) and sell them cleanly right away.
function bot:UnlockOldTrashAndSell()
 local ownLock=false
 if not bot.TaskLock then
  if not bot:AcquireTaskLock('UNLOCK_OLD_TRASH')then return {Unlocked=0,Sold=false,Detail='TASK_LOCKED'}end
  ownLock=true
 end
 local oldCast=C.AutoCast;local oldProtectExisting=C.ProtectExistingInventory;local oldAutoUnlock=C.AutoUnlockSellableFish
 C.AutoCast=false;C.ProtectExistingInventory=false;C.AutoUnlockSellableFish=true;release()
 local unlockIds={}
 local okRun,sellOK,sellWhy=pcall(function()
  for id,item in pairs(inventory())do
   if item and item.name and item.sub and item.sub.Favourited then
    local f=Fish[item.name]
    local isNormalFish=f~=nil and not f.IsCrate and not f.RelicGroup and not isProtectedItem(id,item)
    if isNormalFish then
     Net:RemoteEvent('Backpack/Favourite'):FireServer(id,false)
     unlockIds[#unlockIds+1]=id
     if #unlockIds%25==0 then task.wait(.03)end
    end
   end
  end
  if #unlockIds>0 then
   waiting(5,function()
    local inv=inventory()
    for _,id in ipairs(unlockIds)do
     local it=inv[id]
     if it and it.sub and it.sub.Favourited then return false end
    end
    return true
   end)
  end
  table.clear(protectedClientItems)
  if type(delfile)=='function'and type(isfile)=='function'then
   for _,f in ipairs({getProtectedFile(),'FischClientProtected_'..tostring(player.UserId)..'.json'})do
    if isfile(f)then pcall(delfile,f)end
   end
  end
  automation.LastInvQty=nil
  return Actions.SafeSellAll()
 end)
 C.ProtectExistingInventory=oldProtectExisting;C.AutoUnlockSellableFish=oldAutoUnlock
 if ownLock then bot:ReleaseTaskLock('UNLOCK_OLD_TRASH')end
 C.AutoCast=oldCast and alive and C.Enabled and not machine.EnchantPending and(S.ActiveFarmZone~=nil or C.FreeFarmMode)
 local res={Unlocked=#unlockIds,Sold=okRun and sellOK==true,Detail=okRun and tostring(sellWhy)or tostring(sellOK)}
 note('UNLOCK_OLD_TRASH',string.format('Unlocked=%d Sold=%s (%s)',res.Unlocked,tostring(res.Sold),tostring(res.Detail)))
 print(string.format('[FischAutoFish] UnlockOldTrashAndSell: Unlocked=%d, Sold=%s, Detail=%s',res.Unlocked,tostring(res.Sold),tostring(res.Detail)))
 return res
end

-- Native Joe/Amulet interaction; only this quest, not a general quest scanner.
local Dialog={Serial=0}
connect(R.events.dialogstart.OnClientEvent,function(context,head,options)
 Dialog.Serial+=1;Dialog.Context=context;Dialog.Options=options;Dialog.At=os.clock()
end)
local function tagged(tag)
 for _,obj in ipairs(Collection:GetTagged(tag))do if obj:IsDescendantOf(workspace)then return obj end end
 -- Q-04: Expand fallback search to npcs, interactables, and map (handles spaces like "Dead Man Joe" vs "DeadManJoe").
 local world=workspace:FindFirstChild('world')
 local low=tag:lower()
 local compact=low:gsub('[%s_%-]+','')
 for _,folderName in ipairs({'npcs','interactables','map'})do
  local folder=world and world:FindFirstChild(folderName)
  if folder then
   for _,obj in ipairs(folder:GetDescendants())do
    if obj:IsA('Model')or obj:IsA('BasePart')then
     local nLow=obj.Name:lower()
     local nCompact=nLow:gsub('[%s_%-]+','')
     if nLow==low or nCompact==compact or obj:GetAttribute('Nav/Tag')==tag or tostring(obj:GetAttribute('UID')):lower()==low
      or(compact=='deadmanjoe'and nCompact:find('deadmanjoe',1,true))then
      return obj
     end
    end
   end
  end
 end
 for _,p in ipairs(workspace:GetDescendants())do
  if p:IsA('ProximityPrompt')and p.Enabled then
   local oLow=tostring(p.ObjectText or''):lower():gsub('[%s_%-]+','')
   local pLow=p.Parent and p.Parent.Name:lower():gsub('[%s_%-]+','')or''
   if oLow==compact or pLow==compact or(compact=='deadmanjoe'and(oLow:find('deadmanjoe',1,true)or pLow:find('deadmanjoe',1,true)))then
    return p.Parent
   end
  end
 end
end
local function legacyFlag(folder,key)
 local d=data.fetch();local f=d and d:FindFirstChild(folder);local v=f and f:FindFirstChild(key)
 return v and v.Value==true or false
end
questDone=function()
 if legacyFlag('QuestFinished','DeadMansTale')then return true end
 local ok,value=pcall(QuestShared.IsRewardCollected,QuestShared,player,'DeadMansTale')
 return ok and value==true
end
local function chooseQuestDialogue(model)
 local roots={gui}
 local okHud,safeZone=pcall(function()return require(R.client.legacyControllers.HudController):GetSafeZone()end)
 if okHud and safeZone then table.insert(roots,safeZone)end
 local choices,seen={},{}
 local function collectButton(button,labelObj)
  if not button or not button:IsA('GuiButton')or seen[button]or not visible(button)then return end
  seen[button]=true
  local rawText=(labelObj and type(labelObj.Text)=='string'and labelObj.Text)or(button:IsA('TextButton')and button.Text)or''
  local text=rawText:gsub('<[^>]->',''):lower()
  if text==''then return end
  if text:find('robux',1,true)or text:find('r$',1,true)or rawText:find('R$',1,true)or text:find('gamepass',1,true)then return end
  local isExit=text:find('bye',1,true)or text:find('nevermind',1,true)or text:find('no thanks',1,true)
   or text:find('leave',1,true)or text:find('close',1,true)or text=='no'or text=='không'
   or text:find('tạm biệt',1,true)or text:find('thôi',1,true)or text:find('không cần',1,true)or text:find('hủy',1,true)
  if not isExit then table.insert(choices,{Button=button,Text=text})end
 end
 -- Scan both options containers and any visible dialogue option buttons across PlayerGui/SafeZone.
 for _,root in ipairs(roots)do
  if root then
   for _,desc in ipairs(root:GetDescendants())do
    local nLow=desc.Name:lower()
    if desc.Name:match('^%d+option$')or nLow:find('option',1,true)or nLow:find('choice',1,true)or nLow:find('response',1,true)then
     local label=desc:FindFirstChild('text')or desc:FindFirstChild('Label')or desc:FindFirstChildWhichIsA('TextLabel')
     local button=desc:FindFirstChild('button')or(desc:IsA('GuiButton')and desc)
     if desc:IsA('TextButton')then label=desc;button=desc end
     collectButton(button,label)
    end
   end
  end
 end
 if #choices==0 then return false,'NO_DIALOG_OPTIONS_VISIBLE'end
 local selected
 for _,needle in ipairs({'amulet','bùa','oscar','legend','huyền thoại','here','brought','found','mang','tìm thấy','quest','nhiệm vụ','help','giúp','yes','sure','okay','ok','có','đồng ý','continue','tiếp','next','tell me','what'})do
  for _,choice in ipairs(choices)do if choice.Text:find(needle,1,true)then selected=choice;break end end
  if selected then break end
 end
 selected=selected or choices[1]
 if not selected then return false,'NO_UNAMBIGUOUS_QUEST_CHOICE'end
 safeFireSignal(selected.Button.MouseButton1Click)
 safeFireSignal(selected.Button.Activated)
 return true,selected.Text
end
function Actions.OscarQuest()
 if questDone()then return true,'QUEST_ALREADY_COMPLETE'end
 -- Q-01: Only consider Amulet collected if it is actually present in inventory.
 local got=findItem('Amulet')~=nil
 local started=false;pcall(function()started=QuestShared:IsStarted(player,'DeadMansTale')end)
 local key=started and not got and'Amulet'or'Joe'
 local row=CFG.LOCATIONS[key];local at=navAt(row.tag)or vector(row.at)
 -- Stream first; use tightRoom=true so Joe/Amulet cave ledges never block approach.
 stream(at)
 local arrived,object,usedAnchored=stagedApproach(at,key,function()return tagged(row.tag)or(key=='Amulet'and tagged('OscarAmulet'))end,true)
 if not arrived then return false,object end
 local function releaseAnchored()
  if usedAnchored then local _,r=charParts();if r then r.Anchored=false end end
 end
 local okQuest,qRes,qWhy=pcall(function()
  local amuletId=got and findItem('Amulet')or nil
  if key=='Joe'and got and amuletId then
   if not equipItem(amuletId)then return false,'AMULET_NOT_HELD_FOR_JOE'end
  else
   local _,_,qh=charParts();if qh then qh:UnequipTools()end
  end
  local _,questRoot,questH=charParts()
  local camera=workspace.CurrentCamera
  local focus=object:IsA('Model')and(object.PrimaryPart or object:FindFirstChild('Head'))or(object:IsA('BasePart')and object)
  if key=='Joe'and focus and questRoot and camera then
   local direction=(questRoot.Position-focus.Position)*Vector3.new(1,0,1)
   if direction.Magnitude<1 then direction=Vector3.new(1,0,0)end
   camera.CameraType=Enum.CameraType.Custom;camera.CameraSubject=questH
   camera.CFrame=CFrame.lookAt(focus.Position+direction.Unit*8+Vector3.new(0,2,0),focus.Position)
   S.QuestCamera='FOCUSED_JOE_AT_8_STUDS'
  end
  task.wait(.15)
  local activeLink=player.Character and player.Character:FindFirstChild('dialoglink')
  local linked=activeLink and(activeLink.Value==object or(typeof(activeLink.Value)=='Instance'and activeLink.Value:IsDescendantOf(object)))
  if not linked then
   if not trigger(object)then
    task.wait(.3)
    if not trigger(object)then return false,'QUEST_PROMPT_DISABLED'end
   end
  end
  if key=='Amulet'then
   if not waiting(5,function()return findItem('Amulet')~=nil end)then return false,'AMULET_PICKUP_NOT_CONFIRMED'end
   protect();return true,'AMULET_PICKUP_CONFIRMED'
  end
  local deadline=os.clock()+35
  local lastClick,lastTrigger=0,os.clock()
  while alive and C.Enabled and os.clock()<deadline do
   if questDone()then return true,'DEAD_MANS_TALE_COMPLETE'end
   if not got then
    local nowStarted=false;pcall(function()nowStarted=QuestShared:IsStarted(player,'DeadMansTale')end)
    if nowStarted then return true,'QUEST_STARTED_PROCEED_TO_AMULET'end
    if findItem('Amulet')~=nil then return true,'AMULET_ALREADY_COLLECTED'end
   else
    -- Ensure Amulet stays equipped when turning in to Joe!
    if amuletId and not held(amuletId)then pcall(equipItem,amuletId)end
   end
   local now=os.clock()
   if now-lastClick>=0.65 then
    local clicked,text=chooseQuestDialogue(object)
    if clicked then
     lastClick=now;lastTrigger=now;S.LastQuestReply=text
    elseif now-lastTrigger>=2.5 then
     -- Re-trigger Joe's ProximityPrompt if dialogue never opened or closed early!
     lastTrigger=now
     trigger(object)
    end
   end
   task.wait(.1)
  end
  return false,'WAITING_NATIVE_QUEST_PROGRESS'
 end)
 releaseAnchored()
 if not okQuest then return false,tostring(qRes)end
 return qRes,qWhy
end
local function enchantRecord()local r=bot:GetOwnedRods();return(r and type(r['Great Rod of Oscar'])=='table')and r['Great Rod of Oscar']or{}end
local function clever()local x=enchantRecord();return x.enchant=='Clever'or x.secondaryEnchant=='Clever'end
function Actions.EnchantRod()
 if clever()then machine.EnchantPending=false;return true,'CLEVER_ALREADY_PRESENT'end
 if not owned('Great Rod of Oscar')then return false,'OSCAR_NOT_OWNED'end
 if R.world.cycle.Value~='Night'then machine.EnchantPending=false;return true,'DAYTIME_RESUME_FARM'end
 -- ENC-01 (1): Prefer an unfavourited Enchant Relic; if all relics are favourited, temporarily unlock that exact id.
 local id,favFallbackId=nil,nil
 for itemId,item in pairs(inventory())do
  if item.name=='Enchant Relic'then
   if not(item.sub and item.sub.Favourited)then id=itemId;break
   elseif not favFallbackId then favFallbackId=itemId end
  end
 end
 local tempUnlocked=false
 if not id and favFallbackId then
  id=favFallbackId
  Net:RemoteEvent('Backpack/Favourite'):FireServer(id,false)
  local unlocked=waiting(3,function()
   local it=inventory()[id]
   return it~=nil and not(it.sub and it.sub.Favourited)
  end)
  if not unlocked then return false,'RELIC_UNFAVOURITE_UNCONFIRMED'end
  tempUnlocked=true
 end
 if not id then machine.EnchantPending=false;return true,'NO_RELIC_RESUME_FARM'end
 local equipped,why=Actions.EquipRod('Great Rod of Oscar');if not equipped then return false,why end
 -- ENC-01 (2): Fallback Keepers Altar search + tightRoom=true in stagedApproach.
 local function getAltar()
  for _,v in ipairs(Collection:GetTagged('EnchantAltar'))do if v:IsDescendantOf(workspace)then return v end end
  local world=workspace:FindFirstChild('world')
  local inter=world and world:FindFirstChild('interactables')
  if inter then
   local hit=inter:FindFirstChild('EnchantAltar',true)or inter:FindFirstChild('Altar',true)or inter:FindFirstChild('Keepers Altar',true)
   if hit then return hit end
  end
  for _,p in ipairs(workspace:GetDescendants())do
   if p:IsA('ProximityPrompt')then
    local o=tostring(p.ObjectText or''):lower()
    local a=tostring(p.ActionText or''):lower()
    local n=p.Parent and p.Parent.Name:lower()or''
    if o:find('altar',1,true)or a:find('enchant',1,true)or n:find('altar',1,true)then return p.Parent end
   end
  end
 end
 local altar=getAltar();local _,root=charParts()
 local usedAnchored=false
 if not altar or not root or(point(altar)-root.Position).Magnitude>7 then
  local safe,object,anchoredFlag=stagedApproach(navAt('EnchantAltar')or vector(CFG.LOCATIONS.Altar.at),'Keepers Altar',getAltar,true)
  if not safe then return false,object end
  altar=object;usedAnchored=anchoredFlag==true
 end
 local function cleanupAnchored()
  if usedAnchored then
   local _,rNow=charParts()
   if rNow then rNow.Anchored=false end
  end
 end
 local heldOK,reason=equipItem(id)
 if not heldOK then cleanupAnchored();return false,reason end
 local beforeItem=inventory()[id];local quantity=beforeItem and(beforeItem.sub and beforeItem.sub.Stack or 1)or 0
 local before=enchantRecord().enchant
 local done,called,result,serverReason=false,false,nil,nil
 local thread=task.spawn(function()
  called,result,serverReason=pcall(function()return Net:RemoteFunction('EnchantAltar/Interact',-1):InvokeServer('Enchant Relic')end)
  done=true
 end)
 -- ENC-01 (3): Throttle confirm clicks to 0.35s (no 33Hz spam), fire both Activated + MouseButton1Click, flexible text match.
 local lastConfirmClick=0
 local confirmed=waiting(10,function()
  local now=os.clock()
  if now-lastConfirmClick>=0.35 then
   local panel=gui:FindFirstChild('PromptConfirmation');panel=panel and panel:FindFirstChild('Frame')
   if panel and panel.Visible and panel:FindFirstChild('Body')then
    local bodyLow=tostring(panel.Body.Text or''):lower()
    local hasRobux=bodyLow:find('robux',1,true)or bodyLow:find('r$',1,true)or bodyLow:find('gamepass',1,true)
    local isEnchantDlg=bodyLow:find('oscar',1,true)or bodyLow:find('enchant',1,true)or bodyLow:find('relic',1,true)or bodyLow:find('phù phép',1,true)
    if isEnchantDlg and not hasRobux then
     local options=panel:FindFirstChild('Options')
     for _,button in ipairs(options and options:GetChildren()or{})do
      local textObj=button:FindFirstChild('Label')or(button:IsA('TextButton')and button)
      local txt=textObj and type(textObj.Text)=='string'and textObj.Text:lower()or''
      local isCancel=txt:find('cancel',1,true)or txt:find('hủy',1,true)or txt=='no'or txt=='không'or txt:find('không ',1,true)
      local isConfirm=txt:find('enchant',1,true)or txt:find('phù phép',1,true)or txt:find('confirm',1,true)or txt:find('xác nhận',1,true)or txt=='yes'or txt=='có'
      if button:IsA('GuiButton')and isConfirm and not isCancel then
       safeFireSignal(button.Activated)
       safeFireSignal(button.MouseButton1Click)
       lastConfirmClick=now
       break
      end
     end
    end
   end
   local confirm=gui:FindFirstChild('EnchantConfirm',true)
   if confirm and confirm.Visible and confirm:FindFirstChild('enchantButton')then
    local hdrLow=confirm:FindFirstChild('header')and tostring(confirm.header.Text or''):lower()or''
    local hasRobux=hdrLow:find('robux',1,true)or hdrLow:find('r$',1,true)
    if(hdrLow==''or hdrLow:find('oscar',1,true)or hdrLow:find('enchant',1,true))and not hasRobux then
     safeFireSignal(confirm.enchantButton.Activated)
     safeFireSignal(confirm.enchantButton.MouseButton1Click)
     lastConfirmClick=now
    end
   end
  end
  return done
 end)
 cleanupAnchored()
 if not confirmed then pcall(task.cancel,thread);return false,'ENCHANT_REMOTE_TIMEOUT'end
 if not called then return false,tostring(result)end
 if result~=true then
  if type(serverReason)=='string'and serverReason:find('recharging',1,true)then
   machine.EnchantPending=true;machine.NextEnchant=os.clock()+1;return true,'ALTAR_RECHARGING_WAIT'
  end
  return false,tostring(serverReason or result)
 end
 local consumed=waiting(3,function()
  local item=inventory()[id];local n=item and(item.sub and item.sub.Stack or 1)or 0
  return n<quantity
 end)
 if not consumed then return false,'RELIC_CONSUMPTION_UNCONFIRMED'end
 -- Server applies the native enchant/VFX after consuming the relic; don't reroll it immediately.
 waiting(2,function()return enchantRecord().enchant~=before or clever()end)
 local stAfter=safeStats()
 local curLv=stAfter and stAfter.realLevel.Value or S.Level or 0
 S.LastEnchant={Before=before,After=enchantRecord().enchant,RelicConsumedOrChanged=true,Clever=clever(),Level=curLv,UnlockedFavourite=tempUnlocked}
 if clever()then S.CleverConfirmedAtLevel=curLv end
 machine.EnchantPending=not clever();machine.NextEnchant=os.clock()+4
 return true,clever()and'CLEVER_CONFIRMED'or'REROLLED_WAIT_NATIVE_COOLDOWN'
end

function Actions.BuyRelic()
 local st0=safeStats();if not st0 then return false,'STATS_NOT_READY'end
 -- BUG-3C: Respect CFG.CashReserve when checking funds for Merlin Enchant Relic.
 local avail=math.max(0,st0.coins.Value-(CFG.CashReserve or 0))
 if avail<(CFG.RelicReserve or 5000)+11000 then return false,'RELIC_CASH_RESERVE'end
 local at=navAt('Merlin')or Vector3.new(-929,224,-997)
 land(at,'Merlin',false);stream(at)
 local model=tagged('Merlin')
 if not model then return false,'MERLIN_NOT_LOADED'end
 if not approach(model)or not trigger(model)then return false,'MERLIN_DIALOG_UNAVAILABLE'end
 local before=st0.coins.Value;local count=0
 for _,item in pairs(inventory())do if item.name=='Enchant Relic'then count+=item.sub and item.sub.Stack or 1 end end
 -- Explicit native relic purchase choice only; never luck/Robux purchases.
 local clicked=waiting(5,function()
  for _,b in ipairs(gui:GetDescendants())do if b:IsA('TextButton')and b.Name:find('option')and visible(b)and(b.Text:lower():find('power')or b.Text:lower():find('relic'))then safeFireSignal(b.MouseButton1Click);return true end end
 end)
 if not clicked then return false,'NO_NATIVE_RELIC_CHOICE'end
 local acquired=waiting(6,function()
  local n=0;for _,item in pairs(inventory())do if item.name=='Enchant Relic'then n+=item.sub and item.sub.Stack or 1 end end
  return n>count
 end)
 local stEnd=safeStats()
 S.LastRelicPurchase={Confirmed=acquired,Before=before,After=stEnd and stEnd.coins.Value or before}
 return acquired,acquired and'RELIC_PURCHASE_CONFIRMED'or'RELIC_PURCHASE_UNCONFIRMED'
end
function Actions.CastRod()C.AutoCast=true;return true,'CAST_LOOP_ENABLED'end
function Actions.ReelFish()C.FastReel=true;return true,'FAST_REEL_ENABLED'end
-- TUTORIAL_POLICY_BEGIN
local TutorialPolicy = {}
function TutorialPolicy.next(o)
 if type(o)~='table' then return 'WAIT_DATA' end
 if o.Done==true then return 'DONE' end
 local known={fish=true,sell=true,bait_crate=true,equip_bait=true,buy_rod=true,equip_rod=true,fish_more=true,boat=true,sail=true}
 return known[o.Step] and o.Step or 'WAIT_UNKNOWN_STEP'
end
-- TUTORIAL_POLICY_END
C.AutoTutorial=true
S.Tutorial={State='WAIT_DATA',History={}}
local tutorialLastStep,tutorialNext= nil,0
local function onboarding()
 return DC.PlayerDataReplicator:TryIndex({'Onboarding'})
end
local function tutorialClick(button)
 if not button or not button:IsA('GuiButton') or not visible(button) then return false end
 return safeFireSignal(button.Activated)
end
local function tutorialConfirm(expected,maxPrice)
 local over=gui:FindFirstChild('over');local panel=over and over:FindFirstChild('prompt')
 local question=panel and panel:FindFirstChild('question')
 if not question or not visible(question) then return false end
 local text=question.Text
 if not text:lower():find(expected:lower(),1,true) then return false end
 if maxPrice then
  local st=safeStats()
  local amount=parseCashAmount(text)
  if not st or not amount or amount>maxPrice or amount>st.coins.Value then return false end
 end
 return tutorialClick(panel:FindFirstChild('confirm'))
end
local function tutorialBoat()
 local active=workspace:FindFirstChild('active');local boats=active and active:FindFirstChild('boats')
 local folder=boats and boats:FindFirstChild(player.Name)
 local model=folder and folder:FindFirstChildWhichIsA('Model')
 return model,model and model:FindFirstChild('owner')
end
local function tutorialShipwright()
 local at=navAt('Shipwright');if at then stream(at)end
 local npc=tagged('Shipwright')
 if not npc then
  local npcs=workspace:FindFirstChild('world')and workspace.world:FindFirstChild('npcs')
  npc=npcs and (npcs:FindFirstChild('Moosewood Shipwright',true)or npcs:FindFirstChild('Shipwright',true))
 end
 if not npc then return false,'SHIPWRIGHT_NOT_LOADED'end
 if not approach(npc)then return false,'NO_SAFE_SHIPWRIGHT_FLOOR'end
 local folder=data.fetch():FindFirstChild('Boats')
 if not folder then return false,'BOAT_DATA_UNAVAILABLE'end
 if not folder:FindFirstChild('Rowboat')then
  local st=safeStats();if not st then return false,'STATS_NOT_READY'end
  local price=require(R.shared.modules.vessels).library.Rowboat.Price
  if price~=400 or st.coins.Value<price then return false,'ROWBOAT_CASH_GUARD'end
  local before=st.coins.Value
  local called,result=invoke(Net:RemoteFunction('Boats/Purchase',-1),'Rowboat')
  local confirmed=waiting(5,function()tutorialConfirm('Rowboat',400);return folder:FindFirstChild('Rowboat')~=nil end)
  local stAfter=safeStats()
  S.LastTutorialBoatPurchase={Name='Rowboat',Before=before,After=stAfter and stAfter.coins.Value or before,Confirmed=confirmed,Result=tostring(result)}
  if not called or not confirmed then return false,'ROWBOAT_PURCHASE_UNCONFIRMED'end
 end
 local model=tutorialBoat()
 if model then return true,'OWNED_BOAT_SPAWN_CONFIRMED'end
 local called,result=invoke(Net:RemoteFunction('Boats/Spawn',-1),'Rowboat')
 if not called then return false,tostring(result)end
 local spawned=waiting(6,function()return tutorialBoat()~=nil end)
 return spawned,spawned and'ROWBOAT_SPAWN_CONFIRMED'or'ROWBOAT_SPAWN_UNCONFIRMED'
end
function bot:TutorialTick()
 local o=onboarding();local step=TutorialPolicy.next(o)
 local status=S.Tutorial;status.State=step;status.ServerDone=o and o.Done==true
 if step~=tutorialLastStep then
  table.insert(status.History,{From=tutorialLastStep,To=step,At=os.clock()})
  if #status.History>30 then table.remove(status.History,1)end
  tutorialLastStep=step;tutorialNext=0
 end
 if step=='DONE' then
  if not status.BoatExitChecked then
   local _,_,h=charParts()
   if not h then return true end
   if h.SeatPart or h.Sit then
    C.AutoCast=false;h.Sit=false;h.Jump=true
    status.LastResult='EXITING_TUTORIAL_BOAT'
    return true
   end
   status.BoatExitChecked=true;status.LastResult='TUTORIAL_DONE_AND_UNSEATED'
  end
  return false
 end
 if not C.AutoTutorial then return false end
 -- Unknown/missing data blocks progression instead of pretending tutorial is done.
 if step=='WAIT_DATA'or step=='WAIT_UNKNOWN_STEP'then C.AutoCast=false;release();return true end
 if os.clock()<tutorialNext then return true end
 tutorialNext=os.clock()+2
 if step=='fish'or step=='fish_more'then
  if not S.ActiveFarmZone or S.ActiveFarmZone~='Moosewood'then
   C.AutoCast=false;bot.AutomationBusy=true;release()
   local area=workspace.active:FindFirstChild('TutorialArea')or R.resources.replicated.fishing:FindFirstChild('TutorialArea')
   local center=area and area:GetPivot().Position or vector(CFG.LOCATIONS.Moosewood.at)
   stream(center)
   local ok,why=false,'NO_TUTORIAL_DRY_BANK'
   local ray=params()
   for radius=8,48,8 do
    for angle=0,15 do
     local d=Vector3.new(math.cos(angle*math.pi/8),0,math.sin(angle*math.pi/8))
     local at=center+d*radius
     local floor=workspace:Raycast(Vector3.new(at.X,center.Y+45,at.Z),Vector3.new(0,-90,0),ray)
     if floor and floor.Material~=Enum.Material.Water and floor.Normal.Y>.65 and landingClear(floor.Position+Vector3.new(0,3,0)) then
      local stand=floor.Position+Vector3.new(0,3,0)
      for heading=0,15 do
       local dir=Vector3.new(math.cos(heading*math.pi/8),0,math.sin(heading*math.pi/8))
       local clear=not workspace:Raycast(stand,dir*12,ray)
       for _,dist in ipairs({8,12,16,24,32})do
        local hit=workspace:Raycast(stand+dir*dist+Vector3.new(0,4,0),Vector3.new(0,-65,0),ray)
        if not hit or hit.Material~=Enum.Material.Water then clear=false;break end
       end
       if clear then
        ok,why=land(stand,'Moosewood',false,stand+dir*16)
        if ok then
         S.ActiveFarmZone='Moosewood';automation.CastWaterPoint=stand+dir*16
         break
        end
       end
      end
     end
     if ok or not alive or not C.Enabled then break end
    end
    if ok or not alive or not C.Enabled then break end
   end
   bot.AutomationBusy=false
   status.LastResult=tostring(why);C.AutoCast=ok and C.Enabled;return true
  end
  Actions.EquipRod();C.AutoCast=true;return true
 end
 -- Finish any current catch before manipulating inventory, shops or boats.
 local rod=getRod();local rodValue=rod and rod:FindFirstChild('values')
 local rs=rodValue and rodValue:FindFirstChild('state')
 if Reel.ActiveReel or rs and rs.Value>=RodState.Casting and rs.Value<RodState.CatchFinished then
  C.AutoCast=false;status.LastResult='WAIT_CURRENT_CAST'
  status.WaitingSince=status.WaitingSince or os.clock()
  if not Reel.ActiveReel and os.clock()-status.WaitingSince>20 then
   Net:RemoteEvent('FishingRod/Reset',-1):FireServer()
   local _,_,h=charParts();if h then h:UnequipTools()end
   status.WaitingSince=nil;status.LastResult='RESET_STALE_CAST'
  end
  return true
 end
 status.WaitingSince=nil
 C.AutoCast=false;bot.AutomationBusy=true;release()
 local ok,result=pcall(function()
  if step=='sell'then
   if not nearestMerchant()then Actions.SmartTeleport('Moosewood')end
   local success,why=Actions.SafeSellAll();return tostring(success)..':'..tostring(why)
  elseif step=='bait_crate'then
   if tutorialConfirm('Bait Crate')then return 'CRATE_CONFIRM'end
   local id=findItem('Bait Crate');if not id then return 'NO_BAIT_CRATE'end
   local equipped= equipItem(id);local tool=held(id)
   if equipped and tool then
    local x,y=mousePoint();VIM:SendMouseButtonEvent(x,y,0,true,game,0);VIM:SendMouseButtonEvent(x,y,0,false,game,0)
    return 'CRATE_NATIVE_CLICK'end
   return 'CRATE_NOT_EQUIPPED'
  elseif step=='equip_bait'then
   local folder=stats()and stats():FindFirstChild('bait')
   for _,v in ipairs(folder and folder:GetChildren()or{})do
    if v:IsA('ValueBase')and type(v.Value)=='number'and v.Value>0 and v.Name:sub(1,5)=='bait_' then
     local name=v.Name:sub(6)
     Net:RemoteEvent('Bait/Equip',-1):FireServer(name);return 'BAIT_REQUEST:'..name
    end
   end
   return 'NO_BAIT_AVAILABLE'
  elseif step=='buy_rod'then
   CFG.PRICES['Training Rod']=300;shopRoutes['Training Rod']='Moosewood'
   local success,why=Actions.BuyItem('Training Rod');return tostring(success)..':'..tostring(why)
  elseif step=='equip_rod'then
   local name=owned('Training Rod')and'Training Rod'or nil
   if not name then for n in pairs(DC.PlayerDataReplicator.Data.Rods or{})do if n~='Flimsy Rod'then name=n;break end end end
   if not name then return 'NO_UPGRADED_ROD'end
   local success,why=Actions.EquipRod(name);return tostring(success)..':'..tostring(why)
  elseif step=='boat'then
   local _,_,h=charParts();h:UnequipTools()
   local success,why=tutorialShipwright();return tostring(success)..':'..tostring(why)
  elseif step=='sail'then
   local _,seat=tutorialBoat();local _,root,h=charParts()
   h:UnequipTools()
   if not seat or not seat:IsA('VehicleSeat')then tutorialShipwright();return 'WAIT_OWNED_BOAT'end
   if h.SeatPart~=seat then
    local origin=root.CFrame;root.Anchored=true;root.CFrame=seat.CFrame*CFrame.new(0,3,0)
    local prompt=seat:FindFirstChild('sitprompt')
    if prompt and prompt.Enabled then fireproximityprompt(prompt)else seat:Sit(h)end
    task.wait(.2)
    if h.SeatPart~=seat then returnToSafe(origin);return 'BOARD_FAILED_RESTORED_SAFE_GROUND'end
    root.Anchored=false;return 'BOARD_OWNED_BOAT'
   end
   local target=require(R.shared.modules.Onboarding).ROSLIT_FALLBACK
   local delta=Vector3.new(target.X-seat.Position.X,0,target.Z-seat.Position.Z)
   if delta.Magnitude<80 then return 'WAIT_SERVER_ROSLIT_CONFIRM'end
   local direction=delta.Unit;local dot=seat.CFrame.LookVector:Dot(direction)
   local cross=seat.CFrame.LookVector:Cross(direction).Y
   -- Native driving input, bounded and always released, including Stop/error.
   local key=cross>0 and Enum.KeyCode.A or Enum.KeyCode.D
   local pressed={Enum.KeyCode.W};if dot<.98 then table.insert(pressed,key)end
   local driven,why=pcall(function()
    for _,k in ipairs(pressed)do VIM:SendKeyEvent(true,k,false,game)end
    local untilTime=os.clock()+.8
    while alive and C.Enabled and os.clock()<untilTime do task.wait(.05)end
   end)
   for _,k in ipairs(pressed)do pcall(function()VIM:SendKeyEvent(false,k,false,game)end)end
   if not driven then error(why)end
   tutorialNext=os.clock()+.1;return 'SAILING_NATIVE_INPUT'
  end
 end)
 bot.AutomationBusy=false
 status.LastResult=tostring(result);status.LastError=not ok and tostring(result)or nil
 -- A successful request is not a completed step: reread replicated state next tick.
 return true
end




C.AutoDailyReward=true
S.DailyReward={State='WAIT_SERVER_OFFER',Attempts=0,Confirmed=0}
do
 local nextAttempt=0
 local function dailyTick()
  if not alive or not C.Enabled or not C.AutoDailyReward or bot:IsTaskLocked() or machine.EnchantPending or os.clock()<nextAttempt then return end
  local screen=gui:FindFirstChild('DailyRewards')
  local st=safeStats();local streak=st and st:FindFirstChild('dailystreak')
  if not screen or not screen.Enabled or not streak then return end
  local frame=screen:FindFirstChild('Frame');if not frame then return end
  local index=streak.Value%7
  local days=frame:FindFirstChild('Day0-5');days=days and days:FindFirstChild('Container')
  local day=index==6 and frame:FindFirstChild('Day6')or days and days:FindFirstChild('Day'..index)
  local claim=day and day:FindFirstChild('Claim')
  if not claim or not claim:IsA('GuiButton')or not visible(claim)then return end
  nextAttempt=os.clock()+30
  local before=streak.Value
  S.DailyReward.Attempts+=1;S.DailyReward.State='CLAIM_REQUESTED'
  S.DailyReward.BeforeStreak=before
  -- Exactly the offered day's native button; no local date reset or reward flags.
  if not safeFireSignal(claim.Activated)then Net:RemoteEvent('DailyReward/Claim',-1):FireServer()end
  task.spawn(function()
   local stop=os.clock()+8
   repeat
    if streak.Value~=before then
     S.DailyReward.State='SERVER_CONFIRMED';S.DailyReward.AfterStreak=streak.Value
     S.DailyReward.Confirmed+=1;return
    end
    task.wait(.2)
   until not alive or os.clock()>=stop
   S.DailyReward.State='REQUEST_UNCONFIRMED'
  end)
 end
 connect(Net:RemoteEvent('DailyReward/Show',-1).OnClientEvent,function()
  task.delay(.5,function()pcall(dailyTick)end)
 end)
 task.spawn(function()
  while alive do
   local ok,err=pcall(dailyTick)
   if not ok then S.DailyReward.LastError=tostring(err)end
   task.wait(10)
  end
 end)
end

C.DisableAFKStatus=true
do
 local disabled={}
 local function disableNativeAFK()
  if not C.DisableAFKStatus then return end
  local count=0
  if type(getconnections)=='function' then
   for _,connection in ipairs(getconnections(UIS.WindowFocusReleased))do
    local fn=connection.Function
    local ok,scope=pcall(function()return fn and getfenv(fn)end)
    local owner=ok and scope and scope.script
    local source=fn and debug.info(fn,'s')or ''
    if ((typeof(owner)=='Instance'and owner.Name=='CL_Rework')or source=='ReplicatedStorage.client.legacy.StarterPlayerScripts.client')and connection.Enabled then
     connection:Disable();table.insert(disabled,connection);count+=1
    end
   end
  end
  local event=R:FindFirstChild('events')and R.events:FindFirstChild('afk')
  if event and event:IsA('RemoteEvent')then event:FireServer(false)end
  S.AFKStatus={NativeFocusHandlersDisabled=#disabled,LastDisabled=count,ClearRequested=event~=nil}
 end
 task.defer(disableNativeAFK)
 connect(player.CharacterAdded,function()task.delay(2,disableNativeAFK)end)
 bot:OnStop(function()
  for _,connection in ipairs(disabled)do pcall(function()connection:Enable()end)end
 end)
end

C.AutoCloseStarterPack=true
S.StarterPackPopup={Closed=0}
do
 local watched=setmetatable({}, {__mode='k'})
 local function closeStarter(panel)
  if not alive or not C.Enabled or not C.AutoCloseStarterPack or bot:IsTaskLocked() or machine.EnchantPending or not panel.Visible then return end
  local button=panel:FindFirstChild('Close')
  if not button or not button:IsA('GuiButton')then return end
  if not safeFireSignal(button.Activated)then return end
  if not panel.Visible then S.StarterPackPopup.Closed+=1;S.StarterPackPopup.LastResult='NATIVE_CLOSE_CONFIRMED'end
 end
 task.spawn(function()
  while alive do
   local hud=gui:FindFirstChild('hud');local safe=hud and hud:FindFirstChild('safezone')
   local panel=safe and safe:FindFirstChild('starterpack')
   if panel and panel:IsA('GuiObject')then
    if not watched[panel]then
     watched[panel]=true
     connect(panel:GetPropertyChangedSignal('Visible'),function()task.defer(function()pcall(closeStarter,panel)end)end)
    end
    local ok,err=pcall(closeStarter,panel)
    if not ok then S.StarterPackPopup.LastError=tostring(err)end
   end
   task.wait(8)
  end
 end)
end

 C.AutoBait=true
do
 local BaitLibrary=require(R.shared.modules.library.bait)
 local Zones=require(R.shared.modules.library.fish.zones)
 local poolCache={}
 local function getPoolWeights(poolName)
  if not poolName then return{},0 end
  local cached=poolCache[poolName]
  if cached then return cached.preferred,cached.total end
  local pool=Zones[poolName]and Zones[poolName].Pool or{}
  local preferred,total={},0
  for _,name in ipairs(pool)do
   local fish=Fish[name]
   if fish and(fish.Chance or 0)>0 and not fish.IsCrate and not fish.RelicGroup then
    local weight=fish.Chance;total+=weight
    if fish.FavouriteBait then preferred[fish.FavouriteBait]=(preferred[fish.FavouriteBait]or 0)+weight end
   end
  end
  poolCache[poolName]={preferred=preferred,total=total}
  return preferred,total
 end
 local function choose(rows,preferred,total)
  local best,score,speed
  for _,row in ipairs(rows)do
   if row.Quantity>0 then
    local value=(row.Luck or 0)+(row.PreferredLuck or 0)*((preferred[row.Name]or 0)/math.max(total,1))
    local lure=row.Lure or 0
    if not best or value>score or value==score and(lure>speed or lure==speed and row.Name<best.Name)then
     best,score,speed=row,value,lure
    end
   end
  end
  return best,score
 end
 bot.ChooseBait=choose
 S.AutoBait={State='WAITING',Requests=0}
 local lastRequest=0
 local function detectDynamicZone()
  -- V2-08: Ignore S.ActiveFarmZone when in FreeFarmMode so AutoBait detects the real current zone.
  if not C.FreeFarmMode and S.ActiveFarmZone then return S.ActiveFarmZone end
  local tool=getRod();local vals=tool and tool:FindFirstChild('values')
  local bz=vals and vals:FindFirstChild('bobberzone_object')
  if bz and bz.Value and bz.Value.Name then return bz.Value.Name end
  local _,root=charParts()
  local pz=workspace:FindFirstChild('zones')and workspace.zones:FindFirstChild('player')
  if root and pz then
   for _,part in ipairs(pz:GetChildren())do
    if part:IsA('BasePart')then
     local p=part.CFrame:PointToObjectSpace(root.Position);local half=part.Size/2
     if math.abs(p.X)<=half.X and math.abs(p.Y)<=half.Y and math.abs(p.Z)<=half.Z then return part.Name end
    end
   end
  end
  return nil
 end
 function bot:SelectBestBait()
  if not alive or not C.Enabled or not C.AutoBait or bot:IsTaskLocked() or machine.EnchantPending then return end
  if not C.FreeFarmMode and S.Tutorial and S.Tutorial.State~='DONE'then return end
  local st=safeStats()
  local bait=st and st:FindFirstChild('bait');if not bait then return end
  -- DEEP-08: Detect dynamic zone in Free Farm mode when S.ActiveFarmZone is nil.
  local activeZone=detectDynamicZone()
  local poolName=activeZone=='Desolate Pocket'and'Desolate Deep'or activeZone
  local preferred,total=getPoolWeights(poolName)
  local rows={}
  for _,v in ipairs(bait:GetChildren())do
   if v:IsA('ValueBase')and v.Name:sub(1,5)=='bait_'and type(v.Value)=='number'and v.Value>0 then
    local rawName=v.Name:sub(6)
    local spaced=rawName:gsub('_',' ')
    local name=BaitLibrary[rawName]and rawName or(BaitLibrary[spaced]and spaced or rawName)
    local lib=BaitLibrary[name]or{Luck=0,PreferredLuck=0,Lure=0}
    table.insert(rows,{Name=name,Quantity=v.Value,Luck=lib.Luck or 0,PreferredLuck=lib.PreferredLuck or 0,Lure=lib.Lure or 0})
   end
  end
  local best,score=choose(rows,preferred,total)
  if C.PreferredFarmBait then for _,row in ipairs(rows)do if row.Name==C.PreferredFarmBait and row.Quantity>0 then best=row;score=nil;break end end end
  local status=S.AutoBait;status.Pool=poolName;status.Equipped=bait.Value
  if not best then status.State='NO_OWNED_BAIT';return end
  status.Selected=best.Name;status.Score=score
  status.Note='Heuristic library-weight match, not measured catch odds'
  if bait.Value==best.Name then status.State='EQUIP_CONFIRMED';return end
  local curQty=baitQuantity(bait.Value)
  local cooldown=curQty<=0 and 1.5 or 4
  if os.clock()-lastRequest<cooldown then return end
  lastRequest=os.clock();status.Requests+=1;status.State='EQUIP_REQUESTED'
  Net:RemoteEvent('Bait/Equip',-1):FireServer(best.Name)
 end
 task.spawn(function()
  while alive do
   local ok,err=pcall(function()bot:SelectBestBait()end)
   if not ok then S.AutoBait.LastError=tostring(err)end
   task.wait(2)
  end
 end)
end

C.AutoOpenCrates=true
C.AutoOpenBaitCrate=true
C.AutoOpenAllCrates=true
S.BaitCrates={Opened=0,Attempts=0,State='WAITING',CurrentCrate=''}
bot.CrateOpenPendingUntil=0
do
 local retryAt,crateBackoff=0,{}
 bot:OnStop(function()bot.CrateOpenPendingUntil=0 end)
 local function cratesEnabled()
  return C.AutoOpenCrates~=false and(C.AutoOpenBaitCrate or C.AutoOpenAllCrates)
 end
 local function isOpenableCrate(item)
  if not item or not item.name or not cratesEnabled()then return false end
  local sub=item.sub
  -- BUG-06: Never auto-open favourited, Shiny, Sparkling, or Mutated crates/geodes!
  if sub and(sub.Favourited or sub.Shiny or sub.Sparkling or(sub.Mutation~=nil and sub.Mutation~=''))then return false end
  if CFG.QUEST_ITEMS[item.name]then return false end
  if item.name=='Bait Crate'then return C.AutoOpenBaitCrate end
  if not C.AutoOpenAllCrates then return false end
  local f=Fish[item.name]
  if f and f.RelicGroup then return false end
  if f and f.IsCrate then return true end
  return item.name:find('Crate',1,true)~=nil or item.name:find('Geode',1,true)~=nil or item.name:find('Barrel',1,true)~=nil
 end
 -- Always prefer MAX / Open All buttons (or set amount TextBox to max stack) before confirming!
 local function confirmCratePromptMax(targetName,stackQty,lastClickRef)
  local now=os.clock()
  if now-(lastClickRef[1]or 0)<0.22 then return false end
  local targetLow=tostring(targetName or''):lower()
  local fired=false
  -- 1. Check any visible crate batch / max prompt in PlayerGui (over.prompt, PromptConfirmation, CrateOpen, etc.)
  local containers={}
  local over=gui:FindFirstChild('over');local overPrompt=over and over:FindFirstChild('prompt')
  if overPrompt and visible(overPrompt)then containers[#containers+1]=overPrompt end
  local pc=gui:FindFirstChild('PromptConfirmation');local pcFrame=pc and pc:FindFirstChild('Frame')
  if pcFrame and visible(pcFrame)then containers[#containers+1]=pcFrame end
  for _,sc in ipairs(gui:GetChildren())do
   if sc:IsA('ScreenGui')and sc.Enabled then
    local n=sc.Name:lower()
    if n:find('crate',1,true)or n:find('geode',1,true)or n:find('open',1,true)then containers[#containers+1]=sc end
   end
  end
  for _,panel in ipairs(containers)do
   -- Guard against any Robux / Gamepass dialog inside this panel
   local hasRobux,contextOk=false,false
   for _,d in ipairs(panel:GetDescendants())do
    if d:IsA('TextLabel')or d:IsA('TextButton')then
     local raw=tostring(d.Text or'');local low=raw:lower()
     if low:find('robux',1,true)or low:find('r$',1,true)or raw:find('R$',1,true)or low:find('gamepass',1,true)then hasRobux=true;break end
     if(targetLow~=''and low:find(targetLow,1,true))or((low:find('open',1,true)or low:find('mở',1,true))and(low:find('crate',1,true)or low:find('geode',1,true)or low:find('barrel',1,true)or low:find('hòm',1,true)))then
      contextOk=true
     end
    end
   end
   if not hasRobux and contextOk then
    -- Fill any amount/quantity TextBox with full stackQty
    for _,d in ipairs(panel:GetDescendants())do
     if d:IsA('TextBox')and visible(d)then
      local n=d.Name:lower()
      if n:find('amount',1,true)or n:find('qty',1,true)or n:find('count',1,true)or n:find('num',1,true)or n:find('input',1,true)then
       pcall(function()d.Text=tostring(math.max(1,tonumber(stackQty)or 1))end)
      end
     end
    end
    local maxBtn,openAllBtn,confirmBtn=nil,nil,nil
    for _,d in ipairs(panel:GetDescendants())do
     if d:IsA('GuiButton')and visible(d)then
      local raw=(d:IsA('TextButton')and d.Text)or(d:FindFirstChildWhichIsA('TextLabel')and d:FindFirstChildWhichIsA('TextLabel').Text)or d.Name
      local low=tostring(raw or''):lower()
      local nLow=d.Name:lower()
      local isCancel=low:find('cancel',1,true)or low:find('close',1,true)or low:find('hủy',1,true)or low=='no'or low=='không'or nLow:find('cancel',1,true)or nLow:find('close',1,true)
      if not isCancel then
       if low=='max'or low:find('open max',1,true)or nLow:find('max',1,true)then maxBtn=d
       elseif low:find('open all',1,true)or low:find('all',1,true)or low:find('mở hết',1,true)or low:find('tất cả',1,true)or nLow:find('openall',1,true)or nLow:find('all',1,true)then openAllBtn=d
       elseif nLow=='confirm'or low:find('open',1,true)or low:find('confirm',1,true)or low:find('mở',1,true)or low:find('xác nhận',1,true)then confirmBtn=confirmBtn or d end
      end
     end
    end
    if maxBtn then safeFireSignal(maxBtn.Activated);safeFireSignal(maxBtn.MouseButton1Click);task.wait(0.05)end
    local targetBtn=openAllBtn or confirmBtn
    if targetBtn then
     lastClickRef[1]=now
     local a=safeFireSignal(targetBtn.Activated)
     local b=safeFireSignal(targetBtn.MouseButton1Click)
     fired=fired or a or b
    end
   end
  end
  return fired
 end
 local function findNextCrate()
  local now=os.clock()
  local fallbackId,fallbackItem
  for id,item in pairs(inventory())do
   if(crateBackoff[id]or 0)<=now and isOpenableCrate(item)then
    if item.name=='Bait Crate'then return id,item end
    if not fallbackId then fallbackId,fallbackItem=id,item end
   end
  end
  return fallbackId,fallbackItem
 end
 function bot:OpenBaitCrateTick()
  if not alive or not C.Enabled or not cratesEnabled()or bot:IsTaskLocked()or machine.EnchantPending or os.clock()<retryAt then return false end
  if not C.FreeFarmMode and C.AutoTutorial then
   local o=onboarding()
   if type(o)~='table'or o.Done~=true then return false end
  end
  local id,item=findNextCrate()
  if not id then bot.CrateOpenPendingUntil=0;S.BaitCrates.State='NO_CRATE';S.BaitCrates.CurrentCrate='';return false end
  local tool=getRod();local values=tool and tool:FindFirstChild('values');local rs=values and values:FindFirstChild('state')
  if Reel.ActiveReel or(tool and tool.Parent==player.Character and rs and rs.Value>=RodState.Casting and rs.Value<RodState.CatchFinished)then
   bot.CrateOpenPendingUntil=os.clock()+5
   return false
  end
  if not bot:AcquireTaskLock('CRATE')then return false end
  local oldCast=C.AutoCast;C.AutoCast=false;release()
  local st0=safeStats()
  local prevRod=(currentRod and currentRod.Name)or(st0 and st0.rod.Value)or nil
  local status=S.BaitCrates;status.State='OPENING_BATCH';status.CurrentCrate=item.name
  local started=os.clock();local openedBefore=status.Opened
  local ok,result=pcall(function()
   local elevate=setthreadidentity or setidentity;if type(elevate)=='function'then elevate(8)end
   while alive and C.Enabled and cratesEnabled()and id and os.clock()-started<60 do
    status.CurrentCrate=item.name
    local wasHeld=held(id)~=nil
    if not wasHeld then
     if not equipItem(id)then crateBackoff[id]=os.clock()+60;break end
     task.wait(0.10)
    end
    local misses=0
    local lastPromptClick={0}
    while alive and C.Enabled and cratesEnabled()and os.clock()-started<60 do
     local current=inventory()[id];local before=current and(current.sub and current.sub.Stack or 1)or 0
     if before<=0 then break end
     local heldNow=held(id)
     if not heldNow then
      if not equipItem(id)then crateBackoff[id]=os.clock()+60;misses=3;break end
      task.wait(0.10)
      heldNow=held(id)
     end
     local targetName=item.name
     -- Rapid MAX burst: fire up to min(before, 20) instant open pulses + Max/Open All UI confirm!
     local burst=math.min(before,20)
     local x,y=mousePoint()
     for i=1,burst do
      if not alive or not C.Enabled or not cratesEnabled()then break end
      local curNow=inventory()[id];local qtyNow=curNow and(curNow.sub and curNow.sub.Stack or 1)or 0
      if qtyNow<=0 then break end
      status.Attempts+=1
      if heldNow then pcall(function()heldNow:Activate()end)end
      VIM:SendMouseButtonEvent(x,y,0,true,game,0)
      task.wait(0.02)
      VIM:SendMouseButtonEvent(x,y,0,false,game,0)
      if confirmCratePromptMax(targetName,qtyNow,lastPromptClick)then break end
      task.wait(0.03)
     end
     local consumed=waiting(2.0,function()
      local v=inventory()[id];local qty=v and(v.sub and v.sub.Stack or 1)or 0
      confirmCratePromptMax(targetName,qty,lastPromptClick)
      if qty<before then status.Opened+=before-qty;return true end
     end)
     if consumed then misses=0 else misses+=1;if misses>=3 then crateBackoff[id]=os.clock()+90;break end end
    end
    id,item=findNextCrate()
   end
   return status.Opened>openedBefore
  end)
  -- V2-05: In FreeFarmMode restore the exact rod the user was holding instead of overriding with FixedRoute.best().
  pcall(function()Actions.EquipRod(C.FreeFarmMode and prevRod or nil)end)
  bot:ReleaseTaskLock('CRATE');bot.CrateOpenPendingUntil=0
  C.AutoCast=oldCast and alive and C.Enabled and not machine.EnchantPending and(S.ActiveFarmZone~=nil or C.FreeFarmMode)
  pcall(function()bot:SelectBestBait()end)
  status.CurrentCrate=''
  status.LastBatchSeconds=os.clock()-started;status.LastBatchOpened=status.Opened-openedBefore
  if ok and result then status.State='BATCH_CONFIRMED';retryAt=0
  else status.State='OPEN_UNCONFIRMED';status.LastError=not ok and tostring(result)or nil;retryAt=os.clock()+2 end
  return true
 end
end

C.HideFishingUI=true
C.HideFishingAnimations=true
C.MuteAllLocalAnimations=true
S.FishingVisuals={Hidden=0,AnimationTracksMuted=0}
;(function()
 local changed=setmetatable({}, {__mode='k'})
 local hookedScreens=setmetatable({}, {__mode='k'})
 local hookedAnims=setmetatable({}, {__mode='k'})
 local function setVisual(object,key,value)
  -- BUG-09: Always store original shakeui/reel transparency independently of FPSBoostKeepRestore!
  local original=changed[object]
  if not original then original={};changed[object]=original end
  if original[key]==nil then original[key]=object[key]end
  if object[key]~=value then object[key]=value end
 end
 local function hideVisual(object)
  if not alive or not C.Enabled or not C.HideFishingUI then return end
  if object:IsA('GuiObject')then setVisual(object,'BackgroundTransparency',1)end
  if object:IsA('CanvasGroup')then setVisual(object,'GroupTransparency',1)end
  if object:IsA('TextLabel')or object:IsA('TextButton')or object:IsA('TextBox')then
   setVisual(object,'TextTransparency',1);setVisual(object,'TextStrokeTransparency',1)
  end
  if object:IsA('ImageLabel')or object:IsA('ImageButton')then setVisual(object,'ImageTransparency',1)end
  if object:IsA('UIStroke')then setVisual(object,'Transparency',1)end
 end
 local function watchScreen(screen)
  if not screen or hookedScreens[screen]or(screen.Name~='shakeui'and screen.Name~='reel')then return end
  hookedScreens[screen]=true
  for _,object in ipairs(screen:GetDescendants())do pcall(hideVisual,object)end
  connect(screen.DescendantAdded,function(object)pcall(hideVisual,object)end)
  S.FishingVisuals.Hidden=(S.FishingVisuals.Hidden or 0)+1
 end
 for _,name in ipairs({'shakeui','reel'})do watchScreen(gui:FindFirstChild(name))end
 connect(gui.ChildAdded,watchScreen)
 local animRoot=R.resources and R.resources:FindFirstChild('animations')
 local animFolder=animRoot and animRoot:FindFirstChild('fishing')
 local function applyMute(t)
  -- Ultra-Headless: Mute LocalPlayer tracks via AdjustWeight(0,0) ONLY (never Stop(0) so rod callbacks stay intact).
  pcall(t.AdjustWeight,t,0,0)
  task.defer(function()
   if alive and t.IsPlaying then pcall(t.AdjustWeight,t,0,0)end
  end)
  S.FishingVisuals.AnimationTracksMuted+=1
 end
 local function isFishingTrack(track)
  local animation=track.Animation
  if animation then
   if animFolder and animation:IsDescendantOf(animFolder)then return true end
   if animRoot and animation:IsDescendantOf(animRoot)then return true end
  end
  local low=(track.Name or''):lower()
  return low:find('fish',1,true)~=nil or low:find('cast',1,true)~=nil or low:find('reel',1,true)~=nil
   or low:find('shake',1,true)~=nil or low:find('rod',1,true)~=nil or low:find('catch',1,true)~=nil
   or low:find('hold',1,true)~=nil or low:find('bobber',1,true)~=nil or low:find('lure',1,true)~=nil
 end
 local function muteTrack(track)
  if not alive or not track then return end
  if C.MuteAllLocalAnimations then applyMute(track);return end
  if not C.HideFishingAnimations then return end
  if isFishingTrack(track)then applyMute(track)end
 end
 local function attachLocalAnimator(anim)
  if not alive or not anim or hookedAnims[anim]then return end
  if not(anim:IsA('Animator')or anim:IsA('AnimationController'))then return end
  hookedAnims[anim]=true
  pcall(function()
   for _,track in ipairs(anim:GetPlayingAnimationTracks())do muteTrack(track)end
  end)
  connect(anim.AnimationPlayed,muteTrack,'PerCharacter')
 end
 local function hookCharacterAnim(ch)
  if not ch then return end
  task.spawn(function()
   local h=ch:WaitForChild('Humanoid',5)
   local animator=h and h:WaitForChild('Animator',5)
   if not alive then return end
   if animator then attachLocalAnimator(animator)end
   for _,d in ipairs(ch:GetDescendants())do
    if d:IsA('Animator')or d:IsA('AnimationController')then attachLocalAnimator(d)end
   end
   connect(ch.DescendantAdded,attachLocalAnimator,'PerCharacter')
  end)
 end
 hookCharacterAnim(player.Character)
 connect(player.CharacterAdded,hookCharacterAnim)
 bot:OnStop(function()
  for object,properties in pairs(changed)do
   for key,value in pairs(properties)do pcall(function()object[key]=value end)end
  end
 end)
end)()

-- Server-reported inventory full is separate from our emergency stack threshold.
S.InventoryCapacity={State='SERVER_LIMIT_UNKNOWN'}
automation.InventoryFullObserved=false
do
 local function observeFull(message)
  if type(message)~='string'then return end
  local text=message:lower():gsub('<[^>]->','')
  local inventoryWord=text:find('inventory',1,true)or text:find('backpack',1,true)
   or text:find('kho đồ',1,true)or text:find('túi đồ',1,true)or text:find('balo',1,true)or text:find('hành trang',1,true)
  local full=text:find('full',1,true)or text:find('capacity reached',1,true)
   or text:find('đã đầy',1,true)or text:find('quá tải',1,true)
  local negated=text:find('not full',1,true)or text:find('chưa đầy',1,true)or text:find('không đầy',1,true)
  if inventoryWord and full and not negated then
   automation.InventoryFullObserved=true
   S.InventoryCapacity={State='SERVER_FULL_MESSAGE',Message=message}
  end
 end
 for _,name in ipairs({'anno_thought','anno_thought_big','notification'})do
  local event=R.events:FindFirstChild(name)
  if event and event:IsA('RemoteEvent')then connect(event.OnClientEvent,function(...)
   for _,v in ipairs({...})do observeFull(v)end
  end)end
 end
end

C.AutoBuyGoldenShrimp=false
C.PreferredFarmBait=nil
CFG.EnchantRefillRelics=50
local function farmBoostActive()
 local world=R.world
 local function value(name,fallback)local v=world:FindFirstChild(name);return v and tonumber(v.Value)or fallback end
 local xp=math.max(value('xp_Server',1),value('multiple_XP',1))
 local luck=math.max(value('luck_ServerSide',1),value('luck_Server',1))
 local active=xp>1 or luck>=2000
 S.FarmBoost={XP=xp,Luck=luck,Active=active,ShoppingDeferred=active}
 return active
end
function Actions.BuyGoldenShrimp()
 return true,'BAIT_SHOP_REMOVED'
end
;(function()
-- FPS_POLICY_BEGIN
local FpsPolicy={}
function FpsPolicy.action(class,isPart,isLight,isPostEffect,isSoundEffect)
 if isPart then return'WHITE_PART'end
 if isLight or isPostEffect or isSoundEffect or class=='ParticleEmitter'or class=='Trail'or class=='Beam'or class=='Fire'or class=='Smoke'or class=='Sparkles'or class=='Highlight'then return'DISABLE'end
 if class=='Decal'or class=='Texture'then return'CLEAR_TEXTURE'end
 if class=='SpecialMesh'then return'CLEAR_MESH_TEXTURE'end
 if class=='SurfaceAppearance'or class=='WrapLayer'then return'DETACH_SURFACE'end
 if class=='Atmosphere'then return'CLEAR_ATMOSPHERE'end
 if class=='Clouds'then return'CLEAR_CLOUDS'end
 if class=='Sky'then return'CLEAR_SKY'end
 if class=='Shirt'or class=='Pants'or class=='ShirtGraphic'then return'CLEAR_CLOTHES'end
 if class=='Sound'then return'MUTE_SOUND'end
 if class=='SoundGroup'then return'MUTE_SOUND_GROUP'end
 if class=='Explosion'then return'DISABLE_EXPLOSION'end
 if class=='ForceField'then return'DISABLE_VISUAL'end
 if class=='BillboardGui'or class=='SurfaceGui'then return'DISABLE_WORLD_GUI'end
 return'KEEP'
end
-- FPS_POLICY_END
C.FPSBoost=true;C.CleanWhite=true;C.FPSBoostKeepRestore=false
C.Disable3DRendering=true;C.MuteGameSounds=true;C.SimplifyOtherPlayers=true
C.UltraBlockyMode=true;C.MuteWorldAnimations=true
C.FPSCap=30
local Lighting=game:GetService('Lighting')
local SoundService=game:GetService('SoundService')
local terrain=workspace.Terrain
local boost={Original=setmetatable({},{__mode='k'}),Detached={},Queue={},Head=1,Stopped=false,Changed=0,Applied=0,Errors=0,WorldAnimsMuted=0}
bot.FPSBoost=boost;bot.FpsPolicy=FpsPolicy
S.FPSBoost={State='APPLYING',Mode='ULTRA_HEADLESS_BLOCKY',Changed=0,Headless3D=true,FPSCap=C.FPSCap,Preserves='geometry/collision/query/NPC/prompts/power-UI/fishing-water'}

function bot:SetFPSCap(cap)
 C.FPSCap=cap
 S.FPSBoost.FPSCap=cap
 if type(setfpscap)=='function'then pcall(setfpscap,cap or 0)end
end
function bot:SetHeadless(enabled)
 C.Disable3DRendering=enabled==true
 S.FPSBoost.Headless3D=C.Disable3DRendering
 pcall(function()RunService:Set3dRenderingEnabled(not C.Disable3DRendering)end)
 if bot.OnHeadlessChanged then pcall(bot.OnHeadlessChanged,C.Disable3DRendering)end
end
bot:SetFPSCap(C.FPSCap)
bot:SetHeadless(C.Disable3DRendering)

local white=Color3.fromRGB(235,235,235)
local function set(obj,key,value)
 local ok,old=pcall(function()return obj[key]end)
 if not ok or old==value then return end
 if C.FPSBoostKeepRestore then
  local row=boost.Original[obj]
  if not row then row={};boost.Original[obj]=row end
  if row[key]==nil then row[key]=old end
 end
 if pcall(function()obj[key]=value end)then boost.Changed+=1 else boost.Errors+=1 end
end
local wsZones,wsActive,wsNpcs,wsInter=nil,nil,nil,nil
local function refreshProtectedCache()
 wsZones=workspace:FindFirstChild('zones')
 wsActive=workspace:FindFirstChild('active')
 local world=workspace:FindFirstChild('world')
 wsNpcs=world and world:FindFirstChild('npcs')or nil
 wsInter=world and world:FindFirstChild('interactables')or nil
end
refreshProtectedCache()
local function isProtectedObject(obj)
 local ch=player.Character
 if ch and obj:IsDescendantOf(ch)then return true end
 if obj:FindFirstAncestorOfClass('Tool')then return true end
 if wsZones and obj:IsDescendantOf(wsZones)then return true end
 if wsActive and obj:IsDescendantOf(wsActive)then return true end
 if wsNpcs and obj:IsDescendantOf(wsNpcs)then return true end
 if wsInter and obj:IsDescendantOf(wsInter)then return true end
 -- BUG-3C: Use non-recursive FindFirstChildWhichIsA('ProximityPrompt') to avoid O(N^2) scans across tens of thousands of BaseParts.
 if obj:FindFirstChildWhichIsA('ProximityPrompt')or obj:IsA('Seat')or obj:IsA('VehicleSeat')then return true end
 return false
end
function boost:ApplyOne(obj)
 if self.Stopped or not C.FPSBoost or not obj or not obj.Parent then return end
 local class=obj.ClassName
 local action=FpsPolicy.action(class,obj:IsA('BasePart'),obj:IsA('Light'),obj:IsA('PostEffect'),obj:IsA('SoundEffect'))
 if action=='WHITE_PART'then
  -- Preserve Enum.Material.Water on water parts and skip invisible zone triggers!
  set(obj,'CastShadow',false);set(obj,'Reflectance',0)
  if obj.Material~=Enum.Material.Water then
   if C.UltraBlockyMode and not obj.CanCollide and not obj.CanTouch and not isProtectedObject(obj)then
    set(obj,'Transparency',1)
   elseif obj.Transparency<.99 then
    set(obj,'Material',Enum.Material.SmoothPlastic)
    if C.CleanWhite then set(obj,'Color',white)end
   end
  end
  if obj:IsA('MeshPart')then
   set(obj,'TextureID','')
   if C.UltraBlockyMode then set(obj,'RenderFidelity',Enum.RenderFidelity.Performance)end
  elseif obj:IsA('UnionOperation')or obj:IsA('PartOperation')then
   if C.UltraBlockyMode then set(obj,'RenderFidelity',Enum.RenderFidelity.Performance)end
  end
 elseif action=='DISABLE'then
  set(obj,'Enabled',false)
  if class=='ParticleEmitter'then
   set(obj,'Rate',0)
   set(obj,'Lifetime',NumberRange.new(0))
   pcall(function()obj:Clear()end)
  elseif class=='Trail'then
   set(obj,'Lifetime',0)
  elseif class=='Beam'then
   set(obj,'Segments',1)
  end
 elseif action=='CLEAR_TEXTURE'then set(obj,'Texture','');set(obj,'Transparency',1)
 elseif action=='CLEAR_MESH_TEXTURE'then
  set(obj,'TextureId','')
  if C.CleanWhite then set(obj,'VertexColor',Vector3.one)end
  if C.UltraBlockyMode and not isProtectedObject(obj)then
   set(obj,'MeshType',Enum.MeshType.Brick)
   set(obj,'MeshId','')
  end
 elseif action=='DETACH_SURFACE'then
  if obj.Parent then
   if C.FPSBoostKeepRestore then
    if not self.Detached[obj]then self.Detached[obj]=obj.Parent;obj.Parent=nil;self.Changed+=1 end
   else
    if pcall(function()obj:Destroy()end)then self.Changed+=1 end
   end
  end
 elseif action=='CLEAR_ATMOSPHERE'then set(obj,'Density',0);set(obj,'Haze',0);set(obj,'Glare',0)
 elseif action=='CLEAR_CLOUDS'then set(obj,'Cover',0);set(obj,'Density',0)
 elseif action=='CLEAR_SKY'then
  set(obj,'StarCount',0);set(obj,'CelestialBodiesShown',false)
  for _,key in ipairs({'SkyboxBk','SkyboxDn','SkyboxFt','SkyboxLf','SkyboxRt','SkyboxUp','SunTextureId','MoonTextureId'})do set(obj,key,'')end
 elseif action=='CLEAR_CLOTHES'then
  set(obj,obj:IsA('Shirt')and'ShirtTemplate'or(obj:IsA('Pants')and'PantsTemplate'or'Graphic'),'')
 elseif action=='MUTE_SOUND'or action=='MUTE_SOUND_GROUP'then
  if C.MuteGameSounds then set(obj,'Volume',0)end
 elseif action=='DISABLE_EXPLOSION'or action=='DISABLE_VISUAL'then
  set(obj,'Visible',false)
 elseif action=='DISABLE_WORLD_GUI'then
  if C.UltraBlockyMode then
   local n=obj.Name:lower()
   local ch=player.Character
   local keep=(n=='power'or n=='thunderpower'or(ch and obj:IsDescendantOf(ch))or obj:FindFirstChildWhichIsA('GuiButton',true)~=nil)
   if not keep then set(obj,'Enabled',false)end
  end
 end
 self.Applied+=1
end
local function flatLighting()
 set(Lighting,'GlobalShadows',false);set(Lighting,'ShadowSoftness',0);set(Lighting,'Brightness',1);set(Lighting,'Ambient',white);set(Lighting,'OutdoorAmbient',white)
 set(Lighting,'FogStart',0);set(Lighting,'FogEnd',1000000000);set(Lighting,'FogColor',white)
 set(Lighting,'EnvironmentDiffuseScale',0);set(Lighting,'EnvironmentSpecularScale',0)
 set(terrain,'Decoration',false);set(terrain,'WaterWaveSize',0);set(terrain,'WaterWaveSpeed',0);set(terrain,'WaterReflectance',0);set(terrain,'WaterTransparency',1)
 if type(sethiddenproperty)=='function'then
  pcall(sethiddenproperty,Lighting,'Technology',Enum.Technology.Compatibility)
  pcall(sethiddenproperty,terrain,'Decoration',false)
 end
 if C.MuteGameSounds then
  set(SoundService,'AmbientReverb',Enum.ReverbType.NoReverb)
  set(SoundService,'DopplerScale',0)
  set(SoundService,'RolloffScale',0)
 end
end
boost.TerrainColors={}
for _,material in ipairs(Enum.Material:GetEnumItems())do
 if material~=Enum.Material.Water and material~=Enum.Material.Air then
  if C.FPSBoostKeepRestore then
   local ok,color=pcall(function()return terrain:GetMaterialColor(material)end)
   if ok then boost.TerrainColors[material]=color end
  end
  pcall(function()terrain:SetMaterialColor(material,white)end)
 end
end
local qualityOK,quality=pcall(function()return settings().Rendering.QualityLevel end)
if qualityOK then boost.Quality=quality;pcall(function()settings().Rendering.QualityLevel=Enum.QualityLevel.Level01 end)end
pcall(function()settings().Rendering.MeshPartDetailLevel=Enum.MeshPartDetailLevel.Level01 end)
pcall(function()game:GetService('MaterialService').Use2022Materials=false end)
if C.MuteGameSounds then
 local okVol,oldVol=pcall(function()return UserSettings():GetService('UserGameSettings').MasterVolume end)
 if okVol and type(oldVol)=='number'then
  boost.MasterVolume=oldVol
  pcall(function()UserSettings():GetService('UserGameSettings').MasterVolume=0 end)
 end
end
flatLighting()

-- Mute 100% of world Animator & AnimationController (NPCs, fish/creatures, other players) with leak-free cleanup!
local worldAnimConns={}
local function unhookWorldAnim(anim)
 local rec=worldAnimConns[anim]
 if not rec then return end
 if rec.played then pcall(function()rec.played:Disconnect()end)end
 if rec.anc then pcall(function()rec.anc:Disconnect()end)end
 worldAnimConns[anim]=nil
end
local function hookWorldAnimator(obj)
 if boost.Stopped or not C.MuteWorldAnimations or not obj or worldAnimConns[obj]then return end
 if not(obj:IsA('Animator')or obj:IsA('AnimationController'))then return end
 local ch=player.Character
 if ch and obj:IsDescendantOf(ch)then return end
 local mdl=obj:FindFirstAncestorOfClass('Model')
 if mdl and Players:GetPlayerFromCharacter(mdl)==player then return end
 local function stopTrack(t)
  if C.MuteWorldAnimations and not boost.Stopped then
   pcall(function()t:AdjustWeight(0,0);t:Stop(0)end)
   boost.WorldAnimsMuted+=1
  end
 end
 pcall(function()
  for _,t in ipairs(obj:GetPlayingAnimationTracks())do stopTrack(t)end
 end)
 local rec={}
 local okPlayed,playedConn=pcall(function()return obj.AnimationPlayed:Connect(stopTrack)end)
 if okPlayed then rec.played=playedConn end
 rec.anc=obj.AncestryChanged:Connect(function(_,parent)
  if not parent or not obj:IsDescendantOf(workspace)then unhookWorldAnim(obj)end
 end)
 worldAnimConns[obj]=rec
end

local immediateActions={DISABLE=true,MUTE_SOUND=true,MUTE_SOUND_GROUP=true,DISABLE_WORLD_GUI=true,DISABLE_EXPLOSION=true,DISABLE_VISUAL=true,DETACH_SURFACE=true}
local function queue(obj,isInitial)
 if boost.Stopped or not C.FPSBoost or not obj or obj==terrain then return end
 if obj:IsA('Animator')or obj:IsA('AnimationController')then hookWorldAnimator(obj);return end
 local action=FpsPolicy.action(obj.ClassName,obj:IsA('BasePart'),obj:IsA('Light'),obj:IsA('PostEffect'),obj:IsA('SoundEffect'))
 if action=='KEEP'then return end
 if not isInitial and immediateActions[action]then
  pcall(boost.ApplyOne,boost,obj)
  return
 end
 -- Uncapped initial map scan (processed in 300/tick batches); cap dynamic DescendantAdded queue at 4000.
 if not isInitial and(#boost.Queue-boost.Head+1)>=4000 then return end
 boost.Queue[#boost.Queue+1]=obj
end
local addedWorkspace=workspace.DescendantAdded:Connect(function(obj)queue(obj,false)end)
local addedLighting=Lighting.DescendantAdded:Connect(function(obj)queue(obj,false)end)
local addedSound=SoundService.DescendantAdded:Connect(function(obj)queue(obj,false)end)
local function muteGuiAudioObj(obj)
 if boost.Stopped or not C.FPSBoost or not C.MuteGameSounds or not obj then return end
 if obj:IsA('Sound')or obj:IsA('SoundGroup')or obj:IsA('SoundEffect')then
  pcall(boost.ApplyOne,boost,obj)
 end
end
local addedGuiSound=gui.DescendantAdded:Connect(muteGuiAudioObj)
for _,obj in ipairs(gui:GetDescendants())do muteGuiAudioObj(obj)end
for _,obj in ipairs(workspace:GetDescendants())do queue(obj,true)end
for _,obj in ipairs(Lighting:GetDescendants())do queue(obj,true)end
for _,obj in ipairs(SoundService:GetDescendants())do queue(obj,true)end

local otherPlayerConns={}
local function simplifyPlayerChar(ch)
 if boost.Stopped or not C.FPSBoost or not C.SimplifyOtherPlayers or not ch or ch==player.Character then return end
 for _,d in ipairs(ch:GetDescendants())do
  if d:IsA('Accessory')then
   local handle=d:FindFirstChild('Handle')
   if handle and handle:IsA('BasePart')and handle.Name~='HumanoidRootPart'then
    set(handle,'Transparency',1);set(handle,'CastShadow',false)
   end
  elseif d:IsA('Animator')or d:IsA('AnimationController')then
   hookWorldAnimator(d)
  elseif d:IsA('ParticleEmitter')or d:IsA('Trail')or d:IsA('Beam')or d:IsA('Fire')or d:IsA('Smoke')or d:IsA('Sparkles')or d:IsA('Highlight')or d:IsA('Sound')or d:IsA('SoundGroup')or d:IsA('SoundEffect')or d:IsA('BillboardGui')or d:IsA('SurfaceGui')or d:IsA('ForceField')then
   pcall(boost.ApplyOne,boost,d)
  end
 end
end
local function watchOtherPlayer(p)
 if not p or p==player then return end
 if p.Character then task.defer(simplifyPlayerChar,p.Character)end
 otherPlayerConns[#otherPlayerConns+1]=p.CharacterAdded:Connect(function(ch)
  task.defer(simplifyPlayerChar,ch)
 end)
end
for _,p in ipairs(Players:GetPlayers())do watchOtherPlayer(p)end
otherPlayerConns[#otherPlayerConns+1]=Players.PlayerAdded:Connect(watchOtherPlayer)

-- BUG-3C: hookWorldAnimator already mutes all non-LocalPlayer Animators (including other players); only clean up on PlayerRemoving.
local playerRemovingConn=Players.PlayerRemoving:Connect(function(p)
 if p and p.Character then
  for _,d in ipairs(p.Character:GetDescendants())do
   if worldAnimConns[d]then unhookWorldAnim(d)end
  end
 end
end)

function boost:Restore()
 if self.Stopped then return end
 self.Stopped=true;C.FPSBoost=false
 addedWorkspace:Disconnect();addedLighting:Disconnect();addedSound:Disconnect()
 if addedGuiSound then pcall(function()addedGuiSound:Disconnect()end)end
 for _,c in ipairs(otherPlayerConns)do pcall(function()c:Disconnect()end)end
 table.clear(otherPlayerConns)
 if playerRemovingConn then pcall(function()playerRemovingConn:Disconnect()end)end
 local animKeys={}
 for anim in pairs(worldAnimConns)do animKeys[#animKeys+1]=anim end
 for _,anim in ipairs(animKeys)do unhookWorldAnim(anim)end
 table.clear(worldAnimConns)
 pcall(function()RunService:Set3dRenderingEnabled(true)end)
 if type(setfpscap)=='function'then pcall(setfpscap,60)end
 if self.MasterVolume~=nil then pcall(function()UserSettings():GetService('UserGameSettings').MasterVolume=self.MasterVolume end)end
 for obj,row in pairs(self.Original)do for key,value in pairs(row)do pcall(function()obj[key]=value end)end end
 for obj,parent in pairs(self.Detached)do if parent.Parent then pcall(function()obj.Parent=parent end)end end
 for material,color in pairs(self.TerrainColors)do pcall(function()terrain:SetMaterialColor(material,color)end)end
 if self.Quality then pcall(function()settings().Rendering.QualityLevel=self.Quality end)end
 table.clear(self.Queue);table.clear(self.Detached);table.clear(self.Original);table.clear(self.TerrainColors);S.FPSBoost.State='RESTORED'
end
bot:OnStop(function()boost:Restore()end)
task.spawn(function()
 local nextLighting=0
 while not boost.Stopped do
  local busy=false
  if C.FPSBoost then
   refreshProtectedCache()
   for _=1,300 do
    local obj=boost.Queue[boost.Head];if not obj then break end
    busy=true
    boost.Queue[boost.Head]=nil;boost.Head+=1
    if obj.Parent then local ok=pcall(boost.ApplyOne,boost,obj);if not ok then boost.Errors+=1 end end
   end
   S.FPSBoost.Changed=boost.Changed;S.FPSBoost.Applied=boost.Applied;S.FPSBoost.Errors=boost.Errors
   if boost.Head>#boost.Queue then
    if #boost.Queue>0 then table.clear(boost.Queue);boost.Head=1 end
    S.FPSBoost.State='ACTIVE'
   end
   if os.clock()>=nextLighting then nextLighting=os.clock()+8;flatLighting()end
  end
  task.wait(busy and 0 or 1.5)
 end
end)
end)()

function bot:ScanAccount(force)
 local now=os.clock()
 local prev=S.AccountScan
 if not force and type(prev)=='table'and prev.Ready and(now-(prev.Clock or 0))<0.5 then
  return prev
 end
 local st=safeStats()
 local rodsMap=bot:GetOwnedRods()
 local ownedMap=rodsMap or{}
 local level=st and tonumber(st.realLevel.Value)or tonumber(S.Level)or 0
 local coins=st and tonumber(st.coins.Value)or tonumber(S.Money)or 0
 local rodName=st and tostring(st.rod.Value or'')or tostring(S.Rod or'')
 local ownedCount=0
 for n in pairs(ownedMap)do
  if FixedRoute.isOwned(ownedMap,n)then ownedCount+=1 end
 end
 local bestRod,bestRank=FixedRoute.best(ownedMap,rodName,rods)
 local ownsOscar=FixedRoute.isOwned(ownedMap,'Great Rod of Oscar')
 local qDone=questDone()
 local hasClever=clever()
 local hasAmulet=(findItem('Amulet')~=nil)or(player.Character~=nil and player.Character:GetAttribute('BlockDeterioration')==true)
 local stageNum=FixedRoute.stage({level=level,coins=coins,owned=ownedMap,rod=rodName,rodLib=rods},CFG)
 local ready=(st~=nil and rodsMap~=nil)
 local scan={
  Ready=ready,Clock=now,Level=level,Coins=coins,Rod=rodName,
  BestRod=bestRod,BestRodRank=bestRank,OwnedRodCount=ownedCount,
  OwnsOscar=ownsOscar,QuestDone=qDone,Clever=hasClever,Amulet=hasAmulet,
  Stage=stageNum,
 }
 S.AccountScan=scan
 if st then S.Level=level;S.Money=coins;S.Rod=rodName end
 if ready then S.ProgressionStage=stageNum;machine.Stage=stageNum end
 return scan
end
local function snapshot()
 local s=safeStats();if not s then return nil end
 local all=bot:GetOwnedRods()or{}
 automation:SaleDue()
 -- CONC-02: Only treat as actively fishing when Reel.ActiveReel.active OR rod is equipped in Character and Casting <= state < CatchFinished.
 local reel=Reel.ActiveReel;local tool=getRod();local v=tool and tool.values.state.Value
 local rodInHand=tool~=nil and player.Character~=nil and tool.Parent==player.Character
 local fishing=(reel and reel.active)or(rodInHand and v~=nil and v>=RodState.Casting and v<RodState.CatchFinished)or false
 local inv=automation:InventoryQuantities()
 local relics=inv.Relics or 0
 machine.RefillRelics=FixedRoute.refillRelics(machine.RefillRelics,relics,clever(),CFG.EnchantRefillRelics)
 S.EnchantRefill={Refilling=machine.RefillRelics,Have=relics,Target=CFG.EnchantRefillRelics,Clever=clever()}
 local availCoins=math.max(0,s.coins.Value-(CFG.CashReserve or 0))
 return{level=s.realLevel.Value,coins=s.coins.Value,availableCoins=availCoins,noSell=C.NoSellFish or C.SellMode=='NO_SELL'or not C.AutoSell,sellMode=C.SellMode,autoBuyMerlinRelics=C.AutoBuyMerlinRelics==true,ownsOscar=owned('Great Rod of Oscar'),
  rod=s.rod.Value,rodLib=rods,owned=all,
  inventoryFull=automation.InventoryFullObserved,inventoryCapacity=CFG.InventoryCapacity,inventoryValue=S.InventorySellValue or 0,unpriced=S.InventoryUnpriced or 0,inventoryStacks=S.InventoryStacks or 0,
  supportReady=C.AutoSupportPurchases and owned('Great Rod of Oscar')and clever()and os.clock()>=(machine.NextSupport or 0),questReady=true,
  fishing=fishing,sellable=inv.Sellable,catches=S.CycleCatches or 0,pendingSale=automation.PendingSale,
  buffActive=farmBoostActive(),baitRefillNeeded=false,enchantRefilling=machine.RefillRelics,location=S.ActiveFarmZone,questComplete=questDone(),clever=clever(),relics=relics,night=R.world.cycle.Value=='Night',enchantPending=machine.EnchantPending,enchantReady=os.clock()>=machine.NextEnchant}
end
function bot:decideNextState()return FixedRoute.decide(snapshot(),CFG)end
local function persist()
 local state={Version=CFG.Version,UserId=player.UserId,Stage=machine.Stage,CycleCatches=S.CycleCatches or 0,CompletedSaleCycles=S.CompletedSaleCycles or 0,RefillRelics=machine.RefillRelics==true}
 if type(writefile)=='function'then pcall(writefile,'FischFixed1000_state.json',Http:JSONEncode(state))end
 return state
end
local function execute(plan)
 if plan.action=='STOP'then local st=safeStats();S.CompletedAtLevel=st and st.realLevel.Value or S.Level;persist();bot:Stop();return true,'LEVEL2000_STOPPED'end
 if plan.action=='BUY_GOLDEN_BAIT'then return Actions.BuyGoldenShrimp()end
 if plan.action=='WAIT_ENCHANT'then C.AutoCast=false;return true,'WAIT_NATIVE_ENCHANT_COOLDOWN'end
 if plan.action=='FINISH_CAST'then return true,'FINISH_CURRENT_CAST'end
 if plan.action=='FISH'then
  Actions.EquipRod();C.AutoCast=true;return true,'FARMING_FIXED_ROUTE'
 elseif plan.action=='TRAVEL'then return Actions.SmartTeleport(plan.location)
 elseif plan.action=='BUY'then return Actions.BuyItem(plan.item)
 elseif plan.action=='SELL_LOCAL'then
  if C.NoSellFish or C.SellMode=='NO_SELL'or not C.AutoSell then return true,'NO_SELL_FISH_ACTIVE'end
  return Actions.SafeSellAll()
 elseif plan.action=='OSCAR_QUEST'then return Actions.OscarQuest()
 elseif plan.action=='CLEVER'then return Actions.EnchantRod()
 elseif plan.action=='RELIC'then return Actions.BuyRelic()end
 if plan.action=='POST_SUPPORT'and bot.PostOscarSupport then return bot:PostOscarSupport()end
 return false,'UNKNOWN_ACTION'
end
bot.executeState=execute
if type(readfile)=='function'and type(isfile)=='function'and isfile('FischFixed1000_state.json')then
 local ok,saved=pcall(function()return Http:JSONDecode(readfile('FischFixed1000_state.json'))end)
 if ok and saved.Version==CFG.Version and saved.UserId==player.UserId then
  automation.CycleBaseline=(catchCounter())-math.clamp(tonumber(saved.CycleCatches)or 0,0,CFG.SellAfterFish)
  S.CompletedSaleCycles=saved.CompletedSaleCycles or 0;machine.RefillRelics=saved.RefillRelics==true
 end
end
function bot:RecoverStall()
 machine.ResetRequested=true;return true
end
-- Only native inventory/fish counters establish progress; no server flags are written.
connect(player:GetAttributeChangedSignal('FishCaughtInSession'),function()
 machine.LastProgress=os.clock();machine.LastFish=catchCounter()
end)
connect(player.CharacterAdded,function()S.ActiveFarmZone=nil;machine.LastProgress=os.clock()end)
local nextAfk=0
connect(player.Idled,function()
 pcall(function()game:GetService('VirtualUser'):CaptureController();game:GetService('VirtualUser'):ClickButton2(Vector2.zero)end)
end)
local queue=queue_on_teleport or(syn and syn.queue_on_teleport)
local src=env.FischRuntimeSource
-- Pillar 7 & BUG-10: Lightweight local-file queue_on_teleport loader with duplicate guard.
if type(queue)=='function'and type(src)=='string'then
 local ok=false
 if type(writefile)=='function'and type(readfile)=='function'and type(isfile)=='function'then
  local wrote=pcall(writefile,'FischAutoFish_resume.lua',src)
  if wrote then
   local loader="local e=getgenv and getgenv()or _G;if e.FischAutoFishResuming then return end;e.FischAutoFishResuming=true\nwhile not game:IsLoaded()do task.wait(.5)end;local p=game.Players.LocalPlayer;while not p or not p:GetAttribute('ControllersLoaded')do task.wait(1);p=game.Players.LocalPlayer end\ne.FischAutoFishResuming=nil;if isfile('FischAutoFish_resume.lua')then local s=readfile('FischAutoFish_resume.lua');e.FischRuntimeSource=s;local f=loadstring(s,'FischResume');if f then f()end end"
   ok=pcall(queue,loader)
  end
 else
  local payload='local e=getgenv and getgenv()or _G;if e.FischAutoFishResuming then return end;e.FischAutoFishResuming=true;local src='..string.format('%q',src)..'\nif not game:IsLoaded()then game.Loaded:Wait()end\nlocal p=game.Players.LocalPlayer\nwhile not p or not p:GetAttribute("ControllersLoaded")do task.wait(1);p=game.Players.LocalPlayer end\ne.FischAutoFishResuming=nil;e.FischRuntimeSource=src\nlocal f,e2=loadstring(src,"FischFixed1000Resume");if f then f()else warn(e2)end'
  ok=pcall(queue,payload)
 end
 S.QueuedReloadArmed=ok
end
local rejoinRequested,rejoinRequestedAt=false,0
connect(Teleports.TeleportInitFailed,function(who,_,message)
 if who==player then rejoinRequested=false;rejoinRequestedAt=0;S.RejoinError=tostring(message)end
end)
task.spawn(function()
 local scanDeadline=os.clock()+8
 local initScan=bot:ScanAccount(true)
 while alive and not initScan.Ready and os.clock()<scanDeadline do
  task.wait(0.15)
  initScan=bot:ScanAccount(true)
 end
 note('ACCOUNT_SCAN',string.format('Lv=%d Coins=%d Rod=%s Best=%s(%d) Rods=%d Stage=%d/5 Quest=%s Ready=%s',
  initScan.Level,initScan.Coins,initScan.Rod,initScan.BestRod,initScan.BestRodRank,
  initScan.OwnedRodCount,initScan.Stage,tostring(initScan.QuestDone),tostring(initScan.Ready)))
 while alive do
  local ok,why=pcall(function()
   if not C.Enabled or bot:IsTaskLocked()then return end
   local s=safeStats();if not s then return end
   S.Level,S.Money,S.Rod=s.realLevel.Value,s.coins.Value,s.rod.Value
   if S.Level>=CFG.StopLevel then execute({action='STOP'});return end
   local ch,root,h=charParts();if not root or not h or h.Health<=0 then return end
   if os.clock()>=nextAfk then nextAfk=os.clock()+60
    pcall(function()game:GetService('VirtualUser'):CaptureController();game:GetService('VirtualUser'):ClickButton2(Vector2.zero)end)
    persist()
   end
   -- BUG-03: Unified Anti-Stuck handler (handles ResetRequested & 45s hung Reel.ActiveReel).
   if machine.ResetRequested or(Reel.ActiveReel and reelStartedAt and os.clock()-reelStartedAt>45)then
    local whyReset=machine.ResetRequested and'RESET_REQUESTED'or'REEL_HUNG_45S'
    clearFullBar();if fastReel then clearFastReel()end;release()
    Net:RemoteEvent('FishingRod/Reset',-1):FireServer()
    h:UnequipTools()
    machine.ResetRequested=false;machine.LastProgress=os.clock();reelStartedAt=nil
    if not C.FreeFarmMode then S.ActiveFarmZone=nil end
    note('ANTI_STUCK_RESET',whyReset);return
   end
   if bot:OpenBaitCrateTick()then return end
   -- Q-02: Never block the entire FSM loop on EnsureAmulet.
   pcall(function()bot:EnsureAmulet()end)
   if C.FreeFarmMode then
    machine.State='FREE_FARM';S.MachineState='FREE_FARM';S.MachineAction='FREE_FISH'
    if os.clock()-machine.LastProgress>CFG.StuckSeconds and not Reel.ActiveReel then
     local tool=getRod();local v=tool and tool.values.state.Value
     if v~=RodState.Equipped then
      Net:RemoteEvent('FishingRod/Reset',-1):FireServer()
      h:UnequipTools()
     end
     machine.ResetRequested=false;machine.LastProgress=os.clock()
     note('ANTI_STUCK_RESET','Free Farm');return
    end
    C.AutoCast=true;return
   end
   if bot:TutorialTick()then return end
   local plan=bot:decideNextState();if not plan then return end
   machine.Stage=plan.stage;machine.State=plan.state
   S.ProgressionStage,S.MachineState,S.MachineAction=plan.stage,plan.state,plan.action
   local key=plan.action..':'..tostring(plan.item or plan.location or'')
   if os.clock()<(machine.Backoff[key]or 0)then
    -- Q-05: Only wait on OSCAR_QUEST backoff if already >= OscarMinLevel; otherwise keep farming!
    if plan.action=='OSCAR_QUEST'and s.realLevel.Value>=CFG.OscarMinLevel then C.AutoCast=false;state('WAIT_QUEST_RETRY');return end
    -- A blocked purchase/quest/enchant returns to the fixed farm instead of freezing forever.
    local farm=plan.stage>=1 and'Desolate Pocket'or(plan.stage==0 and not owned('Carbon Rod')and'Moosewood'or'Roslit')
    if S.ActiveFarmZone~=farm then
     if bot:AcquireTaskLock('FSM:BACKOFF_TRAVEL')then
      C.AutoCast=false;release();Actions.SmartTeleport(farm);bot:ReleaseTaskLock('FSM:BACKOFF_TRAVEL')
     end
    end
    C.AutoCast=alive and C.Enabled and not machine.EnchantPending;return
   end
   if(plan.action=='FISH'or plan.action=='FINISH_CAST')and os.clock()-machine.LastProgress>CFG.StuckSeconds then
    local tool=getRod();local v=tool and tool.values.state.Value
    if not Reel.ActiveReel then
     if v~=RodState.Equipped then
      Net:RemoteEvent('FishingRod/Reset',-1):FireServer()
      h:UnequipTools()
     end
     machine.ResetRequested=false;machine.LastProgress=os.clock();S.ActiveFarmZone=nil
     note('ANTI_STUCK_RESET',plan.location or'fixed farm');return
    end
   end
   if plan.action=='WAIT_ENCHANT'then
    C.AutoCast=false;release();return
   end
   if plan.action=='FISH'or plan.action=='FINISH_CAST'then execute(plan);return end
   local lockTag='FSM:'..tostring(plan.action)
   if not bot:AcquireTaskLock(lockTag)then return end
   C.AutoCast=false;release();protect()
   local success,result,tries=FixedRoute.retry(CFG.RetryLimit,function()
    if not alive then return false,'STOPPED'end
    return execute(plan)
   end)
   bot:ReleaseTaskLock(lockTag)
   C.AutoCast=alive and C.Enabled and not machine.EnchantPending and(S.ActiveFarmZone~=nil or C.FreeFarmMode)
   S.MachineLastResult={Action=plan.action,Success=success,Result=tostring(result),Attempts=tries}
   if not success then
    local errStr=tostring(result)
    local isTransient=errStr:find('TIMEOUT',1,true)or errStr:find('UNCONFIRMED',1,true)or errStr:find('NOT_STREAMED',1,true)or errStr:find('NO_CLEAR_FLOOR',1,true)
    local delaySec=isTransient and 15 or(plan.action=='OSCAR_QUEST'and 3 or CFG.RetryBackoff)
    machine.Backoff[key]=os.clock()+delaySec;S.LastError=errStr
    if plan.action=='CLEVER'or plan.action=='RELIC'then
     machine.NextEnchant=os.clock()+(isTransient and 15 or CFG.EnchantRetrySeconds)
    end
   else machine.LastProgress=os.clock();S.LastError=''end
   persist()
  end)
  if not ok then bot:ReleaseTaskLock();C.AutoCast=false;release();S.LastError=tostring(why);note('FSM_ERROR',why)end
  task.wait(CFG.Tick)
 end
end)
-- Watch the real disconnect UI. No forced disconnect is used to test this.
task.spawn(function()
 while alive do
  task.wait(5)
  -- DEEP-07: Reset rejoinRequested after 20s if Teleport silently failed.
  if rejoinRequested and os.clock()-rejoinRequestedAt>20 then rejoinRequested=false;rejoinRequestedAt=0 end
  if not C.Enabled or rejoinRequested or not S.QueuedReloadArmed then continue end
  local core=game:GetService('CoreGui');local roblox=core:FindFirstChild('RobloxPromptGui')
  local overlay=roblox and roblox:FindFirstChild('promptOverlay')
  local prompt=overlay and overlay:FindFirstChild('ErrorPrompt')
  if prompt and prompt.Visible then
   local label=prompt:FindFirstChild('ErrorMessage',true)
   local text=label and label.Text:lower()or''
   if text:find('disconnect')or text:find('connection')or text:find('kicked')then
    persist();rejoinRequested=true;rejoinRequestedAt=os.clock();C.AutoCast=false
    pcall(function()Teleports:Teleport(game.PlaceId,player)end)
   end
  end
 end
end)
S.RouteVersion=CFG.Version
S.RouteScope='ONLY_FIXED_0_TO5_NO_BOATS_NO_EXTRA_BRANCHES'

-- Quotes use the exact preview routine used by the native Backpack price display.
;(function()
local FishingPreview=require(R.shared.modules.fishing)
local PriceMutations=require(R.shared.modules.fishing.mutations).Mutations
local PriceAttributes=require(R.shared.modules.library.attributes)
local PriceCache=require(R.packages.Cache)
local Effects=require(R.client.legacyControllers.StatusEffectsController)
local itemQuoteCache=setmetatable({},{__mode='k'})
function automation:WealthSnapshot(force)
 local st=safeStats()
 if not st then return self.LastWealth or{SellableValue=0,ProtectedValue=0,Stacks=0,SellableQuantity=0,Unpriced=0,Cash=0,Total=0,Missing=CFG.OscarCashTarget,Time=os.clock()}end
 local now,caught=os.clock(),catchCounter()
 if not force and self.LastWealth then
  local dt=now-self.LastWealth.Time
  if dt<2 or(self.LastWealth.Caught==caught and dt<15)then
   local cash=st.coins.Value
   if self.LastWealth.Cash~=cash then
    self.LastWealth.Cash=cash
    self.LastWealth.Total=cash+self.LastWealth.SellableValue
    self.LastWealth.Missing=math.max(0,CFG.OscarCashTarget-self.LastWealth.Total)
    S.TotalWealth,S.MissingOscarCash=self.LastWealth.Total,self.LastWealth.Missing
   end
   return self.LastWealth
  end
 end
 local boostObj=PriceCache:Get('ServerBoost')
 local boostMult=boostObj and(boostObj:Get('C$')or 1)or 1
 local result={SellableValue=0,ProtectedValue=0,Stacks=0,SellableQuantity=0,Unpriced=0,Time=now,Caught=caught}
 for id,item in pairs(inventory())do
  result.Stacks+=1
  local f=Fish[item.name]
  if f and not f.IsCrate and not f.RelicGroup then
   local qty=item.sub and item.sub.Stack or 1
   local entry=itemQuoteCache[item]
   local unitPrice
   if entry and entry.boost==boostMult then
    unitPrice=entry.price
   else
    local ok,price=pcall(FishingPreview.SellFish,FishingPreview,player,item,true)
    if not ok then
     S.PricePreviewNativeError=tostring(price)
     ok,price=pcall(FixedRoute.previewQuote,item,Fish,PriceMutations,PriceAttributes,boostMult)
    end
    if ok and type(price)=='number'and price==price and price>=0 and price<math.huge then
     unitPrice=math.ceil(price)
     itemQuoteCache[item]={price=unitPrice,boost=boostMult}
    end
   end
   -- V2-04: Exclude protected/VIP items from SellableValue; include auto-unlockable non-VIP fish when C.AutoUnlockSellableFish is on.
   local canSell=(not isProtectedItem(id,item))and not f.IsCrate and not f.RelicGroup and not CFG.QUEST_ITEMS[item.name]
    and(C.AutoUnlockSellableFish or not(item.sub and item.sub.Favourited))
   if unitPrice then
    local value=unitPrice*qty
    if canSell then result.SellableValue+=value;result.SellableQuantity+=qty
    else result.ProtectedValue+=value end
   elseif canSell then result.Unpriced+=qty end
  end
 end
 local stEnd=safeStats()
 result.Cash=stEnd and stEnd.coins.Value or st.coins.Value;result.Total=result.Cash+result.SellableValue
 result.Missing=math.max(0,CFG.OscarCashTarget-result.Total)
 self.LastWealth=result
 S.InventorySellValue,S.InventoryProtectedValue,S.InventoryUnpriced=result.SellableValue,result.ProtectedValue,result.Unpriced
 S.InventoryStacks,S.TotalWealth,S.MissingOscarCash=result.Stacks,result.Total,result.Missing
 S.WealthPolicy='CASH_PLUS_NATIVE_PREVIEW_OF_UNFAVOURED_NONQUEST_FISH; STACK_QUANTITY_INCLUDED'
 return result
end
local function effectSignature()
 local rows={}
 for key,e in pairs(Effects:GetAllStatuses()or{})do
  if type(e)=='table'then table.insert(rows,tostring(key)..':'..tostring(e.Id)..':'..tostring(e.EndTime)..':'..tostring(e.Data and e.Data.BoostValue))end
 end
 table.sort(rows);return table.concat(rows,'|')
end
local function supportAllowed()
 return owned('Great Rod of Oscar')and clever()
end
local function readPrice(text)
 local n=text:match('([%d,]+)%s*C%$')or text:match('C%$%s*([%d,]+)')
 return n and tonumber((n:gsub(',','')))or nil
end
local function supportKind(text)
 text=text:lower()
 if text:find('golden shrimp',1,true)then return'BAIT'end
 if text:find('experience',1,true)or text:find('xp',1,true)or text:find('insight',1,true)then return'XP'end
 if text:find('luck',1,true)then return'LUCK'end
end
local function findSupportNpc(kind)
 local names=kind=='BAIT'and{'Lars','Some Guy That Sells Comically Overpriced Baits'}or{'Merlin','merlin'}
 for _,name in ipairs(names)do local obj=tagged(name);if obj then return obj end end
 if kind~='BAIT'then
  local at=navAt('Merlin')or Vector3.new(-929,224,-997)
  land(at,'Merlin support route',false);stream(at)
 else
  local region=workspace.zones.player:FindFirstChild('Treasure Island')
  if region then
   -- Native region anchor; a failed floor check never leaves the player underwater.
   land(region.Position,'Treasure Island support route',false);stream(region.Position)
  end
 end
 for _,name in ipairs(names)do local obj=tagged(name);if obj then return obj end end
 return nil
end
local function buyNativeSupport(kind)
 if not supportAllowed()then return false,'SUPPORT_LOCKED_UNTIL_OSCAR_AND_CLEVER'end
 local npc=findSupportNpc(kind)
 if not npc or not approach(npc)then return false,'SUPPORT_VENDOR_NOT_LOADED: '..kind end
 local st0=safeStats();if not st0 then return false,'STATS_NOT_READY'end
 local beforeMoney=st0.coins.Value
 local beforeEffects=effectSignature()
 local beforeBait=baitQuantity('Golden Shrimp Bait')
 local beforeSerial=Dialog.Serial
 if not trigger(npc)then return false,'NO_NATIVE_SUPPORT_DIALOG'end
 if not waiting(4,function()return Dialog.Serial>beforeSerial and Dialog.Context and Dialog.Context.npc==npc end)then return false,'SUPPORT_CONTEXT_UNCONFIRMED'end
 local spent,selectedBenefit,previousQuote=false,false,nil
 for _=1,8 do
  if not supportAllowed()then return false,'SUPPORT_GATE_CHANGED'end
  local stNow=safeStats();if not stNow then return false,'STATS_NOT_READY'end
  local curCoins=stNow.coins.Value
  local candidate,quoted
  for _,b in ipairs(gui:GetDescendants())do
   if b:IsA('TextButton')and b.Name:find('option')and visible(b)then
    local text=b.Text
    local matches=supportKind(text)==kind
    local menuPrice=readPrice(text)
    if not text:lower():find('robux')and not text:find('R$',1,true)and(matches or selectedBenefit and supportKind(text)==nil and menuPrice~=nil)then
     local price=readPrice(text)
     if not price or price<=curCoins then candidate,quoted=b,price;break end
    end
   end
  end
  if not candidate then
   -- A generic cash confirmation is accepted only after selecting this benefit.
   for _,b in ipairs(gui:GetDescendants())do
    if b:IsA('TextButton')and b.Name:find('option')and visible(b)and b.Text:lower():find('yes',1,true)then
     local price=readPrice(b.Text)
     price=price or previousQuote
     if selectedBenefit and price and price<=curCoins then candidate,quoted=b,price;break end
    end
   end
  end
  if not candidate then break end
  -- No-price choices only navigate the current NPC's named benefit menu.
  if quoted and quoted<=0 then return false,'INVALID_SUPPORT_QUOTE'end
  if supportKind(candidate.Text)==kind then selectedBenefit=true end
  previousQuote=quoted or previousQuote
  safeFireSignal(candidate.MouseButton1Click);spent=spent or quoted~=nil
  task.wait(.35)
  local stAfter=safeStats()
  local afterCoins=stAfter and stAfter.coins.Value or curCoins
  local confirmed=afterCoins<beforeMoney and(kind=='BAIT'and baitQuantity('Golden Shrimp Bait')>beforeBait or kind~='BAIT'and effectSignature()~=beforeEffects)
  if confirmed then
   S.LastSupportPurchase={Kind=kind,Before=beforeMoney,After=afterCoins,Confirmed=true}
   return true,'NATIVE_SUPPORT_CONFIRMED'
  end
  if afterCoins<beforeMoney then
   if waiting(4,function()return kind=='BAIT'and baitQuantity('Golden Shrimp Bait')>beforeBait or kind~='BAIT'and effectSignature()~=beforeEffects end)then
    local stDone=safeStats()
    S.LastSupportPurchase={Kind=kind,Before=beforeMoney,After=stDone and stDone.coins.Value or afterCoins,Confirmed=true}
    return true,'NATIVE_SUPPORT_CONFIRMED'
   end
   return false,'CASH_SPENT_WITHOUT_EXPECTED_SUPPORT_READBACK'
  end
 end
 return false,spent and'SUPPORT_NOT_CONFIRMED'or'NO_MATCHING_AFFORDABLE_CASH_OFFER'
end
function bot:PostOscarSupport()
 if not supportAllowed()then return false,'SUPPORT_LOCKED_UNTIL_OSCAR_AND_CLEVER'end
 machine.NextSupport=os.clock()+300
 local log={};local purchases=0
 -- Alternate benefits so an affordable luck offer is not starved by XP purchases.
 for i=1,12 do
  local kind=({'XP','LUCK','BAIT'})[(i-1)%3+1]
  local stL=safeStats();if not stL or stL.coins.Value<=(CFG.CashReserve or 0)then break end
  local ok,why=buyNativeSupport(kind)
  table.insert(log,{Kind=kind,Success=ok,Reason=why})
  if ok then purchases+=1 end
  if not CFG.PostOscarSpendAll then break end
  if i>=3 and purchases==0 then break end
 end
 local stEnd=safeStats()
 local baitFolder=stEnd and stEnd:FindFirstChild('bait')
 if baitQuantity('Golden Shrimp Bait')>0 and baitFolder and baitFolder.Value~='Golden Shrimp Bait'then
  Net:RemoteEvent('Bait/Equip',-1):FireServer('Golden Shrimp Bait')
  waiting(3,function()local bf=safeStats()and safeStats():FindFirstChild('bait');return bf and bf.Value=='Golden Shrimp Bait'end)
 end
 S.SupportScan={Offers=log,Purchases=purchases,RemainingCash=stEnd and stEnd.coins.Value or 0,
  BaitOwned=baitQuantity('Golden Shrimp Bait'),EquippedBait=baitFolder and baitFolder.Value or'',NoRobux=true,Reserve=CFG.CashReserve or 0}
 S.ActiveFarmZone=nil
 return true,purchases>0 and'SUPPORT_PURCHASES_CONFIRMED_RETURN_TO_DESOLATE'or'NO_VERIFIED_AFFORDABLE_SUPPORT_RETURN_TO_DESOLATE'
end
end)()

-- Bounded input loop owned by this bot; native game callbacks are not overwritten.
C.FastShakeBurst=false -- public-server trial did not confirm catches; native UI recovered.
C.ShakeInterval=1/60
C.FastShakeWindow=2
C.AutoPerfectCast=true
C.CastChargeTimeout=3.5
C.NearBobber=true
C.FastPerfectCharge=true
local shakeRemote=Net:RemoteEvent('LureShake/Shake',-1)
local shakeButton,shakeStarted,lastBurst=nil,nil,-math.huge
local castRequested=-math.huge
local rotateHumanoid,rotateOriginal
local previousPower={}
local nativePowerState,nativePowerTool,nextPowerBind,powerBindAttempts=nil,nil,0,0
local function promoteNativePower(tool,bar,power)
 if not C.FastPerfectCharge or not tool or not bar or not holding then return false end
 if type(power)~='number'or power<=0 or power>1 then return false end
 if nativePowerTool~=tool then nativePowerState=nil;nativePowerTool=tool;nextPowerBind=0;powerBindAttempts=0 end
 if not nativePowerState and powerBindAttempts<4 and os.clock()>=nextPowerBind and type(getgc)=='function'then
  nextPowerBind=os.clock()+.35;powerBindAttempts+=1
  local candidates,seen,bestCand,bestDelta={}, {}, nil, math.huge
  local function checkTable(t)
   if type(t)=='table'and not seen[t]then
    seen[t]=true
    if type(rawget(t,'power'))=='number'and rawget(t,'mb1down')==true and rawget(t,'equipped')==true then
     local d=math.abs(t.power-power*100)
     if d<2.5 then
      table.insert(candidates,t)
      if d<bestDelta then bestDelta=d;bestCand=t end
     end
    end
   end
  end
  -- AUD-08: Scan getgc(false) functions + upvalues first (much lighter than getgc(true)).
  local getUpvals=(type(debug)=='table'and debug.getupvalues)or getupvalues
  if type(getUpvals)=='function'then
   for _,fn in ipairs(getgc(false))do
    if type(fn)=='function'then
     local ok,ups=pcall(getUpvals,fn)
     if ok and type(ups)=='table'then
      for _,v in pairs(ups)do if type(v)=='table'then checkTable(v)end end
     end
    end
   end
  end
  if #candidates==0 then
   for _,value in ipairs(getgc(true))do if type(value)=='table'then checkTable(value)end end
  end
  -- DEEP-07: Pick closest-delta candidate instead of failing forever when #candidates > 1.
  if bestCand then nativePowerState=bestCand end
  S.NativePowerBinding={Candidates=#candidates,Bound=nativePowerState~=nil,Tool=tool.Name,Attempts=powerBindAttempts}
 end
 if not nativePowerState or nativePowerState.mb1down~=true or nativePowerState.equipped~=true then return false end
 -- Set 99.5 (inside Perfect window, avoids bounce-back wrap at >=100 before release).
 nativePowerState.power=99.5
 bar.Size=UDim2.new(1,0,0.995,0)
 return true
end
local timing={Samples={},Counter=catchCounter()}
bot.CatchTiming=timing
local function restoreRotate()
 if rotateHumanoid and rotateHumanoid.Parent then rotateHumanoid.AutoRotate=rotateOriginal end
 rotateHumanoid,rotateOriginal=nil,nil
end
local verifiedCastPos,verifiedCastZone,verifiedCastDir=nil,nil,nil
local function invalidateCast(reason,position)
 verifiedCastPos,verifiedCastZone,verifiedCastDir=nil,nil,nil
 S.BadCastCount=(S.BadCastCount or 0)+1
 S.LastBadCast={Reason=reason,Position=position and tostring(position),Time=os.clock()}
 S.ActiveFarmZone=nil;automation.CastWaterPoint=nil;C.AutoCast=false
 machine.ResetRequested=true
 release();restoreRotate()
 Net:RemoteEvent('FishingRod/Reset',-1):FireServer()
 local _,root,h=charParts()
 if h then h:UnequipTools()end
 if root then root.Anchored=false end
 castRequested=-math.huge
end
local function pointInFishingZone(pos,zoneName)
 if not pos or not zoneName then return false end
 local folder=workspace:FindFirstChild('zones')and workspace.zones:FindFirstChild('fishing')
 if not folder then return false end
 local targetName=zoneName=='Desolate Pocket'and'Desolate Deep'or zoneName
 for _,part in ipairs(folder:GetChildren())do
  if part:IsA('BasePart')and(part.Name==targetName or part:GetAttribute('BoundPlayerZone')==zoneName)then
   local p=part.CFrame:PointToObjectSpace(pos);local half=part.Size/2
   if math.abs(p.X)<=half.X+1 and math.abs(p.Z)<=half.Z+1 then return true end
  end
 end
 return false
end
function bot:PrepareCast()
 local ch,root,h=charParts()
 if not root or not h then return false end
 local ray=params()
 if C.FreeFarmMode then
  -- OPT-03: Free Farm casts directly toward water ahead of current character pose without teleporting.
  local lookFlat=Vector3.new(root.CFrame.LookVector.X,0,root.CFrame.LookVector.Z)
  local direction=lookFlat.Magnitude>.05 and lookFlat.Unit or Vector3.new(0,0,-1)
  local nearWater
  for distance=6,16 do
   local hit=workspace:Raycast(root.Position+direction*distance+Vector3.new(0,4,0),Vector3.new(0,-65,0),ray)
   if hit and hit.Material==Enum.Material.Water then nearWater=hit.Position;break end
  end
  if not nearWater then
   for angle=0,15 do
    local dir=Vector3.new(math.cos(angle*math.pi/8),0,math.sin(angle*math.pi/8))
    if not workspace:Raycast(root.Position,dir*10,ray)then
     local hit=workspace:Raycast(root.Position+dir*12+Vector3.new(0,4,0),Vector3.new(0,-65,0),ray)
     if hit and hit.Material==Enum.Material.Water then direction=dir;nearWater=hit.Position;break end
    end
   end
  end
  automation.NearWaterPoint=nearWater
  if nearWater then root.CFrame=CFrame.lookAt(root.Position,root.Position+direction)end
  root.Anchored=false
  if not rotateHumanoid then rotateHumanoid,rotateOriginal=h,h.AutoRotate end
  h.AutoRotate=false
  table.clear(previousPower)
  for _,v in ipairs(root:GetChildren())do if v.Name=='power'or v.Name=='thunderpower'then previousPower[v]=true end end
  castRequested=os.clock()
  return true
 end
 local target=automation.CastWaterPoint
 if not target or not S.ActiveFarmZone then return false end
 local floor=workspace:Raycast(root.Position+Vector3.new(0,2,0),Vector3.new(0,-9,0),ray)
 if not floor or floor.Material==Enum.Material.Water or floor.Normal.Y<.65 then invalidateCast('CHARACTER_NOT_ON_DRY_BANK');return false end
 local direction
 if verifiedCastPos and verifiedCastZone==S.ActiveFarmZone and verifiedCastDir and automation.NearWaterPoint and(root.Position-verifiedCastPos).Magnitude<=1.5 then
  direction=verifiedCastDir
 else
  direction=Vector3.new(target.X-root.Position.X,0,target.Z-root.Position.Z)
  if direction.Magnitude<1 then invalidateCast('NO_FORWARD_WATER');return false end
  direction=direction.Unit
  -- Validate a corridor, not one isolated water ray, and reject high cliffs (>14 studs above water).
  for _,distance in ipairs({8,12,16,24,32})do
   local origin=root.Position+direction*distance+Vector3.new(0,4,0)
   local hit=workspace:Raycast(origin,Vector3.new(0,-24,0),ray)
   if not hit or hit.Material~=Enum.Material.Water then invalidateCast('CAST_CORRIDOR_HITS_SHORE',hit and hit.Position);return false end
   local drop=root.Position.Y-hit.Position.Y
   if drop>14 or drop<-1 then invalidateCast('TOO_HIGH_ABOVE_WATER',hit.Position);return false end
  end
  if workspace:Raycast(root.Position,direction*12,ray)then invalidateCast('WALL_IN_CAST_DIRECTION');return false end
  -- AUD-04: Scan 6..16 studs (never 2 studs at shore edge) and prefer matching fishing zone!
  automation.NearWaterPoint=nil
  local fallbackWater
  for distance=6,16 do
   local at=root.Position+direction*distance
   local hit=workspace:Raycast(at+Vector3.new(0,3,0),Vector3.new(0,-24,0),ray)
   if hit and hit.Material==Enum.Material.Water and(root.Position.Y-hit.Position.Y)<=14 then
    fallbackWater=fallbackWater or hit.Position
    if pointInFishingZone(hit.Position,S.ActiveFarmZone)then automation.NearWaterPoint=hit.Position;break end
   end
  end
  automation.NearWaterPoint=automation.NearWaterPoint or fallbackWater
  verifiedCastPos,verifiedCastZone,verifiedCastDir=root.Position,S.ActiveFarmZone,direction
 end
 root.CFrame=CFrame.lookAt(root.Position,root.Position+direction)
 root.Anchored=false
 if not rotateHumanoid then rotateHumanoid,rotateOriginal=h,h.AutoRotate end
 h.AutoRotate=false
 table.clear(previousPower)
 for _,v in ipairs(root:GetChildren())do if v.Name=='power'or v.Name=='thunderpower'then previousPower[v]=true end end
 castRequested=os.clock()
 S.LastCastCorridor={At=tostring(root.Position),Direction=tostring(direction),WaterSamples=5}
 return true
end
local nativeBobberEvent=Net:RemoteEvent('FishingRod/HandleBobber',-1)
connect(nativeBobberEvent.OnClientEvent,function()
 if not alive or not C.Enabled or not C.NearBobber or bot.AutomationBusy then return end
 local target=automation.NearWaterPoint
 if not target then return end
 task.spawn(function()
  local stop=os.clock()+2;local bobber
  repeat local tool=getRod();bobber=tool and tool:FindFirstChild('bobber');if bobber then break end;task.wait()until os.clock()>=stop or not alive
  if not alive or not bobber or not bobber:IsA('BasePart')then return end
  local hit=workspace:Raycast(target+Vector3.new(0,2,0),Vector3.new(0,-5,0),params())
  if not hit or hit.Material~=Enum.Material.Water then return end
  local before=bobber.Position
  bobber.AssemblyLinearVelocity=Vector3.zero;bobber.AssemblyAngularVelocity=Vector3.zero
  bobber.CFrame=CFrame.new(hit.Position+Vector3.new(0,.1,0))
  S.NearBobberAttempt={Before=tostring(before),Target=tostring(hit.Position),Time=os.clock(),Note='Local physics attempt; native catch counter increase required'}
 end)
end)
function bot:FinishCastCharge(sessionId)
 local sid=sessionId or bot.CastSessionId
 task.spawn(function()
  local started=os.clock();local powerValue,releaseReason,previousValue,promoted
  while alive and C.Enabled and holding and sid==bot.CastSessionId and not bot:IsTaskLocked() and not machine.EnchantPending and os.clock()-started<C.CastChargeTimeout do
   local _,root=charParts()
   if not root then releaseReason='CHARACTER_REMOVED';break end
   for _,v in ipairs(root:GetChildren())do
    if not previousPower[v]and(v.Name=='power'or v.Name=='thunderpower')then
     local powerbar=v:FindFirstChild('powerbar');local bar=powerbar and powerbar:FindFirstChild('bar')
     if v.Name=='thunderpower'then powerValue=1
     elseif bar and bar:IsA('GuiObject')then powerValue=bar.Size.Y.Scale end
     if bar and powerValue and promoteNativePower(getRod(),bar,powerValue)then
      powerValue=0.995;promoted=true;S.LastPromotedCounter=catchCounter()
     end
     if C.AutoPerfectCast and FixedRoute.perfectRelease(powerValue,previousValue)then releaseReason='PERFECT_POWER_OBSERVED';break end
     if previousValue and powerValue and powerValue<previousValue and previousValue>.8 then
      releaseReason='FIRST_SWEEP_MISSED_RELEASE_WITHOUT_SECOND_CYCLE';break
     end
     previousValue=powerValue
    end
   end
   if releaseReason then break end
   if not C.AutoPerfectCast and os.clock()-started>=C.CastHold then releaseReason='FIXED_HOLD';break end
   RunService.Heartbeat:Wait()
  end
  if holding and sid==bot.CastSessionId then pcall(mouse,false)end
  -- DEEP-03: Always restore Humanoid.AutoRotate after finishing cast charge.
  restoreRotate()
  S.LastPerfectCast={ReleaseReason=releaseReason or(sid~=bot.CastSessionId and'CANCELLED_BY_TASK_LOCK'or(os.clock()-started>=C.CastChargeTimeout and'CHARGE_TIMEOUT'or'INPUT_RELEASED_OR_CANCELLED')),ObservedPower=powerValue,
   Seconds=os.clock()-started,PerfectWindowObserved=releaseReason=='PERFECT_POWER_OBSERVED',NativePowerPromoted=promoted==true}
 end)
end
function bot:ShakeTick(button)
 local now=os.clock()
 if button~=shakeButton then
  shakeButton=button;shakeStarted=now
  timing.ShakeStarted=now;timing.Counter=catchCounter()
  S.ShakeBurstRequests=0
 end
 -- Native UI activation only when FastShakeBurst is disabled (avoids unnecessary raycast 60x/s).
 safeFireSignal(button.Activated)
 if not C.FastShakeBurst then S.ShakeMode='NATIVE_UI_FAST';return end
 local tool=getRod();local values=tool and tool:FindFirstChild('values')
 local zone=values and values:FindFirstChild('bobberzone_object')
 local onWater=zone and zone.Value~=nil
 if not onWater then
  local bobber=tool and tool:FindFirstChild('bobber')
  local hit=bobber and bobber:IsA('BasePart')and workspace:Raycast(bobber.Position+Vector3.new(0,2,0),Vector3.new(0,-8,0),params())
  onWater=hit and hit.Material==Enum.Material.Water
 end
 if onWater and now-(shakeStarted or now)<=C.FastShakeWindow and now-lastBurst>=1/60 then
  shakeRemote:FireServer();lastBurst=now
  S.ShakeBurstRequests=(S.ShakeBurstRequests or 0)+1
  S.ShakeMode='BOUNDED_NATIVE_EVENT_BURST'
 else S.ShakeMode='NATIVE_UI_FALLBACK'end
end
local function counterChanged()
 local count=catchCounter()
 S.SessionCatchDelta=math.max(0,count-sessionCatchBaseline)
 if count>timing.Counter then
  if timing.ShakeStarted then
   local seconds=os.clock()-timing.ShakeStarted
   local sample={Seconds=seconds,ServerCatchCounter=count,CounterDelta=count-timing.Counter,
    Requests=S.ShakeBurstRequests or 0,Within1Second=seconds<=1}
   table.insert(timing.Samples,sample);if #timing.Samples>20 then table.remove(timing.Samples,1)end
   S.LastCatchTiming=sample;timing.ShakeStarted=nil
  end
  machine.LastProgress=os.clock();machine.LastFish=count
 end
 timing.Counter=count
end
local actualStats=stats()
local nativeCounter=actualStats and actualStats:FindFirstChild('tracker_fishcaught')
if nativeCounter then connect(nativeCounter:GetPropertyChangedSignal('Value'),counterChanged)end
connect(player:GetAttributeChangedSignal('FishCaughtInSession'),counterChanged)
local lastWaterCheck,lastConfirmedCast=0,-1
local bobberRay,bobberRayChar=RaycastParams.new(),nil
bobberRay.FilterType=Enum.RaycastFilterType.Exclude;bobberRay.RespectCanCollide=true
local function getBobberRay()
 if bobberRayChar~=player.Character then
  bobberRayChar=player.Character
  local list={bobberRayChar}
  for _,n in ipairs({'zones','active'})do local v=workspace:FindFirstChild(n);if v then table.insert(list,v)end end
  bobberRay.FilterDescendantsInstances=list
 end
 return bobberRay
end
local function checkBobberWater(now)
 if now-lastWaterCheck<.25 then return end
 lastWaterCheck=now
 if bot.AutomationBusy or now-castRequested<2 then return end
 local tool=currentRod and currentRod.Parent==player.Character and currentRod or getRod()
 local values=tool and tool:FindFirstChild('values')
 local value=values and values:FindFirstChild('state')and values.state.Value
 if not values or value~=RodState.Searching and value~=RodState.Luring then return end
 local bobber=tool:FindFirstChild('bobber')
 if not bobber or not bobber:IsA('BasePart')then return end
 local zone=values:FindFirstChild('bobberzone_object')
 local nativeWater=zone and zone.Value~=nil
 local hit=not nativeWater and workspace:Raycast(bobber.Position+Vector3.new(0,2,0),Vector3.new(0,-8,0),getBobberRay())or nil
 if nativeWater or hit and hit.Material==Enum.Material.Water then
  if lastConfirmedCast~=S.Casts then
   lastConfirmedCast=S.Casts
   S.BobberWaterConfirmed={NativeZone=nativeWater and tostring(zone.Value),Position=tostring(bobber.Position),Counter=catchCounter()}
  end
 elseif hit and hit.Normal.Y>.4 and not C.FreeFarmMode then invalidateCast('BOBBER_LANDED_ON_SHORE',bobber.Position)end
end
bot:OnStop(function()
 restoreRotate()
 local _,root=charParts();if root and bot.AutomationBusy then root.Anchored=false end
end)

-- Read-only Desolate radar scan; never switches to an unrelated island.
function bot:ScanDesolateRadar()
 local Zones=require(R.shared.modules.library.fish.zones)
 local pool=Zones['Desolate Deep']and Zones['Desolate Deep'].Pool or{}
 local report={Fish={},Abundances={},CurrentAbundances={},CurrentPoolConfirmed=false,
  Note='XP per fish is not XP per hour; Chance fields are weights, not percentages'}
 for _,name in ipairs(pool)do
  local f=Fish[name]or{}
  table.insert(report.Fish,{Name=name,XP=f.XP or 0,Rarity=f.Rarity,RawChance=f.Chance,
   Bait=f.FavouriteBait,NaturalChancePositive=(f.Chance or 0)>0,MinimumKg=f.WeightPool and f.WeightPool[1]/10})
 end
 table.sort(report.Fish,function(a,b)return a.XP>b.XP end)
 local tool=getRod();local bobber=tool and tool:FindFirstChild('bobber')
 local point=bobber and bobber:IsA('BasePart')and bobber.Position or automation.NearWaterPoint or automation.CastWaterPoint
 local function contains(part)
  if not point then return false end
  local p=part.CFrame:PointToObjectSpace(point);local half=part.Size/2
  return math.abs(p.X)<=half.X+.5 and math.abs(p.Y)<=half.Y+.5 and math.abs(p.Z)<=half.Z+.5
 end
 local folder=workspace:FindFirstChild('zones')and workspace.zones:FindFirstChild('fishing')
 for _,part in ipairs(folder and folder:GetChildren()or{})do
  if part:IsA('BasePart')and part.Name=='Desolate Deep'then
   if contains(part)then report.CurrentPoolConfirmed=true end
   local abundance=part:FindFirstChild('Abundance')
   if abundance and part:GetAttribute('BoundPlayerZone')=='Desolate Pocket'then
    local chance=abundance:FindFirstChild('Chance');local f=Fish[abundance.Value]or{}
    local row={Fish=abundance.Value,XP=f.XP or 0,Position=tostring(part.Position),Size=tostring(part.Size),
     WeightMultiplier=chance and 1+chance.Value/100 or 1.7,ContainsCurrentBobber=contains(part)}
    table.insert(report.Abundances,row)
    if row.ContainsCurrentBobber then table.insert(report.CurrentAbundances,row.Fish)end
   end
  end
 end
 table.sort(report.Abundances,function(a,b)return a.XP>b.XP end)
 report.BobberPosition=point and tostring(point)
 report.BestAbundanceByPerFishXP=report.Abundances[1]and report.Abundances[1].Fish
 report.CurrentPositionVerdict=not report.CurrentPoolConfirmed and'OUTSIDE_DESOLATE_POOL'
  or #report.CurrentAbundances>0 and'INSIDE_DESOLATE_WITH_RADAR_BONUS'or'INSIDE_DESOLATE_GENERAL_POOL_NO_RADAR_BONUS'
 S.DesolateRadar=report
 if type(writefile)=='function'then pcall(writefile,'FischDesolateRadar.json',Http:JSONEncode(report))end
 return report
end
C.AutoScanRadar=false
task.spawn(function()
 while alive do
  if C.Enabled and C.AutoScanRadar then pcall(function()bot:ScanDesolateRadar()end)end
  task.wait(60)
 end
end)

C.FastReel=true
C.ProgressSpeedMultiplier=10
C.TrueProgressSpeedMultiplier=10
clearFastReel=function()
    for _,modifier in ipairs(fastModifiers) do pcall(function()modifier:Destroy()end) end
    table.clear(fastModifiers)
    fastReel=nil
end
local function finiteMultiplier(value)
    if type(value)~='number' or value~=value or value==math.huge or value==-math.huge then return 1 end
    return math.clamp(value,1,10)
end
function bot:SetFastReel(enabled)
    C.FastReel=enabled==true
    if not C.FastReel then clearFastReel() end
end
local function syncFastReel(reel)
    if not C.Enabled or not C.FastReel or not reel or not reel.active or reel.isPaused then
        if fastReel then clearFastReel() end
        return
    end
    if fastReel~=reel then
        clearFastReel()
        fastReel=reel
        fastModifiers[1]=reel:CreateModifier('progressefficiency','force_final')
        fastModifiers[2]=reel:CreateModifier('trueprogressefficiency','force_final')
    end
    fastModifiers[1].Value=finiteMultiplier(C.ProgressSpeedMultiplier)
    fastModifiers[2].Value=finiteMultiplier(C.TrueProgressSpeedMultiplier)
    local obs=S.FastReelObserved
    if not obs then obs={};S.FastReelObserved=obs end
    obs.Rod=S.Rod;obs.ProgressSpeed=reel.progressefficiency
    obs.TrueProgressSpeed=reel.trueprogressefficiency
    obs.RequestedProgress=fastModifiers[1].Value;obs.RequestedTrueProgress=fastModifiers[2].Value
end


bot:OnStop(clearFastReel)

connect(UIS.InputBegan, function(input, processed)
    if not processed and input.KeyCode == Enum.KeyCode.F8 then bot:Stop() end
end)
do
 local endConnection
 local lastRodScan,cachedShakeBtn=0,nil
 local hbFrames,hbFpsClock=0,os.clock()
 bot._fpsMeasured=C.FPSCap or 30
 local function heartbeatBody(nowFrame)
  if not C.Enabled then clearFullBar(); if fastReel then clearFastReel() end; release(); restoreRotate(); state('PAUSED'); return end
  checkBobberWater(nowFrame)
  if not C.FreeFarmMode and C.AutoTutorial and S.Tutorial and S.Tutorial.State~='DONE' and S.Tutorial.State~='fish' and S.Tutorial.State~='fish_more' and not Reel.ActiveReel then
   release();state('TUTORIAL_'..S.Tutorial.State);return
  end
  if bot:IsTaskLocked() or machine.EnchantPending then release();state(machine.EnchantPending and 'WAIT_ENCHANT' or 'SUPERVISOR_BUSY');return end
  if C.PauseUnfocused and type(isrbxactive) == 'function' and not isrbxactive() then
   release(); state('WINDOW_UNFOCUSED'); return
  end
  if UIS:GetFocusedTextBox() then release(); state('TEXT_INPUT_PAUSED'); return end
  if workspace:GetAttribute('ClientCutsceneRunning') or player:GetAttribute('BlockCast') then
   release(); state('GAME_BLOCKED'); return
  end
  local reel = Reel.ActiveReel
  if reel ~= currentReel then
   clearFullBar()
   release()
   if endConnection then endConnection:Disconnect(); endConnection = nil end
   currentReel = reel
   reelStartedAt = reel and nowFrame or nil
   if reel then
    endConnection = connect(reel.OnMinigameEnd, function(won)
     if won then S.ReelWins += 1 else S.ReelLosses += 1 end
     S.LastAction = 'minigame result=' .. tostring(won)
    end)
   end
  end
  if reel then syncFastReel(reel); reelTick(reel) else
   if fastReel then clearFastReel() end
   if not currentRod or currentRod.Parent~=player.Character or nowFrame-lastRodScan>.4 then
    lastRodScan=nowFrame;currentRod=getRod()
   end
   if not currentRod then state('NO_ROD'); return end
   if currentRod.Parent ~= player.Character then
    local humanoid = player.Character and player.Character:FindFirstChildOfClass('Humanoid')
    if humanoid then humanoid:EquipTool(currentRod) end
    state('EQUIPPING'); return
   end
   local value = currentRod.values.state.Value
   if value ~= previousState then previousState = value; stateSince = nowFrame; powerBindAttempts = 0 end
   if nowFrame - stateSince > C.StallTimeout then
    state('STALLED_MOVE_NEAR_WATER');release();stateSince=nowFrame;if bot.RecoverStall then bot:RecoverStall()end;return
   end
   local castElapsed = math.min(nowFrame - lastCast, nowFrame - lastCastRelease)
   if nowFrame>=(bot.CrateOpenPendingUntil or 0) and FixedRoute.canStartCast(value==RodState.Equipped,C.AutoCast,holding,castElapsed,C.CastInterval) then
    if bot.PrepareCast and not bot:PrepareCast()then state('WAIT_VERIFIED_WATER');return end
    lastCast = nowFrame; S.Casts += 1; state('CASTING')
    bot.CastSessionId = (bot.CastSessionId or 0) + 1
    local castSid = bot.CastSessionId
    -- BUG-05 & V2-03: Support Mobile / Android emulator cast button and track for MouseButton1Up release.
    local mobile = gui:FindFirstChild('FishButtonMobile')
    local mBtn = mobile and mobile.Enabled and mobile:FindFirstChildWhichIsA('GuiButton', true)
    if mBtn and visible(mBtn) and safeFireSignal(mBtn.MouseButton1Down) then
     activeMobileBtn = mBtn
     holding = true
    else
     activeMobileBtn = nil
     mouse(true)
    end
    bot:FinishCastCharge(castSid)
   elseif value == RodState.Luring or value == RodState.Searching then
    state('WAITING_BITE')
    if C.AutoShake and nowFrame - lastShake >= C.ShakeInterval then
     local button=cachedShakeBtn
     local isBtnReady=(button~=nil and button.Parent~=nil and visible(button))
     if not isBtnReady then
      local shakeui=gui:FindFirstChild('shakeui')
      local safezone=shakeui and shakeui:FindFirstChild('safezone')
      button=safezone and safezone:FindFirstChildWhichIsA('GuiButton',true)
      cachedShakeBtn=button
      isBtnReady=(button~=nil and button:IsA('GuiButton') and visible(button))
     end
     if isBtnReady then
      lastShake = nowFrame
      if bot.ShakeTick then bot:ShakeTick(button)
      elseif not safeFireSignal(button.Activated) then
       local at=button.AbsolutePosition+button.AbsoluteSize/2
       VIM:SendMouseButtonEvent(at.X,at.Y,0,true,game,0)
       VIM:SendMouseButtonEvent(at.X,at.Y,0,false,game,0)
      end
      S.ShakeInputs=(S.ShakeInputs or 0)+1
     end
    end
   elseif value ~= RodState.Casting then state('ROD_STATE_' .. tostring(value)) end
  end
  if nowFrame - lastPlanner > 2 then
   lastPlanner = nowFrame; inspectUpgrade()
  end
 end
 connect(RunService.Heartbeat, function()
  if not alive then return end
  local nowFrame=os.clock()
  hbFrames+=1
  if nowFrame-hbFpsClock>=1 then
   bot._fpsMeasured=math.floor(hbFrames/(nowFrame-hbFpsClock)+0.5)
   hbFrames=0;hbFpsClock=nowFrame
  end
  local ok, err = pcall(heartbeatBody, nowFrame)
  if not ok then S.LastError = tostring(err); warn('[FischAutoFish] ' .. S.LastError) end
 end)
end

-- KAITOKID ULTRA-LITE CONTROL BAR (Zero TweenService, Zero Avatar Fetch, Zero Heavy Scanner)
local hudOK,hudErr=pcall(function()
 local startedAt=os.clock()
 local function getGuiParent()
  if type(gethui)=='function'then local ok,h=pcall(gethui);if ok and h then return h end end
  local ok,cg=pcall(function()return game:GetService('CoreGui')end)
  if ok and cg then return cg end
  return gui
 end
 local parent=getGuiParent()
 for _,n in ipairs({'FischAutoFishHUD','KaitokidHUD','KaitokidLiteHUD'})do
  local old=parent and parent:FindFirstChild(n)
  if old then pcall(function()old:Destroy()end)end
 end
 local screen=Instance.new('ScreenGui')
 screen.Name='KaitokidLiteHUD';screen.ResetOnSpawn=false;screen.IgnoreGuiInset=true
 screen.ZIndexBehavior=Enum.ZIndexBehavior.Sibling;screen.DisplayOrder=9999;screen.Parent=parent
 bot.Gui=screen

 local T={
  Bg=Color3.fromRGB(10,12,18),Hdr=Color3.fromRGB(15,18,27),Btn=Color3.fromRGB(22,27,40),
  Border=Color3.fromRGB(42,52,74),Text=Color3.fromRGB(245,248,252),Sub=Color3.fromRGB(148,163,184),
  Green=Color3.fromRGB(16,185,129),Cyan=Color3.fromRGB(56,189,248),
  Amber=Color3.fromRGB(245,158,11),Red=Color3.fromRGB(244,63,94),
 }
 local function corner(p,r)local c=Instance.new('UICorner');c.CornerRadius=UDim.new(0,r or 6);c.Parent=p end
 local function stroke(p,col)local s=Instance.new('UIStroke');s.Color=col or T.Border;s.Thickness=1;s.ApplyStrokeMode=Enum.ApplyStrokeMode.Border;s.Parent=p;return s end
 local function fmtMoney(n)
  n=tonumber(n)or 0
  if n>=1e9 then return string.format('%.2fB',n/1e9)
  elseif n>=1e6 then return string.format('%.2fM',n/1e6)
  elseif n>=1e3 then return string.format('%.1fK',n/1e3) end
  return tostring(math.floor(n))
 end
 local function fmtTime(s)s=math.max(0,math.floor(s));return string.format('%02d:%02d:%02d',math.floor(s/3600),math.floor(s%3600/60),s%60)end

 -- Pure Headless Backdrop (Active=false so VIM casts at 50%X 25%Y pass straight through)
 local backdrop=Instance.new('Frame')
 backdrop.Name='HeadlessBackdrop';backdrop.Size=UDim2.new(1,0,1,0)
 backdrop.BackgroundColor3=Color3.fromRGB(4,6,10);backdrop.BorderSizePixel=0
 backdrop.Active=false;backdrop.ZIndex=0;backdrop.Visible=C.Disable3DRendering==true
 pcall(function()backdrop.Interactable=false end);backdrop.Parent=screen

 local W,H_FULL,H_MIN=368,142,32
 local main=Instance.new('Frame')
 main.Name='KaitokidLiteMain';main.AnchorPoint=Vector2.new(1,0)
 main.Size=UDim2.new(0,W,0,H_FULL);main.Position=UDim2.new(1,-12,0,42)
 main.BackgroundColor3=T.Bg;main.BackgroundTransparency=0.05;main.BorderSizePixel=0
 main.ClipsDescendants=true;main.ZIndex=2;main.Parent=screen
 corner(main,9);stroke(main,T.Border)

 local mainScale=Instance.new('UIScale');mainScale.Parent=main
 local function computeScale()
  local cam=workspace.CurrentCamera;local vp=cam and cam.ViewportSize or Vector2.new(1280,720)
  return math.clamp(math.min((vp.Y-56)/(H_FULL+16),(vp.X-24)/W),0.62,1)
 end
 mainScale.Scale=computeScale()
 if workspace.CurrentCamera then
  connect(workspace.CurrentCamera:GetPropertyChangedSignal('ViewportSize'),function()mainScale.Scale=computeScale()end)
 end

 -- Header (Draggable)
 local hdr=Instance.new('Frame')
 hdr.Size=UDim2.new(1,0,0,H_MIN);hdr.BackgroundColor3=T.Hdr;hdr.BorderSizePixel=0;hdr.ZIndex=3;hdr.Parent=main
 corner(hdr,9)
 local titleLbl=Instance.new('TextLabel')
 titleLbl.BackgroundTransparency=1;titleLbl.Position=UDim2.new(0,10,0,0);titleLbl.Size=UDim2.new(1,-70,1,0)
 titleLbl.Font=Enum.Font.GothamBold;titleLbl.Text='KAITUN LITE • Lv 0 • 0 C$ • S0/5'
 titleLbl.TextColor3=T.Text;titleLbl.TextSize=11;titleLbl.TextTruncate=Enum.TextTruncate.AtEnd
 titleLbl.TextXAlignment=Enum.TextXAlignment.Left;titleLbl.ZIndex=4;titleLbl.Parent=hdr

 local function topBtn(txt,xOff,bg,fg)
  local b=Instance.new('TextButton')
  b.Size=UDim2.new(0,22,0,22);b.Position=UDim2.new(1,xOff,0.5,-11);b.BackgroundColor3=bg
  b.Font=Enum.Font.GothamBold;b.Text=txt;b.TextColor3=fg or T.Text;b.TextSize=11;b.AutoButtonColor=false;b.ZIndex=4;b.Parent=hdr
  corner(b,5);stroke(b,T.Border);return b
 end
 local minBtn=topBtn('—',-54,T.Btn)
 local stopBtn=topBtn('X',-28,Color3.fromRGB(48,16,26),Color3.fromRGB(253,164,175))

 local dragging,dragStart,startPos=false,nil,nil
 connect(hdr.InputBegan,function(inp)
  if inp.UserInputType==Enum.UserInputType.MouseButton1 or inp.UserInputType==Enum.UserInputType.Touch then
   dragging=true;dragStart=inp.Position;startPos=main.Position
  end
 end)
 connect(UIS.InputChanged,function(inp)
  if dragging and(inp.UserInputType==Enum.UserInputType.MouseMovement or inp.UserInputType==Enum.UserInputType.Touch)then
   local d=inp.Position-dragStart;local cam=workspace.CurrentCamera;local vp=cam and cam.ViewportSize or Vector2.new(1280,720)
   local sc=mainScale.Scale or 1
   local tx=math.clamp(startPos.X.Scale*vp.X+startPos.X.Offset+d.X,math.min(vp.X-6,W*sc+6),math.max(6,vp.X-6))
   local ty=math.clamp(startPos.Y.Scale*vp.Y+startPos.Y.Offset+d.Y,6,math.max(6,vp.Y-H_MIN*sc-6))
   main.Position=UDim2.new(0,math.floor(tx),0,math.floor(ty))
  end
 end)
 connect(UIS.InputEnded,function(inp)
  if inp.UserInputType==Enum.UserInputType.MouseButton1 or inp.UserInputType==Enum.UserInputType.Touch then dragging=false end
 end)

 -- Compact 2x4 Toggle Grid + 1 Status Line
 local body=Instance.new('Frame')
 body.BackgroundTransparency=1;body.Position=UDim2.new(0,8,0,36);body.Size=UDim2.new(1,-16,1,-42);body.ZIndex=3;body.Parent=main
 local function makeBtn(col,row,txt)
  local b=Instance.new('TextButton')
  b.Position=UDim2.new(col*0.25,col>0 and 2 or 0,0,row*32)
  b.Size=UDim2.new(0.25,col==0 and -2 or(col==3 and -2 or -4),0,28)
  b.BackgroundColor3=T.Btn;b.Font=Enum.Font.GothamBold;b.Text=txt;b.TextColor3=T.Text
  b.TextSize=10;b.TextTruncate=Enum.TextTruncate.AtEnd;b.AutoButtonColor=false;b.ZIndex=4;b.Parent=body
  corner(b,6);local st=stroke(b,T.Border);return b,st
 end
 local runBtn,runSt=makeBtn(0,0,'CHẠY')
 local modeBtn,modeSt=makeBtn(1,0,'FARM: TUYẾN')
 local crateBtn,crateSt=makeBtn(2,0,'HÒM: BẬT')
 local sellBtn,sellSt=makeBtn(3,0,'BÁN: MYTHIC')
 local renderBtn,renderSt=makeBtn(0,1,'3D: TẮT')
 local fpsBtn,fpsSt=makeBtn(1,1,'FPS: 30')
 local baitBtn,baitSt=makeBtn(2,1,'MỒI: BẬT')
 local reelBtn,reelSt=makeBtn(3,1,'REEL: x10')

 local infoLbl=Instance.new('TextLabel')
 infoLbl.BackgroundTransparency=1;infoLbl.Position=UDim2.new(0,2,0,66);infoLbl.Size=UDim2.new(1,-4,0,32)
 infoLbl.Font=Enum.Font.Code;infoLbl.Text='Đang khởi chạy... • F6 Thu gọn • F7 3D • F8 Dừng'
 infoLbl.TextColor3=T.Sub;infoLbl.TextSize=10;infoLbl.TextWrapped=true;infoLbl.TextXAlignment=Enum.TextXAlignment.Left;infoLbl.ZIndex=4;infoLbl.Parent=body

 local function syncAll()
  runBtn.Text=C.Enabled and'CHẠY'or'DỪNG';runSt.Color=C.Enabled and T.Green or T.Red
  modeBtn.Text=C.FreeFarmMode and'FARM: TẠI CHỖ'or'FARM: TUYẾN';modeSt.Color=C.FreeFarmMode and T.Cyan or T.Border
  local crateOn=C.AutoOpenCrates~=false and(C.AutoOpenAllCrates or C.AutoOpenBaitCrate)
  crateBtn.Text=crateOn and'HÒM: MAX'or'HÒM: TẮT';crateSt.Color=crateOn and T.Green or T.Red
  if C.SellMode=='NO_SELL'or C.NoSellFish then
   sellBtn.Text='BÁN: TẮT';sellSt.Color=T.Red
  elseif C.SellRareAndMythic then
   sellBtn.Text='BÁN: +MYTHIC';sellSt.Color=T.Amber
  else
   sellBtn.Text='BÁN: GIỮ VIP';sellSt.Color=T.Green
  end
  local off3d=C.Disable3DRendering==true
  backdrop.Visible=off3d;renderBtn.Text=off3d and'3D: TẮT'or'3D: BẬT';renderSt.Color=off3d and T.Green or T.Border
  fpsBtn.Text=(C.FPSCap or 0)>0 and('FPS: '..C.FPSCap)or'FPS: MAX'
  baitBtn.Text=C.AutoBait and'MỒI: BẬT'or'MỒI: TẮT';baitSt.Color=C.AutoBait and T.Green or T.Border
  reelBtn.Text=C.FastReel and'REEL: x10'or'REEL: THƯỜNG';reelSt.Color=C.FastReel and T.Cyan or T.Border
 end
 bot.OnHeadlessChanged=syncAll
 syncAll()

 local minimized=false
 local function toggleMin()
  minimized=not minimized;minBtn.Text=minimized and'+'or'—'
  main.Size=UDim2.new(0,W,0,minimized and H_MIN or H_FULL)
  body.Visible=not minimized
 end
 local fpsChoices,fpsIdx={30,20,15,60,0},1
 connect(minBtn.MouseButton1Click,toggleMin)
 connect(stopBtn.MouseButton1Click,function()bot:Stop()end)
 connect(runBtn.MouseButton1Click,function()C.Enabled=not C.Enabled;syncAll()end)
 connect(modeBtn.MouseButton1Click,function()
  C.FreeFarmMode=not C.FreeFarmMode
  if C.FreeFarmMode then restoreRotate();S.ActiveFarmZone=nil;automation.CastWaterPoint=nil end
  syncAll()
 end)
 connect(crateBtn.MouseButton1Click,function()
  local nextOn=not(C.AutoOpenCrates~=false and(C.AutoOpenAllCrates or C.AutoOpenBaitCrate))
  C.AutoOpenCrates=nextOn;C.AutoOpenAllCrates=nextOn;C.AutoOpenBaitCrate=nextOn;syncAll()
 end)
 connect(sellBtn.MouseButton1Click,function()
  if C.SellMode=='NO_SELL'or C.NoSellFish then
   C.SellMode='SELL_ALL_SAFE';C.NoSellFish=false;C.SellRareAndMythic=true
  elseif C.SellRareAndMythic then
   C.SellMode='SELL_ALL_SAFE';C.NoSellFish=false;C.SellRareAndMythic=false
  else
   C.SellMode='NO_SELL';C.NoSellFish=true;automation.PendingSale=false
  end
  automation.LastInvQty=nil;syncAll()
 end)
 connect(renderBtn.MouseButton1Click,function()bot:SetHeadless(not C.Disable3DRendering)end)
 connect(fpsBtn.MouseButton1Click,function()fpsIdx=fpsIdx%#fpsChoices+1;bot:SetFPSCap(fpsChoices[fpsIdx]);syncAll()end)
 connect(baitBtn.MouseButton1Click,function()C.AutoBait=not C.AutoBait;syncAll()end)
 connect(reelBtn.MouseButton1Click,function()
  C.FastReel=not C.FastReel;C.FullBar=C.FastReel
  if not C.FastReel then clearFullBar();if fastReel then clearFastReel()end end
  syncAll()
 end)
 connect(UIS.InputBegan,function(inp,proc)
  if proc then return end
  if inp.KeyCode==Enum.KeyCode.F7 then bot:SetHeadless(not C.Disable3DRendering)
  elseif inp.KeyCode==Enum.KeyCode.F6 then toggleMin() end
 end)

 task.spawn(function()
  while alive and screen.Parent do
   pcall(function()
    local stNum=tonumber(S.ProgressionStage)or 0
    local hdrTxt=string.format('KAITUN • Lv %d • %s C$ • %s',tonumber(S.Level)or 0,fmtMoney(S.Money),C.FreeFarmMode and'TẠI CHỖ'or('S'..stNum..'/5'))
    if titleLbl.Text~=hdrTxt then titleLbl.Text=hdrTxt end
    if not minimized then
     local txt=string.format('%s | +%d cá | %d FPS | %s\nCần: %s',tostring(S.State or'--'),tonumber(S.SessionCatchDelta)or 0,tonumber(bot._fpsMeasured)or 0,fmtTime(os.clock()-startedAt),tostring(S.Rod~=''and S.Rod or'--'))
     if infoLbl.Text~=txt then infoLbl.Text=txt end
    end
   end)
   task.wait(minimized and 2.5 or 1.5)
  end
 end)
end)
if not hudOK then warn('[KaitokidLiteHUD] '..tostring(hudErr));pcall(function()bot:SetHeadless(false)end)end
print('[FischAutoFish] STARTED; F8 or getgenv().FischAutoFish:Stop() to stop. Fixed route0..5; target Lv2000; no boats.')
return bot
]====]
if not game:IsLoaded()then game.Loaded:Wait()end
local p=game.Players.LocalPlayer
while not p or not p:GetAttribute('ControllersLoaded')do task.wait(1);p=game.Players.LocalPlayer end
local envOuter=getgenv and getgenv()or _G
envOuter.FischRuntimeSource=src
local fn,e=loadstring(src,'FischFixed1000');assert(fn,e);return fn()
