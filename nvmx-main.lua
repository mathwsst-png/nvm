-- n4th-plant.lua | TAHAP 1: Auto Plant + respawn otomatis kalau seed habis
-- Dibuat ulang dari nol (hanya bagian penting dari n4th-main.lua v6.7.42-fix71)
--   * Cari data game lewat getgc: World, Inventori, State (posisi), Hud (jangkauan), ItemDB, SetTile
--   * Tanam seed di tile kosong yang terjangkau dari posisi karakter (belum ada gerakan, itu tahap berikutnya)
--   * Seed habis -> respawn lewat handler tombol Respawn (tanpa klik menu), lalu lanjut tanam
-- Kontrol: tombol di layar, atau getgenv().N4TH_Plant.Start() / .Stop() / .Config

local G = (getgenv and getgenv()) or _G
if G.N4TH_Plant and G.N4TH_Plant.Cleanup then pcall(G.N4TH_Plant.Cleanup) end

local P = {
    Running = false,
    Planted = 0,
    Respawns = 0,
    Status = "Menyiapkan...",
    Config = {
        SeedId = nil,          -- nil = pakai seed pertama yang ada di inventori
        PlantMs = 250,         -- jeda tiap tanam (minimal 140)
        RespawnRetrySec = 60,  -- seed masih kosong setelah respawn: ulangi respawn tiap sekian detik
        AutoStart = false,
    },
}
G.N4TH_Plant = P
local function alive() return G.N4TH_Plant == P end

local floor, abs, min, max = math.floor, math.abs, math.min, math.max
local getgc_ = getgc or get_gc_objects

---------------------------------------------------------------------
-- SERVICES & TUNGGU GAME SIAP
---------------------------------------------------------------------
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer
do
    local t0 = os.clock()
    while not LocalPlayer and os.clock() - t0 < 15 do task.wait(0.1) LocalPlayer = Players.LocalPlayer end
    assert(LocalPlayer, "[n4th-plant] LocalPlayer belum ada")
end
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui", 15)
assert(PlayerGui, "[n4th-plant] PlayerGui tidak ketemu")
if not game:IsLoaded() then game.Loaded:Wait() end
do
    local t0 = os.clock()
    while alive() and os.clock() - t0 < 30 do
        if LocalPlayer:GetAttribute("GameReady") == true and PlayerGui:FindFirstChild("GameGui") then break end
        task.wait(0.25)
    end
    task.wait(0.5)
end

---------------------------------------------------------------------
-- CARI DATA & FUNGSI GAME (getgc)
---------------------------------------------------------------------
local Refs = {}   -- World, Inv, State, Hud, SetTile, Net
local ItemDB = {}

local function consts(fn)
    for _, api in ipairs({ (debug and debug.getconstants) or false, getconstants or false }) do
        if type(api) == "function" then
            local ok, v = pcall(api, fn)
            if ok and type(v) == "table" and next(v) ~= nil then return v end
        end
    end
    return {}
end

local function upvalues(fn)
    for _, api in ipairs({ (debug and debug.getupvalues) or false, getupvalues or false }) do
        if type(api) == "function" then
            local ok, v = pcall(api, fn)
            if ok and type(v) == "table" and next(v) ~= nil then return v end
        end
    end
    return {}
end

local function isInventory(v)
    if type(rawget(v, "slots")) ~= "table" or type(rawget(v, "capacity")) ~= "number" then return false end
    if type(v.count) ~= "function" or type(v.remove) ~= "function" or type(v.add) ~= "function"
        or type(v.used) ~= "function" or type(v.select) ~= "function" or type(v.room) ~= "function" then return false end
    for _, slot in pairs(rawget(v, "slots")) do
        if type(slot) ~= "table" or type(slot.id) ~= "number" or type(slot.n) ~= "number" then return false end
    end
    return true
end

local function isWorld(v)
    return type(rawget(v, "fg")) == "table" and type(rawget(v, "bg")) == "table"
        and type(rawget(v, "w")) == "number" and type(rawget(v, "h")) == "number" and rawget(v, "spawn") ~= nil
end

local function isStateHolder(v)
    local fn = rawget(v, "state")
    if type(fn) ~= "function" then return false end
    local ok, s = pcall(fn)
    return ok and type(s) == "table" and type(s.x) == "number" and type(s.y) == "number"
        and s.facing ~= nil and s.vx ~= nil
end

-- ItemDB: key = id angka, value = { name=, hits=/solid=/kind="seed" ... }
local function itemDbSize(v)
    local checked, entries, named, meta, seeds, solids = 0, 0, 0, 0, 0, 0
    for id, item in pairs(v) do
        checked = checked + 1
        if type(id) == "number" and id >= 0 and id % 1 == 0 then
            entries = entries + 1
            if type(item) == "table" and type(rawget(item, "name")) == "string" and rawget(item, "name") ~= "" then
                named = named + 1
                if type(rawget(item, "hits")) == "number" or type(rawget(item, "solid")) == "boolean"
                    or rawget(item, "kind") == "seed" then meta = meta + 1 end
                if rawget(item, "kind") == "seed" then seeds = seeds + 1 end
                if rawget(item, "solid") == true then solids = solids + 1 end
            end
        end
        if checked >= 160 or entries >= 64 then break end
    end
    if entries >= 12 and named / entries >= 0.85 and meta >= 8 and (seeds > 0 or solids >= 4) then
        local n = 0
        for id in pairs(v) do if type(id) == "number" then n = n + 1 end end
        return n
    end
    return 0
end

local function isNet(v)
    for _, k in ipairs({ "call", "on", "worldTag" }) do if type(rawget(v, k)) ~= "function" then return false end end
    local punch = rawget(v, "punch")
    return type(rawget(v, "CALLS")) == "table" and type(rawget(v, "EVENTS")) == "table"
        and type(punch) == "table" and type(rawget(punch, "send")) == "function"
end

local isSetTileFn
function isSetTileFn(fn)
    local a, b, c = false, false, false
    for _, k in pairs(consts(fn)) do
        if k == "tile" or k == "SetTile" then a = true
        elseif k == "placedAt" then b = true
        elseif k == "flips" then c = true end
    end
    return a and b and c
end

local function scanGame()
    if type(getgc_) ~= "function" then return false, "executor tidak punya getgc()" end
    local ok, objects = pcall(getgc_, true)
    if not ok or type(objects) ~= "table" then ok, objects = pcall(getgc_) end
    if not ok or type(objects) ~= "table" then return false, "getgc gagal" end
    local bestDb, bestN, seen = nil, 0, 0
    for _, v in pairs(objects) do
        seen = seen + 1
        local tv = type(v)
        if tv == "table" then
            if not Refs.World and pcall(isWorld, v) and isWorld(v) then Refs.World = v end
            if not Refs.Inv then local o, y = pcall(isInventory, v) if o and y then Refs.Inv = v end end
            if not Refs.State then
                local o, y = pcall(isStateHolder, v)
                if o and y then Refs.State = rawget(v, "state") end
            end
            if not Refs.Hud then
                local o, y = pcall(function()
                    return type(rawget(v, "punchRange")) == "function" and type(rawget(v, "handPower")) == "function"
                end)
                if o and y then Refs.Hud = v end
            end
            if not Refs.Net then local o, y = pcall(isNet, v) if o and y then Refs.Net = v end end
            local o, n = pcall(itemDbSize, v)
            if o and n > bestN then bestDb, bestN = v, n end
        elseif tv == "function" and not Refs.SetTile and v ~= isSetTileFn then
            local own = false
            if isexecutorclosure then
                local o, r = pcall(isexecutorclosure, v)
                own = o and r or false
            end
            if not own and isSetTileFn(v) then Refs.SetTile = v end
        end
        if seen % 2000 == 0 then task.wait() end
    end
    if bestDb then ItemDB = bestDb end
    return Refs.World ~= nil and Refs.Inv ~= nil and Refs.State ~= nil and bestDb ~= nil
end

---------------------------------------------------------------------
-- DASAR: posisi, tile, inventori
---------------------------------------------------------------------
local function playerState()
    if not Refs.State then return nil end
    local ok, s = pcall(Refs.State)
    if ok and type(s) == "table" and type(s.x) == "number" and type(s.y) == "number" and s.active ~= false then
        return s
    end
end

local function fgIdAt(x, y)
    local w = Refs.World
    local row = w and w.fg[y]
    return (row and row[x]) or 0
end

local function invCount(id)
    if not Refs.Inv then return 0 end
    local ok, n = pcall(function() return Refs.Inv:count(id) end)
    return ok and n or 0
end

local function itemName(id)
    local it = ItemDB[id]
    return type(it) == "table" and it.name or ("Item #" .. tostring(id))
end

-- seed yang dipakai: pilihan manual, atau seed pertama di inventori
local function pickSeed()
    local want = P.Config.SeedId
    if want then return invCount(want) > 0 and want or nil end
    local best
    for _, slot in ipairs(Refs.Inv.slots) do
        if slot.id and (slot.n or 0) > 0 then
            local it = ItemDB[slot.id]
            if type(it) == "table" and it.kind == "seed" and (not best or slot.id < best) then best = slot.id end
        end
    end
    return best
end

local function hudRange(name, def)
    local f = Refs.Hud and Refs.Hud[name]
    if type(f) == "function" then
        local ok, r = pcall(f)
        if ok and type(r) == "number" and r > 0 then return r end
    end
    return def
end

local function reach() return min(hudRange("punchRange", 2.5), hudRange("buildRange", 2.5)) - 0.08 end

local function stateReaches(s, tx, ty, R)
    return abs(tx + 0.5 - s.x) <= R and abs(ty + 0.5 - (s.y - 0.475)) <= R
end

local function solidAt(x, y)
    local w = Refs.World
    if x < 0 or x >= w.w or y >= w.h then return true end
    if y < 0 then return false end
    local it = ItemDB[fgIdAt(x, y)]
    return type(it) == "table" and it.solid == true
end

-- boleh tanam seed di (x,y)? tile kosong, di bawahnya tanah padat / platform (bukan seed), dan area boleh dibangun
local function plantSpotOk(x, y, seedId)
    local w = Refs.World
    if x < 0 or y < 0 or x >= w.w or y + 1 >= w.h then return false end
    if fgIdAt(x, y) ~= 0 then return false end
    local below = fgIdAt(x, y + 1)
    if below == 0 then return false end
    local it = ItemDB[below]
    if type(it) ~= "table" or it.kind == "seed" then return false end
    if not (solidAt(x, y + 1) or it.platform) then return false end
    local ok, res = pcall(function()
        if w.areas and type(w.areas.canEdit) == "function" and not w.areas.canEdit(x, y) then return false end
        if type(w.builderOk) == "function" and not w.builderOk(x, y, true) then return false end
        local seed = ItemDB[seedId]
        if seed and type(w.needsWay) == "function" and w.needsWay(seed)
            and type(w.wayBlocked) == "function" and w.wayBlocked(x, y) then
            return false
        end
        return true
    end)
    return (not ok) or res
end

-- place tile: fungsi game dulu, cadangan Net.tile / remote SetTile
local function sendSetTile(x, y, id)
    if Refs.SetTile then
        local ok = pcall(Refs.SetTile, "fg", x, y, id, false, false)
        if ok then return true end
    end
    if type(Refs.Net) == "table" and type(Refs.Net.tile) == "table" and type(Refs.Net.tile.send) == "function" then
        local ok = pcall(Refs.Net.tile.send, { layer = 1, x = x, y = y, id = id, flip = false })
        if not ok then return false end
    else
        local wr = ReplicatedStorage:FindFirstChild("WorldRemotes")
        local rem = wr and wr:FindFirstChild("SetTile")
        if not rem then return false end
        rem:FireServer("fg", x, y, id, false)
    end
    local row = Refs.World.fg[y]
    if row then row[x] = id end
    return true
end

local function plantSeed(x, y, id)
    if invCount(id) <= 0 then return false end
    if not sendSetTile(x, y, id) then return false end
    pcall(function() Refs.Inv:remove(id, 1) end)
    P.Planted = P.Planted + 1
    P.Status = ("Tanam %s (%d,%d)"):format(itemName(id), x, y)
    return true
end

---------------------------------------------------------------------
-- RESPAWN: jalankan handler tombol "Respawn" langsung (tanpa buka menu, tanpa klik mouse)
---------------------------------------------------------------------
local function fnHasConst(fn, name, depth)
    if type(fn) ~= "function" then return false end
    for _, c in pairs(consts(fn)) do if c == name then return true end end
    if depth < 2 then
        for _, v in pairs(upvalues(fn)) do
            if type(v) == "function" and fnHasConst(v, name, depth + 1) then return true end
        end
    end
    return false
end

local function connFunction(c)
    if type(c) == "function" then return c end
    local ok, fn = pcall(function() return c.Function end)
    if ok and type(fn) == "function" then return fn end
    if type(getconnectionfunction) == "function" then
        ok, fn = pcall(getconnectionfunction, c)
        if ok and type(fn) == "function" then return fn end
    end
end

local RespawnBtn, RespawnWhy
local function findRespawnButton()
    if RespawnBtn and RespawnBtn.Parent and RespawnBtn:IsDescendantOf(PlayerGui) then return RespawnBtn end
    RespawnBtn = nil
    if type(getconnections) ~= "function" then return nil, "getconnections tidak tersedia" end
    local root = PlayerGui:FindFirstChild("MenuGui")
    if not root then return nil, "MenuGui tidak ketemu" end
    local found = {}
    for _, o in ipairs(root:GetDescendants()) do
        if o:IsA("GuiButton") then
            local okS, sig = pcall(function() return o.Activated end)
            local okC, conns = false, nil
            if okS and sig then okC, conns = pcall(getconnections, sig) end
            if okC and type(conns) == "table" then
                for _, c in ipairs(conns) do
                    local fn = connFunction(c)
                    if fn and fnHasConst(fn, "respawn", 0) then found[#found + 1] = o break end
                end
            end
        end
    end
    if #found == 0 then return nil, "tombol Respawn tidak ketemu lewat isi handler" end
    if #found > 1 then return nil, #found .. " tombol cocok 'respawn' (ambigu), dibatalkan" end
    RespawnBtn = found[1]
    return RespawnBtn
end

local function respawnDirect()
    local btn, why = findRespawnButton()
    if not btn then RespawnWhy = why return false end
    for _, sigName in ipairs({ "Activated", "MouseButton1Click" }) do
        local okS, sig = pcall(function() return btn[sigName] end)
        if okS and sig then
            local okC, conns = pcall(getconnections, sig)
            if okC and type(conns) == "table" then
                local fired = false
                for _, c in ipairs(conns) do
                    if pcall(function() c:Fire() end) then fired = true end
                end
                if fired then return true end
            end
        end
    end
    RespawnWhy = "koneksi tombol Respawn tidak bisa dijalankan"
    return false
end

local function respawn()
    if respawnDirect() then return true end
    -- cadangan: matikan karakter Roblox biasa (kalau game memakainya)
    local ch = LocalPlayer.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if hum then hum.Health = 0 return true end
    return false
end

-- respawn lalu tunggu sampai karakter benar-benar respawn, hidup, dan berdiri
local function respawnAndWait(live)
    local p0 = playerState()
    local x0, y0 = p0 and p0.x, p0 and p0.y
    if not respawn() then return false end
    local t0 = os.clock()
    while live() and os.clock() - t0 < 4 do
        local st = playerState()
        if st and (st.dead or (x0 and (abs(st.x - x0) > 4 or abs(st.y - y0) > 4))) then break end
        task.wait(0.1)
    end
    t0 = os.clock()
    while live() and os.clock() - t0 < 20 do
        local st = playerState()
        if st and not st.dead and st.grounded then break end
        task.wait(0.2)
    end
    task.wait(1)
    return true
end

---------------------------------------------------------------------
-- AUTO PLANT
---------------------------------------------------------------------
local lastRespawn, emptyDone = 0, false

local function live() return alive() and P.Running end

local function step()
    local w = Refs.World
    local s = playerState()
    if not w or not s or s.dead then P.Status = "Menunggu karakter / world..." task.wait(0.3) return end

    local id = pickSeed()
    if not id then
        -- seed habis -> respawn (sekali per kondisi habis; ulangi tiap RespawnRetrySec kalau masih kosong)
        if not emptyDone or os.clock() - lastRespawn > P.Config.RespawnRetrySec then
            emptyDone, lastRespawn = true, os.clock()
            P.Status = "Seed habis: respawn..."
            if respawnAndWait(live) then
                P.Respawns = P.Respawns + 1
                P.Status = "Respawn selesai"
            else
                P.Status = "Respawn gagal: " .. tostring(RespawnWhy or "tidak diketahui")
                task.wait(1)
            end
        else
            P.Status = "Seed habis, menunggu seed..."
            task.wait(0.5)
        end
        return
    end
    emptyDone = false

    if not s.grounded then task.wait(0.05) return end

    -- tile kosong terjangkau, paling dekat dulu
    local R = reach()
    local cx, cy = s.x, s.y - 0.475
    local best, bestD
    for ty = max(0, floor(cy - R - 0.5)), min(floor(cy + R + 0.5), w.h - 1) do
        for tx = max(0, floor(s.x - R - 0.5)), min(floor(s.x + R + 0.5), w.w - 1) do
            if stateReaches(s, tx, ty, R) and fgIdAt(tx, ty) == 0 and plantSpotOk(tx, ty, id) then
                local d = abs(tx + 0.5 - s.x) + abs(ty + 0.5 - cy) * 0.5
                if not bestD or d < bestD then best, bestD = { x = tx, y = ty }, d end
            end
        end
    end
    if not best then P.Status = "Tidak ada tile tanam terjangkau" task.wait(0.3) return end
    plantSeed(best.x, best.y, id)
    task.wait(max(P.Config.PlantMs, 140) / 1000)
end

function P.Start()
    if P.Running then return end
    if not Refs.World then P.Status = "Data game belum siap" return end
    P.Running, emptyDone = true, false
    task.spawn(function()
        while live() do
            local ok, err = pcall(step)
            if not ok then P.Status = "Error: " .. tostring(err):sub(1, 120) warn("[n4th-plant] " .. tostring(err)) task.wait(1) end
        end
        if alive() then P.Status = "Berhenti" end
    end)
end

function P.Stop() P.Running = false end

---------------------------------------------------------------------
-- UI KECIL
---------------------------------------------------------------------
local Gui
function P.Cleanup()
    P.Running = false
    if G.N4TH_Plant == P then G.N4TH_Plant = nil end
    if Gui then pcall(function() Gui:Destroy() end) end
end

local function buildUI()
    local parent = (type(gethui) == "function" and gethui()) or PlayerGui
    Gui = Instance.new("ScreenGui")
    Gui.Name = "n4thPlant"
    Gui.ResetOnSpawn = false
    Gui.Parent = parent
    local f = Instance.new("Frame")
    f.Size, f.Position = UDim2.fromOffset(230, 112), UDim2.new(0, 12, 0.5, -56)
    f.BackgroundColor3, f.BorderSizePixel = Color3.fromRGB(24, 24, 30), 0
    f.Active, f.Draggable = true, true
    f.Parent = Gui
    Instance.new("UICorner", f).CornerRadius = UDim.new(0, 8)
    local title = Instance.new("TextLabel")
    title.Size, title.Position = UDim2.new(1, -12, 0, 22), UDim2.fromOffset(8, 4)
    title.BackgroundTransparency, title.TextXAlignment = 1, Enum.TextXAlignment.Left
    title.Font, title.TextSize, title.TextColor3 = Enum.Font.GothamBold, 14, Color3.new(1, 1, 1)
    title.Text, title.Parent = "n4th | Auto Plant", f
    local btn = Instance.new("TextButton")
    btn.Size, btn.Position = UDim2.new(1, -16, 0, 30), UDim2.fromOffset(8, 28)
    btn.BackgroundColor3, btn.BorderSizePixel = Color3.fromRGB(46, 160, 90), 0
    btn.Font, btn.TextSize, btn.TextColor3 = Enum.Font.GothamBold, 14, Color3.new(1, 1, 1)
    btn.Text, btn.Parent = "START", f
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    local info = Instance.new("TextLabel")
    info.Size, info.Position = UDim2.new(1, -16, 0, 44), UDim2.fromOffset(8, 62)
    info.BackgroundTransparency, info.TextXAlignment, info.TextYAlignment = 1, Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
    info.Font, info.TextSize, info.TextColor3, info.TextWrapped = Enum.Font.Gotham, 12, Color3.fromRGB(200, 200, 210), true
    info.Text, info.Parent = "-", f
    btn.MouseButton1Click:Connect(function()
        if P.Running then P.Stop() else P.Start() end
    end)
    task.spawn(function()
        while alive() and Gui and Gui.Parent do
            btn.Text = P.Running and "STOP" or "START"
            btn.BackgroundColor3 = P.Running and Color3.fromRGB(200, 70, 70) or Color3.fromRGB(46, 160, 90)
            info.Text = ("%s\nTanam: %d | Respawn: %d"):format(P.Status, P.Planted, P.Respawns)
            task.wait(0.25)
        end
    end)
end

---------------------------------------------------------------------
-- INIT
---------------------------------------------------------------------
P.Status = "Mencari data game..."
buildUI()
local ok, res = pcall(scanGame)
if not ok or not res then
    local missing = {}
    for _, k in ipairs({ "World", "Inv", "State", "Hud", "SetTile", "Net" }) do
        if not Refs[k] then missing[#missing + 1] = k end
    end
    if next(ItemDB) == nil then missing[#missing + 1] = "ItemDB" end
    P.Status = "Data belum lengkap: " .. table.concat(missing, ", ")
    warn("[n4th-plant] scan: " .. tostring(ok and res or ("error " .. tostring(res))) .. " | kurang: " .. table.concat(missing, ", "))
else
    P.Status = "Siap. Tekan START"
    print(("[n4th-plant] siap | World=%s Inv=%s State=%s Hud=%s SetTile=%s Net=%s ItemDB=%s"):format(
        tostring(Refs.World ~= nil), tostring(Refs.Inv ~= nil), tostring(Refs.State ~= nil),
        tostring(Refs.Hud ~= nil), tostring(Refs.SetTile ~= nil), tostring(Refs.Net ~= nil), tostring(next(ItemDB) ~= nil)))
    if P.Config.AutoStart then P.Start() end
end
