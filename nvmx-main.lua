local VERSION = "v2.9"
-- Scan khusus Helicopter Keys dan tool Zebra Limited Edition. Jalankan saat sudah di town.
local Players = game:GetService("Players")
local lp = Players.LocalPlayer
local PATTERNS = {"helicopterkey", "helikey"}
local GREEN = Color3.fromRGB(0, 255, 0)

local function norm(v)
    return (tostring(v):lower():gsub("[%s_%-%.]", ""))
end

local function match(v, patterns)
    local n = norm(v)
    for _, p in ipairs(patterns or PATTERNS) do
        if n:find(p, 1, true) then return true end
    end
    return false
end

-- cocok lewat nama, atribut, value, atau teks prompt/label
local function isKey(d, patterns)
    if match(d.Name, patterns) then return true end
    for k, v in pairs(d:GetAttributes()) do
        -- "Keeps" cuma daftar nama item (mis. di Dumpster), bukan key-nya
        if k ~= "Keeps" and type(v) == "string" and match(v, patterns) then return true end
    end
    if d:IsA("StringValue") then return match(d.Value, patterns) end
    if d:IsA("ProximityPrompt") then return match(d.ObjectText, patterns) or match(d.ActionText, patterns) end
    if d:IsA("TextLabel") then return match(d.Text, patterns) end
    return false
end

-- objek yang bisa di-outline: Tool induknya, kalau tidak ada Model/Part terdekat
local function resolve(d)
    local obj = d:IsA("Tool") and d or d:FindFirstAncestorWhichIsA("Tool")
    if obj then return obj end
    obj = d
    while obj and obj ~= workspace and not (obj:IsA("Model") or obj:IsA("BasePart")) do
        obj = obj.Parent
    end
    if obj ~= workspace then return obj end
end

-- benda yang semua part-nya transparan dianggap belum spawn
local function visible(o)
    if o:IsA("BasePart") and o.Transparency < 0.95 then return true end
    for _, x in ipairs(o:GetDescendants()) do
        if x:IsA("BasePart") and x.Transparency < 0.95 then return true end
    end
    return false
end

-- hasil: objek, label, pola yang cocok (nil kalau bukan target)
local function target(d)
    -- label buatan script sendiri jangan ikut terdeteksi
    if d.Name == "KeyOutline" or d:FindFirstAncestor("KeyOutline") then return end
    if isKey(d) then
        local obj = resolve(d)
        if obj then return obj, "KUNCI HELI", PATTERNS end
        return
    end

    -- zebra: hanya sepatunya sendiri, sama seperti HeliKey (tidak ada = tidak tampil)
    if not isKey(d, {"zebra"}) then return end
    local obj = resolve(d)
    if not obj then return end
    local shoe = {"limitedsneaker", "limitededitionsneaker"}
    local sneaker = isKey(obj, shoe) or (obj.Parent ~= workspace and isKey(obj.Parent, shoe))
    for _, x in ipairs(obj:GetDescendants()) do
        sneaker = sneaker or isKey(x, shoe)
    end
    -- part bernama zebra yang disembunyikan juga tidak dihitung
    if d:IsA("BasePart") and match(d.Name, {"zebra"}) and not visible(d) then return end
    if sneaker and visible(obj) then return obj, "ZEBRA LIMITED", {"zebra"} end
end

-- urutan tampil: makin kecil makin atas
local RANK = {["KUNCI HELI"] = 1, ["ZEBRA LIMITED"] = 2}

-- label target untuk satu tool/objek, termasuk isi di dalamnya
local function labelOf(inst)
    local _, label = target(inst)
    if label then return label end
    for _, x in ipairs(inst:GetDescendants()) do
        local obj, l = target(x)
        if obj == inst then return l end
    end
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
    -- diminta sekaligus, ditunggu paling lama 3 detik
    local pending = 0
    for _, x in ipairs({0, -60, 60}) do
        for _, z in ipairs({0, -60, 60}) do
            pending = pending + 1
            task.spawn(function()
                pcall(function()
                    lp:RequestStreamAroundAsync(center + Vector3.new(x, 0, z), 5)
                end)
                pending = pending - 1
            end)
        end
    end
    local start = os.clock()
    while pending > 0 and os.clock() - start < 3 do task.wait(0.1) end
end

local found, results = {}, {}
local RED = Color3.fromRGB(255, 0, 0)

-- bersihkan outline sisa dari script sebelumnya
for _, d in ipairs(workspace:GetDescendants()) do
    if d.Name == "KeyOutline" and d:IsA("Highlight") then d:Destroy() end
end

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

make("TextLabel", 8, 8, 270, 26, "Scan HeliKey + Zebra " .. VERSION)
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
    table.sort(results, function(x, y)
        local rx, ry = RANK[x:match("^%[(.-)%]")], RANK[y:match("^%[(.-)%]")]
        if rx ~= ry then return rx < ry end
        return x < y
    end)
    return table.concat(results, "\n")
end

local function copy()
    local ok = pcall(function() (setclipboard or toclipboard)(report()) end)
    status.Text = "Ketemu: " .. #results .. (ok and " | tersalin" or " | clipboard tidak didukung")
end

local function reason(d, patterns)
    local why
    if match(d.Name, patterns) then why = "nama"
    else
        for k, v in pairs(d:GetAttributes()) do
            if type(v) == "string" and match(v, patterns) then why = "atribut " .. k .. "=" .. v end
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
    local obj, label, patterns = target(d)
    if not obj or label ~= "KUNCI HELI" or found[obj] then return end
    local zebra = label:find("ZEBRA", 1, true) ~= nil
    found[obj] = true

    local h = Instance.new("Highlight")
    h.Name = "KeyOutline"
    h.FillColor = zebra and RED or Color3.fromRGB(255, 0, 255)
    h.FillTransparency = zebra and 0.5 or 0.2
    h.OutlineColor = zebra and RED or Color3.fromRGB(255, 255, 0)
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
        text.BackgroundColor3 = zebra and RED or Color3.fromRGB(255, 255, 0)
        text.TextColor3 = zebra and Color3.new(1, 1, 1) or Color3.new(0, 0, 0)
        text.Font = Enum.Font.SourceSansBold
        text.TextSize = 22
        text.Text = label
        text.Parent = tag
        tag.Parent = h
        task.spawn(function()
            while tag.Parent and part.Parent do
                local char = lp.Character
                if char then
                    local dist = (part.Position - char:GetPivot().Position).Magnitude
                    text.Text = string.format("%s | %d stud", label, dist)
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
    local line = "[" .. label .. "] KETEMU (" .. owner .. "): " .. obj:GetFullName() .. " | cocok: " .. reason(d, patterns) .. " | posisi: " .. tostring(obj:GetPivot().Position)
    found[obj] = line
    results[#results + 1] = line
    list.Text = report()
    print(line)
end

local busy = false
local scanned = false -- true setelah scan penuh pertama selesai

-- scan ulang: cukup cek HeliKey yang sudah ditemukan, buang yang sudah hilang
local function refresh()
    results = {}
    for obj, line in pairs(found) do
        if obj:IsDescendantOf(workspace) then
            results[#results + 1] = line
        else
            local h = obj:FindFirstChild("KeyOutline")
            if h then h:Destroy() end
            found[obj] = nil
        end
    end
end

local function scan()
    if busy then return end
    busy = true
    status.Text = "Memuat area..."
    local ok, err = pcall(function()
        loadArea()
        if scanned then
            refresh()
            list.Text = report()
            copy()
            return
        end
        local all = workspace:GetDescendants()
        for i, d in ipairs(all) do
            pcall(mark, d)
            -- jeda berkala supaya game tidak freeze
            if i % 2000 == 0 then
                status.Text = string.format("Scanning %d/%d", i, #all)
                task.wait()
            end
        end
        scanned = true
        list.Text = report()
        copy()
    end)
    if not ok then status.Text = "Error: " .. tostring(err) end
    busy = false
end

-- yang ter-load belakangan ikut ditandai dan disalin
local conn = workspace.DescendantAdded:Connect(function(d)
    task.wait(0.5)
    pcall(function()
        local before = #results
        mark(d)
        if #results > before then
            list.Text = report()
            copy()
        end
    end)
end)

-- ===== daftar tool, outline, label posisi =====
local toolsBtn = make("TextButton", 8, 248, 304, 32, "SCAN SEMUA TOOLS")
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

local function isSneaker(d)
    return norm(d.Name):find("limitedsneaker", 1, true) ~= nil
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
        -- semua target di map, termasuk yang bukan class Tool
        local hits = {}
        for i, d in ipairs(workspace:GetDescendants()) do
            pcall(function()
                local obj, label = target(d)
                if obj then hits[obj] = label end
            end)
            if i % 2000 == 0 then task.wait() end
        end
        for _, d in ipairs(radius and nearby(me, radius) or workspace:GetDescendants()) do
            if filter(d, hits) and not (char and d:IsDescendantOf(char)) then
                local pos = d:IsA("BasePart") and d.Position or d:GetPivot().Position
                if inStation(pos) then tools[#tools + 1] = {inst = d, pos = pos, label = hits[d] or labelOf(d), dist = me and (pos - me).Magnitude or 0} end
            end
        end
        -- target selalu di atas, sisanya urut jarak
        table.sort(tools, function(a, b)
            local ra, rb = RANK[a.label] or 9, RANK[b.label] or 9
            if ra ~= rb then return ra < rb end
            return a.dist < b.dist
        end)

        local lines = {"[" .. title .. "] total: " .. #tools}
        -- ringkasan nama: Limited Sneakers dulu (Zebra paling atas), lalu tool lain
        local counts, sneakers, others, zebra, total = {}, {}, {}, {}, 0
        for _, t in ipairs(tools) do
            local n = t.inst.Name
            local group = isSneaker(t.inst) and sneakers or others
            if not counts[n] then counts[n] = 0; group[#group + 1] = n end
            counts[n] = counts[n] + 1
            if group == sneakers then total = total + 1 end
            if t.label == "ZEBRA LIMITED" then zebra[n] = true end
        end
        table.sort(sneakers, function(a, b)
            if (zebra[a] == true) ~= (zebra[b] == true) then return zebra[a] == true end
            return a < b
        end)
        table.sort(others, function(a, b) return counts[a] < counts[b] end)
        lines[#lines + 1] = "== LIMITED SNEAKERS (" .. total .. ") =="
        for _, n in ipairs(sneakers) do
            lines[#lines + 1] = n .. " x" .. counts[n] .. (zebra[n] and "  <-- ZEBRA" or "")
        end
        if total == 0 then lines[#lines + 1] = "(tidak ada)" end
        lines[#lines + 1] = "== TOOL LAIN =="
        for _, n in ipairs(others) do lines[#lines + 1] = n .. " x" .. counts[n] end
        lines[#lines + 1] = "---"
        for i, t in ipairs(tools) do
            -- atribut ikut ditulis, nama asli item kadang disimpan di situ
            local attrs = {}
            for k, v in pairs(t.inst:GetAttributes()) do
                attrs[#attrs + 1] = k .. "=" .. tostring(v)
            end
            lines[#lines + 1] = string.format("%d. %s | %d stud | (%d, %d, %d) | %s",
                i, (t.label and "[" .. t.label .. "] " or "") .. t.inst.Name, t.dist, t.pos.X, t.pos.Y, t.pos.Z, t.inst:GetFullName())
                .. (#attrs > 0 and " | " .. table.concat(attrs, ", ") or "")

            -- Roblox membatasi Highlight, jadi hanya 30 terdekat yang di-outline
            local show = t.label ~= nil and not found[t.inst]
            local color = t.label and t.label:find("ZEBRA", 1, true) and RED or GREEN
            if show and i <= 30 then
                local h = Instance.new("Highlight")
                h.Name = "ToolOutline"
                h.Adornee = t.inst
                h.FillTransparency = 1
                h.OutlineColor = color
                h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                h.Parent = folder
                marks[#marks + 1] = h
            end

            if not show or i > 80 then continue end
            local tag = Instance.new("BillboardGui")
            tag.Adornee = t.inst:IsA("BasePart") and t.inst or t.inst:FindFirstChildWhichIsA("BasePart", true)
            tag.Size = UDim2.fromOffset(150, 20)
            tag.AlwaysOnTop = true
            tag.Parent = folder
            local text = Instance.new("TextLabel")
            text.Size = UDim2.fromScale(1, 1)
            text.BackgroundTransparency = 1
            text.TextColor3 = color
            text.TextStrokeTransparency = 0
            text.TextSize = 14
            text.Text = i .. ". " .. (t.label and "[" .. t.label .. "] " or "") .. t.inst.Name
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

toolsBtn.Activated:Connect(function() scanTools(function(d, hits)
    if isTool(d) or hits[d] then return true end
    -- sneaker yang bukan class Tool juga ikut (bagian di dalamnya tidak dihitung dua kali)
    return (d:IsA("Model") or d:IsA("BasePart")) and isSneaker(d) and not isSneaker(d.Parent)
end, "Tools") end)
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
