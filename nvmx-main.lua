local VERSION = "tp-1.2"
-- Scan Helicopter Keys + teleport. Jalankan saat sudah di town.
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
frame.Size = UDim2.fromOffset(320, 372)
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

make("TextLabel", 8, 8, 270, 26, "Helicopter Keys " .. VERSION)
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
    list.Text = report()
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

-- ===== teleport ke kunci =====
local tpBtn = make("TextButton", 8, 248, 304, 36, "TELEPORT KE KUNCI")
local lastIndex = 0

tpBtn.Activated:Connect(function()
    local ok, err = pcall(function()
        local char = lp.Character
        assert(char, "karakter belum ada")
        local me = char:GetPivot().Position
        local keys = {}
        for obj in pairs(found) do
            local mine = obj:IsDescendantOf(char)
            if obj:IsDescendantOf(workspace) and not mine then
                local pos = obj:IsA("BasePart") and obj.Position or obj:GetPivot().Position
                keys[#keys + 1] = {obj = obj, pos = pos, dist = (pos - me).Magnitude}
            end
        end
        if #keys == 0 then
            status.Text = "Belum ada kunci, tekan SCAN dulu"
            return
        end
        -- urutan tetap, jadi tekan lagi untuk pindah ke kunci berikutnya
        table.sort(keys, function(a, b) if a.pos.X ~= b.pos.X then return a.pos.X < b.pos.X end return a.pos.Z < b.pos.Z end)
        lastIndex = lastIndex % #keys + 1
        local key = keys[lastIndex]
        pcall(function() lp:RequestStreamAroundAsync(key.pos, 5) end)
        local root = char:FindFirstChild("HumanoidRootPart")
        if root then root.AssemblyLinearVelocity = Vector3.zero end
        char:PivotTo(CFrame.new(key.pos + Vector3.new(0, 3, 0)))
        status.Text = string.format("Teleport ke kunci %d/%d", lastIndex, #keys)
    end)
    if not ok then status.Text = "Error: " .. tostring(err) end
end)

-- ===== AUTO: teleport terus, arahkan, ambil =====
local RunService = game:GetService("RunService")
local autoBtn = make("TextButton", 8, 332, 304, 32, "AUTO KUNCI: OFF")
local auto, target = false, nil

local function keyPos(obj)
    return obj:IsA("BasePart") and obj.Position or obj:GetPivot().Position
end

-- kunci terdekat di map yang tidak sedang dipegang pemain
local function nearestKey()
    local char = lp.Character
    if not char then return end
    local me = char:GetPivot().Position
    local best, bestDist
    for obj in pairs(found) do
        if obj:IsDescendantOf(workspace) then
            local held = false
            for _, pl in ipairs(Players:GetPlayers()) do
                if pl.Character and obj:IsDescendantOf(pl.Character) then held = true end
            end
            local dist = (keyPos(obj) - me).Magnitude
            if not held and (not bestDist or dist < bestDist) then best, bestDist = obj, dist end
        end
    end
    return best
end

local function stopAuto()
    auto, target = false, nil
    RunService:UnbindFromRenderStep("KeyAim")
    autoBtn.Text = "AUTO KUNCI: OFF"
end

local function autoLoop()
    local tries, lastGrab = 0, 0
    RunService:BindToRenderStep("KeyAim", Enum.RenderPriority.Camera.Value + 1, function()
        if target and target:IsDescendantOf(workspace) then
            local cam = workspace.CurrentCamera
            cam.CFrame = CFrame.lookAt(cam.CFrame.Position, keyPos(target))
        end
    end)
    while auto and gui.Parent do
        local key = nearestKey()
        if key ~= target then tries = 0 end
        target = key
        local char = lp.Character
        if key and char then
            local root = char:FindFirstChild("HumanoidRootPart")
            if root then root.AssemblyLinearVelocity = Vector3.zero end
            char:PivotTo(CFrame.new(keyPos(key) + Vector3.new(0, 3, 0)))
            local loot = workspace:FindFirstChild("Loot")
            if key.Parent == loot and os.clock() - lastGrab > 1.2 then
                lastGrab = os.clock()
                tries = tries + 1
                status.Text = "Ambil kunci, percobaan " .. tries
                local remotes = game:GetService("ReplicatedStorage").Remotes
                remotes.LootGrab:FireServer(key)
                task.wait(0.4)
                remotes.Hotbar:FireServer("Stash")
                task.wait(0.6)
                if key.Parent == loot then
                    remotes.LootRelease:FireServer()
                else
                    status.Text = "Kunci sudah tidak di map, cek tas"
                end
            elseif key.Parent ~= loot then
                status.Text = "Kunci bukan di folder Loot, hanya teleport"
            end
        else
            status.Text = "Menunggu kunci..."
        end
        task.wait(0.1)
    end
end

autoBtn.Activated:Connect(function()
    if auto then
        stopAuto()
        status.Text = "Auto dimatikan"
        return
    end
    auto = true
    autoBtn.Text = "AUTO KUNCI: ON"
    task.spawn(function()
        local ok, err = pcall(autoLoop)
        stopAuto()
        if not ok then status.Text = "Error: " .. tostring(err) end
    end)
end)

scanBtn.Activated:Connect(scan)
copyBtn.Activated:Connect(copy)
local function cleanup()
    stopAuto()
    conn:Disconnect()
    for obj in pairs(found) do
        local h = obj:FindFirstChild("KeyOutline")
        if h then h:Destroy() end
    end
    gui:Destroy()
end
closeBtn.Activated:Connect(cleanup)

-- ===== update dari GitHub =====
local URL = "https://raw.githubusercontent.com/mathwsst-png/nvm/refs/heads/main/nvmx-main.lua"
local updateBtn = make("TextButton", 8, 292, 304, 32, "UPDATE (" .. VERSION .. ")")

updateBtn.Activated:Connect(function()
    status.Text = "Mengambil versi terbaru..."
    local ok, err = pcall(function()
        local source = game:HttpGet(URL .. "?t=" .. os.time())
        local fn = assert(loadstring(source))
        cleanup()
        task.spawn(fn)
    end)
    if not ok then status.Text = "Update gagal: " .. tostring(err) end
end)

scan()
