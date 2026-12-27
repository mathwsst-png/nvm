local VERSION = "polisi-1.0"
local URL = "https://raw.githubusercontent.com/mathwsst-png/nvm/refs/heads/main/nvmx-main.lua"

-- Merekam: gerakanmu, NPC/polisi, pintu, dan pesan game. Plus scan dan buka pintu.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local PPS = game:GetService("ProximityPromptService")
local RS = game:GetService("ReplicatedStorage")
local lp = Players.LocalPlayer
local genv = (getgenv and getgenv()) or _G
if genv.DetStop then pcall(genv.DetStop) end

local alive, recording, start = true, false, 0
local conns, lines, counts, npcs, seenDoors = {}, {}, {}, {}, {}
local box, status

local function connect(signal, fn)
    local c = signal:Connect(function(...)
        if alive then pcall(fn, ...) end
    end)
    conns[#conns + 1] = c
end

local function log(kind, msg, limitKey)
    if not recording then return end
    if limitKey then
        counts[limitKey] = (counts[limitKey] or 0) + 1
        if counts[limitKey] > 25 then return end
    end
    lines[#lines + 1] = string.format("%.1f [%s] %s", os.clock() - start, kind, msg)
    if #lines > 2000 then table.remove(lines, 1) end
    box.Text = table.concat(lines, "\n", math.max(1, #lines - 8))
    status.Text = "MEREKAM | " .. #lines .. " baris"
end

local function short(v, depth)
    if typeof(v) == "Instance" then return v:GetFullName() end
    if type(v) == "table" then
        if (depth or 0) > 1 then return "{...}" end
        local t = {}
        for k, x in pairs(v) do
            if #t >= 8 then t[#t + 1] = "..." break end
            t[#t + 1] = tostring(k) .. "=" .. short(x, (depth or 0) + 1)
        end
        return "{" .. table.concat(t, ", ") .. "}"
    end
    return tostring(v)
end

local function myRoot()
    local c = lp.Character
    return c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
end

local function distTo(pos)
    local root = myRoot()
    return root and math.floor((pos - root.Position).Magnitude) or -1
end

local function xyz(p) return string.format("(%d,%d,%d)", p.X, p.Y, p.Z) end

local function station()
    local town = workspace:FindFirstChild("Town")
    return town and town:FindFirstChild("PoliceStation")
end

local function inStation(pos)
    local st = station()
    if not st then return false end
    local cf, size = st:GetBoundingBox()
    local r = cf:PointToObjectSpace(pos)
    return math.abs(r.X) <= size.X / 2 and math.abs(r.Z) <= size.Z / 2
end

-- ===== NPC / polisi =====
local function addNpc(hum)
    local model = hum.Parent
    if not model or not model:IsA("Model") or npcs[model] or Players:GetPlayerFromCharacter(model) then return end
    local n = {hum = hum}
    npcs[model] = n
    local function changed(obj)
        connect(obj.AttributeChanged, function(a)
            local v = short(obj:GetAttribute(a))
            log("NPC-STATUS", model.Name .. " " .. a .. "=" .. v, model:GetFullName() .. a)
        end)
    end
    changed(model)
    changed(hum)
    connect(model.ChildAdded, function(c)
        if c:IsA("Tool") then log("NPC-SENJATA", model.Name .. " pegang " .. c.Name) end
    end)
end

local function npcSnapshot()
    for model, n in pairs(npcs) do
        local root = model:FindFirstChild("HumanoidRootPart")
        if root and model.Parent and distTo(root.Position) <= 250 then
            log("NPC", string.format("%s %s jarak=%d diPolice=%s hp=%d atribut=%s", model.Name, xyz(root.Position),
                distTo(root.Position), tostring(inStation(root.Position)), n.hum.Health, short(model:GetAttributes())))
            n.last, n.inside = root.Position, inStation(root.Position)
        end
    end
end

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
frame.Size = UDim2.fromOffset(300, 340)
frame.Position = UDim2.new(1, -310, 0, 60)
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

make("TextLabel", 8, 8, 248, 26, "Perekam " .. VERSION)
local closeBtn = make("TextButton", 264, 8, 28, 26, "X")
local recBtn = make("TextButton", 8, 40, 284, 36, "MULAI REKAM")
local doorBtn = make("TextButton", 8, 80, 140, 32, "SCAN PINTU")
local openBtn = make("TextButton", 152, 80, 140, 32, "BUKA TERDEKAT")
local copyBtn = make("TextButton", 8, 116, 92, 28, "SALIN")
local clearBtn = make("TextButton", 104, 116, 92, 28, "HAPUS")
local updateBtn = make("TextButton", 200, 116, 92, 28, "UPDATE")
status = make("TextLabel", 8, 148, 284, 22, "Siap")
box = make("TextLabel", 8, 174, 284, 158, "")
box.TextSize = 13
box.TextWrapped = true
box.ClipsDescendants = true
box.TextXAlignment = Enum.TextXAlignment.Left
box.TextYAlignment = Enum.TextYAlignment.Bottom
local marks = Instance.new("Folder")
marks.Parent = gui

local function stop()
    alive, recording = false, false
    genv.DetRemote = nil
    for _, c in ipairs(conns) do c:Disconnect() end
    gui:Destroy()
end
genv.DetStop = stop
closeBtn.Activated:Connect(stop)

recBtn.Activated:Connect(function()
    if recording then
        npcSnapshot()
        recording = false
        recBtn.Text = "MULAI REKAM"
        status.Text = "Berhenti | " .. #lines .. " baris"
    else
        recording, start, counts = true, os.clock(), {}
        recBtn.Text = "BERHENTI REKAM"
        log("MULAI", "police=" .. tostring(station() and xyz(station():GetPivot().Position)))
        npcSnapshot()
    end
end)
copyBtn.Activated:Connect(function()
    local ok = pcall(function() (setclipboard or toclipboard)("Perekam " .. VERSION .. "\n" .. table.concat(lines, "\n")) end)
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
        local fn = assert(loadstring(game:HttpGet(URL .. "?t=" .. os.time())))
        stop()
        task.spawn(fn)
    end)
    if not ok then status.Text = "Update gagal: " .. tostring(err) end
end)

-- ===== pintu =====
local function doors()
    local root = myRoot()
    local list = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("BasePart") and d:GetAttribute("Locked") ~= nil then
            list[#list + 1] = {door = d, dist = root and (d.Position - root.Position).Magnitude or 0}
        end
    end
    table.sort(list, function(a, b) return a.dist < b.dist end)
    return list
end

local function watchDoor(d)
    if seenDoors[d] or not d:IsA("BasePart") or d:GetAttribute("Locked") == nil then return end
    seenDoors[d] = true
    for _, a in ipairs({"Locked", "Open"}) do
        connect(d:GetAttributeChangedSignal(a), function()
            if distTo(d.Position) <= 150 then
                log("PINTU", xyz(d.Position) .. " " .. a .. "=" .. tostring(d:GetAttribute(a)) .. " jarak=" .. distTo(d.Position))
            end
        end)
    end
end

doorBtn.Activated:Connect(function()
    marks:ClearAllChildren()
    local list, locked = doors(), 0
    for i, t in ipairs(list) do
        local isLocked = t.door:GetAttribute("Locked")
        if isLocked then locked = locked + 1 end
        if i <= 30 then
            local h = Instance.new("Highlight")
            h.Adornee = t.door
            h.FillTransparency = 0.6
            h.FillColor = isLocked and Color3.fromRGB(255, 40, 40) or Color3.fromRGB(40, 255, 80)
            h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            h.Parent = marks
        end
    end
    status.Text = "Pintu: " .. #list .. " | terkunci: " .. locked
end)

local opening = false
openBtn.Activated:Connect(function()
    if opening then return end
    local root = myRoot()
    if not root then return end
    local best, bestDist
    for _, t in ipairs(doors()) do
        for _, d in ipairs(t.door:GetDescendants()) do
            if d:IsA("ProximityPrompt") and d.Enabled and d.Parent:IsA("BasePart")
                and (d.ActionText == "Open" or d.ActionText == "Pick Lock" or d.ActionText == "Unlock") then
                local dist = (d.Parent.Position - root.Position).Magnitude
                if dist <= d.MaxActivationDistance and (not bestDist or dist < bestDist) then
                    best, bestDist = d, dist
                end
            end
        end
    end
    if not best then
        status.Text = "Tidak ada pintu dalam jangkauan (picklock dipegang?)"
        return
    end
    opening = true
    status.Text = best.ActionText .. "..."
    pcall(function()
        best:InputHoldBegin()
        task.wait(best.HoldDuration + 0.3)
        best:InputHoldEnd()
    end)
    opening = false
end)

-- ===== perekam gerakan dan game =====
local function inputName(i)
    if i.UserInputType == Enum.UserInputType.Keyboard then return i.KeyCode.Name end
    if i.UserInputType == Enum.UserInputType.MouseButton1 then return "klik kiri" end
    if i.UserInputType == Enum.UserInputType.Touch then return "sentuh" end
end
connect(UIS.InputBegan, function(i)
    local n = inputName(i)
    if not n then return end
    local char = lp.Character
    local tool = char and char:FindFirstChildOfClass("Tool")
    local cam = workspace.CurrentCamera
    local extra = ""
    if n == "klik kiri" or n == "sentuh" then
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {char}
        local hit = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 30, params)
        if hit then
            extra = " arah=" .. hit.Instance:GetFullName() .. " jarak=" .. distTo(hit.Position) .. " bahan=" .. hit.Material.Name
        end
    end
    log("TEKAN", n .. " alat=" .. (tool and tool.Name or "-") .. extra)
end)
connect(UIS.InputEnded, function(i)
    local n = inputName(i)
    if n == "LeftShift" or n == "C" then log("LEPAS", n) end
end)
connect(PPS.PromptTriggered, function(p)
    log("PROMPT", p.ActionText .. " " .. p.ObjectText .. " | " .. p.Parent:GetFullName())
end)

local function watchRemote(r)
    if r:IsA("RemoteEvent") then
        connect(r.OnClientEvent, function(...)
            log("SERVER", r.Name .. " " .. short({...}), "srv" .. r.Name)
        end)
    end
end
for _, d in ipairs(RS:GetDescendants()) do watchRemote(d) end
connect(RS.DescendantAdded, watchRemote)

local function watchSound(d)
    if d:IsA("Sound") then
        connect(d.Played, function()
            local p = d.Parent
            if p and p:IsA("BasePart") and distTo(p.Position) <= 60 then
                log("SUARA", d.Name .. " di " .. p:GetFullName(), "snd" .. d.Name)
            end
        end)
    end
end
local function watchAll(d)
    if d:IsA("Humanoid") then addNpc(d) end
    watchDoor(d)
    watchSound(d)
end
for _, d in ipairs(workspace:GetDescendants()) do pcall(watchAll, d) end
connect(workspace.DescendantAdded, function(d)
    task.wait(0.5)
    watchAll(d)
end)

local function watchSelf(obj, label)
    connect(obj.AttributeChanged, function(a)
        log(label, a .. "=" .. short(obj:GetAttribute(a)), label .. a)
    end)
end
watchSelf(lp, "PEMAIN")
if lp.Character then watchSelf(lp.Character, "KARAKTER") end
connect(lp.CharacterAdded, function(c) watchSelf(c, "KARAKTER") end)

-- posisimu tiap 1 detik, polisi keluar/masuk dan bergerak
task.spawn(function()
    local tick = 0
    while alive do
        task.wait(1)
        tick = tick + 1
        pcall(function()
            if not recording then return end
            local root, hum = myRoot()
            if root and hum then
                local speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
                if speed > 1 then
                    log("GERAK", string.format("%s laju=%.0f diPolice=%s", xyz(root.Position), speed, tostring(inStation(root.Position))))
                end
            end
            for model, n in pairs(npcs) do
                local r = model:FindFirstChild("HumanoidRootPart")
                if r and model.Parent and distTo(r.Position) <= 250 then
                    local inside = inStation(r.Position)
                    if n.inside ~= nil and inside ~= n.inside then
                        log("NPC-" .. (inside and "MASUK" or "KELUAR"), model.Name .. " " .. xyz(r.Position) .. " jarakKamu=" .. distTo(r.Position))
                    end
                    n.inside = inside
                    if tick % 3 == 0 and n.last and (r.Position - n.last).Magnitude > 6 then
                        log("NPC-GERAK", model.Name .. " " .. xyz(r.Position) .. " laju=" .. math.floor(n.hum.WalkSpeed) .. " jarakKamu=" .. distTo(r.Position), "gerak" .. model:GetFullName())
                        n.last = r.Position
                    end
                    n.last = n.last or r.Position
                end
            end
        end)
    end
end)

-- kiriman ke server (kalau executor mendukung)
genv.DetRemote = function(method, remote, args)
    log("KIRIM", remote.Name .. " " .. short(args), "out" .. remote.Name)
end
if not genv.DetHooked and hookmetamethod and getnamecallmethod then
    genv.DetHooked = pcall(function()
        local original
        original = hookmetamethod(game, "__namecall", function(self, ...)
            local method = getnamecallmethod()
            if genv.DetRemote and (method == "FireServer" or method == "InvokeServer") then
                task.defer(genv.DetRemote, method, self, {...})
            end
            return original(self, ...)
        end)
    end)
end
