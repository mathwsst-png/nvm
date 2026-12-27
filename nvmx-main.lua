local VERSION = "jalan-1.0"
-- Scan Helicopter Keys + jalan ke kunci. Jalankan saat sudah di town.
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
frame.Size = UDim2.fromOffset(320, 332)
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

local diag = {}
local function report()
    local head = #results == 0 and "[HeliKey] Belum ketemu" or results[#results]
    return head .. "\n=== LOG JALAN (" .. VERSION .. ") ===\n" .. table.concat(diag, "\n")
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
    found[obj] = os.clock() -- waktu pertama terlihat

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

-- ===== pilih kunci: hanya yang sendirian =====
local STACK_RADIUS = 10 -- kunci lain dalam jarak ini (stud) = tumpukan, dilewati

local function keyPos(obj)
    return obj:IsA("BasePart") and obj.Position or obj:GetPivot().Position
end

-- daftar kunci sendirian, yang terbaru paling depan (seri: yang terdekat)
local function loneKeys()
    local char = lp.Character
    if not char then return {}, 0 end
    local me = char:GetPivot().Position
    local all = {}
    for obj, seen in pairs(found) do
        if obj:IsDescendantOf(workspace) then
            local held = false
            for _, pl in ipairs(Players:GetPlayers()) do
                if pl.Character and obj:IsDescendantOf(pl.Character) then held = true end
            end
            if not held then
                local pos = keyPos(obj)
                all[#all + 1] = {obj = obj, pos = pos, seen = seen, dist = (pos - me).Magnitude}
            end
        end
    end
    local lone = {}
    for _, a in ipairs(all) do
        local stacked = false
        for _, b in ipairs(all) do
            if a ~= b and (a.pos - b.pos).Magnitude <= STACK_RADIUS then stacked = true break end
        end
        if not stacked then lone[#lone + 1] = a end
    end
    table.sort(lone, function(a, b)
        local x, y = math.floor(a.seen / 3), math.floor(b.seen / 3)
        if x ~= y then return x > y end
        return a.dist < b.dist
    end)
    return lone, #all - #lone
end

-- ===== posisi di depan kunci (sisi kotak yang terbuka) =====
local STAND_DIST = 4 -- jarak berdiri dari kunci (stud)

-- daftar arah mendatar, yang paling lapang paling depan
local function openSides(obj)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local ignore = {obj}
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl.Character then ignore[#ignore + 1] = pl.Character end
    end
    params.FilterDescendantsInstances = ignore
    local from = keyPos(obj) + Vector3.new(0, 0.3, 0)
    local rays = {}
    for i = 1, 16 do
        local angle = math.rad((i - 1) * 22.5)
        local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
        local hit = workspace:Raycast(from, dir * 10, params)
        rays[i] = {dir = dir, dist = hit and (hit.Position - from).Magnitude or 10}
    end
    for i, r in ipairs(rays) do
        -- tetangga ikut dihitung supaya terpilih tengah bukaan, bukan celah sempit
        r.score = r.dist + rays[(i - 2) % 16 + 1].dist + rays[i % 16 + 1].dist
    end
    table.sort(rays, function(a, b) return a.score > b.score end)
    return rays
end

local function frontCFrame(obj, side)
    local pos = keyPos(obj)
    local stand = math.clamp(side.dist - 1, 1.5, STAND_DIST)
    local at = pos + side.dir * stand + Vector3.new(0, 1.5, 0)
    return CFrame.lookAt(at, Vector3.new(pos.X, at.Y, pos.Z))
end

-- ===== jalan ke kunci =====
local PathfindingService = game:GetService("PathfindingService")
local walkBtn = make("TextButton", 8, 248, 304, 36, "JALAN KE KUNCI")
local walking = 0 -- nomor perjalanan aktif, 0 = diam

local function wlog(msg)
    diag[#diag + 1] = msg
    if #diag > 100 then table.remove(diag, 1) end
    status.Text = msg
    print("[KunciLog] " .. msg)
end

local function humanoidRoot()
    local char = lp.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if hum and root and hum.Health > 0 then return hum, root end
end

local function stopWalk()
    walking = 0
    walkBtn.Text = "JALAN KE KUNCI"
    local hum, root = humanoidRoot()
    if hum then hum:MoveTo(root.Position) end
end

-- titik lantai di depan bukaan kotak
local function goalFor(key)
    local at = frontCFrame(key, openSides(key)[1]).Position
    local hit = workspace:Raycast(at, Vector3.new(0, -20, 0))
    return hit and hit.Position + Vector3.new(0, 2, 0) or at
end

local function walk(id, key)
    local hum, root = humanoidRoot()
    assert(hum, "karakter belum siap")
    pcall(function() lp:RequestStreamAroundAsync(keyPos(key), 5) end)
    for attempt = 1, 8 do
        if walking ~= id then return end
        local goal = goalFor(key)
        local path = PathfindingService:CreatePath({AgentRadius = 2, AgentHeight = 5, AgentCanJump = true})
        local ok = pcall(function() path:ComputeAsync(root.Position, goal) end)
        if not ok or path.Status ~= Enum.PathStatus.Success then
            wlog("Rute tidak ketemu (pintu tertutup / area terkunci?), jarak " .. math.floor((goal - root.Position).Magnitude))
            return
        end
        wlog("Jalan, percobaan rute " .. attempt)
        local stuck = false
        for _, point in ipairs(path:GetWaypoints()) do
            if walking ~= id then return end
            if point.Action == Enum.PathWaypointAction.Jump then hum.Jump = true end
            hum:MoveTo(point.Position)
            local started = os.clock()
            while walking == id do
                local flat = (point.Position - root.Position) * Vector3.new(1, 0, 1)
                if flat.Magnitude < 3 then break end
                if os.clock() - started > 3 then stuck = true break end
                task.wait(0.1)
            end
            if stuck then break end
        end
        if walking ~= id then return end
        if not key:IsDescendantOf(workspace) then
            wlog("Kunci sudah tidak ada")
            return
        end
        if not stuck and (root.Position - keyPos(key)).Magnitude <= 10 then
            local cam = workspace.CurrentCamera
            cam.CFrame = CFrame.lookAt(cam.CFrame.Position, keyPos(key))
            wlog("Sampai, tekan E untuk ambil")
            return
        end
        wlog("Tersangkut / belum sampai, hitung rute lagi")
        hum.Jump = true
        task.wait(0.5)
    end
    wlog("Menyerah setelah 8 rute")
end

walkBtn.Activated:Connect(function()
    if walking ~= 0 then
        stopWalk()
        status.Text = "Dihentikan"
        return
    end
    local lone, stacked = loneKeys()
    if not lone[1] then
        status.Text = "Tidak ada kunci sendirian (tumpukan: " .. stacked .. ")"
        return
    end
    local id = os.clock()
    walking = id
    walkBtn.Text = "BERHENTI"
    task.spawn(function()
        local ok, err = pcall(walk, id, lone[1].obj)
        if not ok then wlog("Error: " .. tostring(err)) end
        if walking == id then
            walking = 0
            walkBtn.Text = "JALAN KE KUNCI"
        end
    end)
end)

scanBtn.Activated:Connect(scan)
copyBtn.Activated:Connect(copy)
local function cleanup()
    stopWalk()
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
