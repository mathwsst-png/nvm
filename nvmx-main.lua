-- Uji: tandai posisi AWAL dan posisi 2, lalu jalan AWAL -> 2
local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local lp = Players.LocalPlayer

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
frame.Size = UDim2.fromOffset(220, 228)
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

make("TextLabel", 8, 8, 172, 26, "Jalan Posisi (uji)")
local closeBtn = make("TextButton", 184, 8, 28, 26, "X")
local setABtn = make("TextButton", 8, 40, 204, 32, "TANDAI AWAL")
local setBBtn = make("TextButton", 8, 76, 204, 32, "TANDAI POSISI 2")
local goBtn = make("TextButton", 8, 112, 204, 32, "JALAN: AWAL -> 2")
local stopBtn = make("TextButton", 8, 148, 204, 32, "STOP")
local status = make("TextLabel", 8, 184, 204, 36, "Tandai posisi awal dulu")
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
        while flatDist(root.Position, wp.Position) > 3 do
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

local function stop()
    runId = runId + 1
    local hum, root = getChar()
    if hum then hum:MoveTo(root.Position) end
end

setABtn.Activated:Connect(function() setPoint("A", "AWAL", Color3.fromRGB(0, 255, 0)) end)
setBBtn.Activated:Connect(function() setPoint("B", "POSISI 2", Color3.fromRGB(255, 80, 80)) end)

goBtn.Activated:Connect(function()
    if not (points.A and points.B) then status.Text = "Tandai AWAL dan POSISI 2 dulu" return end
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

    status.Text = "Menuju POSISI 2..."
    local arrived = walkTo(points.B, id)
    if id == runId then
        status.Text = arrived and "Sampai di POSISI 2" or "Gagal / tersangkut"
    end
end)

stopBtn.Activated:Connect(function()
    stop()
    status.Text = "Dihentikan"
end)

closeBtn.Activated:Connect(function()
    stop()
    for _, m in pairs(markers) do m:Destroy() end
    gui:Destroy()
end)
