--]] Lynoria Nexus.hub for Rivals
--]] Delta Executor Optimized | Touch Friendly | Custom Config System

-- ========================== [ 0. ANTI-CHEAT BYPASS (AUTO-RUN) ] ==========================
pcall(function()
    local qwe;qwe=hookfunction(getrenv().setmetatable,newcclosure(function(Table,Metatable)
        if Metatable and typeof(Metatable)=="table" and rawget(Metatable,"__mode")=="kv" then
            local trace=debug.traceback()
            if trace:find("MiscellaneousController")then return qwe({1,2,3},{}) end
        end
        return qwe(Table,Metatable)
    end))
    local mt = getrawmetatable(game)
    local oldNamecall = mt.__namecall
    if setreadonly then setreadonly(mt, false) end
    mt.__namecall = newcclosure(function(self, ...)
        local method = getnamecallmethod()
        if method == "Kick" then return end
        return oldNamecall(self, ...)
    end)
    if setreadonly then setreadonly(mt, true) end
end)

local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/t17635898-cell/fdsafdsafd/refs/heads/main/dsa"))()
local ThemeManager = loadstring(game:HttpGet("https://raw.githubusercontent.com/t17635898-cell/fadsdfasfdas/refs/heads/main/sda"))()
local SaveManager = loadstring(game:HttpGet("https://raw.githubusercontent.com/mstudio45/LinoriaLib/main/addons/SaveManager.lua"))()

local Options = Library.Options
local Toggles = Library.Toggles

Library.ShowToggleFrameInKeybinds = true
Library.ShowCustomCursor = true
Library.NotifySide = "Left"

local Window = Library:CreateWindow({
    Title = "Lynoria Nexus.hub",
    Center = true, AutoShow = true, Resizable = true,
    ShowCustomCursor = true, UnlockMouseWhileOpen = true,
    NotifySide = "Left", TabPadding = 8, MenuFadeTime = 0.2
})

-- Services & Variables
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local LP = Players.LocalPlayer
local Cam = Workspace.CurrentCamera

local library_unloaded = false
local env = getgenv()

-- [팀 체크 모듈 적용]
local teamcheck = {}
function teamcheck.isSameTeam(targetPlayer)
    if not targetPlayer or targetPlayer == LP then return false end
    local playerTeamID = targetPlayer:GetAttribute("TeamID")
    local localTeamID = LP:GetAttribute("TeamID")
    if playerTeamID and localTeamID then
        return playerTeamID == localTeamID
    end
    return false
end

-- Tabs Setup
local Tabs = {
    Combat = Window:AddTab("Combat"),
    Movement = Window:AddTab("Movement"),
    Rage = Window:AddTab("Rage"),
    RageSetting = Window:AddTab("Rage Setting"),
    Visuals = Window:AddTab("Visuals"),
    Settings = Window:AddTab("Settings"),
}

-- ========================== [ 1번 코드 내부 로직 주입 ] ==========================
local v = {
    aim = { wall = true }, mov = { strafe = false },
    rb = {
        on = false, mode = "Teleport", targetMode = "Closest", autoSwitch = true,
        hyper = false, useManipulation = false, autoSwapSecondary = true, autoReloadPrimary = true,
        primarySlot = 1, secondarySlot = 2, shootDelay = 0, acSpd = 0.05,
        teleportDelay = 0.05, strafeSpeed = 1, orbitDist = 3, orbitHeight = -2,
        undergroundDepth = 5, randomMovement = false, randomOffsetRange = 3.5,
        randomHeightRange = 2, antiAim = false,
        dirBack = true, dirFront = false, dirLeft = true, dirRight = true, dirUp = false, dirDown = false,
        voidHideTime = 0, voidShootTime = 0.5,
    },
}

local _s = {
    rbActive = false, rbTarget = nil, rbConn = nil, rbACThread = nil,
    rbVoidHbConn = nil, rbVoidThread = nil, rbVoidTargetCF = nil,
    rbNextTeleportAt = 0, rbAmmoActionAt = 0, rbRandPos = nil, rbRandT = 0, rbLastFakePos = nil,
    csyncCF = nil, csyncLV = nil, csyncAV = nil,
    csyncLocalCF = nil, csyncLocalLV = nil, csyncLocalAV = nil,
    csyncConn = nil, csyncWarmRoot = nil, csyncWarmFrames = 0, csyncReadyAt = 0, csyncIdleT = 0,
    noclipConn = nil,
}

local PARTS = { "Head", "Torso", "UpperTorso", "HumanoidRootPart" }
local _slotKey = { [1] = Enum.KeyCode.One, [2] = Enum.KeyCode.Two, [3] = Enum.KeyCode.Three, [4] = Enum.KeyCode.Four }
local _losParams = RaycastParams.new() _losParams.FilterType = Enum.RaycastFilterType.Exclude

local FighterCtrl = nil
pcall(function() FighterCtrl = require(LP.PlayerScripts.Controllers:WaitForChild("FighterController", 10)) end)

local DesyncController = { Start = function(self, _t) end, Stop = function(self) end }
local EnumLib, manipulation = nil, nil

local function IsUnloaded() return not LP or not LP.Parent end
local function GetVM() return Workspace:FindFirstChild("ViewModels") end

local function EnableNoclip()
    if _s.noclipConn then return end
    _s.noclipConn = RunService.Stepped:Connect(function()
        local lc = LP.Character if not lc then return end
        for _, p in lc:GetDescendants() do if p:IsA("BasePart") then p.CanCollide = false end end
    end)
end

local function _scanWeapon(p)
    local vms = GetVM() if not vms then return "", "" end local pname = p.Name
    for _, m in vms:GetChildren() do
        if m:IsA("Model") then local s = m.Name local sp = s:find(" - ", 1, true) if sp and s:sub(1, sp - 1) == pname then local raw = s:sub(sp + 3) return raw, raw:lower() end end
    end
    return "", ""
end

local function IsDangerousWeapon(p)
    local _, w = _scanWeapon(p) return w:find("katana", 1, true) ~= nil or w:find("riot", 1, true) ~= nil or w:find("shield", 1, true) ~= nil
end

local function PlayerIsDead(p)
    if not p then return true end local c = p.Character if not c then return true end local h = c:FindFirstChild("Humanoid") return not h or h.Health <= 0 or not c:FindFirstChild("HumanoidRootPart")
end

local function ShouldSkip(p, checkTeam, checkRiot, checkKatana)
    if p == LP then return true end local c = p.Character if not c then return true end
    local h = c:FindFirstChild("Humanoid") local hrp = c:FindFirstChild("HumanoidRootPart")
    if not h or h.Health <= 0 or not hrp then return true end
    if checkTeam and teamcheck.isSameTeam(p) then return true end
    if (checkRiot or checkKatana) and IsDangerousWeapon(p) then return true end
    return false
end

local function _rand(mi, ma, dmi, dma) local r = math.random(mi, ma) while r >= dmi and r <= dma do r = math.random(mi, ma) end return r end
local _RND_LO, _RND_HI, _RND_DLO, _RND_DHI = -2147483646, 2147483646, -1147483646, 1147483646
local function _fakev() return Vector3.new(_rand(_RND_LO, _RND_HI, _RND_DLO, _RND_DHI), _rand(_RND_LO, _RND_HI, _RND_DLO, _RND_DHI), _rand(_RND_LO, _RND_HI, _RND_DLO, _RND_DHI)) end
local function _sliding(h) return h:FindFirstChildOfClass("BodyVelocity") ~= nil end

local function StopCsync()
    RunService:UnbindFromRenderStep("sh_csync") if _s.csyncConn then _s.csyncConn:Disconnect(); _s.csyncConn = nil end
    _s.csyncCF = nil; _s.csyncLV = nil; _s.csyncAV = nil; _s.csyncLocalCF = nil; _s.csyncLocalLV = nil; _s.csyncLocalAV = nil _s.csyncWarmRoot = nil; _s.csyncWarmFrames = 0; _s.csyncReadyAt = 0; _s.csyncIdleT = 0
end

local function StartCsync()
    RunService:UnbindFromRenderStep("sh_csync") if _s.csyncConn then _s.csyncConn:Disconnect(); _s.csyncConn = nil end
    _s.csyncWarmRoot = nil; _s.csyncWarmFrames = 0; _s.csyncReadyAt = tick() + 0.2; _s.csyncIdleT = 0
    _s.csyncConn = RunService.Heartbeat:Connect(function()
        if not _s.csyncCF and not v.mov.strafe and not _s.rbActive then _s.csyncIdleT += 1 if _s.csyncIdleT >= 30 then StopCsync(); return end else _s.csyncIdleT = 0 end
        local c = LP.Character local h = c and c:FindFirstChild("HumanoidRootPart") if not h then return end
        if h ~= _s.csyncWarmRoot then _s.csyncWarmRoot = h; _s.csyncWarmFrames = 0; _s.csyncReadyAt = tick() + 0.25 else _s.csyncWarmFrames += 1 end
        _s.csyncLocalCF = h.CFrame; _s.csyncLocalLV = h.AssemblyLinearVelocity; _s.csyncLocalAV = h.AssemblyAngularVelocity
        local cf = _s.csyncCF if not cf or _s.csyncWarmFrames < 3 or tick() < _s.csyncReadyAt then return end
        if _sliding(h) then local q = cf.Position h.CFrame = CFrame.new(q.X, q.Y, q.Z) * _s.csyncLocalCF.Rotation h.AssemblyAngularVelocity = _s.csyncAV or _fakev()
        else h.CFrame = cf; h.AssemblyLinearVelocity = _s.csyncLV or _fakev(); h.AssemblyAngularVelocity = _s.csyncAV or _fakev() end
    end)
    RunService:BindToRenderStep("sh_csync", Enum.RenderPriority.First.Value, function()
        local cf = _s.csyncLocalCF if not cf then return end local c = LP.Character local h = c and c:FindFirstChild("HumanoidRootPart") if not h then return end
        h.CFrame = cf; h.AssemblyLinearVelocity = _s.csyncLocalLV or Vector3.zero; h.AssemblyAngularVelocity = _s.csyncLocalAV or Vector3.zero
    end)
end

local _rbGen, _rbDuelMod, _rbInMatchT, _rbInMatch, _rbDSTgt, _rbTgtT = 0, nil, 0, false, nil, 0
local _TAU = math.pi * 2
local function RB_PressKey(kc) VirtualInputManager:SendKeyEvent(true, kc, false, game) task.wait(0.03) VirtualInputManager:SendKeyEvent(false, kc, false, game) end
local function RB_GetFighter() if not FighterCtrl then return nil end if FighterCtrl.LocalFighter then return FighterCtrl.LocalFighter end if FighterCtrl.GetFighter then return FighterCtrl:GetFighter(LP) end return nil end

local function RB_GetBestTarget()
    local lc = LP.Character local lhrp = lc and lc:FindFirstChild("HumanoidRootPart") if not lhrp then return nil end
    local lpos = lhrp.Position local best, bestV = nil, math.huge local useHP = v.rb.targetMode == "Lowest Health"
    for _, p in Players:GetPlayers() do
        if ShouldSkip(p, true, true, true) then continue end local c = p.Character local hrp = c:FindFirstChild("HumanoidRootPart") local hum = c:FindFirstChild("Humanoid")
        if not hrp or not hum or hum.Health <= 0 then continue end local val = useHP and hum.Health or (hrp.Position - lpos).Magnitude
        if val < bestV then bestV = val; best = p end
    end return best
end

local function RB_HasValidTarget() return _s.rbTarget ~= nil and not PlayerIsDead(_s.rbTarget) end
local function RB_ShouldShoot() return RB_HasValidTarget() and not IsDangerousWeapon(_s.rbTarget) end
local function RB_StopAutoClick() _s.rbACThread = nil end

local function RB_HandleAmmo()
    local fighter = RB_GetFighter() local item = fighter and fighter.EquippedItem if not fighter or not item then return false end
    local ammo = item:Get("Ammo") or 0 local slot = item:Get("Slot") or 1 if fighter:Get("Reloading") then return true end if ammo > 0 then return false end
    local now = tick() if now < _s.rbAmmoActionAt then return true end local ps = v.rb.primarySlot or 1 local ss = v.rb.secondarySlot or 2
    if slot == ps and v.rb.autoSwapSecondary then _s.rbAmmoActionAt = now + 0.45; RB_PressKey(_slotKey[ss] or Enum.KeyCode.Two); return true end
    if slot == ss and v.rb.autoReloadPrimary then _s.rbAmmoActionAt = now + 0.6; RB_PressKey(_slotKey[ps] or Enum.KeyCode.One) task.delay(0.18, function() if not _s.rbActive or IsUnloaded() then return end local f2 = RB_GetFighter() local i2 = f2 and f2.EquippedItem if not f2 or not i2 then return end if (i2:Get("Slot") or 1) == ps and (i2:Get("Ammo") or 0) <= 0 and not f2:Get("Reloading") then RB_PressKey(Enum.KeyCode.R) end end) return true end
    if slot == ps and v.rb.autoReloadPrimary then _s.rbAmmoActionAt = now + 0.5; RB_PressKey(Enum.KeyCode.R); return true end return true
end

local function RB_DoFire(thead)
    Cam = Workspace.CurrentCamera or Cam local f = RB_GetFighter() local i = f and f.EquippedItem local fired = false
    if v.rb.useManipulation and manipulation then if manipulation.fire then fired = manipulation.fire(thead) end if not fired and i and manipulation.builddata then local ammo = i.Get and i:Get("Ammo") or 0 if ammo > 0 then local oid = i:Get("ObjectID") local se = EnumLib and EnumLib:ToEnum("StartShooting") local fromPos = _s.csyncCF and _s.csyncCF.Position or Cam.CFrame.Position local shotPos = manipulation.shootpos and manipulation.shootpos(fromPos, thead.Position, thead.Parent) or fromPos if oid and se then fired = pcall(function() ReplicatedStorage.Remotes.Replication.Fighter.UseItem:FireServer(oid, se, manipulation.builddata(shotPos, thead), nil) end) end end end end
    if not fired and i and i.UseItem then fired = pcall(function() i:UseItem() end) end if not fired and f and f.UseItem then pcall(function() f:UseItem() end) end
end

local function RB_StartAmmoLoop()
    if _s.rbACThread then return end _s.rbACThread = task.spawn(function() while _s.rbActive and not IsUnloaded() do if not RB_HandleAmmo() and RB_ShouldShoot() and not v.rb.hyper then local tc = _s.rbTarget.Character local thead = tc and (tc:FindFirstChild("Head") or tc:FindFirstChild("HumanoidRootPart")) if thead then if v.rb.shootDelay > 0 then task.wait(v.rb.shootDelay) end RB_DoFire(thead) end end task.wait(math.max(0.01, v.rb.acSpd)) end _s.rbACThread = nil end)
end

local function RB_InMatch()
    local now = tick() if now - _rbInMatchT < 1 then return _rbInMatch end _rbInMatchT = now if not _rbDuelMod then local ps = LP:FindFirstChild("PlayerScripts") local ct = ps and ps:FindFirstChild("Controllers") local dc = ct and ct:FindFirstChild("DuelController") if dc then local ok, m = pcall(require, dc) if ok and m then _rbDuelMod = m end end end
    if _rbDuelMod and _rbDuelMod.GetDuel then local ok, duel = pcall(_rbDuelMod.GetDuel, _rbDuelMod, LP) _rbInMatch = ok and duel ~= nil else _rbInMatch = RB_GetFighter() ~= nil and LP.Character ~= nil and not PlayerIsDead(LP) end return _rbInMatch
end

local function RB_GetDirs(tr) local t = {} local lv = tr.CFrame.LookVector local rv = tr.CFrame.RightVector if v.rb.dirBack then t[#t + 1] = -lv end if v.rb.dirFront then t[#t + 1] = lv end if v.rb.dirLeft then t[#t + 1] = -rv end if v.rb.dirRight then t[#t + 1] = rv end if #t == 0 then t[1] = -lv; t[2] = rv; t[3] = -rv end return t end
local function RB_PickOffset(tr, thead) local ds = RB_GetDirs(tr) local d = ds[math.random(1, #ds)] local r = v.rb.orbitDist local h = v.rb.orbitHeight local pos = thead.Position + d * r + Vector3.new(0, h, 0) if v.rb.dirUp and math.random() < 0.2 then pos += Vector3.new(0, math.max(1, h), 0) elseif v.rb.dirDown and math.random() < 0.15 then pos += Vector3.new(0, -math.clamp(v.rb.undergroundDepth or 2, 1, 3), 0) end return pos end
local function RB_SetCsync(cf, pos, dt) local old = _s.rbLastFakePos _s.csyncCF = cf _s.csyncLV = (old and dt > 0) and (pos - old) / dt or Vector3.zero _s.csyncAV = Vector3.zero _s.rbLastFakePos = pos end

local _voidSavedCF, _voidSavedLV, _voidSavedAV
local function _voidBR() local n = math.random(_RND_LO, _RND_HI) while n >= _RND_DLO and n <= _RND_DHI do n = math.random(_RND_LO, _RND_HI) end return n end

local function EnableVoidCsync()
    if _s.rbVoidHbConn then return end _s.rbVoidHbConn = RunService.Heartbeat:Connect(function() pcall(function() local lc = LP.Character local h = lc and lc:FindFirstChild("HumanoidRootPart") if not h then return end _voidSavedCF = h.CFrame _voidSavedLV = h.AssemblyLinearVelocity _voidSavedAV = h.AssemblyAngularVelocity local tcf = _s.rbVoidTargetCF if tcf then h.CFrame = tcf; h.AssemblyLinearVelocity = Vector3.zero; h.AssemblyAngularVelocity = Vector3.zero elseif _sliding(h) then local p = _voidSavedCF.Position h.CFrame = CFrame.new(p.X + _voidBR(), p.Y + _voidBR(), p.Z + _voidBR()) * _voidSavedCF.Rotation h.AssemblyAngularVelocity = Vector3.new(_voidBR(), _voidBR(), _voidBR()) else h.CFrame = CFrame.new(_voidBR(), _voidBR(), _voidBR()) * CFrame.Angles(math.pi, math.pi, math.pi) h.AssemblyLinearVelocity = Vector3.new(_voidBR(), _voidBR(), _voidBR()) h.AssemblyAngularVelocity = Vector3.new(_voidBR(), _voidBR(), _voidBR()) end end) end)
    RunService:BindToRenderStep("sh_rbvoid", Enum.RenderPriority.First.Value, function() if not _voidSavedCF then return end pcall(function() local lc = LP.Character local h = lc and lc:FindFirstChild("HumanoidRootPart") if not h then return end h.CFrame = _voidSavedCF h.AssemblyLinearVelocity = _voidSavedLV h.AssemblyAngularVelocity = _voidSavedAV end) end)
end

local function DisableVoidCsync() if _s.rbVoidHbConn then _s.rbVoidHbConn:Disconnect(); _s.rbVoidHbConn = nil end RunService:UnbindFromRenderStep("sh_rbvoid") _s.rbVoidTargetCF = nil _s.rbVoidThread = nil _voidSavedCF = nil _voidSavedLV = nil _voidSavedAV = nil end

local function RB_StartVoidLoop(myGen)
    if _s.rbVoidThread then return end EnableVoidCsync() _s.rbVoidThread = task.spawn(function() local rb = v.rb while _s.rbActive and rb.on and _rbGen == myGen and not IsUnloaded() do if not RB_HasValidTarget() then _s.rbVoidTargetCF = nil task.wait(0.05) continue end _s.rbVoidTargetCF = nil if rb.voidHideTime > 0 then task.wait(rb.voidHideTime) end if not _s.rbActive or not rb.on or _rbGen ~= myGen then break end local tgt = _s.rbTarget if tgt and not PlayerIsDead(tgt) then local tc = tgt.Character local tr = tc and tc:FindFirstChild("HumanoidRootPart") local thead = tc and (tc:FindFirstChild("Head") or tr) if tr and thead then local shootCF = CFrame.new(thead.Position) _s.rbVoidTargetCF = shootCF _s.csyncCF = shootCF if rb.voidShootTime > 0 then task.wait(rb.voidShootTime) end if not IsDangerousWeapon(tgt) and RB_HasValidTarget() then RB_DoFire(thead) end _s.csyncCF = nil end end end _s.rbVoidThread = nil if _rbGen == myGen then DisableVoidCsync() end end)
end

local function StartRageBot()
    if not v.rb.on then return end _rbGen += 1 local myGen = _rbGen _s.rbActive = false if _s.rbConn then _s.rbConn:Disconnect(); _s.rbConn = nil end DisableVoidCsync() RB_StopAutoClick() task.wait(0.05) if myGen ~= _rbGen or not v.rb.on then return end
    _s.rbActive = true _s.rbTarget = nil _s.rbNextTeleportAt = 0 _s.rbAmmoActionAt = 0 _s.rbRandPos = nil _s.rbRandT = 0 _s.rbLastFakePos = nil _rbDSTgt = nil _rbInMatchT = 0 _rbInMatch = false _rbTgtT = 0 RB_StartAmmoLoop() EnableNoclip() local rb = v.rb if rb.mode == "Void" then RB_StartVoidLoop(myGen) else StartCsync() end
    local aaPhase = 0 local orbitAngle = math.random() * _TAU
    _s.rbConn = RunService.Stepped:Connect(function(_, dt) if not _s.rbActive or not rb.on or IsUnloaded() then if _s.rbConn then _s.rbConn:Disconnect(); _s.rbConn = nil end RB_StopAutoClick() return end local lc = LP.Character local lhrp = lc and lc:FindFirstChild("HumanoidRootPart") if not lhrp then return end if not RB_InMatch() then _s.csyncCF = nil _s.csyncLV = nil _s.csyncAV = nil _s.rbLastFakePos = nil return end
        local now = tick() local tgt = _s.rbTarget if tgt and PlayerIsDead(tgt) then _s.rbTarget = nil tgt = nil end if now - _rbTgtT >= 0.1 and (rb.autoSwitch or not tgt) then _rbTgtT = now local t = RB_GetBestTarget() if t then _s.rbTarget = t tgt = t if t ~= _rbDSTgt then _rbDSTgt = t DesyncController:Start(t) end end end
        if not tgt then if _rbDSTgt then DesyncController:Stop() _rbDSTgt = nil end _s.csyncCF = nil _s.csyncLV = nil _s.csyncAV = nil _s.rbLastFakePos = nil return end
        local tc = tgt.Character local tr = tc and tc:FindFirstChild("HumanoidRootPart") local thead = tc and (tc:FindFirstChild("Head") or tr) if not tc or not tr or not thead then _s.rbTarget = nil return end local mode = rb.mode if mode == "Void" then return end
        local isUG = mode == "Underground" local h = rb.orbitHeight local r = rb.orbitDist local targetPos
        if isUG then targetPos = thead.Position - tr.CFrame.LookVector * r + Vector3.new(0, -rb.undergroundDepth, 0) elseif mode == "Teleport" then if rb.randomMovement then if not _s.rbRandPos or (now - _s.rbRandT) >= (0.08) then _s.rbRandT = now _s.rbRandPos = RB_PickOffset(tr, thead) + Vector3.new(math.cos(math.random() * _TAU), 0, math.sin(math.random() * _TAU)) * (math.random() * rb.randomOffsetRange * 0.35) + Vector3.new(0, (math.random() * 2 - 1) * rb.randomHeightRange * 0.35, 0) end targetPos = _s.rbRandPos else targetPos = RB_PickOffset(tr, thead) end elseif mode == "Orbit" then orbitAngle += dt * math.max(1, rb.strafeSpeed * 1.5) targetPos = thead.Position + Vector3.new(math.cos(orbitAngle) * r, h, math.sin(orbitAngle) * r) else targetPos = thead.Position - tr.CFrame.LookVector * r + Vector3.new(0, -rb.undergroundDepth, 0) end
        local faceCF = CFrame.new(targetPos, thead.Position) if rb.antiAim then aaPhase += dt * 20 faceCF = faceCF * CFrame.Angles(0, math.rad(math.sin(aaPhase) * 70), 0) end RB_SetCsync(faceCF, targetPos, dt)
        local shouldFire = not IsDangerousWeapon(tgt) and RB_HasValidTarget() if shouldFire then if rb.hyper or (mode == "Orbit" and not isUG) then RB_DoFire(thead) elseif mode == "Teleport" and not isUG and now >= _s.rbNextTeleportAt then _s.rbNextTeleportAt = now + rb.teleportDelay RB_DoFire(thead) end end end)
end

local function StopRageBot() _rbGen += 1 _s.rbActive = false if _s.rbConn then _s.rbConn:Disconnect(); _s.rbConn = nil end RB_StopAutoClick() _s.rbTarget = nil _s.rbNextTeleportAt = 0 _s.rbAmmoActionAt = 0 _s.rbRandPos = nil _s.rbRandT = 0 _s.rbLastFakePos = nil _rbDSTgt = nil _rbInMatchT = 0 _rbInMatch = false _s.csyncCF = nil _s.csyncLV = nil _s.csyncAV = nil v.rb.on = false DesyncController:Stop() StopCsync() DisableVoidCsync() if _s.noclipConn then _s.noclipConn:Disconnect(); _s.noclipConn = nil end local lc = LP.Character if lc then for _, p in lc:GetDescendants() do if p:IsA("BasePart") then p.CanCollide = true end end end end

LP.CharacterAdded:Connect(function() if not _s.rbActive then return end _s.csyncCF = nil _s.csyncLV = nil _s.csyncAV = nil _s.rbLastFakePos = nil task.wait(1.5) StartRageBot() end)

-- ========================== [ 1. COMBAT TAB ] ==========================
local CombatGroup = Tabs.Combat:AddLeftGroupbox("Combat")
local AutomationGroup = Tabs.Combat:AddLeftGroupbox("Automation")

CombatGroup:AddToggle("NoRecoil", { Text = "No Recoil", Default = false })
CombatGroup:AddToggle("NoSpread", { Text = "No Spread", Default = false })
CombatGroup:AddToggle("KnifeFarm", { Text = "Knife Farm (Auto Backstab)", Default = false })
CombatGroup:AddToggle("TriggerBot", { Text = "Trigger Bot (Auto Fire)", Default = false })
CombatGroup:AddToggle("GunUnequip", { Text = "Quick Switch (No Unequip CD)", Default = false })
CombatGroup:AddToggle("InfDoubleJump", { Text = "Infinite Double Jump", Default = false })

-- [복원됨] 슬라이더 형식으로 되돌림. 최대(100)가 일반 속도, 낮아질수록 빨라짐.
CombatGroup:AddSlider("InstantHit", { Text = "Instant Projectile (1=Fast, 100=Normal)", Default = 100, Min = 1, Max = 100, Rounding = 0 })
CombatGroup:AddSlider("RapidFire", { Text = "Rapid Fire (1=Fast, 100=Normal)", Default = 100, Min = 1, Max = 100, Rounding = 0 })

AutomationGroup:AddToggle("AutoCollect", { Text = "Auto Collect (Health/Ammo)", Default = false })

local HitRunGroup = Tabs.Combat:AddRightGroupbox("Hit & Run")
HitRunGroup:AddToggle("HitRun", { Text = "Hit Run (Teleport)", Default = false })
HitRunGroup:AddSlider("HitRunHideTime", { Text = "Hit Run Hide Time", Default = 0.05, Min = 0, Max = 0.1, Rounding = 3 })

-- Combat Logic Setup
local clientItemModule = require(LP.PlayerScripts.Modules.ClientReplicatedClasses.ClientFighter.ClientItem)
local Utility = require(ReplicatedStorage.Modules.Utility)

-- [수정됨] 슬라이더 값에 따라 속도/쿨타임 조절 (100=원래 속도 유지, 1=초고속/초연사)
local originalInput = clientItemModule.Input
clientItemModule.Input = function(self, ...)
    if self and type(self) == "table" and self.Info then
        local speedVal = Options.InstantHit.Value
        self.Info.ProjectileSpeed = (speedVal == 100) and self.Info.ProjectileSpeed or (99999999 / speedVal)
        
        local fireVal = Options.RapidFire.Value
        self.Info.ShootCooldown = (fireVal == 100) and self.Info.ShootCooldown or (fireVal / 100)
        self.Info.QuickShotCooldown = (fireVal == 100) and self.Info.QuickShotCooldown or (fireVal / 100)
    end
    return originalInput(self, ...)
end

-- [새로운 노 스프레드 로직 - IsAiming 강제]
pcall(function()
    local Gun = require(LP.PlayerScripts.Modules.ItemTypes.Gun)
    if Gun and Gun.Update then
        local oldGunUpdate = Gun.Update
        Gun.Update = function(self, dt, ...)
            if Toggles.NoSpread.Value then
                if self.SetReplicate then
                    self:SetReplicate("IsAiming", true)
                end
            end
            return oldGunUpdate(self, dt, ...)
        end
    end
end)

-- [새로운 노 반동 로직 - _Recoil 무시]
pcall(function()
    local ClientItemHook = require(LP.PlayerScripts.Modules.ClientReplicatedClasses.ClientFighter.ClientItem)
    if ClientItemHook and ClientItemHook._Recoil then
        local oldRecoil = ClientItemHook._Recoil
        ClientItemHook._Recoil = function(...)
            if Toggles.NoRecoil.Value then return end
            return oldRecoil(...)
        end
    end
end)

-- [Gun Unequip Logic]
pcall(function()
    local Gun = require(LP.PlayerScripts.Modules.ItemTypes.Gun)
    if Gun and Gun.Unequip then 
        local oldUnequip = Gun.Unequip 
        Gun.Unequip = function(self, ...) 
            if Toggles.GunUnequip.Value then self._shoot_cooldown = 0 end 
            return oldUnequip(self, ...) 
        end 
    end
end)

-- [Infinite Double Jump Logic]
local mechController pcall(function() mechController = require(LP.PlayerScripts.Controllers.MechanicsController) end)
RunService.Heartbeat:Connect(function() if Toggles.InfDoubleJump.Value and mechController then table.clear(mechController._double_jumps_used) local item = mechController.LocalFighter and mechController.LocalFighter.EquippedItem if item and item.Info then item.Info.MaxDoubleJumps = 1 end end end)

-- [TargetController]
local TargetController = {}
do 
    function TargetController:init() 
        self.active = true; self.target = nil 
        self.connection = RunService.Heartbeat:Connect(function()
            if not self.active then return end 
            self.target = self:GetClosestTarget()            
        end)
    end 
    function TargetController:IsValidTarget(character)
        local rootPart = character:FindFirstChild('HumanoidRootPart')
        local head = character:FindFirstChild('Head')
        local humanoid = character:FindFirstChildWhichIsA('Humanoid')
        return rootPart and head and humanoid and humanoid.Health > 0 or false 
    end 
    function TargetController:GetClosestTarget() 
        local closestTarget = nil; local maxDistance = math.huge 
        local mousePos = UserInputService:GetMouseLocation()
        for _, player in next, Players:GetPlayers() do 
            if player == LP then continue end 
            if teamcheck.isSameTeam(player) then continue end
            local character = player.Character 
            if not character or not self:IsValidTarget(character) then continue end 
            local rootPart = character.HumanoidRootPart 
            local screenPos, onScreen = Workspace.CurrentCamera:WorldToViewportPoint(rootPart.Position)
            if not onScreen then continue end 
            local rootPos = Vector2.new(screenPos.X, screenPos.Y)
            local targetDist = (mousePos - rootPos).magnitude 
            if targetDist < maxDistance then maxDistance = targetDist; closestTarget = player end 
        end 
        return closestTarget
    end 
    TargetController:init()
end 

-- [Wallbang Logic]
local WallbangController = {}
do 
    function WallbangController:init() 
        self.active = true; self.desyncCleanup = nil; self:Start()
    end 
    function WallbangController:Start() 
        self:Stop(); self.active = true 
        local GunItem = require(LP.PlayerScripts.Modules.ItemTypes.Gun)
        self.startShootingRef = GunItem.StartShooting
        GunItem.StartShooting = function(controller, ...) 
            local result = {self.startShootingRef(controller, ...)} 
            local clientFighter = controller.ClientFighter 
            if not clientFighter.IsLocalPlayer then return unpack(result) end 
            local cameraData = result[3]
            if not cameraData or typeof(cameraData) ~= 'table' then return unpack(result) end 
            result[4] = true
            local targetPlayer = TargetController.target
            if not self.active or not targetPlayer or (targetPlayer and not targetPlayer.Character) then return unpack(result) end 
            local useDesync = Toggles.DesyncWallbang.Value
            local useBulletWb = Toggles.BulletWallbang.Value
            if useDesync then 
                if env.DesyncController.currentTarget ~= targetPlayer then env.DesyncController:Start(targetPlayer) task.wait(0.1) end 
                if self.desyncCleanup then task.cancel(self.desyncCleanup) self.desyncCleanup = nil end 
            end
            if useDesync or useBulletWb then
                local targetHead = targetPlayer.Character.Head 
                local targetPos = targetHead.Position; local targetCFrame = targetHead.CFrame 
                local shootingPos = targetHead.Position - Vector3.new(0, 8, 0)
                local shootingOffset = targetCFrame:ToObjectSpace(CFrame.new(targetPos + Vector3.new(math.random(), math.random(), math.random())))
                cameraData[utf8.char(0)] = Utility:EncodeCFrame(CFrame.new(shootingPos, targetPos) * CFrame.Angles(CFrame.lookAt(shootingPos, targetPos):ToOrientation()))
                cameraData[utf8.char(1)] = Utility:EncodeCFrame(CFrame.new(targetPos) * CFrame.Angles(CFrame.lookAt(shootingPos, targetPos):ToOrientation()))
                cameraData[utf8.char(2)] = targetHead
                cameraData[utf8.char(3)] = Utility:EncodeCFrame(shootingOffset)
            end
            if useDesync then self.desyncCleanup = task.delay(0.15, function() env.DesyncController:Stop() end) end
            return unpack(result)
        end 
    end 
    function WallbangController:Stop()
        self.active = false 
        local GunItem = require(LP.PlayerScripts.Modules.ItemTypes.Gun)
        GunItem.StartShooting = self.startShootingRef 
        if self.desyncCleanup then task.cancel(self.desyncCleanup) self.desyncCleanup = nil end 
    end 
    WallbangController:init() 
end 

-- [DesyncController]
env.DesyncController = {} 
do 
    function DesyncController:init() self.active = false; self.connection = nil; self.currentTarget = nil end 
    function DesyncController:Start(target)
        self:Stop(); self.active = true 
        self.connection = RunService.Heartbeat:Connect(function() 
            if not self.active then return end 
            local rootPart = LP.Character and LP.Character:FindFirstChild('HumanoidRootPart')
            if not rootPart then return end 
            local targetRoot = target and target.Character and target.Character:FindFirstChild('HumanoidRootPart')
            if not targetRoot then self:Stop() return end 
            self.currentTarget = target
            local desyncCFrame = targetRoot.CFrame * CFrame.new(0, 7, -2)
            local backupCFrame = rootPart.CFrame; local backupVelocity = rootPart.Velocity; local backupRotVelocity = rootPart.RotVelocity 
            rootPart.CFrame = desyncCFrame 
            RunService:BindToRenderStep('desync_fallback', 101, function() 
                rootPart.CFrame = backupCFrame; rootPart.Velocity = backupVelocity; rootPart.RotVelocity = backupRotVelocity 
                RunService:UnbindFromRenderStep('desync_fallback')
            end)
        end) 
    end 
    function DesyncController:Stop() self.active = false; self.currentTarget = nil; if self.connection then self.connection:Disconnect() self.connection = nil end end 
    DesyncController:init()
end 

-- [Knife Farm Logic]
task.spawn(function()
    while task.wait(0.1) do
        if library_unloaded then break end
        if Toggles.KnifeFarm.Value then
            local item = FighterCtrl and FighterCtrl:GetFighter(LP) and FighterCtrl:GetFighter(LP).EquippedItem
            if item and item.Info and (item.Info.Class == "Melee" or item.Info.Type == "Melee") then
                local targetPlayer = TargetController.target
                if targetPlayer and targetPlayer.Character and targetPlayer.Character:FindFirstChild("HumanoidRootPart") then
                    local myChar = LP.Character local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart") local targetRoot = targetPlayer.Character.HumanoidRootPart
                    if myRoot and targetRoot then
                        local savedCFrame = myRoot.CFrame myRoot.CFrame = targetRoot.CFrame * CFrame.new(0, 0, 3) if mouse2click then mouse2click() end task.wait(0.1) if myRoot and myRoot.Parent then myRoot.CFrame = savedCFrame end task.wait(0.5)
                    end
                end
            end
        end
    end
end)

-- [Trigger Bot Logic]
task.spawn(function()
    while task.wait(0.05) do
        if library_unloaded then break end
        if Toggles.TriggerBot.Value and TargetController.target then
            VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 1) task.wait(0.05) VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 1) task.wait(0.1)
        end
    end
end)

-- [Auto Collect Logic]
RunService.RenderStepped:Connect(function()
    if library_unloaded then return end if not Toggles.AutoCollect.Value then return end
    local character = LP.Character; if not character then return end local hrp = character:FindFirstChild("HumanoidRootPart"); if not hrp then return end
    local humanoid = character:FindFirstChild("Humanoid") local needsHealth = humanoid and humanoid.Health < humanoid.MaxHealth
    for _, obj in Workspace:GetChildren() do if obj.Name == "_drop" and obj:IsA("BasePart") then if (obj:FindFirstChild("Health") and needsHealth) or obj:FindFirstChild("Ammo") then firetouchinterest(hrp, obj, 0); firetouchinterest(hrp, obj, 1) end end end
end)

-- ========================== [ 2. MOVEMENT TAB ] ==========================
local MoveGroup = Tabs.Movement:AddLeftGroupbox("Movement")
MoveGroup:AddToggle("VoidMode", { Text = "Void Mode", Default = false })
MoveGroup:AddToggle("AntiAim", { Text = "Anti-Aim", Default = false })
MoveGroup:AddToggle("Csync", { Text = "Csync", Default = false })
MoveGroup:AddToggle("Noclip", { Text = "Noclip", Default = false })

local SlideGroup = Tabs.Movement:AddLeftGroupbox("Slide")
SlideGroup:AddSlider("SlideBoost", { Text = "Slide Boost (1=Normal)", Default = 1, Min = 1, Max = 5, Rounding = 1 })

local OrbitGroup = Tabs.Movement:AddRightGroupbox("Orbit")
OrbitGroup:AddToggle("Orbit", { Text = "Enable Orbit Loop", Default = false })
OrbitGroup:AddToggle("OrbitTeamCheck", { Text = "Team Check", Default = true })
OrbitGroup:AddSlider("OrbitRadius", { Text = "Orbit Radius Distance", Default = 50, Min = 0, Max = 10000, Rounding = 0 })
OrbitGroup:AddSlider("OrbitSpeed", { Text = "Orbit Rotate Speed Rate", Default = 5, Min = 1, Max = 100, Rounding = 1 })
OrbitGroup:AddDropdown("OrbitTargetMode", { Values = {"Closest", "Farthest", "Random"}, Default = 1, Text = "Target Mode" })

local function gH() local c=LP.Character return c and c:FindFirstChild("HumanoidRootPart") or nil end
local orbitAngle = 0
task.spawn(function()
    while task.wait() do if library_unloaded then break end local h = gH() if h then if Toggles.Orbit.Value then local t = nil; local cD, fD = math.huge, -1; local plrs = {} for _, p in ipairs(Players:GetPlayers()) do if p ~= LP and p.Character then if Toggles.OrbitTeamCheck.Value and teamcheck.isSameTeam(p) then continue end local th, tm = p.Character:FindFirstChild("HumanoidRootPart"), p.Character:FindFirstChild("Humanoid") if th and tm and tm.Health > 0 then table.insert(plrs, {h=th, d=LP:DistanceFromCharacter(th.Position)}) end end end if #plrs > 0 then local mode = Options.OrbitTargetMode.Value if mode == "Closest" then for _, v in ipairs(plrs) do if v.d < cD then cD = v.d; t = v.h end end elseif mode == "Farthest" then for _, v in ipairs(plrs) do if v.d > fD then fD = v.d; t = v.h end end else t = plrs[math.random(1, #plrs)].h end if t then orbitAngle = orbitAngle + Options.OrbitSpeed.Value h.Velocity = Vector3.new(0,0,0) h.CFrame = CFrame.new(t.Position.X + math.cos(orbitAngle) * Options.OrbitRadius.Value, t.Position.Y + 2, t.Position.Z + math.sin(orbitAngle) * Options.OrbitRadius.Value) end end end end end end)

if mechController then local origSlideSpeed = nil local oldSlide = mechController.Slide function mechController:Slide(...) local f = self.LocalFighter if f then local currentMax = f:Get("SlidingSpeedMax") if not origSlideSpeed then origSlideSpeed = currentMax or 3 end if Options.SlideBoost.Value > 1 then f:Set("SlidingSpeedMax", origSlideSpeed * Options.SlideBoost.Value) end end return oldSlide(self, ...) end end

-- ========================== [ 3. RAGE TAB ] ==========================
local RageGroup = Tabs.Rage:AddLeftGroupbox("Rage Bot")
RageGroup:AddToggle("RageBot", { Text = "Rage Bot", Default = false })
RageGroup:AddDropdown("RageMode", { Values = {"Teleport", "Orbit", "Underground"}, Default = 1, Text = "Rage Mode" })
RageGroup:AddToggle("HyperMode", { Text = "Hyper Mode", Default = false })
RageGroup:AddToggle("UseManipulation", { Text = "Use Manipulation", Default = false })
RageGroup:AddToggle("AutoSwapSecondary", { Text = "Auto Swap Secondary", Default = true })
RageGroup:AddToggle("AutoReloadPrimary", { Text = "Auto Reload Primary", Default = true })
RageGroup:AddSlider("ShootDelay", { Text = "Shoot Delay", Default = 0, Min = 0, Max = 0.5, Rounding = 3 })

local VoidGroupR = Tabs.Rage:AddRightGroupbox("Void Settings")
VoidGroupR:AddSlider("VoidHideTime", { Text = "Void Hide Time", Default = 0, Min = 0, Max = 0.5, Rounding = 3 })
VoidGroupR:AddSlider("VoidShootTime", { Text = "Void Shoot Time", Default = 0.5, Min = 0, Max = 0.5, Rounding = 3 })

local OrbitGroupR = Tabs.Rage:AddLeftGroupbox("Orbit Settings")
OrbitGroupR:AddSlider("OrbitDist", { Text = "Orbit Distance", Default = 3, Min = 1.25, Max = 5, Rounding = 2 })
OrbitGroupR:AddSlider("OrbitHeight", { Text = "Orbit Height", Default = -2, Min = -2, Max = 6, Rounding = 1 })
OrbitGroupR:AddSlider("StrafeSpeed", { Text = "Strafe Speed", Default = 1, Min = 1, Max = 20, Rounding = 1 })

local TeleGroupR = Tabs.Rage:AddRightGroupbox("Teleport Settings")
TeleGroupR:AddSlider("TeleportDelay", { Text = "Teleport Delay", Default = 0.05, Min = 0, Max = 0.1, Rounding = 3 })
TeleGroupR:AddDropdown("Direction", { Values = {"Back", "Front", "Left", "Right", "Up", "Down"}, Default = 1, Text = "Direction" })
TeleGroupR:AddToggle("DirectionEnabled", { Text = "Enable Direction", Default = false })
TeleGroupR:AddSlider("RandomOffsetRange", { Text = "Random Offset Range", Default = 3.5, Min = 1, Max = 6, Rounding = 1 })
TeleGroupR:AddSlider("RandomHeightRange", { Text = "Random Height Range", Default = 2, Min = 0, Max = 4, Rounding = 1 })

-- ========================== [ 4. RAGE SETTING TAB ] ==========================
local RagSetGroup = Tabs.RageSetting:AddLeftGroupbox("Rage Settings")
RagSetGroup:AddSlider("UndergroundDepth", { Text = "Underground Depth", Default = 5, Min = 3, Max = 8, Rounding = 1 })

-- ========================== [ 로직 연동 ] ==========================
local function UpdateRageBot()
    v.rb.on = Toggles.RageBot.Value or Toggles.HitRun.Value or Toggles.VoidMode.Value
    if Toggles.VoidMode.Value then v.rb.mode = "Void" elseif Toggles.HitRun.Value then v.rb.mode = "Teleport" elseif Toggles.RageBot.Value then v.rb.mode = Options.RageMode.Value end
    v.rb.hyper = Toggles.HyperMode.Value v.rb.useManipulation = Toggles.UseManipulation.Value v.rb.autoSwapSecondary = Toggles.AutoSwapSecondary.Value v.rb.autoReloadPrimary = Toggles.AutoReloadPrimary.Value v.rb.shootDelay = Options.ShootDelay.Value v.rb.voidHideTime = Toggles.HitRun.Value and Options.HitRunHideTime.Value or Options.VoidHideTime.Value v.rb.voidShootTime = Options.VoidShootTime.Value v.rb.orbitDist = Options.OrbitDist.Value v.rb.orbitHeight = Options.OrbitHeight.Value v.rb.strafeSpeed = Options.StrafeSpeed.Value v.rb.teleportDelay = Options.TeleportDelay.Value v.rb.undergroundDepth = Options.UndergroundDepth.Value v.rb.randomOffsetRange = Options.RandomOffsetRange.Value v.rb.randomHeightRange = Options.RandomHeightRange.Value v.rb.antiAim = Toggles.AntiAim.Value
    v.rb.dirBack = false v.rb.dirFront = false v.rb.dirLeft = false v.rb.dirRight = false v.rb.dirUp = false v.rb.dirDown = false
    if Toggles.DirectionEnabled.Value then local dir = Options.Direction.Value if dir == "Back" then v.rb.dirBack = true elseif dir == "Front" then v.rb.dirFront = true elseif dir == "Left" then v.rb.dirLeft = true elseif dir == "Right" then v.rb.dirRight = true elseif dir == "Up" then v.rb.dirUp = true elseif dir == "Down" then v.rb.dirDown = true end else v.rb.dirBack = true v.rb.dirLeft = true v.rb.dirRight = true end
    if v.rb.on then StartRageBot() else StopRageBot() end
end

local rbToggles = {"RageBot", "HitRun", "VoidMode", "HyperMode", "UseManipulation", "AutoSwapSecondary", "AutoReloadPrimary", "DirectionEnabled", "AntiAim", "Csync", "Noclip"}
for _, t in ipairs(rbToggles) do if Toggles[t] then Toggles[t]:OnChanged(UpdateRageBot) end end
local rbSliders = {"ShootDelay", "VoidHideTime", "VoidShootTime", "OrbitDist", "OrbitHeight", "StrafeSpeed", "TeleportDelay", "UndergroundDepth", "RandomOffsetRange", "RandomHeightRange", "HitRunHideTime"}
for _, s in ipairs(rbSliders) do if Options[s] then Options[s]:OnChanged(UpdateRageBot) end end
if Options.RageMode then Options.RageMode:OnChanged(UpdateRageBot) end if Options.Direction then Options.Direction:OnChanged(UpdateRageBot) end

Toggles.Csync:OnChanged(function() if Toggles.Csync.Value and not v.rb.on then StartCsync() elseif not Toggles.Csync.Value and not v.rb.on then StopCsync() end end)
Toggles.Noclip:OnChanged(function() if Toggles.Noclip.Value then EnableNoclip() else if _s.noclipConn then _s.noclipConn:Disconnect() _s.noclipConn = nil end end end)

-- ========================== [ 5. VISUALS TAB ] ==========================
local VisualsGroup = Tabs.Visuals:AddLeftGroupbox("Visuals")
local UnlockGroup = Tabs.Visuals:AddLeftGroupbox("Unlocker")

VisualsGroup:AddToggle("ESP", { Text = "Player ESP", Default = false })
VisualsGroup:AddToggle("SubspaceTripmineESP", { Text = "Subspace Tripmine ESP", Default = false })
VisualsGroup:AddToggle("AntiFlash", { Text = "Anti-Flashbang", Default = false })
VisualsGroup:AddToggle("AntiSmoke", { Text = "Anti-Smoke", Default = false })
VisualsGroup:AddToggle("RainbowTracers", { Text = "Rainbow Bullet Tracers", Default = false })

-- [Player ESP 로직 연동]
local Camera = Workspace.CurrentCamera
local ESP_Objects = {}

local function removeESP(player)
    if ESP_Objects[player] then
        if ESP_Objects[player].highlight then ESP_Objects[player].highlight:Destroy() end
        if ESP_Objects[player].billboard then ESP_Objects[player].billboard:Destroy() end
        if ESP_Objects[player].tracer then ESP_Objects[player].tracer:Remove() end
        if ESP_Objects[player].charAddedConn then ESP_Objects[player].charAddedConn:Disconnect() end
        ESP_Objects[player] = nil
    end
end

local function createESP(player)
    if player == LP then return end
    removeESP(player)

    local highlight = Instance.new("Highlight") highlight.Name = "ESP_Highlight" highlight.FillColor = Color3.fromRGB(255, 0, 0) highlight.OutlineColor = Color3.fromRGB(255, 255, 255) highlight.FillTransparency = 0.5 highlight.OutlineTransparency = 0 highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    local billboard = Instance.new("BillboardGui") billboard.Name = "ESP_Name" billboard.Size = UDim2.new(0, 200, 0, 50) billboard.StudsOffset = Vector3.new(0, 3, 0) billboard.AlwaysOnTop = true
    local textLabel = Instance.new("TextLabel") textLabel.Size = UDim2.new(1, 0, 1, 0) textLabel.BackgroundTransparency = 1 textLabel.TextColor3 = Color3.fromRGB(255, 255, 255) textLabel.TextStrokeTransparency = 0 textLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0) textLabel.TextScaled = true textLabel.Font = Enum.Font.SourceSansBold textLabel.Parent = billboard
    local tracer = Drawing.new("Line") tracer.Thickness = 2 tracer.Transparency = 1 tracer.Color = Color3.fromRGB(180, 0, 255) tracer.Visible = false

    local function onCharacterAdded(char) task.wait(1) if not Toggles.ESP.Value then return end highlight.Parent = char billboard.Adornee = char:FindFirstChild("Head") billboard.Parent = char end
    local charAddedConn = player.CharacterAdded:Connect(onCharacterAdded) ESP_Objects[player] = { highlight = highlight, billboard = billboard, tracer = tracer, charAddedConn = charAddedConn }
    if player.Character then onCharacterAdded(player.Character) end

    task.spawn(function()
        while Toggles.ESP.Value and not library_unloaded and player.Parent == Players do
            local character = player.Character
            if character and character:FindFirstChild("HumanoidRootPart") and LP.Character and LP.Character:FindFirstChild("HumanoidRootPart") then
                local rootPart = character.HumanoidRootPart local myRoot = LP.Character.HumanoidRootPart
                local screenPos, onScreen = Camera:WorldToViewportPoint(rootPart.Position) local myScreenPos = Camera:WorldToViewportPoint(myRoot.Position)
                local hue = (tick() / 3) % 1 tracer.Color = Color3.fromHSV(hue, 1, 1)
                if screenPos.Z > 0 then tracer.Visible = true tracer.From = Vector2.new(myScreenPos.X, myScreenPos.Y) tracer.To = Vector2.new(screenPos.X, screenPos.Y) else tracer.Visible = false end
                local distance = (rootPart.Position - myRoot.Position).Magnitude textLabel.Text = string.format("%s\n[%.0f studs]", player.DisplayName or player.Name, distance)
            else tracer.Visible = false end task.wait(0.03)
        end removeESP(player)
    end)
end

Toggles.ESP:OnChanged(function() if Toggles.ESP.Value then for _, p in pairs(Players:GetPlayers()) do createESP(p) end else for _, p in pairs(Players:GetPlayers()) do removeESP(p) end end end)
Players.PlayerAdded:Connect(function(player) if Toggles.ESP.Value then createESP(player) end end)
Players.PlayerRemoving:Connect(function(player) removeESP(player) end)

-- [Subspace Tripmine ESP]
local TripmineESP_Coroutine
local function setupTripmineESP()
    if TripmineESP_Coroutine then task.cancel(TripmineESP_Coroutine) end
    TripmineESP_Coroutine = task.spawn(function()
        local function createTripmineESP(hitbox) if hitbox:FindFirstChild("TripmineESP") then return end local bb = Instance.new("BillboardGui") bb.Name = "TripmineESP" bb.Adornee = hitbox bb.Size = UDim2.new(0, 160, 0, 60) bb.AlwaysOnTop = true bb.Parent = hitbox local text = Instance.new("TextLabel") text.Size = UDim2.new(1,0,1,0) text.BackgroundTransparency = 1 text.Text = "SubspaceTripmine" text.TextColor3 = Color3.fromRGB(255, 255, 100) text.TextStrokeTransparency = 0.3 text.TextScaled = true text.Font = Enum.Font.SourceSansBold text.Parent = bb local outline = Instance.new("Part") outline.Name = "Outline" outline.Anchored = true outline.CanCollide = false outline.Transparency = 0.55 outline.Color = Color3.fromRGB(255, 200, 60) outline.Material = Enum.Material.Neon outline.Size = hitbox.Size * 1.12 outline.CFrame = hitbox.CFrame outline.Parent = hitbox end
        for _, obj in pairs(Workspace:GetChildren()) do if obj.Name == "SubspaceTripmineHitbox" then local hitbox = obj:FindFirstChild("Hitbox") or obj if hitbox then createTripmineESP(hitbox) end end end
        local conn conn = Workspace.ChildAdded:Connect(function(child) if not Toggles.SubspaceTripmineESP.Value then conn:Disconnect() return end if child.Name ~= "SubspaceTripmineHitbox" then return end task.wait() local hitbox = child:FindFirstChild("Hitbox") or child if hitbox then createTripmineESP(hitbox) end end)
        while Toggles.SubspaceTripmineESP.Value and task.wait() do for _, obj in pairs(Workspace:GetChildren()) do if obj.Name == "SubspaceTripmineHitbox" then local hitbox = obj:FindFirstChild("Hitbox") or obj if hitbox then local outline = hitbox:FindFirstChild("Outline") if outline then outline.CFrame = hitbox.CFrame outline.Size = hitbox.Size * 1.12 end end end end end
        for _, obj in pairs(Workspace:GetChildren()) do if obj.Name == "SubspaceTripmineHitbox" then local hitbox = obj:FindFirstChild("Hitbox") or obj if hitbox then local esp = hitbox:FindFirstChild("TripmineESP") local out = hitbox:FindFirstChild("Outline") if esp then esp:Destroy() end if out then out:Destroy() end end end end
    end)
end
Toggles.SubspaceTripmineESP:OnChanged(function() if Toggles.SubspaceTripmineESP.Value then setupTripmineESP() end end)

-- [Anti-Flashbang Logic]
pcall(function() local Flashed = require(LP.PlayerScripts.Modules.ClientReplicatedClasses.ClientFighter.FighterInterface.Flashed) if Flashed and Flashed.Flash then local oldFlash = Flashed.Flash Flashed.Flash = function(...) if Toggles.AntiFlash.Value then return end return oldFlash(...) end end end)

-- [Anti-Smoke Logic] (잘려있던 부분 복원 및 마저 작성)
pcall(function() 
    local SmokeScreen = require(LP.PlayerScripts.Modules.ClientReplicatedClasses.ClientFighter.FighterInterface.SmokeScreen) 
    if SmokeScreen and SmokeScreen.Update then 
        local oldUpdate = SmokeScreen.Update 
        SmokeScreen.Update = function(self, ...) 
            if Toggles.AntiSmoke.Value then 
                self._smoke_cloud_spring.Target = 0 
                self._smoke_cloud_current = 0 
                return 
            end 
            return oldUpdate(self, ...) 
        end 
    end 
end)
