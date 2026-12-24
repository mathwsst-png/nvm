local VERSION = "v2.8"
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

local layout = Instance.new("UIListLayout")
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, 2)
layout.Parent = scroll

-- ===== teleport =====
status.Size = UDim2.fromOffset(200, 22)
local backBtn = make("TextButton", 212, 77, 100, 24, "KEMBALI")
local lastCF

local function moveTo(cf)
    local char = lp.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return false end
    -- kalau lagi duduk, berdiri dulu supaya kursi/kendaraan tidak ikut terbawa
    if hum.SeatPart then
        hum.Sit = false
        local weld = hum.SeatPart and hum.SeatPart:FindFirstChild("SeatWeld")
        if weld then weld:Destroy() end
        task.wait(0.1)
    end
    pcall(function() lp:RequestStreamAroundAsync(cf.Position, 5) end)
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return false end
    char:PivotTo(cf)
    root.AssemblyLinearVelocity = Vector3.zero
    return true
end

-- jarak mendatar dari objek (stud), ubah kalau terlalu dekat/jauh
local SIDE = 4

-- titik berdiri di LANTAI dekat objek, walau objeknya ada di atas lemari/locker
local function spotNear(pos, obj)
    local char = lp.Character
    local diff = char:GetPivot().Position - pos
    local base = Vector3.new(diff.X, 0, diff.Z)
    base = base.Magnitude > 1 and base.Unit or Vector3.new(0, 0, 1)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {char, obj}
    params.RespectCanCollide = true

    local bestY, bestXZ
    for _, dist in ipairs({SIDE, SIDE + 2, SIDE - 1.5}) do
        for _, angle in ipairs({0, 45, -45, 90, -90, 135, -135, 180}) do
            local offset = CFrame.Angles(0, math.rad(angle), 0) * base * dist
            local from = pos + Vector3.new(0, 1.5, 0)
            -- lewati sisi yang terhalang tembok
            if not workspace:Raycast(from, offset, params) then
                local floor = workspace:Raycast(from + offset, Vector3.new(0, -20, 0), params)
                -- pilih permukaan paling rendah = lantai, bukan atas perabot
                if floor and (not bestY or floor.Position.Y < bestY - 0.5) then
                    bestY, bestXZ = floor.Position.Y, pos + offset
                end
            end
        end
    end
    local at = bestY and Vector3.new(bestXZ.X, bestY + 3, bestXZ.Z) or (pos + base * SIDE)
    return CFrame.lookAt(at, Vector3.new(pos.X, at.Y, pos.Z))
end

local function teleport(obj, savedPos, name)
    local char = lp.Character
    if not char then
        status.Text = "Karakter belum ada"
        return
    end
    -- pakai posisi terbaru (item/NPC bisa pindah), kalau hilang pakai posisi saat scan
    local alive = obj and obj:IsDescendantOf(workspace)
    local pos = savedPos
    if alive then pos = obj:IsA("BasePart") and obj.Position or obj:GetPivot().Position end
    if not pos then
        status.Text = "Posisi tidak diketahui"
        return
    end
    local before = char:GetPivot()
    if moveTo(spotNear(pos, obj)) then
        lastCF = before
        status.Text = (alive and "TP: " or "TP (posisi lama): ") .. name
    else
        status.Text = "Teleport gagal"
    end
end

backBtn.Activated:Connect(function()
    if not lastCF then
        status.Text = "Belum pernah teleport"
    elseif moveTo(lastCF) then
        status.Text = "Kembali ke posisi awal"
    end
end)

-- ===== daftar hasil yang bisa diklik =====
local order = 0

local function clearList()
    order = 0
    for _, o in ipairs(scroll:GetChildren()) do
        if o:IsA("GuiObject") then o:Destroy() end
    end
    scroll.CanvasPosition = Vector2.zero
end

local function addRow(text, onClick)
    order = order + 1
    local row = make(onClick and "TextButton" or "TextLabel", 0, 0, 290, 26, text)
    row.LayoutOrder = order
    row.AutomaticSize = Enum.AutomaticSize.Y
    row.TextWrapped = true
    row.TextSize = 15
    row.TextXAlignment = Enum.TextXAlignment.Left
    if onClick then
        row.Activated:Connect(onClick)
    else
        row.BackgroundTransparency = 1
    end
    row.Parent = scroll
end

local keys = {}

local function showKeys()
    clearList()
    if #keys == 0 then
        addRow("[HeliKey] Belum ketemu")
        return
    end
    addRow("Klik baris untuk teleport (" .. #keys .. " kunci)")
    for i, k in ipairs(keys) do
        addRow("TP > KUNCI " .. i .. " (" .. k.owner .. ")", function()
            teleport(k.obj, k.pos, "KUNCI " .. i)
        end)
    end
end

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
    local id = #results + 1 -- sama dengan nomor di daftar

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
        text.Text = "KUNCI " .. id
        text.Parent = tag
        tag.Parent = h
        task.spawn(function()
            while tag.Parent and part.Parent do
                local char = lp.Character
                if char then
                    local dist = (part.Position - char:GetPivot().Position).Magnitude
                    text.Text = string.format("KUNCI %d | %d stud", id, dist)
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
    local okPos, pos = pcall(function()
        return obj:IsA("BasePart") and obj.Position or obj:GetPivot().Position
    end)
    keys[#keys + 1] = {obj = obj, name = obj.Name, owner = owner, pos = okPos and pos or nil}
    showKeys()
    print(line)
end

local busy = false
local function scan()
    if busy then return end
    busy = true
    status.Text = "Scanning..."
    pcall(function()
        loadArea()
        for _, d in ipairs(workspace:GetDescendants()) do
            pcall(function()
                if isKey(d) then mark(d) end
            end)
        end
    end)
    showKeys()
    copy()
    busy = false
end

-- yang ter-load belakangan ikut ditandai dan disalin
local conn = workspace.DescendantAdded:Connect(function(d)
    task.wait(0.5)
    pcall(function()
        if isKey(d) then
            local before = #results
            mark(d)
            if #results > before then copy() end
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
        print(out)

        clearList()
        addRow("[" .. title .. "] total: " .. #tools .. " | klik baris untuk teleport")
        for i, t in ipairs(tools) do
            if i > 150 then
                addRow("... sisanya ada di clipboard")
                break
            end
            local name = t.inst.Name
            addRow(string.format("TP > %d. %s | %d stud", i, name, t.dist), function()
                teleport(t.inst, t.pos, name)
            end)
        end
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
-- ===== auto take =====
frame.Size = UDim2.fromOffset(320, 436)
local takeBtn = make("TextButton", 8, 396, 304, 32, "AUTO TAKE: OFF")

-- abaikan yang sedang dipegang player/NPC
local function held(obj)
    local m = obj.Parent
    while m and m ~= workspace do
        if m:FindFirstChildOfClass("Humanoid") then return true end
        m = m.Parent
    end
    return false
end

local tries = {}
-- kunci yang sudah ada saat AUTO TAKE dinyalakan (objek + lokasinya) diabaikan
local oldKeys, oldSpots = {}, {}

local function posOf(obj)
    return obj:IsA("BasePart") and obj.Position or obj:GetPivot().Position
end

local function isKeyObject(d)
    return (d:IsA("Model") or d:IsA("Tool") or d:IsA("BasePart")) and match(d.Name) and not held(d)
end

-- lokasi ikut dicek karena kunci lama yang di-load ulang terbaca sebagai objek baru
local function atOldSpot(pos)
    for _, old in ipairs(oldSpots) do
        if (old - pos).Magnitude < 2 then return true end
    end
    return false
end

local function snapshot()
    oldKeys, oldSpots = {}, {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if isKeyObject(d) then
            oldKeys[d] = true
            oldSpots[#oldSpots + 1] = posOf(d)
        end
    end
end

local function findKey()
    for _, d in ipairs(workspace:GetDescendants()) do
        if isKeyObject(d) and not oldKeys[d] and (tries[d] or 0) < 3 and not atOldSpot(posOf(d)) then
            return d
        end
    end
end

-- tahan / lepas E. Bergantian dua cara input, sebagian executor cuma mempan salah satunya
local function setE(down, i)
    if keypress and keyrelease and i % 2 == 0 then
        if down then keypress(0x45) else keyrelease(0x45) end
    else
        pcall(function()
            game:GetService("VirtualInputManager"):SendKeyEvent(down, Enum.KeyCode.E, false, game)
        end)
    end
end

local running = false

local function take(key)
    local char = lp.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    tries[key] = (tries[key] or 0) + 1

    local back = char:GetPivot()
    local start = posOf(key)
    local spot = spotNear(start, key)
    char:PivotTo(spot)
    root.AssemblyLinearVelocity = Vector3.zero
    task.wait(0.6)

    -- kamera ditahan ke kunci tiap frame (game bisa menimpanya), lalu spam E
    local cam = workspace.CurrentCamera
    local oldType = cam.CameraType
    local RunService = game:GetService("RunService")
    local startParent = key.Parent
    local function hidden(obj)
        local parts = obj:GetDescendants()
        parts[#parts + 1] = obj
        local any = false
        for _, d in ipairs(parts) do
            if d:IsA("BasePart") then
                any = true
                if d.Transparency < 1 then return false end
            end
        end
        return any
    end
    local visibleAtStart = not hidden(key)
    local function taken()
        if key:IsDescendantOf(char) or held(key) then return true end
        if key:IsDescendantOf(workspace) then
            -- sebagian game tidak menghapus kuncinya, cuma dipindah atau disembunyikan
            return key.Parent ~= startParent or (posOf(key) - start).Magnitude > 3
                or (visibleAtStart and hidden(key))
        end
        -- objek hilang: bisa saja cuma di-load ulang, cari kunci di lokasi yang sama
        for _, d in ipairs(workspace:GetDescendants()) do
            if isKeyObject(d) and (posOf(d) - start).Magnitude < 2 then
                key = d
                tries[d] = 3
                return false
            end
        end
        return true
    end
    RunService:BindToRenderStep("HeliTakeCam", Enum.RenderPriority.Camera.Value + 1, function()
        if taken() then return end
        cam.CameraType = Enum.CameraType.Scriptable
        cam.CFrame = CFrame.lookAt(Vector3.new(spot.X, start.Y + 2, spot.Z), posOf(key))
    end)
    task.wait(0.3)
    pcall(function()
        local v = cam:WorldToViewportPoint(posOf(key))
        game:GetService("VirtualInputManager"):SendMouseMoveEvent(v.X, v.Y, game)
    end)
    local i, deadline = 0, os.clock() + 15
    local function active()
        return running and gui.Parent and os.clock() < deadline and not taken()
    end
    while active() do
        i = i + 1
        -- kalau kuncinya punya ProximityPrompt, tahan prompt-nya langsung juga
        local prompt = key:FindFirstChildWhichIsA("ProximityPrompt", true)
        local hold = math.max(prompt and prompt.HoldDuration or 0, 2.5) + 0.3
        if prompt and prompt.KeyboardKeyCode == Enum.KeyCode.E then
            pcall(function() prompt:InputHoldBegin() end)
        end
        pcall(setE, true, i)
        local release = os.clock() + hold
        while active() and os.clock() < release do task.wait(0.1) end
        pcall(setE, false, i)
        if prompt then pcall(function() prompt:InputHoldEnd() end) end
        task.wait(0.3)
    end
    RunService:UnbindFromRenderStep("HeliTakeCam")
    cam.CameraType = oldType

    local got = taken()
    lastCF = back -- tombol KEMBALI tetap bisa dipakai
    if got then
        takeBtn.Text = "AUTO TAKE: ON | terambil"
        task.wait(0.5)
        if char.Parent then char:PivotTo(back) end
    else
        -- gagal: tetap di sini supaya bisa ambil manual, jangan dicoba ulang
        tries[key] = 3
        takeBtn.Text = "AUTO TAKE: ON | gagal, ambil manual"
    end
end

takeBtn.Activated:Connect(function()
    running = not running
    takeBtn.Text = running and "AUTO TAKE: ON" or "AUTO TAKE: OFF"
    if not running then return end
    tries = {}
    task.spawn(function()
        takeBtn.Text = "AUTO TAKE: ON | mencatat kunci lama..."
        loadArea()
        snapshot()
        if running then takeBtn.Text = "AUTO TAKE: ON | tunggu kunci baru" end
        while running and gui.Parent do
            local key = findKey()
            if key then
                local ok, err = pcall(take, key)
                if not ok then
                    warn("[AutoTake] " .. tostring(err))
                    game:GetService("RunService"):UnbindFromRenderStep("HeliTakeCam")
                    workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
                end
            end
            task.wait(1.5)
        end
    end)
end)

local function cleanup()
    conn:Disconnect()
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
