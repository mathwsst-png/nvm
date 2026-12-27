local VERSION = "det-1.5"
local URL = "https://raw.githubusercontent.com/mathwsst-png/nvm/refs/heads/main/nvmx-main.lua"

-- Detektor: hanya MEREKAM cara kerja buka pintu / picklock, tidak menjalankan aksi apa pun.
local Players = game:GetService("Players")
local PPS = game:GetService("ProximityPromptService")
local lp = Players.LocalPlayer
local genv = (getgenv and getgenv()) or _G
if genv.DetStop then pcall(genv.DetStop) end

local alive, recording = true, false
local conns, lines, counts, watched = {}, {}, {}, {}
local startTime = os.clock()
local box, status

local function connect(signal, fn)
    local c = signal:Connect(function(...)
        if alive then pcall(fn, ...) end
    end)
    conns[#conns + 1] = c
end

local function path(o)
    return typeof(o) == "Instance" and (o:GetFullName() .. " [" .. o.ClassName .. "]") or tostring(o)
end

local function short(v, depth)
    if typeof(v) == "Instance" then return v:GetFullName() end
    if type(v) == "table" then
        if (depth or 0) > 1 then return "{...}" end
        local t, n = {}, 0
        for k, x in pairs(v) do
            n = n + 1
            if n > 8 then t[#t + 1] = "..." break end
            t[#t + 1] = tostring(k) .. "=" .. short(x, (depth or 0) + 1)
        end
        return "{" .. table.concat(t, ", ") .. "}"
    end
    return tostring(v)
end

local function log(kind, msg)
    if not recording then return end
    local key = kind .. msg
    counts[key] = (counts[key] or 0) + 1
    if counts[key] > 5 then return end -- jangan banjir baris yang sama
    lines[#lines + 1] = string.format("%.1fs [%s] %s", os.clock() - startTime, kind, msg)
    if #lines > 1500 then table.remove(lines, 1) end
    if box then
        box.Text = table.concat(lines, "\n", math.max(1, #lines - 40))
        status.Text = "MEREKAM | " .. #lines .. " baris"
    end
end

local function isKeyName(name)
    local n = name:lower():gsub("[%s_%-%.]", "")
    return n:find("helicopterkey", 1, true) or n:find("helikey", 1, true)
end

local function posOf(o)
    if o:IsA("BasePart") then return o.Position end
    if o:IsA("Model") or o:IsA("Tool") then return o:GetPivot().Position end
end

local function distance(o)
    local p = posOf(o)
    local c = lp.Character
    return p and c and math.floor((p - c:GetPivot().Position).Magnitude) or "?"
end

local function promptInfo(p)
    return string.format("%s | aksi='%s' objek='%s' tahan=%.1f jarakMaks=%d aktif=%s",
        path(p), p.ActionText, p.ObjectText, p.HoldDuration, p.MaxActivationDistance, tostring(p.Enabled))
end

local function attributes(o)
    return short(o:GetAttributes())
end

local function watchKey(o)
    if watched[o] or not isKeyName(o.Name) then return end
    watched[o] = posOf(o) or true
    log("KUNCI", "ada: " .. path(o) .. " jarak=" .. tostring(distance(o)) .. " atribut=" .. attributes(o))
    for _, d in ipairs(o:GetDescendants()) do
        log("KUNCI-ISI", path(d) .. " " .. attributes(d))
    end
    connect(o.AncestryChanged, function(_, parent)
        log("KUNCI", "pindah induk -> " .. (parent and parent:GetFullName() or "HILANG") .. " : " .. o.Name)
    end)
    connect(o.AttributeChanged, function(a)
        log("KUNCI", "atribut " .. a .. "=" .. short(o:GetAttribute(a)))
    end)
end

local function watchRemote(r)
    if r:IsA("RemoteEvent") then
        connect(r.OnClientEvent, function(...)
            log("SERVER>KAMU", r:GetFullName() .. " " .. short({...}))
        end)
    end
end

local function watchGui(o)
    if o:FindFirstAncestor("DetektorGui") then return end
    if o:IsA("ScreenGui") or o:IsA("Frame") then
        log("LAYAR", "muncul: " .. path(o))
        local prop = o:IsA("ScreenGui") and "Enabled" or "Visible"
        connect(o:GetPropertyChangedSignal(prop), function()
            log("LAYAR", o:GetFullName() .. " " .. prop .. "=" .. tostring(o[prop]))
        end)
    end
    if o:IsA("GuiButton") then
        connect(o.Activated, function()
            log("TOMBOL", path(o) .. (o:IsA("TextButton") and (" '" .. o.Text .. "'") or ""))
        end)
    elseif o:IsA("TextLabel") then
        local function check()
            local t = o.Text:lower()
            if t:find("key") or t:find("lock") or t:find("pick") or t:find("door") then
                log("TEKS", o:GetFullName() .. " : " .. o.Text)
            end
        end
        connect(o:GetPropertyChangedSignal("Text"), check)
        check()
    end
end

local function watchHolder(holder, label)
    connect(holder.ChildAdded, function(c) log(label, "masuk: " .. path(c) .. " " .. attributes(c)) end)
    connect(holder.ChildRemoved, function(c) log(label, "keluar: " .. path(c)) end)
end

local function watchCharacter(char)
    watchHolder(char, "KARAKTER")
    connect(char.AttributeChanged, function(a)
        log("KARAKTER", "atribut " .. a .. "=" .. short(char:GetAttribute(a)))
    end)
    local bp = lp:FindFirstChildOfClass("Backpack") or lp:WaitForChild("Backpack", 5)
    if bp then watchHolder(bp, "TAS") end
end

local function snapshot()
    local was = recording
    recording = true
    counts = {}
    log("FOTO", "===== kondisi sekarang =====")
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            local part = d.Parent
            if part and part:IsA("Attachment") then part = part.Parent end
            local dist = part and distance(part)
            if type(dist) == "number" and dist <= 30 then
                log("PROMPT-DEKAT", dist .. " stud " .. promptInfo(d))
            end
        elseif isKeyName(d.Name) then
            log("KUNCI", path(d) .. " jarak=" .. tostring(distance(d)) .. " atribut=" .. attributes(d))
        end
    end
    local bp = lp:FindFirstChildOfClass("Backpack")
    for _, holder in ipairs({lp.Character, bp}) do
        for _, c in ipairs(holder:GetChildren()) do
            if c:IsA("Tool") then log("PUNYA", path(c) .. " " .. attributes(c)) end
        end
    end
    log("PUNYA", "atribut pemain=" .. attributes(lp))
    recording = was
    status.Text = "Foto selesai | " .. #lines .. " baris"
end

-- ===== pintu: pantau objek di sekitar prompt yang kamu pakai =====
local doorParts = {}
local function watchDoor(prompt)
    local target = prompt:FindFirstAncestorOfClass("Model") or prompt.Parent
    if not target or watched[target] then return end
    watched[target] = true
    log("PINTU", "pantau " .. path(target) .. " atribut=" .. attributes(target))
    local list = target:GetDescendants()
    list[#list + 1] = target
    local parts = 0
    for i, d in ipairs(list) do
        if i > 250 then break end
        local name = d:GetFullName()
        if next(d:GetAttributes()) then log("PINTU-ISI", path(d) .. " " .. attributes(d)) end
        connect(d.AttributeChanged, function(a)
            log("PINTU-ATRIBUT", name .. " " .. a .. "=" .. short(d:GetAttribute(a)))
        end)
        if d:IsA("ProximityPrompt") then
            log("PINTU-PROMPT", promptInfo(d))
            for _, prop in ipairs({"ActionText", "ObjectText", "Enabled", "HoldDuration"}) do
                connect(d:GetPropertyChangedSignal(prop), function()
                    log("PINTU-PROMPT", name .. " " .. prop .. " -> " .. tostring(d[prop]))
                end)
            end
        elseif d:IsA("BasePart") and parts < 60 then
            parts = parts + 1
            doorParts[d] = {cf = d.CFrame, collide = d.CanCollide}
        elseif d:IsA("Sound") then
            connect(d.Played, function() log("SUARA", name) end)
        end
    end
end

task.spawn(function()
    while alive do
        for part, last in pairs(doorParts) do
            if recording then
                local cf = part.CFrame
                if (cf.Position - last.cf.Position).Magnitude > 0.3 or cf.LookVector:Dot(last.cf.LookVector) < 0.98 then
                    log("PINTU-GERAK", part:GetFullName())
                    last.cf = cf
                end
                if part.CanCollide ~= last.collide then
                    last.collide = part.CanCollide
                    log("PINTU-TEMBUS", part:GetFullName() .. " CanCollide=" .. tostring(last.collide))
                end
            end
        end
        task.wait(0.2)
    end
end)

-- tombol keyboard/mouse (untuk mini-game picklock)
connect(game:GetService("UserInputService").InputBegan, function(input)
    local t = input.UserInputType
    if t == Enum.UserInputType.Keyboard then
        log("INPUT", input.KeyCode.Name)
    elseif t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
        log("INPUT", "klik")
    end
end)

-- ===== UI =====
local parent
pcall(function() parent = gethui() end)
parent = parent or lp:WaitForChild("PlayerGui")
local old = parent:FindFirstChild("DetektorGui")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "DetektorGui"
gui.ResetOnSpawn = false
gui.Parent = parent

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(340, 500)
frame.Position = UDim2.new(1, -350, 0, 60)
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

make("TextLabel", 8, 8, 290, 26, "Detektor Pintu " .. VERSION)
local closeBtn = make("TextButton", 304, 8, 28, 26, "X")
local recBtn = make("TextButton", 8, 40, 160, 32, "MULAI REKAM")
local snapBtn = make("TextButton", 172, 40, 160, 32, "FOTO SEKITAR")
local copyBtn = make("TextButton", 8, 76, 160, 32, "SALIN LOG")
local clearBtn = make("TextButton", 172, 76, 160, 32, "HAPUS LOG")
local updateBtn = make("TextButton", 8, 112, 324, 32, "UPDATE")
status = make("TextLabel", 8, 148, 324, 22, "Siap")
box = make("TextLabel", 8, 174, 324, 158, "")
box.TextSize = 13
box.TextWrapped = true
box.ClipsDescendants = true
box.TextXAlignment = Enum.TextXAlignment.Left
box.TextYAlignment = Enum.TextYAlignment.Bottom

local function stop()
    alive, recording = false, false
    genv.DetRemote = nil
    for _, c in ipairs(conns) do c:Disconnect() end
    gui:Destroy()
end
genv.DetStop = stop

closeBtn.Activated:Connect(stop)
recBtn.Activated:Connect(function()
    recording = not recording
    counts = {}
    recBtn.Text = recording and "BERHENTI REKAM" or "MULAI REKAM"
    status.Text = recording and "MEREKAM" or ("Berhenti | " .. #lines .. " baris")
end)
snapBtn.Activated:Connect(function()
    local ok, err = pcall(snapshot)
    if not ok then status.Text = "Error: " .. tostring(err) end
end)
copyBtn.Activated:Connect(function()
    local text = "Detektor " .. VERSION .. "\n" .. table.concat(lines, "\n")
    local ok = pcall(function() (setclipboard or toclipboard)(text) end)
    status.Text = ok and ("Tersalin " .. #lines .. " baris") or "Clipboard tidak didukung"
end)
clearBtn.Activated:Connect(function()
    lines, counts = {}, {}
    box.Text = ""
    status.Text = "Log dihapus"
end)
updateBtn.Activated:Connect(function()
    status.Text = "Mengambil versi terbaru..."
    local ok, err = pcall(function()
        local source = game:HttpGet(URL .. "?t=" .. os.time())
        local fn = assert(loadstring(source))
        stop()
        task.spawn(fn)
    end)
    if not ok then status.Text = "Update gagal: " .. tostring(err) end
end)

-- ===== detektor pintu =====
local doorBtn = make("TextButton", 8, 340, 160, 32, "SCAN PINTU")
local openBtn = make("TextButton", 172, 340, 160, 32, "BUKA TERDEKAT")
local marks = Instance.new("Folder")
marks.Name = "Marks"
marks.Parent = gui

local function doors()
    local c = lp.Character
    local me = c and c:GetPivot().Position
    local list = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("BasePart") and d:GetAttribute("Locked") ~= nil then
            list[#list + 1] = {door = d, dist = me and (d.Position - me).Magnitude or 0}
        end
    end
    table.sort(list, function(a, b) return a.dist < b.dist end)
    return list, me
end

doorBtn.Activated:Connect(function()
    marks:ClearAllChildren()
    local list = doors()
    local locked = 0
    for i, t in ipairs(list) do
        local isLocked = t.door:GetAttribute("Locked")
        if isLocked then locked = locked + 1 end
        if i <= 30 then
            local h = Instance.new("Highlight")
            h.Adornee = t.door
            h.FillTransparency = 0.6
            h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            h.FillColor = isLocked and Color3.fromRGB(255, 40, 40) or Color3.fromRGB(40, 255, 80)
            h.Parent = marks
            connect(t.door:GetAttributeChangedSignal("Locked"), function()
                h.FillColor = t.door:GetAttribute("Locked") and Color3.fromRGB(255, 40, 40) or Color3.fromRGB(40, 255, 80)
            end)
        end
    end
    status.Text = "Pintu: " .. #list .. " | terkunci: " .. locked
end)

local opening = false
openBtn.Activated:Connect(function()
    if opening then return end
    local list, me = doors()
    if not me then return end
    local best, bestDist, blocked
    for _, t in ipairs(list) do
        if t.door:GetAttribute("Locked") then
            for _, d in ipairs(t.door:GetDescendants()) do
                if d:IsA("ProximityPrompt") and d.Name == "LockPrompt" and d.Parent:IsA("BasePart") then
                    local dist = (d.Parent.Position - me).Magnitude
                    if dist <= d.MaxActivationDistance then
                        if not d.Enabled then
                            blocked = true
                        elseif not bestDist or dist < bestDist then
                            best, bestDist = d, dist
                        end
                    end
                end
            end
        end
    end
    if not best then
        status.Text = blocked and "Prompt kunci mati: pegang picklock dulu" or "Tidak ada pintu terkunci dalam jangkauan"
        return
    end
    opening = true
    status.Text = "Membuka (" .. best.ActionText .. ")..."
    pcall(function()
        best:InputHoldBegin()
        task.wait(best.HoldDuration + 0.3)
        best:InputHoldEnd()
    end)
    task.wait(0.5)
    local door = best.Parent.Parent
    status.Text = door:GetAttribute("Locked") and "Masih terkunci" or "Pintu terbuka"
    opening = false
end)

-- ===== detektor loot =====
local lootBtn = make("TextButton", 8, 380, 324, 32, "SCAN LOOT")
local lootMarks = Instance.new("Folder")
lootMarks.Name = "LootMarks"
lootMarks.Parent = gui

local function lootList()
    local found, seen = {}, {}
    local function add(obj, how)
        if not obj or seen[obj] or obj == workspace then return end
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl.Character and obj:IsDescendantOf(pl.Character) then return end
        end
        if not (obj:IsA("BasePart") or obj:IsA("Model") or obj:IsA("Tool")) then return end
        seen[obj] = true
        found[#found + 1] = {obj = obj, how = how, dist = tonumber(distance(obj)) or 0}
    end
    local loot = workspace:FindFirstChild("Loot")
    if loot then
        for _, c in ipairs(loot:GetChildren()) do add(c, "Loot") end
    end
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("Tool") then
            add(d, "Tool")
        elseif d:IsA("ProximityPrompt") then
            local a = d.ActionText:lower()
            if a:find("pick up") or a:find("take") or a:find("grab") or a:find("steal") or a:find("collect") then
                local part = d.Parent
                if part and part:IsA("Attachment") then part = part.Parent end
                add(part, "prompt " .. d.ActionText)
            end
        end
    end
    table.sort(found, function(a, b) return a.dist < b.dist end)
    return found
end

lootBtn.Activated:Connect(function()
    local ok, err = pcall(function()
        lootMarks:ClearAllChildren()
        local found = lootList()
        local out = {"===== LOOT: " .. #found .. " ====="}
        for i, t in ipairs(found) do
            out[#out + 1] = string.format("%d. %s | $%s | %d stud | %s | %s", i, t.obj.Name, tostring(t.obj:GetAttribute("Value") or "?"), t.dist, t.how, t.obj:GetFullName())
            if i <= 30 then
                local h = Instance.new("Highlight")
                h.Adornee = t.obj
                h.FillColor = Color3.fromRGB(255, 0, 255)
                h.OutlineColor = Color3.fromRGB(255, 255, 0)
                h.FillTransparency = 0.4
                h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                h.Parent = lootMarks
                local part = t.obj:IsA("BasePart") and t.obj or t.obj:FindFirstChildWhichIsA("BasePart", true)
                if part then
                    local tag = Instance.new("BillboardGui")
                    tag.Adornee = part
                    tag.Size = UDim2.fromOffset(160, 20)
                    tag.AlwaysOnTop = true
                    tag.Parent = lootMarks
                    local text = Instance.new("TextLabel")
                    text.Size = UDim2.fromScale(1, 1)
                    text.BackgroundTransparency = 1
                    text.TextColor3 = Color3.fromRGB(255, 255, 0)
                    text.TextStrokeTransparency = 0
                    text.TextSize = 14
                    text.Text = t.obj.Name .. " [" .. t.dist .. "]"
                    text.Parent = tag
                end
            end
        end
        for _, line in ipairs(out) do lines[#lines + 1] = line end
        box.Text = table.concat(out, "\n", 1, math.min(#out, 12))
        status.Text = "Loot: " .. #found .. " | SALIN LOG untuk menyalin"
    end)
    if not ok then status.Text = "Error: " .. tostring(err) end
end)

-- ambil satu item terdekat: LootGrab lalu Stash, sama seperti menekan E
local GRAB_RANGE = 10
local grabBtn = make("TextButton", 8, 420, 324, 32, "AMBIL TERDEKAT")
local grabbing = false
grabBtn.Activated:Connect(function()
    if grabbing then return end
    grabbing = true
    local ok, err = pcall(function()
        local remotes = game:GetService("ReplicatedStorage").Remotes
        local loot = workspace:FindFirstChild("Loot")
        local best, bestDist
        for _, c in ipairs(loot and loot:GetChildren() or {}) do
            local dist = tonumber(distance(c))
            if dist and dist <= GRAB_RANGE and (not bestDist or dist < bestDist) then
                best, bestDist = c, dist
            end
        end
        if not best then
            status.Text = "Tidak ada loot dalam " .. GRAB_RANGE .. " stud"
            return
        end
        local name = best.Name
        status.Text = "Mengambil " .. name .. "..."
        remotes.LootGrab:FireServer(best)
        task.wait(0.4)
        remotes.Hotbar:FireServer("Stash")
        task.wait(0.8)
        if best.Parent == loot then
            status.Text = name .. " belum masuk tas (penuh / terlalu jauh?)"
        else
            status.Text = name .. " diambil"
        end
    end)
    if not ok then status.Text = "Error: " .. tostring(err) end
    grabbing = false
end)

-- AUTO AMBIL: arahkan titik tengah ke loot terdekat lalu ambil
local RunService = game:GetService("RunService")
local autoBtn = make("TextButton", 8, 460, 324, 32, "AUTO AMBIL: OFF")
local auto = false

local function visible(item, pos)
    local cam = workspace.CurrentCamera
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {lp.Character}
    local hit = workspace:Raycast(cam.CFrame.Position, pos - cam.CFrame.Position, params)
    return not hit or hit.Instance == item or hit.Instance:IsDescendantOf(item)
end

local function aim(pos)
    RunService:BindToRenderStep("DetAim", Enum.RenderPriority.Camera.Value + 1, function()
        local cam = workspace.CurrentCamera
        cam.CFrame = CFrame.lookAt(cam.CFrame.Position, pos)
    end)
    task.wait(0.35)
end

local function autoLoop()
    local skip, fails = {}, 0
    while auto and alive do
        local loot = workspace:FindFirstChild("Loot")
        local best, bestDist, bestPos
        for _, c in ipairs(loot and loot:GetChildren() or {}) do
            local dist = tonumber(distance(c))
            local pos = posOf(c)
            if not skip[c] and pos and dist and dist <= GRAB_RANGE and (not bestDist or dist < bestDist)
                and visible(c, pos) then
                best, bestDist, bestPos = c, dist, pos
            end
        end
        if best and not grabbing then
            grabbing = true
            status.Text = "Auto: " .. best.Name
            aim(bestPos)
            if auto and alive and best.Parent == loot then
                local remotes = game:GetService("ReplicatedStorage").Remotes
                remotes.LootGrab:FireServer(best)
                task.wait(0.4)
                remotes.Hotbar:FireServer("Stash")
                task.wait(0.8)
                if best.Parent == loot then
                    skip[best] = true
                    fails = fails + 1
                    remotes.LootRelease:FireServer()
                else
                    fails = 0
                end
            end
            RunService:UnbindFromRenderStep("DetAim")
            grabbing = false
            if fails >= 3 then
                auto = false
                status.Text = "Auto berhenti: 3x gagal (tas penuh?)"
            end
        end
        task.wait(0.3)
    end
    autoBtn.Text = "AUTO AMBIL: OFF"
end

autoBtn.Activated:Connect(function()
    auto = not auto
    autoBtn.Text = auto and "AUTO AMBIL: ON" or "AUTO AMBIL: OFF"
    if auto then
        task.spawn(function()
            local ok, err = pcall(autoLoop)
            if not ok then
                auto, grabbing = false, false
                RunService:UnbindFromRenderStep("DetAim")
                autoBtn.Text = "AUTO AMBIL: OFF"
                status.Text = "Error: " .. tostring(err)
            end
        end)
    end
end)

-- rekam item yang muncul / diambil dari folder Loot
local function watchLoot(folder)
    if folder.Name ~= "Loot" then return end
    connect(folder.ChildAdded, function(c) log("LOOT", "muncul: " .. path(c)) end)
    connect(folder.ChildRemoved, function(c) log("LOOT", "hilang: " .. c.Name .. " " .. attributes(c)) end)
end
for _, c in ipairs(workspace:GetChildren()) do watchLoot(c) end
connect(workspace.ChildAdded, watchLoot)

-- ===== perekam =====
connect(PPS.PromptShown, function(p)
    log("PROMPT-MUNCUL", promptInfo(p))
    if recording then watchDoor(p) end
end)
connect(PPS.PromptButtonHoldBegan, function(p) log("MULAI-TAHAN", promptInfo(p)) if recording then watchDoor(p) end end)
connect(PPS.PromptButtonHoldEnded, function(p) log("LEPAS-TAHAN", p:GetFullName()) end)
connect(PPS.PromptTriggered, function(p)
    if recording then watchDoor(p) end
    log("PROMPT-BERHASIL", promptInfo(p))
    log("PROMPT-INDUK", path(p.Parent) .. " atribut=" .. attributes(p.Parent))
end)
connect(workspace.DescendantAdded, function(d)
    watchKey(d)
    watchRemote(d)
end)
connect(game:GetService("ReplicatedStorage").DescendantAdded, watchRemote)
connect(lp.CharacterAdded, watchCharacter)
connect(lp.AttributeChanged, function(a) log("PEMAIN", "atribut " .. a .. "=" .. short(lp:GetAttribute(a))) end)
local playerGui = lp:WaitForChild("PlayerGui")
connect(playerGui.DescendantAdded, watchGui)

for _, d in ipairs(game:GetService("ReplicatedStorage"):GetDescendants()) do watchRemote(d) end
for _, d in ipairs(workspace:GetDescendants()) do watchKey(d) watchRemote(d) end
for _, d in ipairs(playerGui:GetDescendants()) do pcall(watchGui, d) end
if lp.Character then task.spawn(watchCharacter, lp.Character) end

-- posisi kunci bergeser
task.spawn(function()
    while alive do
        for o, last in pairs(watched) do
            if recording and o.Parent then
                local p = posOf(o)
                if p and last ~= true and (p - last).Magnitude > 2 then
                    log("KUNCI", string.format("bergerak ke (%d, %d, %d) jarak=%s", p.X, p.Y, p.Z, tostring(distance(o))))
                    watched[o] = p
                end
            end
        end
        task.wait(0.5)
    end
end)

-- kiriman kamu ke server (kalau executor mendukung)
genv.DetRemote = function(method, remote, args)
    log("KAMU>SERVER", method .. " " .. remote:GetFullName() .. " " .. short(args))
end
if not genv.DetHooked and hookmetamethod and getnamecallmethod then
    local ok = pcall(function()
        local original
        original = hookmetamethod(game, "__namecall", function(self, ...)
            local method = getnamecallmethod()
            if genv.DetRemote and (method == "FireServer" or method == "InvokeServer") then
                task.defer(genv.DetRemote, method, self, {...})
            end
            return original(self, ...)
        end)
    end)
    genv.DetHooked = ok
end
if not genv.DetHooked then status.Text = "Siap (kiriman ke server tidak bisa direkam)" end
