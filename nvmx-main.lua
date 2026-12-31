local VERSION = "alur-1.0"
local URL = "https://raw.githubusercontent.com/mathwsst-png/nvm/refs/heads/main/nvmx-main.lua"
local FILE = "alur_heli.json"

local Players = game:GetService("Players")
local PPS = game:GetService("ProximityPromptService")
local RS = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local lp = Players.LocalPlayer
local genv = (getgenv and getgenv()) or _G
if genv.DetStop then pcall(genv.DetStop) end

local alive, recording, playing = true, false, false
local steps, conns, lines = genv.AlurSteps or {}, {}, {}
local lastPos, idle = nil, 0
local box, status, recBtn, playBtn

if #steps == 0 then
    pcall(function() if isfile(FILE) then steps = Http:JSONDecode(readfile(FILE)) end end)
end

local function save()
    genv.AlurSteps = steps
    pcall(function() writefile(FILE, Http:JSONEncode(steps)) end)
end

local function log(msg)
    lines[#lines + 1] = msg
    if #lines > 200 then table.remove(lines, 1) end
    box.Text = table.concat(lines, "\n", math.max(1, #lines - 8))
    status.Text = msg
end

local function connect(signal, fn)
    conns[#conns + 1] = signal:Connect(function(...)
        if alive then pcall(fn, ...) end
    end)
end

local function body()
    local c = lp.Character
    local hum = c and c:FindFirstChildOfClass("Humanoid")
    local root = c and c:FindFirstChild("HumanoidRootPart")
    if hum and root and hum.Health > 0 then return hum, root, c end
end

local function arr(v) return {math.floor(v.X * 10) / 10, math.floor(v.Y * 10) / 10, math.floor(v.Z * 10) / 10} end
local function vec(a) return Vector3.new(a[1], a[2], a[3]) end

local function tapKey(code, down)
    local input = game:GetService("VirtualInputManager")
    if down ~= nil then input:SendKeyEvent(down, code, false, game) return end
    input:SendKeyEvent(true, code, false, game)
    task.wait(0.1)
    input:SendKeyEvent(false, code, false, game)
end

-- ===== rekam =====
local function add(step, holdTime)
    local _, root = body()
    if not recording or not root then return end
    idle = idle - (holdTime or 0)
    if not lastPos or (root.Position - lastPos).Magnitude > 0.8 then
        steps[#steps + 1] = {k = "move", p = arr(root.Position)}
        lastPos = root.Position
    end
    if idle > 1.2 then steps[#steps + 1] = {k = "wait", t = math.floor(idle * 10) / 10} end
    idle = 0
    if step then
        step.look = arr(workspace.CurrentCamera.CFrame.LookVector)
        steps[#steps + 1] = step
        log("Rekam: " .. step.k .. " (" .. #steps .. " langkah)")
    end
end

local function finishRecording()
    if not recording then return end
    recording = false
    recBtn.Text = "REKAM ALUR"
    save()
    log("Alur disimpan: " .. #steps .. " langkah")
end

task.spawn(function()
    while alive do
        local dt = task.wait(0.25)
        pcall(function()
            local _, root = body()
            if not recording or not root then return end
            if not lastPos or (root.Position - lastPos).Magnitude > 2.5 then
                if idle > 1.2 then steps[#steps + 1] = {k = "wait", t = math.floor(idle * 10) / 10} end
                idle = 0
                local fast = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > 25
                steps[#steps + 1] = {k = "move", p = arr(root.Position), run = fast}
                lastPos = root.Position
            else
                idle = idle + dt
            end
        end)
    end
end)

connect(PPS.PromptTriggered, function(p)
    if p.ActionText ~= "Open" and p.ActionText ~= "Pick Lock" and p.ActionText ~= "Unlock" then return end
    local door = p.Parent
    while door and door:GetAttribute("Locked") == nil do door = door.Parent end
    if door then add({k = "door", p = arr(door:GetAttribute("ClosedCFrame") and door:GetAttribute("ClosedCFrame").Position or door.Position)}, p.HoldDuration) end
end)

genv.DetRemote = function(_, remote, args)
    local obj = args[1]
    if remote.Name == "Punch" and typeof(obj) == "Instance" then
        add({k = "punch", p = arr(obj.Position), name = obj.Name})
    elseif remote.Name == "LootGrab" and typeof(obj) == "Instance" and obj.Name == "HelicopterKeys" then
        add({k = "grab", p = arr(obj:GetPivot().Position)})
    end
end

local KEYS = {One = true, Two = true, Three = true, Four = true, Five = true, Q = true}
connect(game:GetService("UserInputService").InputBegan, function(i)
    if KEYS[i.KeyCode.Name] then add({k = "key", code = i.KeyCode.Name}) end
end)

local function watchCharacter(c)
    connect(c:GetAttributeChangedSignal("Sneaking"), function()
        add({k = "sneak", on = c:GetAttribute("Sneaking") == true})
    end)
    local hum = c:WaitForChild("Humanoid", 10)
    if hum then
        connect(hum.Died, function()
            if recording then
                steps[#steps + 1] = {k = "respawn"}
                finishRecording()
            end
        end)
    end
end
connect(lp.CharacterAdded, watchCharacter)
if lp.Character then task.spawn(watchCharacter, lp.Character) end

-- ===== putar ulang =====
local function check()
    assert(playing and alive, "dihentikan")
    assert(body(), "karakter mati")
    assert(not lp:GetAttribute("Downed") and not lp.Character:GetAttribute("Downed"), "kamu tumbang")
end

local function walkTo(pos)
    for try = 1, 3 do
        check()
        local hum, root = body()
        hum:MoveTo(pos)
        local t0 = os.clock()
        while os.clock() - t0 < 4 do
            check()
            if ((pos - root.Position) * Vector3.new(1, 0, 1)).Magnitude < 2.5 then return end
            task.wait()
        end
        hum.Jump = true
    end
    error("tersangkut")
end

local function lookAlong(step)
    if not step.look then return end
    local cam = workspace.CurrentCamera
    cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + vec(step.look))
end

local function doorAt(pos)
    local best, bestDist
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("BasePart") and d:GetAttribute("Locked") ~= nil then
            local closed = d:GetAttribute("ClosedCFrame")
            local dist = ((closed and closed.Position or d.Position) - pos).Magnitude
            if dist < 3 and (not bestDist or dist < bestDist) then best, bestDist = d, dist end
        end
    end
    return best
end

local function hold(door, action)
    for _, d in ipairs(door:GetDescendants()) do
        if d:IsA("ProximityPrompt") and d.Enabled and d.ActionText == action and d.Parent:IsA("BasePart") then
            local _, root = body()
            if (d.Parent.Position - root.Position).Magnitude <= d.MaxActivationDistance then
                d:InputHoldBegin()
                task.wait(d.HoldDuration + 0.3)
                d:InputHoldEnd()
                task.wait(0.5)
                return true
            end
        end
    end
    return false
end

local run = {}
run.wait = function(s)
    local t0 = os.clock()
    while os.clock() - t0 < s.t do check() task.wait(0.1) end
end
run.door = function(s)
    local door = assert(doorAt(vec(s.p)), "pintu tidak ketemu")
    if door:GetAttribute("Locked") then
        assert(hold(door, "Pick Lock") or hold(door, "Unlock"), "kunci pintu gagal (picklock dipegang?)")
        assert(not door:GetAttribute("Locked"), "pintu masih terkunci")
    elseif not door:GetAttribute("Open") then
        hold(door, "Open")
    end
end
run.punch = function(s)
    lookAlong(s)
    local best, bestDist
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("BasePart") and d.Name == s.name then
            local dist = (d.Position - vec(s.p)).Magnitude
            if dist < 4 and (not bestDist or dist < bestDist) then best, bestDist = d, dist end
        end
    end
    assert(best, "benda pukulan tidak ketemu")
    RS.Remotes.Punch:FireServer(best)
    task.wait(0.4)
end
run.sneak = function(s)
    if (lp.Character:GetAttribute("Sneaking") == true) ~= s.on then tapKey(Enum.KeyCode.LeftControl) end
    task.wait(0.2)
end
run.grab = function(s)
    local _, root = body()
    local loot = workspace:FindFirstChild("Loot")
    local best, bestDist
    for _, c in ipairs(loot and loot:GetChildren() or {}) do
        if c.Name == "HelicopterKeys" and (c:GetPivot().Position - root.Position).Magnitude <= 10 then
            local dist = (c:GetPivot().Position - vec(s.p)).Magnitude
            if not bestDist or dist < bestDist then best, bestDist = c, dist end
        end
    end
    assert(best, "tidak ada kunci di sini")
    local cam = workspace.CurrentCamera
    cam.CFrame = CFrame.lookAt(cam.CFrame.Position, best:GetPivot().Position)
    task.wait(0.2)
    RS.Remotes.LootGrab:FireServer(best)
    task.wait(0.4)
    RS.Remotes.Hotbar:FireServer("Stash")
    task.wait(0.8)
    assert(best.Parent ~= loot, "kunci tidak masuk tas")
end
run.key = function(s)
    lookAlong(s)
    tapKey(Enum.KeyCode[s.code])
    task.wait(0.8)
end
run.respawn = function()
    local hum = body()
    hum.Health = 0
end

local function play()
    assert(#steps > 0 and steps[1].k == "move", "belum ada alur, rekam dulu")
    local _, root = body()
    assert(root, "karakter belum siap")
    local first = vec(steps[1].p)
    if (first - root.Position).Magnitude > 6 then
        local path = game:GetService("PathfindingService"):CreatePath({AgentRadius = 2, AgentCanJump = true})
        path:ComputeAsync(root.Position, first)
        assert(path.Status == Enum.PathStatus.Success, "jalan ke titik awal tidak ketemu, dekati dulu")
        for _, w in ipairs(path:GetWaypoints()) do walkTo(w.Position) end
    end
    local running = false
    for i, s in ipairs(steps) do
        check()
        status.Text = "Langkah " .. i .. "/" .. #steps .. ": " .. s.k
        local fast = s.k == "move" and s.run == true
        if fast ~= running then
            running = fast
            tapKey(Enum.KeyCode.LeftShift, fast)
        end
        if s.k == "move" then walkTo(vec(s.p)) elseif run[s.k] then run[s.k](s) end
    end
    log("Alur selesai")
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

make("TextLabel", 8, 8, 248, 26, "Alur Kunci " .. VERSION)
local closeBtn = make("TextButton", 264, 8, 28, 26, "X")
recBtn = make("TextButton", 8, 40, 140, 36, "REKAM ALUR")
playBtn = make("TextButton", 152, 40, 140, 36, "JALANKAN")
local copyBtn = make("TextButton", 8, 80, 92, 28, "SALIN")
local clearBtn = make("TextButton", 104, 80, 92, 28, "HAPUS")
local updateBtn = make("TextButton", 200, 80, 92, 28, "UPDATE")
status = make("TextLabel", 8, 112, 284, 22, "Alur tersimpan: " .. #steps .. " langkah")
box = make("TextLabel", 8, 138, 284, 194, "")
box.TextSize = 13
box.TextWrapped = true
box.ClipsDescendants = true
box.TextXAlignment = Enum.TextXAlignment.Left
box.TextYAlignment = Enum.TextYAlignment.Bottom

local function stop()
    alive, recording, playing = false, false, false
    genv.DetRemote = nil
    for _, c in ipairs(conns) do c:Disconnect() end
    pcall(tapKey, Enum.KeyCode.LeftShift, false)
    gui:Destroy()
end
genv.DetStop = stop
closeBtn.Activated:Connect(stop)

recBtn.Activated:Connect(function()
    if playing then return end
    if recording then finishRecording() return end
    steps, lastPos, idle, recording = {}, nil, 0, true
    recBtn.Text = "SELESAI REKAM"
    log(genv.DetHooked and "Merekam alur" or "Peringatan: pukulan dan ambil kunci tidak bisa direkam")
end)
playBtn.Activated:Connect(function()
    if recording then return end
    if playing then playing = false return end
    playing = true
    playBtn.Text = "BERHENTI"
    task.spawn(function()
        local ok, err = pcall(play)
        playing = false
        pcall(tapKey, Enum.KeyCode.LeftShift, false)
        if alive then
            playBtn.Text = "JALANKAN"
            if not ok then log("Berhenti: " .. tostring(err)) end
        end
    end)
end)
copyBtn.Activated:Connect(function()
    local ok = pcall(function()
        (setclipboard or toclipboard)(table.concat(lines, "\n") .. "\n" .. Http:JSONEncode(steps))
    end)
    status.Text = ok and "Tersalin" or "Clipboard tidak didukung"
end)
clearBtn.Activated:Connect(function()
    if playing or recording then return end
    steps, lines = {}, {}
    save()
    box.Text = ""
    status.Text = "Alur dihapus"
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

-- kiriman ke server
if not genv.DetHooked and hookmetamethod and getnamecallmethod then
    genv.DetHooked = pcall(function()
        local original
        original = hookmetamethod(game, "__namecall", function(self, ...)
            local method = getnamecallmethod()
            if genv.DetRemote and method == "FireServer" and not (checkcaller and checkcaller()) then
                task.defer(genv.DetRemote, method, self, {...})
            end
            return original(self, ...)
        end)
    end)
end
