-- n4th-plant.lua | Auto Plant Cycle
-- N4TH_VERSION = "1.0.1"
-- Dibuat ulang dari nol (hanya bagian penting dari n4th-main.lua v6.7.42-fix71)
--   * Cari data game lewat getgc: World, Inventori, State (posisi), Hud (jangkauan), ItemDB, SetTile
--   * Lari menyusuri 1 baris (tombol buatan lewat WorldMenu.isDown) dan tanam SAMBIL berjalan,
--     hanya di atas Dirt / Wooden Platform (bisa diatur), seed bisa dipilih lewat tombol di panel
--   * Belum ada pindah baris (A*), itu tahap berikutnya
--   * Seed habis -> respawn lewat handler tombol Respawn (tanpa klik menu), lalu lanjut tanam
-- Kontrol: tombol di layar, atau getgenv().N4TH_Plant.Start() / .Stop() / .Config

local G = (getgenv and getgenv()) or _G
local N4TH_VERSION = "1.0.1"
local UPDATE_URL = "https://raw.githubusercontent.com/mathwsst-png/nvm/main/nvmx-main.lua"
if G.N4TH_Plant and G.N4TH_Plant.Cleanup then pcall(G.N4TH_Plant.Cleanup) end

local P = {
    Version = N4TH_VERSION,
    UpdateStatus = "Siap",
    Running = false,
    Planted = 0,
    Respawns = 0,
    Harvested = 0,
    Phase = "PLANT",
    Status = "Menyiapkan...",
    Config = {
        SeedId = nil,          -- nil = pakai seed pertama yang ada di inventori
        PlantMs = 250,
        HarvestMs = 350,         -- jeda tiap tanam (minimal 140)
        RespawnRetrySec = 60,  -- seed masih kosong setelah respawn: ulangi respawn tiap sekian detik
        AutoStart = false,
        GroundFilter = true,   -- true = tanam HANYA di atas tanah pilihan di bawah; false = semua tanah padat
        PlantDirt = true,      -- Dirt (termasuk Grass)
        PlantWood = true,      -- Wooden Platform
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
local Refs = {}   -- World, Inv, State, Hud, SetTile, Net, Punch, Trees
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

-- WorldMenu: modul input game (isDown dibaca untuk tombol kiri / kanan / lompat)
local function isMenu(v)
    return type(rawget(v, "mount")) == "function" and type(rawget(v, "isDown")) == "function"
        and type(rawget(v, "SKINS")) == "table" and type(rawget(v, "KEYS")) == "table"
        and type(rawget(v, "DEFAULT_SKIN")) == "number"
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

-- Fungsi pukul game, mengikuti pengenal dari n4th-main.lua.
local function isPunchFn(fn)
    if type(fn) ~= "function" then return false end
    local c = consts(fn)
    local vend, mark, evt, miss, build, fg, bg = false, false, false, false, false, false, false
    for _, v in pairs(c) do
        if type(v) == "string" then
            local low = v:lower()
            if low:find("vending", 1, true) and (low:find("empty", 1, true) or low:find("first", 1, true)) then vend = true end
            if v == "newCrack" or v == "HarvestProvider" or low:find("crack", 1, true) then mark = true end
            if v == "punchEvent" then evt = true elseif v == "punch_miss" then miss = true
            elseif v == "mayBuild" then build = true elseif v == "fg" then fg = true elseif v == "bg" then bg = true end
        end
    end
    return (vend and mark) or (evt and miss and build and fg and bg)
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
            if not Refs.Menu then local o, y = pcall(isMenu, v) if o and y then Refs.Menu = v end end
            local o, n = pcall(itemDbSize, v)
            if o and n > bestN then bestDb, bestN = v, n end
        elseif tv == "function" and (not Refs.SetTile or not Refs.Punch) and v ~= isSetTileFn and v ~= isPunchFn then
            if not Refs.Punch and isPunchFn(v) then Refs.Punch = v end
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
    return Refs.World ~= nil and Refs.Inv ~= nil and Refs.State ~= nil and Refs.Menu ~= nil and bestDb ~= nil
end

-- Data pohon: [y * worldWidth + x] = { p = waktu tanam server }.
-- Struktur ini diambil dari fungsi World.tileChanged, sama seperti referensi utama.
local function findTreeRefs()
    Refs.Trees = nil
    local w = Refs.World
    if not w then return false end
    local function readUps(fn)
        return upvalues(fn)
    end
    for _, name in ipairs({ "tileChanged", "treeChanged", "setTree" }) do
        local root = rawget(w, name)
        if type(root) == "function" then
            local roots = readUps(root)
            local tables = {}
            for _, u in pairs(roots) do if type(u) == "table" and u ~= w then tables[u] = true end end
            for _, u in pairs(roots) do
                if type(u) == "function" then
                    for _, v in pairs(readUps(u)) do
                        if type(v) == "table" and tables[v] then Refs.Trees = v return true end
                    end
                end
            end
            for t in pairs(tables) do
                local n, good = 0, true
                for k, v in pairs(t) do
                    n = n + 1
                    if type(k) ~= "number" or (type(v) ~= "table" and type(v) ~= "number") then good = false break end
                    if n >= 4 then break end
                end
                if good then Refs.Trees = t return true end
            end
        end
    end
    -- Fallback: temukan tabel pohon dari GC berdasarkan timestamp server.
    local now = workspace:GetServerTimeNow()
    if type(getgc_) == "function" then
        local ok, objects = pcall(getgc_, true)
        if ok and type(objects) == "table" then
            for _, t in pairs(objects) do
                if type(t) == "table" and t ~= w and rawget(t, "fg") == nil then
                    local n, hits = 0, 0
                    for k, v in pairs(t) do
                        n = n + 1
                        if type(k) == "number" and type(v) == "table" and type(v.p) == "number" and abs(v.p-now) < 86400*90 then hits = hits + 1 end
                        if n > 40 then break end
                    end
                    if hits > 0 then Refs.Trees = t return true end
                end
            end
        end
    end
    return false
end

local function treeEntry(x, y)
    local w, t = Refs.World, Refs.Trees
    if not w or not t then return nil end
    local e = t[y * w.w + x]
    if type(e) == "number" then return { p = e } end
    return type(e) == "table" and e or nil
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

-- daftar id seed yang ada di inventori (urut id), untuk tombol pilih seed
function P.seedList()
    local out = {}
    if Refs.Inv then
        for _, slot in ipairs(Refs.Inv.slots) do
            if slot.id and (slot.n or 0) > 0 then
                local it = ItemDB[slot.id]
                if type(it) == "table" and it.kind == "seed" and not table.find(out, slot.id) then out[#out + 1] = slot.id end
            end
        end
    end
    table.sort(out)
    return out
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

-- tanah yang boleh dipakai (dikenali dari nama item): Dirt/Grass dan/atau Wooden Platform
local groundCache = {}
local function groundOk(id)
    local key = id .. (P.Config.PlantDirt and "d" or "-") .. (P.Config.PlantWood and "w" or "-")
    local c = groundCache[key]
    if c ~= nil then return c end
    local n = tostring(itemName(id)):lower()
    c = (P.Config.PlantDirt and (n:find("dirt", 1, true) ~= nil or n:find("grass", 1, true) ~= nil))
        or (P.Config.PlantWood and n:find("wooden platform", 1, true) ~= nil) or false
    groundCache[key] = c
    return c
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
    if P.Config.GroundFilter and not groundOk(below) then return false end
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
-- GERAK: tombol buatan lewat WorldMenu.isDown, lari menyusuri 1 baris
---------------------------------------------------------------------
local Input = { active = false, left = false, right = false, jump = false, down = false }
local OrigIsDown

local function isDownWrapper(saved, key, ...)
    if Input.active then
        if key == "keyLeft" then return Input.left end
        if key == "keyRight" then return Input.right end
        if key == "keyJump" then return Input.jump end
        if key == "keyDown" then return Input.down end
    end
    return OrigIsDown(saved, key, ...)
end

local function hookInput()
    if OrigIsDown then return true end
    local m = Refs.Menu
    if m and type(rawget(m, "isDown")) == "function" then
        OrigIsDown = rawget(m, "isDown")
        m.isDown = isDownWrapper
        return true
    end
    return false
end

local function unhookInput()
    local m = Refs.Menu
    if m and OrigIsDown and rawget(m, "isDown") == isDownWrapper then m.isDown = OrigIsDown end
    OrigIsDown = nil
end

local function releaseInput()
    Input.left, Input.right, Input.jump, Input.down = false, false, false, false
end

-- jalan ke targetX, lepas tombol saat cukup dekat untuk berhenti
local function steerX(s, targetX, tol)
    local dx = targetX - s.x
    local vx = s.vx or 0
    local decel = s.grounded and 48 or 17
    local dir = 0
    if abs(dx) > tol then
        dir = dx > 0 and 1 or -1
        if vx * dir > 0 and (vx * vx) / (2 * decel) >= abs(dx) - tol * 0.5 then dir = 0 end
    end
    Input.left = dir < 0
    Input.right = dir > 0
end

local function hazardAt(x, y)
    local it = ItemDB[fgIdAt(x, y)]
    return type(it) == "table" and (it.deadly or it.hurts or it.laser) and true or false
end

-- tile (x,y) bisa diinjak & dilewati: kosong (bukan block padat / bahaya) dan ada pijakan aman di bawahnya
local function standable(x, y)
    local w = Refs.World
    if x < 0 or x >= w.w or y < 0 or y + 1 >= w.h then return false end
    if solidAt(x, y) or hazardAt(x, y) or hazardAt(x, y + 1) then return false end
    local below = ItemDB[fgIdAt(x, y + 1)]
    return type(below) == "table" and (below.solid == true or below.platform == true)
end

-- Jalan sampai berdiri di tengah tile cx. true kalau sampai.
local function walkTo(cx, y, cond)
    local s0 = playerState()
    if not s0 then return false end
    local limit = 2 + abs(cx - s0.x) * 0.5
    local t0, lastX, lastT = os.clock(), s0.x, os.clock()
    while cond() do
        task.wait()
        local s = playerState()
        if not s or s.dead then return false end
        if s.grounded and floor(s.y - 0.475) ~= y then return false end -- jatuh / naik ke baris lain
        local dx = cx - s.x
        if abs(dx) > 1.2 then
            Input.left, Input.right = dx < 0, dx > 0   -- lari penuh
        else
            steerX(s, cx, 0.1)
        end
        if abs(dx) <= 0.3 and s.grounded and abs(s.vx or 0) < 2 then
            Input.left, Input.right = false, false
            return true
        end
        if os.clock() - lastT > 1.2 then                -- macet (tersangkut block)
            if abs(s.x - lastX) < 0.2 then return false end
            lastX, lastT = s.x, os.clock()
        end
        if os.clock() - t0 > limit then return false end
    end
    return false
end

---------------------------------------------------------------------
-- AUTO PLANT
---------------------------------------------------------------------
local lastRespawn, emptyDone = 0, false
local Skip = {}   -- ["x,y"] = waktu habis

local function live() return alive() and P.Running end

-- Lari menyusuri baris tempat karakter berdiri dan tanam semua tile yang terjangkau SAMBIL berjalan.
local function sweepRow(s, id)
    local w = Refs.World
    local y = floor(s.y - 0.475)
    local sx = floor(s.x)
    if not standable(sx, y) then
        P.Status = "Berdiri di atas tanah dulu (tile ini tidak bisa diinjak)"
        task.wait(0.5)
        return
    end
    -- bagian baris yang menyambung dan bisa dilewati, sekitar posisi karakter
    local lo, hi = sx, sx
    while standable(lo - 1, y) do lo = lo - 1 end
    while standable(hi + 1, y) do hi = hi + 1 end

    -- semua tile tanam di bagian itu
    local list, pLo, pHi = {}, math.huge, -math.huge
    local now = os.clock()
    for x = lo, hi do
        local key = x .. "," .. y
        if (not Skip[key] or Skip[key] < now) and plantSpotOk(x, y, id) then
            list[#list + 1] = { x = x, y = y, key = key }
            if x < pLo then pLo = x end
            if x > pHi then pHi = x end
        end
    end
    if #list == 0 then
        P.Status = ("Baris y %d penuh / tidak ada tempat tanam (x %d..%d)"):format(y, lo, hi)
        task.wait(0.5)
        return
    end

    if not hookInput() then
        P.Status = "WorldMenu.isDown tidak ketemu: tidak bisa berjalan"
        task.wait(1)
        return
    end

    -- penanam berjalan paralel dengan gerakan: tiap tile yang masuk jangkauan langsung ditanam
    local R = reach()
    local active, done = true, {}
    task.spawn(function()
        while active and live() do
            local cur = playerState()
            if cur and not cur.dead then
                local sid = pickSeed()
                local bt, bd
                if sid then
                    for _, t in ipairs(list) do
                        if not done[t.key] and stateReaches(cur, t.x, t.y, R) and fgIdAt(t.x, t.y) == 0 then
                            local d = abs(t.x + 0.5 - cur.x)
                            if not bd or d < bd then bt, bd = t, d end
                        end
                    end
                end
                if bt then
                    done[bt.key] = true
                    plantSeed(bt.x, bt.y, sid)
                    task.wait(max(P.Config.PlantMs, 140) / 1000)
                else
                    task.wait()
                end
            else
                task.wait(0.05)
            end
        end
    end)

    -- lari: ke ujung terdekat dulu, lalu terus ke ujung lainnya
    local near, far = pLo, pHi
    if abs(sx - pHi) < abs(sx - pLo) then near, far = pHi, pLo end
    P.Status = ("Lari tanam baris y %d: x %d -> %d (%d tempat)"):format(y, near, far, #list)
    Input.active = true
    local function cond() return live() and pickSeed() ~= nil end
    for _, tx in ipairs({ near, far }) do
        if not cond() then break end
        if not walkTo(tx + 0.5, y, cond) then break end
    end
    releaseInput()
    Input.active = false
    task.wait(max(P.Config.PlantMs, 140) / 1000 + 0.1) -- tile terakhir sempat ditanam
    active = false

    -- tile yang tidak sempat ditanam dilewati sebentar supaya tidak mengulang tanpa henti
    local planted = 0
    for _, t in ipairs(list) do
        if done[t.key] then planted = planted + 1 else Skip[t.key] = os.clock() + 20 end
    end
    if planted == 0 then task.wait(0.5) end
end

-- Panen berurutan di baris karakter. Pohon hanya dipukul bila waktu server
-- sudah melewati waktu tanam + durasi grow dari ItemDB.
local function harvestSweep(s)
    if not Refs.Trees and not findTreeRefs() then
        P.Status = "Data pohon belum terbaca; harvest ditahan"
        task.wait(2)
        return
    end
    if not Refs.Punch then
        P.Status = "Fungsi pukul belum terbaca; harvest ditahan"
        task.wait(2)
        return
    end
    local w = Refs.World
    local y, sx = floor(s.y - 0.475), floor(s.x)
    local lo, hi = sx, sx
    while standable(lo - 1, y) do lo = lo - 1 end
    while standable(hi + 1, y) do hi = hi + 1 end
    local now = workspace:GetServerTimeNow()
    local list, nextReady = {}, nil
    for x = lo, hi do
        local id = fgIdAt(x, y)
        local item = ItemDB[id]
        if id ~= 0 and type(item) == "table" and item.kind == "seed" then
            local entry = treeEntry(x, y)
            if entry and type(entry.p) == "number" then
                local readyAt = entry.p + (item.grow or 0)
                if now >= readyAt then list[#list+1] = {x=x,y=y,id=id,key=x..","..y}
                elseif not nextReady or readyAt < nextReady then nextReady = readyAt end
            end
        end
    end
    table.sort(list, function(a,b) return a.x < b.x end)
    if #list == 0 then
        if nextReady then
            P.Status = ("Menunggu pohon matang (%ds)"):format(max(0, math.ceil(nextReady-now)))
        else
            P.Status = "Menunggu data pohon / pohon di baris ini"
        end
        task.wait(2)
        return
    end
    if not hookInput() then P.Status = "WorldMenu.isDown tidak tersedia" task.wait(1) return end
    local R, done = reach(), {}
    local active = true
    task.spawn(function()
        while active and live() do
            local cur = playerState()
            if cur and not cur.dead then
                local target, dist
                for _, t in ipairs(list) do
                    if not done[t.key] and fgIdAt(t.x,t.y) == t.id and stateReaches(cur,t.x,t.y,R) then
                        local d = abs(t.x + 0.5-cur.x)
                        if not dist or d < dist then target,dist=t,d end
                    end
                end
                if target then
                    done[target.key] = true
                    local before = fgIdAt(target.x,target.y)
                    local ok = pcall(Refs.Punch, target.x, target.y, nil, nil)
                    if ok then
                        local deadline = os.clock()+1.2
                        repeat task.wait(0.05) until not live() or fgIdAt(target.x,target.y) ~= before or os.clock() >= deadline
                        if fgIdAt(target.x,target.y) ~= before then
                            P.Harvested = P.Harvested + 1
                            P.Status = ("Panen %s (%d,%d)"):format(itemName(target.id),target.x,target.y)
                        else
                            P.Status = ("Pohon belum berhasil dipanen (%d,%d)"):format(target.x,target.y)
                        end
                    end
                    task.wait(max(P.Config.HarvestMs or 350, 180)/1000)
                else task.wait() end
            else task.wait(0.05) end
        end
    end)
    local near, far = lo, hi
    if abs(sx-hi) < abs(sx-lo) then near,far=hi,lo end
    P.Status = ("Panen baris y %d: %d pohon"):format(y,#list)
    Input.active = true
    for _, tx in ipairs({near,far}) do
        if not live() then break end
        if not walkTo(tx+0.5,y,function() return live() end) then break end
    end
    releaseInput(); Input.active=false
    task.wait(0.25); active=false
end

local function step()
    local w = Refs.World
    local s = playerState()
    if not w or not s or s.dead then P.Status = "Menunggu karakter / world..." task.wait(0.3) return end

    local id = pickSeed()
    if P.Phase == "PLANT" then
        if id then
            emptyDone = false
            if not s.grounded then task.wait(0.05) return end
            sweepRow(s, id)
            return
        end
        -- Seed habis: respawn SATU KALI untuk mengambil stok berikutnya.
        if not emptyDone then
            emptyDone, lastRespawn = true, os.clock()
            P.Status = "Seed habis: respawn ke spawn point..."
            if respawnAndWait(live) then
                P.Respawns = P.Respawns + 1
                -- Beri waktu inventory/backpack terisi setelah spawn.
                task.wait(1.5)
                local stable = 0
                for _ = 1, 8 do
                    if pickSeed() then stable = stable + 1 else stable = 0 end
                    if stable >= 2 then break end
                    task.wait(0.35)
                end
                if pickSeed() then
                    emptyDone = false
                    P.Status = "Seed ditemukan setelah respawn; lanjut tanam"
                else
                    P.Phase = "HARVEST"
                    P.Status = "Stok seed habis; masuk mode menunggu harvest"
                    if not Refs.Trees then findTreeRefs() end
                end
            else
                P.Status = "Respawn gagal: " .. tostring(RespawnWhy or "tidak diketahui")
                task.wait(1)
            end
        else
            -- Jangan respawn berulang saat stok sudah benar-benar habis.
            P.Phase = "HARVEST"
        end
        return
    end
    if P.Phase == "HARVEST" then
        if not s.grounded then task.wait(0.1) return end
        harvestSweep(s)
        return
    end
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
        releaseInput()
        Input.active = false
        if alive() then P.Status = "Berhenti" end
    end)
end

function P.Stop() P.Running = false end

---------------------------------------------------------------------
-- GITHUB AUTO UPDATE
---------------------------------------------------------------------
local function fetchLatestScript()
    local ok, source = pcall(function()
        return game:HttpGet(UPDATE_URL)
    end)
    if not ok or type(source) ~= "string" or #source < 100 then
        return false, "Gagal mengambil script dari GitHub"
    end
    local remoteVersion = source:match('N4TH_VERSION%s*=%s*"([%w%.%-_]+)"')
        or source:match("N4TH_VERSION%s*=%s*'([%w%.%-_]+)'")
    if not remoteVersion then
        return false, "Versi tidak ditemukan di file GitHub"
    end
    if remoteVersion == N4TH_VERSION then
        return true, "Sudah versi terbaru (" .. remoteVersion .. ")", false
    end
    local compiler = loadstring or load
    if type(compiler) ~= "function" then return false, "loadstring tidak tersedia" end
    local chunk, compileErr = compiler(source)
    if type(chunk) ~= "function" then
        return false, "Compile gagal: " .. tostring(compileErr)
    end
    P.UpdateStatus = "Memasang versi " .. remoteVersion .. "..."
    P.Stop()
    task.wait(0.15)
    local ran, runErr = pcall(chunk)
    if not ran then return false, "Eksekusi update gagal: " .. tostring(runErr) end
    return true, "Update dijalankan: " .. remoteVersion, true
end

---------------------------------------------------------------------
-- UI KECIL
---------------------------------------------------------------------
local Gui
function P.Cleanup()
    P.Running = false
    releaseInput()
    Input.active = false
    unhookInput()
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
    f.Size, f.Position = UDim2.fromOffset(246, 246), UDim2.new(0, 12, 0.5, -123)
    f.BackgroundColor3, f.BorderSizePixel = Color3.fromRGB(24, 24, 30), 0
    f.Active, f.Draggable = true, true
    f.Parent = Gui
    Instance.new("UICorner", f).CornerRadius = UDim.new(0, 8)
    local title = Instance.new("TextLabel")
    title.Size, title.Position = UDim2.new(1, -12, 0, 22), UDim2.fromOffset(8, 4)
    title.BackgroundTransparency, title.TextXAlignment = 1, Enum.TextXAlignment.Left
    title.Font, title.TextSize, title.TextColor3 = Enum.Font.GothamBold, 14, Color3.new(1, 1, 1)
    title.Text, title.Parent = "n4th | Auto Plant", f
    local versionLabel = Instance.new("TextLabel")
    versionLabel.Size, versionLabel.Position = UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 25)
    versionLabel.BackgroundTransparency = 1
    versionLabel.Font, versionLabel.TextSize = Enum.Font.Gotham, 10
    versionLabel.TextColor3, versionLabel.TextXAlignment = Color3.fromRGB(150, 160, 175), Enum.TextXAlignment.Left
    versionLabel.Text, versionLabel.Parent = "VERSION " .. N4TH_VERSION, f
    local btn = Instance.new("TextButton")
    btn.Size, btn.Position = UDim2.new(1, -16, 0, 28), UDim2.fromOffset(8, 44)
    btn.BackgroundColor3, btn.BorderSizePixel = Color3.fromRGB(46, 160, 90), 0
    btn.Font, btn.TextSize, btn.TextColor3 = Enum.Font.GothamBold, 14, Color3.new(1, 1, 1)
    btn.Text, btn.Parent = "START", f
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    local info = Instance.new("TextLabel")
    -- pilihan tanah: [Filter] [Dirt] [Wood]
    local function toggle(text, key, x, w)
        local b = Instance.new("TextButton")
        b.Size, b.Position = UDim2.fromOffset(w, 24), UDim2.fromOffset(x, 77)
        b.BorderSizePixel, b.Font, b.TextSize = 0, Enum.Font.GothamBold, 12
        b.TextColor3, b.Parent = Color3.new(1, 1, 1), f
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        local function paint()
            local on = P.Config[key]
            b.Text = text .. (on and ": ON" or ": OFF")
            b.BackgroundColor3 = on and Color3.fromRGB(60, 110, 190) or Color3.fromRGB(70, 70, 80)
        end
        b.MouseButton1Click:Connect(function() P.Config[key] = not P.Config[key] paint() end)
        paint()
    end
    toggle("Hanya tanah", "GroundFilter", 8, 100)
    toggle("Dirt", "PlantDirt", 112, 54)
    toggle("Wood", "PlantWood", 170, 52)
    -- pilih seed: klik untuk ganti (Auto -> seed di inventori satu per satu)
    local seedBtn = Instance.new("TextButton")
    seedBtn.Size, seedBtn.Position = UDim2.new(1, -16, 0, 25), UDim2.fromOffset(8, 107)
    seedBtn.BackgroundColor3, seedBtn.BorderSizePixel = Color3.fromRGB(70, 70, 80), 0
    seedBtn.Font, seedBtn.TextSize, seedBtn.TextColor3 = Enum.Font.GothamBold, 12, Color3.new(1, 1, 1)
    seedBtn.Text, seedBtn.Parent = "Seed: Auto", f
    Instance.new("UICorner", seedBtn).CornerRadius = UDim.new(0, 6)
    seedBtn.MouseButton1Click:Connect(function()
        local ids = P.seedList()
        local cur = P.Config.SeedId
        local nextId, found = nil, (cur == nil)
        if cur == nil then
            nextId = ids[1]               -- Auto -> seed pertama
        else
            for i, id in ipairs(ids) do
                if id == cur then found = true nextId = ids[i + 1] break end
            end
            if not found then nextId = ids[1] end  -- seed pilihan sudah habis dari daftar -> mulai ulang
        end
        P.Config.SeedId = nextId          -- lewat seed terakhir -> kembali ke Auto (nil)
    end)
    local updateBtn = Instance.new("TextButton")
    updateBtn.Size, updateBtn.Position = UDim2.new(1, -16, 0, 25), UDim2.fromOffset(8, 138)
    updateBtn.BackgroundColor3, updateBtn.BorderSizePixel = Color3.fromRGB(65, 95, 150), 0
    updateBtn.Font, updateBtn.TextSize, updateBtn.TextColor3 = Enum.Font.GothamBold, 12, Color3.new(1, 1, 1)
    updateBtn.Text, updateBtn.Parent = "REFRESH / UPDATE GITHUB", f
    Instance.new("UICorner", updateBtn).CornerRadius = UDim.new(0, 6)
    updateBtn.MouseButton1Click:Connect(function()
        if updateBtn:GetAttribute("Busy") then return end
        updateBtn:SetAttribute("Busy", true)
        updateBtn.Text = "CHECKING GITHUB..."
        P.UpdateStatus = "Memeriksa GitHub..."
        task.spawn(function()
            local okUpdate, message, restarted = fetchLatestScript()
            if not restarted then
                P.UpdateStatus = message
                updateBtn.Text = "REFRESH / UPDATE GITHUB"
                updateBtn:SetAttribute("Busy", false)
            end
            if not okUpdate then warn("[n4th-plant] " .. tostring(message)) end
        end)
    end)
    info.Size, info.Position = UDim2.new(1, -16, 0, 72), UDim2.fromOffset(8, 170)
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
            local sid = P.Config.SeedId
            seedBtn.Text = sid and ("Seed: %s x%d"):format(itemName(sid), invCount(sid)) or "Seed: Auto (klik untuk pilih)"
            info.Text = ("%s\nMode: %s\nTanam: %d | Panen: %d | Respawn: %d\nUpdate: %s"):format(P.Status, P.Phase, P.Planted, P.Harvested, P.Respawns, P.UpdateStatus)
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
    for _, k in ipairs({ "World", "Inv", "State", "Menu", "Hud", "SetTile", "Net" }) do
        if not Refs[k] then missing[#missing + 1] = k end
    end
    if next(ItemDB) == nil then missing[#missing + 1] = "ItemDB" end
    P.Status = "Data belum lengkap: " .. table.concat(missing, ", ")
    warn("[n4th-plant] scan: " .. tostring(ok and res or ("error " .. tostring(res))) .. " | kurang: " .. table.concat(missing, ", "))
else
    pcall(findTreeRefs)
    P.Status = Refs.Punch and "Siap. Tekan START" or "Siap tanam; fungsi panen belum terbaca"
    print(("[n4th-plant] siap | World=%s Inv=%s State=%s Menu=%s Hud=%s SetTile=%s Net=%s ItemDB=%s"):format(
        tostring(Refs.World ~= nil), tostring(Refs.Inv ~= nil), tostring(Refs.State ~= nil), tostring(Refs.Menu ~= nil),
        tostring(Refs.Hud ~= nil), tostring(Refs.SetTile ~= nil), tostring(Refs.Net ~= nil), tostring(next(ItemDB) ~= nil)))
    if P.Config.AutoStart then P.Start() end
end
