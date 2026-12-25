-- Uji: tandai AWAL, rekam pukulan, lalu jalan AWAL -> titik pukul -> pukul
local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local lp = Players.LocalPlayer
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local hit -- data pukulan yang direkam
local recording, conns = false, {}

local points, markers = {}, {}
local runId = 0

local parent
pcall(function() parent = gethui() end)
parent = parent or lp:WaitForChild("PlayerGui")
local old = parent:FindFirstChild("JalanPosisiGui")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "JalanPosisiGui"
gui.ResetOnSpawn = false
gui.Parent = parent

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(220, 264)
frame.Position = UDim2.new(0, 10, 0, 60)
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

make("TextLabel", 8, 8, 172, 26, "Jalan + Pukul (uji)")
local closeBtn = make("TextButton", 184, 8, 28, 26, "X")
local setABtn = make("TextButton", 8, 40, 204, 32, "TANDAI AWAL")
local setBBtn = make("TextButton", 8, 76, 204, 32, "REKAM PUKUL (POSISI 2)")
local goBtn = make("TextButton", 8, 112, 204, 32, "JALAN + PUKUL")
local stopBtn = make("TextButton", 8, 148, 204, 32, "STOP")
local countBox = make("TextBox", 8, 184, 204, 30, "1")
countBox.PlaceholderText = "Jumlah pukul"
countBox.ClearTextOnFocus = false
local status = make("TextLabel", 8, 220, 204, 36, "Tandai posisi awal dulu")
status.TextWrapped = true

local function getChar()
    local char = lp.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if hum and root and hum.Health > 0 then return hum, root end
end

local function flatDist(a, b)
    return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function setPoint(key, label, color)
    local _, root = getChar()
    if not root then status.Text = "Karakter belum siap" return end
    points[key] = root.Position
    if markers[key] then markers[key]:Destroy() end

    local p = Instance.new("Part")
    p.Name = "Marker_" .. key
    p.Anchored = true
    p.CanCollide = false
    p.CanQuery = false
    p.CanTouch = false
    p.Material = Enum.Material.Neon
    p.Color = color
    p.Transparency = 0.3
    p.Size = Vector3.new(2, 0.4, 2)
    p.Position = root.Position - Vector3.new(0, 2.8, 0)
    p.Parent = workspace
    markers[key] = p

    local tag = Instance.new("BillboardGui")
    tag.Size = UDim2.fromOffset(90, 22)
    tag.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
    tag.AlwaysOnTop = true
    tag.Parent = p
    local t = Instance.new("TextLabel")
    t.Size = UDim2.fromScale(1, 1)
    t.BackgroundTransparency = 1
    t.TextColor3 = color
    t.TextStrokeTransparency = 0
    t.TextSize = 18
    t.Text = label
    t.Parent = tag

    status.Text = string.format("%s: (%d, %d, %d)", label, root.Position.X, root.Position.Y, root.Position.Z)
end

-- jalan ke satu titik; return true kalau sampai
local function walkTo(target, id)
    local hum, root = getChar()
    if not hum then return false end

    local path = PathfindingService:CreatePath({AgentRadius = 2, AgentHeight = 5, AgentCanJump = true})
    local ok = pcall(function() path:ComputeAsync(root.Position, target) end)
    local waypoints
    if ok and path.Status == Enum.PathStatus.Success then
        waypoints = path:GetWaypoints()
    else
        waypoints = {{Position = target}} -- jalur tidak ketemu, jalan lurus
    end

    for _, wp in ipairs(waypoints) do
        local started, lastJump = os.clock(), os.clock()
        local tol = (wp == waypoints[#waypoints]) and 1.5 or 3
        while flatDist(root.Position, wp.Position) > tol do
            if id ~= runId or hum.Health <= 0 or not root.Parent then return false end
            if wp.Action == Enum.PathWaypointAction.Jump then hum.Jump = true end
            hum:MoveTo(wp.Position)
            if os.clock() - lastJump > 2 then
                hum.Jump = true -- coba lompat kalau tersangkut
                lastJump = os.clock()
            end
            if os.clock() - started > 8 then return false end
            task.wait(0.1)
        end
    end
    return flatDist(root.Position, target) <= 5
end

-- ===== rekam pukulan =====
local IGNORE = {W=true, A=true, S=true, D=true, Space=true, LeftShift=true, Up=true, Down=true, Left=true, Right=true}
local began = {}

local function insideFrame(pos)
    local p, s = frame.AbsolutePosition, frame.AbsoluteSize
    return pos.X >= p.X and pos.X <= p.X + s.X and pos.Y >= p.Y and pos.Y <= p.Y + s.Y
end

local function saveHit(data)
    local _, root = getChar()
    if not root then return end
    recording = false
    local tool = lp.Character:FindFirstChildOfClass("Tool")
    data.look = root.CFrame.LookVector
    data.cam = workspace.CurrentCamera.CFrame
    data.tool = tool and tool.Name
    hit = data
    setPoint("B", "PUKUL", Color3.fromRGB(255, 80, 80))

    -- titik kuning = benda di depan karakter (mis. tembok)
    if markers.T then markers.T:Destroy() markers.T = nil end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {lp.Character, markers.B}
    local res = workspace:Raycast(root.Position, data.look * 12, params)
    if res then
        local p = Instance.new("Part")
        p.Shape = Enum.PartType.Ball
        p.Size = Vector3.new(0.8, 0.8, 0.8)
        p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
        p.Material = Enum.Material.Neon
        p.Color = Color3.fromRGB(255, 255, 0)
        p.Position = res.Position
        p.Parent = workspace
        markers.T = p
    end
    status.Text = "Pukulan terekam" .. (res and (": " .. res.Instance.Name) or "")
end

conns[1] = UIS.InputBegan:Connect(function(input, processed)
    if not recording then return end
    local t = input.UserInputType
    if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
        began[input] = {pos = input.Position, time = os.clock()}
    elseif t == Enum.UserInputType.Keyboard and not processed and not IGNORE[input.KeyCode.Name] then
        saveHit({kind = "key", key = input.KeyCode})
    end
end)

-- hanya ketukan singkat yang direkam (geser kamera / joystick diabaikan)
conns[2] = UIS.InputEnded:Connect(function(input)
    local b = began[input]
    began[input] = nil
    if not (recording and b) then return end
    if insideFrame(b.pos) or os.clock() - b.time > 0.4 or (input.Position - b.pos).Magnitude > 12 then return end
    local kind = input.UserInputType == Enum.UserInputType.Touch and "touch" or "mouse"
    saveHit({kind = kind, pos = b.pos})
end)

local function press(data)
    local ok = pcall(function()
        local vim = game:GetService("VirtualInputManager")
        if data.kind == "key" then
            vim:SendKeyEvent(true, data.key, false, game)
            task.wait(0.05)
            vim:SendKeyEvent(false, data.key, false, game)
        else
            local p = data.pos + GuiService:GetGuiInset()
            if data.kind == "touch" then
                vim:SendTouchEvent(7, 0, p.X, p.Y)
                task.wait(0.05)
                vim:SendTouchEvent(7, 2, p.X, p.Y)
            else
                vim:SendMouseButtonEvent(p.X, p.Y, 0, true, game, 0)
                task.wait(0.05)
                vim:SendMouseButtonEvent(p.X, p.Y, 0, false, game, 0)
            end
        end
    end)
    if not ok then
        local tool = lp.Character and lp.Character:FindFirstChildOfClass("Tool")
        if tool then tool:Activate() ok = true end
    end
    return ok
end

local function doHit(id)
    local hum, root = getChar()
    if not hum then return false end
    if hit.tool then
        local tool = lp.Backpack:FindFirstChild(hit.tool)
        if tool then hum:EquipTool(tool) task.wait(0.3) end
    end

    local cam = workspace.CurrentCamera
    local oldType, oldRotate = cam.CameraType, hum.AutoRotate
    hum.AutoRotate = false
    cam.CameraType = Enum.CameraType.Scriptable
    local ok, result = pcall(function()
        local n = math.clamp(math.floor(tonumber(countBox.Text) or 1), 1, 50)
        for _ = 1, n do
            if id ~= runId then return false end
            local flat = Vector3.new(hit.look.X, 0, hit.look.Z)
            root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
            cam.CFrame = hit.cam
            task.wait(0.15)
            if not press(hit) then return false end
            task.wait(0.6)
        end
        return true
    end)
    cam.CameraType = oldType
    hum.AutoRotate = oldRotate
    return ok and result
end

local function stop()
    recording = false
    runId = runId + 1
    local hum, root = getChar()
    if hum then hum:MoveTo(root.Position) end
end

setABtn.Activated:Connect(function() setPoint("A", "AWAL", Color3.fromRGB(0, 255, 0)) end)
setBBtn.Activated:Connect(function()
    stop()
    status.Text = "Pukul sekarang (1x ketuk/klik)..."
    task.wait(0.2)
    recording = true
end)

goBtn.Activated:Connect(function()
    if not (points.A and hit) then status.Text = "Tandai AWAL dan REKAM PUKUL dulu" return end
    stop()
    local id = runId
    local _, root = getChar()
    if not root then status.Text = "Karakter belum siap" return end

    if flatDist(root.Position, points.A) > 5 then
        status.Text = "Menuju AWAL..."
        if not walkTo(points.A, id) then
            if id == runId then status.Text = "Gagal ke AWAL" end
            return
        end
    end

    status.Text = "Menuju titik pukul..."
    local arrived = walkTo(points.B, id)
    if id ~= runId then return end
    if not arrived then status.Text = "Gagal / tersangkut" return end
    status.Text = "Memukul..."
    local done = doHit(id)
    if id == runId then status.Text = done and "Selesai pukul" or "Gagal memukul" end
end)

stopBtn.Activated:Connect(function()
    stop()
    status.Text = "Dihentikan"
end)

closeBtn.Activated:Connect(function()
    stop()
    for _, c in ipairs(conns) do c:Disconnect() end
    for _, m in pairs(markers) do m:Destroy() end
    gui:Destroy()
end)
