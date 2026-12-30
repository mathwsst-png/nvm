local VERSION = "v1.9"
-- Scan khusus Helicopter Keys (item, tool, NPC). Jalankan saat sudah di town.
local Players = game:GetService("Players")
local lp = Players.LocalPlayer
local PATTERNS = {"helicopterkey", "helikey"}
local GREEN = Color3.fromRGB(0, 255, 0)

local function norm(v)
    return (tostring(v):lower():gsub("[%s_%-%.]", ""))
end

local function match(v)
    local n = norm(v)
    for _, p in ipairs(PATTERNS) do
        if n:find(p, 1, true) then return true end
    end
    return false
end

-- cocok lewat nama, atribut, value, atau teks prompt/label
local function isKey(d)
    if match(d.Name) then return true end
    for k, v in pairs(d:GetAttributes()) do
        -- "Keeps" cuma daftar nama item (mis. di Dumpster), bukan key-nya
        if k ~= "Keeps" and type(v) == "string" and match(v) then return true end
    end
    if d:IsA("StringValue") then return match(d.Value) end
    if d:IsA("ProximityPrompt") then return match(d.ObjectText) or match(d.ActionText) end
    if d:IsA("TextLabel") then return match(d.Text) end
    return false
end

-- minta server mengirim map di sekitar Police Station (kalau StreamingEnabled)
local function loadArea()
    local town = workspace:FindFirstChild("Town")
    local station = town and town:FindFirstChild("PoliceStation")
    if not station then
        warn("[HeliKey] Workspace.Town.PoliceStation belum ada")
        return
    end
    local center = station:GetPivot().Position
    for _, x in ipairs({0, -60, 60}) do
        for _, z in ipairs({0, -60, 60}) do
            pcall(function()
                lp:RequestStreamAroundAsync(center + Vector3.new(x, 0, z), 5)
            end)
        end
    end
end

local found, results = {}, {}

-- ===== UI =====
local parent
pcall(function() parent = gethui() end)
parent = parent or lp:WaitForChild("PlayerGui")
local old = parent:FindFirstChild("HeliKeyGui")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "HeliKeyGui"
gui.ResetOnSpawn = false
gui.Parent = parent

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(320, 400)
frame.Position = UDim2.new(1, -330, 0, 60)
frame.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
frame.Active = true
frame.Draggable = true
frame.Parent = gui

local function make(class, x, y, w, h, text)
    local o = Instance.new(class)
    o.Position = UDim2.fromOffset(x, y)
    o.Size = UDim2.fromOffset(w, h)
    o.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
    o.TextColor3 = Color3.new(1, 1, 1)
    o.Font = Enum.Font.SourceSans
    o.TextSize = 16
    o.Text = text
    o.Parent = frame
    return o
end

make("TextLabel", 8, 8, 270, 26, "Scan Helicopter Keys " .. VERSION)
local closeBtn = make("TextButton", 284, 8, 28, 26, "X")
local scanBtn = make("TextButton", 8, 40, 150, 32, "SCAN")
local copyBtn = make("TextButton", 162, 40, 150, 32, "SALIN HASIL")
local status = make("TextLabel", 8, 78, 304, 22, "Siap")

local scroll = Instance.new("ScrollingFrame")
scroll.Position = UDim2.fromOffset(8, 104)
scroll.Size = UDim2.fromOffset(304, 138)

scroll.BackgroundColor3 = Color3.fromRGB(32, 32, 38)
scroll.CanvasSize = UDim2.new()
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.Parent = frame

local list = make("TextLabel", 0, 0, 290, 0, "")
list.Parent = scroll
list.AutomaticSize = Enum.AutomaticSize.Y
list.BackgroundTransparency = 1
list.TextWrapped = true
list.TextXAlignment = Enum.TextXAlignment.Left
list.TextYAlignment = Enum.TextYAlignment.Top

local function report()
    if #results == 0 then return "[HeliKey] Belum ketemu" end
    return table.concat(results, "\n")
end

local function copy()
    local ok = pcall(function() (setclipboard or toclipboard)(report()) end)
    status.Text = "Ketemu: " .. #results .. (ok and " | tersalin" or " | clipboard tidak didukung")
end

local function reason(d)
    local why
    if match(d.Name) then why = "nama"
    else
        for k, v in pairs(d:GetAttributes()) do
            if type(v) == "string" and match(v) then why = "atribut " .. k .. "=" .. v end
        end
    end
    if not why then
        if d:IsA("StringValue") then why = "value=" .. d.Value
        elseif d:IsA("ProximityPrompt") then why = "prompt=" .. d.ObjectText .. " " .. d.ActionText
        elseif d:IsA("TextLabel") then why = "teks=" .. d.Text end
    end
    return d.ClassName .. " " .. d:GetFullName() .. " (" .. tostring(why) .. ")"
end

local function mark(d)
    -- cari objek 3D terdekat yang bisa diberi outline
    local obj = d
    while obj and obj ~= workspace and not (obj:IsA("Model") or obj:IsA("BasePart") or obj:IsA("Tool")) do
        obj = obj.Parent
    end
    if not obj or obj == workspace or found[obj] then return end
    found[obj] = true

    local h = Instance.new("Highlight")
    h.Name = "KeyOutline"
    h.FillColor = Color3.fromRGB(255, 0, 255)
    h.FillTransparency = 0.2
    h.OutlineColor = Color3.fromRGB(255, 255, 0)
    h.OutlineTransparency = 0
    h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    h.Adornee = obj
    h.Parent = obj

    -- label besar + jarak, terlihat tembus tembok
    local part = obj:IsA("BasePart") and obj or obj:FindFirstChildWhichIsA("BasePart", true)
    if part then
        local tag = Instance.new("BillboardGui")
        tag.Name = "KeyTag"
        tag.Adornee = part
        tag.Size = UDim2.fromOffset(190, 34)
        tag.StudsOffsetWorldSpace = Vector3.new(0, 2, 0)
        tag.AlwaysOnTop = true
        local text = Instance.new("TextLabel")
        text.Size = UDim2.fromScale(1, 1)
        text.BackgroundColor3 = Color3.fromRGB(255, 255, 0)
        text.TextColor3 = Color3.new(0, 0, 0)
        text.Font = Enum.Font.SourceSansBold
        text.TextSize = 22
        text.Text = "KUNCI HELI"
        text.Parent = tag
        tag.Parent = h
        task.spawn(function()
            while tag.Parent and part.Parent do
                local char = lp.Character
                if char then
                    local dist = (part.Position - char:GetPivot().Position).Magnitude
                    text.Text = string.format("KUNCI HELI | %d stud", dist)
                end
                task.wait(0.3)
            end
        end)
    end

    local owner = "item"
    local m = obj
    while m and m ~= workspace do
        if m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") then
            owner = Players:GetPlayerFromCharacter(m) and "dipegang player" or ("di NPC " .. m.Name)
            break
        end
        m = m.Parent
    end
    local line = "[HeliKey] KETEMU (" .. owner .. "): " .. obj:GetFullName() .. " | cocok: " .. reason(d)
    results[#results + 1] = line
    list.Text = report()
    print(line)
    return obj
end

-- ===== lock arah ke key terbaru =====
local RunService = game:GetService("RunService")
local LOCK_TIME = 5       -- lama lock (detik)
local HIDE_MARK = true    -- outline + label key hilang setelah lock selesai
local LOCK_NAME = "HeliKeyLock"
local lockId = 0
local lockedHum, oldAutoRotate
local seenSpots = {}

local function restoreRotate()
    if lockedHum then
        lockedHum.AutoRotate = oldAutoRotate
        lockedHum = nil
    end
end

local function stopLock()
    lockId = lockId + 1
    RunService:UnbindFromRenderStep(LOCK_NAME)
    restoreRotate()
end

local function isHeld(obj)
    for _, pl in ipairs(Players:GetPlayers()) do
        local c = pl.Character
        if c and (obj == c or obj:IsDescendantOf(c)) then return true end
    end
    return false
end

-- key yang cuma ter-stream ulang di tempat sama tidak dianggap baru (2 menit)
local function isNewSpot(pos)
    local now = os.clock()
    for _, s in ipairs(seenSpots) do
        if now - s.time < 120 and (s.pos - pos).Magnitude < 4 then return false end
    end
    seenSpots[#seenSpots + 1] = {pos = pos, time = now}
    return true
end

local function lockOn(obj)
    if not obj.Parent or isHeld(obj) or not isNewSpot(obj:GetPivot().Position) then return end
    stopLock() -- key yang lebih baru selalu menggantikan yang lama
    local id = lockId
    local finish = os.clock() + LOCK_TIME

    RunService:BindToRenderStep(LOCK_NAME, Enum.RenderPriority.Camera.Value + 1, function()
        if id ~= lockId then return end
        if os.clock() >= finish or not obj.Parent or isHeld(obj) then
            stopLock()
            status.Text = "Lock selesai, arah bebas lagi"
            return
        end
        status.Text = string.format("LOCK key terbaru: %d dtk", math.ceil(finish - os.clock()))
        local target = obj:GetPivot().Position

        -- kamera berputar mengelilingi karakter, jarak zoom tetap
        local cam = workspace.CurrentCamera
        local focus = cam.Focus.Position
        local zoom = (cam.CFrame.Position - focus).Magnitude
        local dir = target - focus
        if dir.Magnitude > 0.5 then
            cam.CFrame = CFrame.lookAt(focus - dir.Unit * zoom, target)
        end

        -- badan ikut menghadap key (dilewati kalau sedang duduk/naik kendaraan)
        local char = lp.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if hum and root and not hum.Sit then
            if lockedHum ~= hum then
                restoreRotate()
                lockedHum, oldAutoRotate = hum, hum.AutoRotate
                hum.AutoRotate = false
            end
            local flat = Vector3.new(target.X, root.Position.Y, target.Z)
            if (flat - root.Position).Magnitude > 0.5 then
                root.CFrame = CFrame.lookAt(root.Position, flat)
            end
        else
            restoreRotate()
        end
    end)

    if HIDE_MARK then
        task.delay(LOCK_TIME, function()
            local h = obj:FindFirstChild("KeyOutline")
            if h then h:Destroy() end
        end)
    end
end

local busy = false
local function scan()
    if busy then return end
    busy = true
    status.Text = "Scanning..."
    local fresh = {}
    pcall(function()
        loadArea()
        for _, d in ipairs(workspace:GetDescendants()) do
            pcall(function()
                if isKey(d) then
                    local obj = mark(d)
                    if obj then fresh[#fresh + 1] = obj end
                end
            end)
        end
    end)
    list.Text = report()
    copy()
    -- kalau beberapa key baru sekaligus, pilih yang paling dekat
    pcall(function()
        local char = lp.Character
        local me = char and char:GetPivot().Position
        local best, bestDist
        for _, obj in ipairs(fresh) do
            if obj.Parent and not isHeld(obj) then
                local dist = me and (obj:GetPivot().Position - me).Magnitude or 0
                if not best or dist < bestDist then best, bestDist = obj, dist end
            end
        end
        if best then lockOn(best) end
    end)
    busy = false
end

-- yang ter-load belakangan ikut ditandai dan disalin
local conn = workspace.DescendantAdded:Connect(function(d)
    task.wait(0.5)
    pcall(function()
        if isKey(d) then
            local obj = mark(d)
            if obj then
                copy()
                lockOn(obj)
            end
        end
    end)
end)

-- ===== semua tool: daftar, outline, label posisi =====
local toolsBtn = make("TextButton", 8, 248, 304, 32, "SCAN TOOLS")
local marks = {}
-- BillboardGui tidak tampil kalau ditaruh di dalam ScreenGui, jadi pakai folder sendiri
local oldFolder = parent:FindFirstChild("HeliKeyMarks")
if oldFolder then oldFolder:Destroy() end
local folder = Instance.new("Folder")
folder.Name = "HeliKeyMarks"
folder.Parent = parent

local function clearTools()
    for _, o in ipairs(marks) do o:Destroy() end
    marks = {}
end

local function isTool(d)
    if d:IsA("Tool") then return true end
    local par = d.Parent
    if not par or not (d:IsA("Model") or d:IsA("BasePart")) then return false end
    local n = norm(par.Name)
    return n == "tool" or n == "tools"
end

local function isLoot(d)
    if d:IsA("Tool") then return true end
    if not d:IsA("Model") or d:FindFirstChildOfClass("Humanoid") then return false end
    if d:FindFirstAncestorOfClass("Model") and d:FindFirstAncestorOfClass("Model"):FindFirstChildOfClass("Humanoid") then
        return false
    end
    local size = d:GetExtentsSize()
    if math.max(size.X, size.Y, size.Z) > 8 then return false end
    if d:FindFirstChildWhichIsA("ProximityPrompt", true) or d:FindFirstChildWhichIsA("ClickDetector", true)
        or d:FindFirstChild("DragDetector", true) or next(d:GetAttributes()) then
        return true
    end
    local p = d:FindFirstChildWhichIsA("BasePart", true)
    return p ~= nil and not p.Anchored
end

-- semua objek kecil di sekitar karakter, tanpa syarat prompt/atribut/anchored
local function nearby(center, radius)
    local out, seen = {}, {}
    local function small(size) return math.max(size.X, size.Y, size.Z) <= 8 end
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("BasePart") and not d:IsA("Terrain") and (d.Position - center).Magnitude <= radius then
            local obj, p = d, d.Parent
            while not obj:IsA("Tool") and p and p ~= workspace do
                if p:IsA("Tool") then
                    obj = p
                elseif p:IsA("Model") then
                    if not small(p:GetExtentsSize()) then break end
                    obj = p
                end
                p = p.Parent
            end
            local skip = seen[obj] or (obj:IsA("BasePart") and not small(obj.Size))
            for _, pl in ipairs(Players:GetPlayers()) do
                if pl.Character and (obj == pl.Character or obj:IsDescendantOf(pl.Character)) then skip = true end
            end
            if not skip then
                seen[obj] = true
                out[#out + 1] = obj
            end
        end
    end
    return out
end

local function scanTools(filter, title, onlyStation, radius)
    if busy then return end
    busy = true
    status.Text = "Scanning " .. title .. "..."
    local ok, err = pcall(function()
        loadArea()
        clearTools()
        local char = lp.Character
        local me = char and char:GetPivot().Position
        local tools = {}
        local boxCF, boxSize
        if onlyStation then
            local town = workspace:FindFirstChild("Town")
            local station = town and town:FindFirstChild("PoliceStation")
            assert(station, "PoliceStation belum ada")
            boxCF, boxSize = station:GetBoundingBox()
        end
        local function inStation(pos)
            if not boxCF then return true end
            local r = boxCF:PointToObjectSpace(pos)
            -- margin 10 stud, ke atas lebih longgar untuk atap
            return math.abs(r.X) <= boxSize.X / 2 + 10 and math.abs(r.Z) <= boxSize.Z / 2 + 10
                and math.abs(r.Y) <= boxSize.Y / 2 + 30
        end
        assert(not radius or me, "karakter belum ada")
        for _, d in ipairs(radius and nearby(me, radius) or workspace:GetDescendants()) do
            if filter(d) and not (char and d:IsDescendantOf(char)) then
                local pos = d:IsA("BasePart") and d.Position or d:GetPivot().Position
                if inStation(pos) then tools[#tools + 1] = {inst = d, pos = pos, dist = me and (pos - me).Magnitude or 0} end
            end
        end
        table.sort(tools, function(a, b) return a.dist < b.dist end)

        local lines = {"[" .. title .. "] total: " .. #tools}
        -- ringkasan nama dulu supaya item yang jarang gampang terlihat
        local counts, names = {}, {}
        for _, t in ipairs(tools) do
            local n = t.inst.Name
            if not counts[n] then counts[n] = 0; names[#names + 1] = n end
            counts[n] = counts[n] + 1
        end
        table.sort(names, function(a, b) return counts[a] < counts[b] end)
        for _, n in ipairs(names) do lines[#lines + 1] = n .. " x" .. counts[n] end
        lines[#lines + 1] = "---"
        for i, t in ipairs(tools) do
            lines[#lines + 1] = string.format("%d. %s | %d stud | (%d, %d, %d) | %s",
                i, t.inst.Name, t.dist, t.pos.X, t.pos.Y, t.pos.Z, t.inst:GetFullName())

            -- Roblox membatasi Highlight, jadi hanya 30 terdekat yang di-outline
            if i <= 30 then
                local h = Instance.new("Highlight")
                h.Name = "ToolOutline"
                h.Adornee = t.inst
                h.FillTransparency = 1
                h.OutlineColor = GREEN
                h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                h.Parent = folder
                marks[#marks + 1] = h
            end

            if i > 80 then continue end
            local tag = Instance.new("BillboardGui")
            tag.Adornee = t.inst:IsA("BasePart") and t.inst or t.inst:FindFirstChildWhichIsA("BasePart", true)
            tag.Size = UDim2.fromOffset(150, 20)
            tag.AlwaysOnTop = true
            tag.Parent = folder
            local text = Instance.new("TextLabel")
            text.Size = UDim2.fromScale(1, 1)
            text.BackgroundTransparency = 1
            text.TextColor3 = GREEN
            text.TextStrokeTransparency = 0
            text.TextSize = 14
            text.Text = i .. ". " .. t.inst.Name
            text.Parent = tag
            marks[#marks + 1] = tag
        end

        local out = table.concat(lines, "\n")
        list.Text = out
        print(out)
        local copied = pcall(function() (setclipboard or toclipboard)(out) end)
        status.Text = title .. ": " .. #tools .. (copied and " | tersalin" or " | clipboard tidak didukung")
    end)
    if not ok then status.Text = "Error: " .. tostring(err) end
    busy = false
end

toolsBtn.Activated:Connect(function() scanTools(isTool, "Tools") end)
local lootBtn = make("TextButton", 8, 324, 304, 32, "SCAN LOOT (Police Station)")
lootBtn.Activated:Connect(function() scanTools(isLoot, "Loot", true) end)
local nearBtn = make("TextButton", 8, 360, 304, 32, "SCAN SEKITAR (40 stud)")
nearBtn.Activated:Connect(function()
    scanTools(function() return true end, "Sekitar", false, 40)
end)
scanBtn.Activated:Connect(scan)
copyBtn.Activated:Connect(copy)
local function cleanup()
    conn:Disconnect()
    stopLock()
    for obj in pairs(found) do
        local h = obj:FindFirstChild("KeyOutline")
        if h then h:Destroy() end
    end
    folder:Destroy()
    gui:Destroy()
end
closeBtn.Activated:Connect(cleanup)

-- ===== update dari GitHub =====
local URL = "https://raw.githubusercontent.com/mathwsst-png/nvm/refs/heads/main/nvmx-main.lua"
local updateBtn = make("TextButton", 8, 286, 304, 32, "UPDATE (" .. VERSION .. ")")

local function number(v)
    return tonumber((tostring(v):gsub("^v", ""))) or 0
end

updateBtn.Activated:Connect(function()
    status.Text = "Cek update..."
    local ok, err = pcall(function()
        local source = game:HttpGet(URL .. "?t=" .. os.time())
        local remote = source:match('VERSION%s*=%s*"([^"]+)"')
        if number(remote) <= number(VERSION) then
            status.Text = "GitHub: " .. tostring(remote) .. " | kamu: " .. VERSION .. " (tidak ada yang baru)"
            return
        end
        local fn = assert(loadstring(source))
        cleanup()
        task.spawn(fn)
    end)
    if not ok then status.Text = "Update gagal: " .. tostring(err) end
end)

scan()
