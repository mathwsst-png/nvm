local VERSION = "tp-1.6"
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

local diag = {}
local function report()
    local head = #results == 0 and "[HeliKey] Belum ketemu" or results[#results]
    return head .. "\n=== LOG AMBIL (" .. VERSION .. ") ===\n" .. table.concat(diag, "\n")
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

-- ===== teleport ke kunci =====
local tpBtn = make("TextButton", 8, 248, 304, 36, "TELEPORT KE KUNCI")
local lastIndex = 0

tpBtn.Activated:Connect(function()
    local ok, err = pcall(function()
        local char = lp.Character
        assert(char, "karakter belum ada")
        local keys, stacked = loneKeys()
        if #keys == 0 then
            status.Text = "Tidak ada kunci sendirian (tumpukan: " .. stacked .. ")"
            return
        end
        lastIndex = lastIndex % #keys + 1
        local key = keys[lastIndex]
        pcall(function() lp:RequestStreamAroundAsync(key.pos, 5) end)
        local root = char:FindFirstChild("HumanoidRootPart")
        if root then root.AssemblyLinearVelocity = Vector3.zero end
        char:PivotTo(frontCFrame(key.obj, openSides(key.obj)[1]))
        status.Text = string.format("Teleport ke kunci %d/%d", lastIndex, #keys)
    end)
    if not ok then status.Text = "Error: " .. tostring(err) end
end)

-- ===== AUTO: teleport terus, arahkan, ambil =====
local RunService = game:GetService("RunService")
local autoBtn = make("TextButton", 8, 332, 304, 32, "AUTO KUNCI: OFF")
local auto, target = false, nil

local function stopAuto()
    auto, target = false, nil
    RunService:UnbindFromRenderStep("KeyAim")
    autoBtn.Text = "AUTO KUNCI: OFF"
end

local function dlog(msg)
    diag[#diag + 1] = string.format("%.1f %s", os.clock() % 1000, msg)
    if #diag > 200 then table.remove(diag, 1) end
    list.Text = table.concat(diag, "\n", math.max(1, #diag - 7))
    print("[KunciLog] " .. msg)
end

-- keadaan saat ini: jarak, halangan pandangan, atribut kunci, isi tas
local function state(key)
    local char = lp.Character
    if not char then return "tidak ada karakter" end
    local pos = keyPos(key)
    local cam = workspace.CurrentCamera
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {char}
    local hit = workspace:Raycast(cam.CFrame.Position, pos - cam.CFrame.Position, params)
    local block = "tidak ada"
    if hit and not hit.Instance:IsDescendantOf(key) then block = hit.Instance:GetFullName() end
    local attrs = {}
    for k, v in pairs(key:GetAttributes()) do
        if k ~= "Rooms" then attrs[#attrs + 1] = k .. "=" .. tostring(v) end
    end
    local tools = {}
    local bp = lp:FindFirstChildOfClass("Backpack")
    for _, t in ipairs(bp and bp:GetChildren() or {}) do tools[#tools + 1] = t.Name end
    return string.format("jarak=%.1f halangan=%s atribut={%s} induk=%s bawa=%s tas={%s}",
        (char:GetPivot().Position - pos).Magnitude, block, table.concat(attrs, ","),
        key.Parent and key.Parent.Name or "HILANG", tostring(lp:GetAttribute("CarryWeight")), table.concat(tools, ","))
end

local function autoLoop()
    RunService:BindToRenderStep("KeyAim", Enum.RenderPriority.Camera.Value + 1, function()
        if target and target:IsDescendantOf(workspace) then
            local cam = workspace.CurrentCamera
            cam.CFrame = CFrame.lookAt(cam.CFrame.Position, keyPos(target))
        end
    end)

    local origin, sides
    local lastCF, drift = nil, 0
    local conns = {}
    pcall(function()
        local notify = game:GetService("ReplicatedStorage").Remotes.Notify
        conns[#conns + 1] = notify.OnClientEvent:Connect(function(a, b)
            dlog("PESAN SERVER: " .. tostring(a) .. " | " .. tostring(b))
        end)
    end)
    local tries, nextGrab, grabbing = 0, 0, false

    local function hold(cf)
        local char = lp.Character
        if not char then return end
        local root = char:FindFirstChild("HumanoidRootPart")
        if root then
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
        char:PivotTo(cf)
    end

    local function goBack()
        if origin then hold(origin) end
        origin = nil
    end

    local ok, err = pcall(function()
        while auto and gui.Parent do
            local loot = workspace:FindFirstChild("Loot")
            if target and target.Parent ~= loot then
                -- kunci sudah tidak di map: tunggu sebentar, baru pulang ke posisi awal
                target = nil
                task.wait(0.8)
                goBack()
                status.Text = "Kunci terambil, kembali ke posisi awal"
                task.wait(1.5)
            elseif not target then
                local lone = loneKeys()
                local key = lone[1] and lone[1].obj
                local char = lp.Character
                if key and key.Parent == loot and char then
                    target = key
                    origin = char:GetPivot()
                    sides = openSides(key)
                    tries, nextGrab = 0, os.clock() + 1
                else
                    status.Text = "Menunggu kunci yang sendirian..."
                    task.wait(0.3)
                end
            else
                -- tetap di depan kunci yang sama sampai terambil
                if lastCF and lp.Character then
                    drift = math.max(drift, (lp.Character:GetPivot().Position - lastCF.Position).Magnitude)
                end
                lastCF = frontCFrame(target, sides[math.floor(tries / 6) % 4 + 1])
                hold(lastCF)
                if not grabbing and os.clock() >= nextGrab then
                    grabbing = true
                    tries = tries + 1
                    status.Text = "Ambil kunci, percobaan " .. tries
                    local key, try = target, tries
                    -- ganjil: kirim perintah langsung, genap: tekan E seperti manual
                    local method = try % 2 == 1 and "perintah" or "tombol E"
                    task.spawn(function()
                        local ok, err = pcall(function()
                            dlog("#" .. try .. " " .. method .. " | geser=" .. string.format("%.1f", drift) .. " | " .. state(key))
                            drift = 0
                            local remotes = game:GetService("ReplicatedStorage").Remotes
                            if method == "perintah" then
                                remotes.LootGrab:FireServer(key)
                                task.wait(0.4)
                                remotes.Hotbar:FireServer("Stash")
                            else
                                local input = game:GetService("VirtualInputManager")
                                input:SendKeyEvent(true, Enum.KeyCode.E, false, game)
                                task.wait(0.1)
                                input:SendKeyEvent(false, Enum.KeyCode.E, false, game)
                            end
                            task.wait(1)
                            dlog("#" .. try .. " hasil | " .. state(key))
                            if key.Parent == loot then remotes.LootRelease:FireServer() end
                        end)
                        if not ok then dlog("#" .. try .. " ERROR: " .. tostring(err)) end
                        nextGrab = os.clock() + 0.6
                        grabbing = false
                    end)
                end
                RunService.Heartbeat:Wait()
            end
        end
    end)
    target, lastCF = nil, nil
    goBack() -- dimatikan di tengah jalan: tetap pulang
    for _, c in ipairs(conns) do c:Disconnect() end
    if not ok then error(err) end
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
