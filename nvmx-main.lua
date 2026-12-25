local VERSION = "v2.6"
-- Rekam jalan + pukul dari awal sampai akhir, simpan, lalu putar ulang
local URL = "https://raw.githubusercontent.com/mathwsst-png/nvm/refs/heads/main/nvmx-main.lua"
local FILE = "rekaman-jalan.json"

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local PathfindingService = game:GetService("PathfindingService")
local lp = Players.LocalPlayer

local rec -- {place=, frames={}}
local recording, playing = false, false
local runId, recStart = 0, 0
local conns, began, logs = {}, {}, {}

-- ===== UI =====
local parent
pcall(function() parent = gethui() end)
parent = parent or lp:WaitForChild("PlayerGui")
local old = parent:FindFirstChild("RekamGui")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "RekamGui"
gui.ResetOnSpawn = false
gui.Parent = parent

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(260, 404)
frame.Position = UDim2.fromOffset(10, 50)
frame.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
frame.Active = true
frame.Draggable = true
frame.Parent = gui

local function make(class, x, y, w, h, text, to)
    local o = Instance.new(class)
    o.Position = UDim2.fromOffset(x, y)
    o.Size = UDim2.fromOffset(w, h)
    o.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
    o.TextColor3 = Color3.new(1, 1, 1)
    o.Font = Enum.Font.SourceSans
    o.TextSize = 15
    o.Text = text
    o.Parent = to or frame
    return o
end

make("TextLabel", 8, 8, 212, 26, "Rekam Jalan + Pukul " .. VERSION)
local closeBtn = make("TextButton", 224, 8, 28, 26, "X")
local recBtn = make("TextButton", 8, 40, 120, 32, "REKAM")
local playBtn = make("TextButton", 132, 40, 120, 32, "PUTAR")
local stopBtn = make("TextButton", 8, 76, 120, 32, "STOP")
local delBtn = make("TextButton", 132, 76, 120, 32, "HAPUS REKAMAN")
local logBtn = make("TextButton", 8, 112, 120, 32, "SALIN LOG")
local updateBtn = make("TextButton", 132, 112, 120, 32, "UPDATE")

local scroll = Instance.new("ScrollingFrame")
scroll.Position = UDim2.fromOffset(8, 224)
scroll.Size = UDim2.fromOffset(244, 172)
scroll.BackgroundColor3 = Color3.fromRGB(32, 32, 38)
scroll.CanvasSize = UDim2.new()
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.Parent = frame

local logLabel = make("TextLabel", 0, 0, 232, 0, "", scroll)
logLabel.AutomaticSize = Enum.AutomaticSize.Y
logLabel.BackgroundTransparency = 1
logLabel.TextWrapped = true
logLabel.TextXAlignment = Enum.TextXAlignment.Left
logLabel.TextYAlignment = Enum.TextYAlignment.Top
logLabel.TextSize = 14

local function log(msg)
    logs[#logs + 1] = os.date("%H:%M:%S") .. " " .. msg
    if #logs > 100 then table.remove(logs, 1) end
    logLabel.Text = table.concat(logs, "\n")
    print("[Rekam] " .. msg)
    task.defer(function() scroll.CanvasPosition = Vector2.new(0, 1e6) end)
end

local function getChar()
    local char = lp.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if hum and root and hum.Health > 0 then return hum, root, char end
end

local function flatDist(a, b)
    return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local waitBtn = make("TextButton", 8, 186, 160, 32, "TITIK TUNGGU POLISI")
local distBox = make("TextBox", 172, 186, 80, 32, "15")
distBox.ClearTextOnFocus = false

-- ===== polisi (NPC) =====
local POLICE = {"police", "cop", "officer", "swat", "sheriff", "guard"}
local npcCache, npcTime = {}, 0

local function safeDist()
    return math.clamp(tonumber(distBox.Text) or 15, 5, 60)
end

local function police()
    if os.clock() - npcTime > 1 then
        npcTime, npcCache = os.clock(), {}
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("Humanoid") and d.Health > 0 and not Players:GetPlayerFromCharacter(d.Parent) then
                local name = (d.Parent:GetFullName() .. " " .. d.DisplayName):lower():gsub("^workspace%.", "")
                for _, p in ipairs(POLICE) do
                    if name:find("%f[%a]" .. p) or (p == "police" and d.Parent.Name:lower():find(p)) then
                        npcCache[#npcCache + 1] = d.Parent
                        break
                    end
                end
            end
        end
    end
    return npcCache
end

local function nearestPolice(pos)
    local best, bestDist = nil, math.huge
    for _, m in ipairs(police()) do
        if m.Parent then
            local p = m:GetPivot().Position
            local d = (p - pos).Magnitude
            if d < bestDist then best, bestDist = p, d end
        end
    end
    return best, bestDist
end

-- tunggu polisi muncul, lalu semua menjauh dari pintu masuk
local function waitPolice(door, id)
    local started, clear, seen, lastLog = os.clock(), nil, false, 0
    log("Menunggu polisi keluar...")
    while id == runId do
        local _, dist = nearestPolice(door)
        if dist <= 60 then seen = true end
        if seen and dist > safeDist() then
            clear = clear or os.clock()
            if os.clock() - clear >= 4 then log("Pintu aman, masuk") return end
        else
            clear = nil
        end
        if os.clock() - lastLog > 3 then
            lastLog = os.clock()
            log(string.format("Polisi: %d, terdekat ke pintu: %s", #police(),
                dist == math.huge and "-" or math.floor(dist) .. " stud"))
        end
        if not seen and os.clock() - started > 30 then
            for _, d in ipairs(workspace:GetDescendants()) do
                if d:IsA("Humanoid") and not Players:GetPlayerFromCharacter(d.Parent) then log("NPC ada: " .. d.Parent:GetFullName()) end
            end
            error("polisi tidak terdeteksi, kirim log ini")
        end
        assert(os.clock() - started < 90, "pintu belum aman setelah 90 detik")
        task.wait(0.2)
    end
end

-- ===== kamera dipegang script =====
local CAM = "RekamKamera"
local aim, locked, savedType -- aim = CFrame saat putar, locked = offset saat dikunci manual

RunService:BindToRenderStep(CAM, Enum.RenderPriority.Camera.Value + 1, function()
    local cam = workspace.CurrentCamera
    local _, root = getChar()
    local goal
    if playing and aim then
        goal = aim
    elseif locked and root then
        goal = locked + root.Position
    end
    if goal then
        savedType = savedType or cam.CameraType
        cam.CameraType = Enum.CameraType.Scriptable
        cam.CFrame = (playing and cam.CFrame:Lerp(goal, 0.25)) or goal
    elseif savedType then
        cam.CameraType = savedType
        savedType = nil
    end
end)

-- kamera di belakang karakter, menghadap titik tujuan
local function lookToward(target)
    local _, root = getChar()
    if not root then return end
    local dir = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
    if dir.Magnitude < 3 then return end -- terlalu dekat, pertahankan arah
    dir = dir.Unit
    aim = CFrame.lookAt(root.Position - dir * 9 + Vector3.new(0, 4, 0), root.Position + dir * 4 + Vector3.new(0, 1, 0))
end

-- ===== pintu =====
local function promptPos(pr)
    local par = pr.Parent
    if not par then return end
    if par:IsA("Attachment") then return par.WorldPosition end
    if par:IsA("BasePart") then return par.Position end
    if par:IsA("Model") then return par:GetPivot().Position end
end

local function nearestDoor(wanted)
    local _, root = getChar()
    if not root then return end
    local best, bestPos, bestScore
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") and d.Enabled and d.KeyboardKeyCode == Enum.KeyCode.E then
            local pos = promptPos(d)
            if pos then
                local off = pos - root.Position
                if off.Magnitude <= d.MaxActivationDistance + 4 then
                    local score = wanted and (pos - wanted).Magnitude
                        or off.Magnitude + (off:Dot(root.CFrame.LookVector) < 0 and 8 or 0)
                    if not bestScore or score < bestScore then
                        best, bestPos, bestScore = d, pos, score
                    end
                end
            end
        end
    end
    return best, bestPos
end

-- ===== pantau ProximityPrompt =====
local PPS = game:GetService("ProximityPromptService")
local shown, fired, seenAt = {}, {}, {}
local autoDoor -- diisi di bawah

local function info(p)
    return string.format("%s | %s/%s | key=%s hold=%.1f jarak=%.0f lihat=%s style=%s",
        p:GetFullName(), p.ObjectText, p.ActionText, p.KeyboardKeyCode.Name, p.HoldDuration,
        p.MaxActivationDistance, tostring(p.RequiresLineOfSight), p.Style.Name)
end

conns[#conns + 1] = PPS.PromptShown:Connect(function(p)
    shown[p] = true
    if os.clock() - (seenAt[p] or -10) > 5 then
        seenAt[p] = os.clock()
        log("MUNCUL " .. info(p))
    end
end)
conns[#conns + 1] = PPS.PromptHidden:Connect(function(p) shown[p] = nil end)
conns[#conns + 1] = PPS.PromptButtonHoldBegan:Connect(function(p)
    log("MULAI TAHAN " .. p.ObjectText .. "/" .. p.ActionText)
end)
conns[#conns + 1] = PPS.PromptTriggered:Connect(function(p)
    fired[p] = os.clock()
    log("DITERIMA " .. p.ObjectText .. "/" .. p.ActionText)
    task.delay(1, function()
        if p.Parent then log("SETELAH 1 dtk: " .. p.ActionText .. " aktif=" .. tostring(p.Enabled)) end
    end)
end)

local function isDoor(p)
    return (p.ObjectText .. p:GetFullName()):lower():find("door") ~= nil
end

local function shownPrompt(doorOnly)
    for p in pairs(shown) do
        if p.Parent and p.Enabled and (not doorOnly or isDoor(p)) then return p end
    end
end

-- ===== simpan / muat =====
local function save()
    local ok, err = pcall(function() writefile(FILE, HttpService:JSONEncode(rec)) end)
    log(ok and ("Tersimpan ke " .. FILE) or ("ERROR simpan: " .. tostring(err)))
end

local function load()
    local ok, data = pcall(function()
        if not isfile(FILE) then return nil end
        return HttpService:JSONDecode(readfile(FILE))
    end)
    if not ok then log("ERROR muat: " .. tostring(data)) return end
    if data and data.frames then
        rec = data
        log("Rekaman dimuat: " .. #rec.frames .. " titik")
        if rec.place ~= game.PlaceId then log("PERINGATAN: rekaman dari map lain") end
    else
        log("Belum ada rekaman tersimpan")
    end
end

-- ===== rekam =====
local function addFrame(input)
    local hum, root, char = getChar()
    if not root then return end
    local tool = char:FindFirstChildOfClass("Tool")
    local p, look = root.Position, root.CFrame.LookVector
    local f = {
        t = os.clock() - recStart,
        p = {p.X, p.Y, p.Z},
        l = {look.X, look.Z},
        j = hum:GetState() == Enum.HumanoidStateType.Jumping or nil,
    }
    if input then
        f.i = input
        f.c = {workspace.CurrentCamera.CFrame:GetComponents()}
        f.tool = tool and tool.Name
        if input.kind == "key" and input.key == "E" then
            local door, pos = nearestDoor()
            if door then f.door = {p = {pos.X, pos.Y, pos.Z}, act = door.ActionText} end
        end
    end
    rec.frames[#rec.frames + 1] = f
end

local function stopRecord()
    if not recording then return end
    addFrame()
    recording = false
    recBtn.Text = "REKAM"
    local hits = 0
    for _, f in ipairs(rec.frames) do
        if f.i then hits = hits + 1 end
    end
    log(string.format("Rekam selesai: %d titik, %d pukulan, %.1f detik",
        #rec.frames, hits, rec.frames[#rec.frames] and rec.frames[#rec.frames].t or 0))
    save()
end

local lastSample = 0
conns[#conns + 1] = RunService.Heartbeat:Connect(function()
    if not recording or os.clock() - lastSample < 0.1 then return end
    lastSample = os.clock()
    local hum, root = getChar()
    if not root then
        log("ERROR: karakter mati/hilang saat merekam")
        stopRecord()
        return
    end
    local last = rec.frames[#rec.frames]
    local jumping = hum:GetState() == Enum.HumanoidStateType.Jumping
    if not last or (root.Position - Vector3.new(unpack(last.p))).Magnitude > 1.5 or (jumping and not last.j) then
        addFrame()
    end
end)

local IGNORE = {None=true, Unknown=true, J=true, W=true, A=true, S=true, D=true, Space=true, LeftShift=true, Up=true, Down=true, Left=true, Right=true}

local function inside(obj, pos)
    local p, s = obj.AbsolutePosition, obj.AbsoluteSize
    return pos.X >= p.X and pos.X <= p.X + s.X and pos.Y >= p.Y and pos.Y <= p.Y + s.Y
end

local function onJumpButton(pos)
    local touch = lp.PlayerGui:FindFirstChild("TouchGui")
    local jump = touch and touch:FindFirstChild("JumpButton", true)
    return jump ~= nil and inside(jump, pos)
end

conns[#conns + 1] = UIS.InputBegan:Connect(function(input, processed)
    if not recording then return end
    local t = input.UserInputType
    if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
        began[input] = {x = input.Position.X, y = input.Position.Y, time = os.clock()}
    elseif t == Enum.UserInputType.Keyboard and not processed and not IGNORE[input.KeyCode.Name] then
        addFrame({kind = "key", key = input.KeyCode.Name})
        log("Terekam tombol " .. input.KeyCode.Name)
    end
end)

-- hanya ketukan singkat (geser kamera / joystick / lompat diabaikan)
conns[#conns + 1] = UIS.InputEnded:Connect(function(input)
    local b = began[input]
    began[input] = nil
    if not (recording and b) then return end
    local pos = Vector2.new(b.x, b.y)
    local moved = (Vector2.new(input.Position.X, input.Position.Y) - pos).Magnitude
    if inside(frame, pos) or onJumpButton(pos) or os.clock() - b.time > 0.4 or moved > 12 then return end
    local kind = input.UserInputType == Enum.UserInputType.Touch and "touch" or "mouse"
    addFrame({kind = kind, x = b.x, y = b.y})
    log("Terekam pukulan")
end)

-- ===== putar =====
local function press(data)
    local ok, err = pcall(function()
        local vim = game:GetService("VirtualInputManager")
        if data.kind == "key" then
            vim:SendKeyEvent(true, Enum.KeyCode[data.key], false, game)
            task.wait(0.05)
            vim:SendKeyEvent(false, Enum.KeyCode[data.key], false, game)
            return
        end
        local p = Vector2.new(data.x, data.y) + GuiService:GetGuiInset()
        if data.kind == "touch" then
            vim:SendTouchEvent(7, 0, p.X, p.Y)
            task.wait(0.05)
            vim:SendTouchEvent(7, 2, p.X, p.Y)
        else
            vim:SendMouseButtonEvent(p.X, p.Y, 0, true, game, 0)
            task.wait(0.05)
            vim:SendMouseButtonEvent(p.X, p.Y, 0, false, game, 0)
        end
    end)
    if not ok then
        local _, _, char = getChar()
        local tool = char and char:FindFirstChildOfClass("Tool")
        assert(tool, "input tidak didukung: " .. tostring(err))
        tool:Activate()
    end
end

local function moveTo(target, tol, id, jump)
    local hum, root = getChar()
    assert(hum, "karakter mati/hilang")
    local started = os.clock()
    if jump then hum.Jump = true end
    while flatDist(root.Position, target) > tol do
        if id ~= runId then return end
        assert(hum.Health > 0 and root.Parent, "karakter mati/hilang")
        if autoDoor and autoDoor(id) then started = os.clock() end
        local cop, dist = nearestPolice(root.Position)
        if cop and dist < safeDist() * 0.7 then
            local away = Vector3.new(root.Position.X - cop.X, 0, root.Position.Z - cop.Z)
            if away.Magnitude > 0.1 then hum:MoveTo(root.Position + away.Unit * 6) end
            started = os.clock()
        else
            hum:MoveTo(target)
        end
        if os.clock() - started > 2 then hum.Jump = true end
        assert(os.clock() - started < 8, "tersangkut")
        task.wait()
    end
end

local function goToStart(target, id)
    local _, root = getChar()
    assert(root, "karakter belum siap")
    if flatDist(root.Position, target) <= 2 then return end
    log("Menuju titik awal...")
    local path = PathfindingService:CreatePath({AgentRadius = 2, AgentHeight = 5, AgentCanJump = true})
    local ok = pcall(function() path:ComputeAsync(root.Position, target) end)
    if ok and path.Status == Enum.PathStatus.Success then
        for _, wp in ipairs(path:GetWaypoints()) do
            if id ~= runId then return end
            moveTo(wp.Position, 3, id, wp.Action == Enum.PathWaypointAction.Jump)
        end
    else
        log("Jalur otomatis tidak ketemu, jalan lurus")
    end
    moveTo(target, 1.5, id)
end

-- Struktur pintu di game ini:
--   Door.DoorPrompt      "Open"/"Close", tekan 1x
--   Door.Knob.LockPrompt "Pick Lock", tahan 2.5 detik (aktif hanya kalau terkunci)
local tried = {}

local function doorParts(prompt)
    local model = prompt:FindFirstAncestor("Door") or prompt:FindFirstAncestorOfClass("Model")
    if not model then return end
    return model, model:FindFirstChild("DoorPrompt", true), model:FindFirstChild("LockPrompt", true)
end

local function usePrompt(p, done, id)
    local seconds = p.HoldDuration + 0.3
    local tries = {
        {"prompt langsung", function()
            p:InputHoldBegin()
            task.wait(seconds)
            p:InputHoldEnd()
        end},
        {"tombol E", function()
            local vim = game:GetService("VirtualInputManager")
            vim:SendKeyEvent(true, Enum.KeyCode.E, false, game)
            task.wait(seconds)
            vim:SendKeyEvent(false, Enum.KeyCode.E, false, game)
        end},
        {"fireproximityprompt", function() fireproximityprompt(p) end},
    }
    for _, try in ipairs(tries) do
        if id ~= runId then return false end
        log(p.ActionText .. ": " .. try[1])
        local ok, err = pcall(try[2])
        if not ok then log("ERROR " .. try[1] .. ": " .. tostring(err)) end
        local untilTime = os.clock() + 1.5
        while os.clock() < untilTime do
            if done() then return true end
            task.wait(0.1)
        end
    end
    return false
end

-- buka kunci dulu kalau ada, baru buka pintunya
local function openDoor(prompt, id)
    local model, door, lock = doorParts(prompt)
    assert(model, "model pintu tidak ketemu: " .. info(prompt))
    local hum, root = getChar()
    assert(hum, "karakter mati/hilang")
    hum:MoveTo(root.Position)
    tried[model] = os.clock()

    if lock and lock.Enabled then
        log("Pintu terkunci, membuka kunci...")
        local ok = usePrompt(lock, function() return not lock.Parent or not lock.Enabled end, id)
        if id ~= runId then return end
        assert(ok, "kunci tidak mau terbuka: " .. info(lock))
        log("Kunci terbuka")
        task.wait(0.5)
    end
    if door and door.ActionText == "Open" then
        local ok = usePrompt(door, function() return door.ActionText == "Close" end, id)
        if id ~= runId then return end
        assert(ok, "pintu tidak mau terbuka: " .. info(door))
    end
    tried[model] = os.clock()
    log("Pintu sudah terbuka")
end

autoDoor = function(id)
    if not playing then return false end
    for p in pairs(shown) do
        if p.Parent and p.Enabled and (p.ActionText == "Open" or p.ActionText == "Pick Lock") and isDoor(p) then
            local model = doorParts(p)
            if model and os.clock() - (tried[model] or -20) >= 10 then
                openDoor(p, id)
                return true
            end
        end
    end
    return false
end

local function doInput(f, id)
    local hum, root, char = getChar()
    assert(hum, "karakter mati/hilang")
    if f.i.kind == "key" and (f.i.key == "None" or f.i.key == "Unknown") then return end
    if f.tool and not char:FindFirstChild(f.tool) then
        local tool = lp.Backpack:FindFirstChild(f.tool)
        assert(tool, "alat tidak ada: " .. f.tool)
        hum:EquipTool(tool)
        task.wait(0.3)
    end
    if id ~= runId then return end

    local isE = f.i.kind == "key" and f.i.key == "E"
    if isE then
        -- pakai prompt yang sedang tampil, kalau tidak ada cari yang terdekat
        local door = shownPrompt(true) or (f.door and nearestDoor(Vector3.new(unpack(f.door.p))))
        if door and isDoor(door) then
            local model, main = doorParts(door)
            if f.door and f.door.act == "Close" then
                if main and main.ActionText == "Close" then
                    tried[model] = os.clock()
                    usePrompt(main, function() return main.ActionText == "Open" end, id)
                end
            else
                openDoor(door, id)
            end
            return
        end
    end

    local oldRotate = hum.AutoRotate
    hum:MoveTo(root.Position)
    hum.AutoRotate = false
    local ok, err = pcall(function()
        root.CFrame = CFrame.lookAt(root.Position, root.Position + Vector3.new(f.l[1], 0, f.l[2]))
        aim = CFrame.new(unpack(f.c))
        task.wait(0.4)
        press(f.i)
        task.wait(0.2)
    end)
    hum.AutoRotate = oldRotate
    assert(ok, err)
end

local function stopAll()
    runId = runId + 1
    playing = false
    aim = nil
    stopRecord()
    local hum, root = getChar()
    if hum then hum:MoveTo(root.Position) end
end

local function play()
    if playing or recording then return end
    if not rec or #rec.frames == 0 then log("Belum ada rekaman") return end
    playing = true
    runId = runId + 1
    local id, step = runId, 0
    local ok, err = pcall(function()
        aim = nil
        local first = Vector3.new(unpack(rec.frames[1].p))
        lookToward(first)
        goToStart(first, id)
        log("Mulai putar")
        local start = os.clock()
        for i, f in ipairs(rec.frames) do
            step = i
            if id ~= runId then return end
            -- fokus kamera ke aksi berikutnya (pukulan / pintu)
            for k = i, #rec.frames do
                local nxt = rec.frames[k]
                if nxt.i then
                    lookToward(Vector3.new(unpack(nxt.door and nxt.door.p or nxt.p)))
                    break
                end
                if k == #rec.frames then lookToward(Vector3.new(unpack(nxt.p))) end
            end
            moveTo(Vector3.new(unpack(f.p)), f.i and 1.5 or 2.5, id, f.j)
            if f.wait and id == runId then
                local target = f.p
                for k = i + 1, #rec.frames do
                    if rec.frames[k].door then target = rec.frames[k].door.p break end
                end
                local door = Vector3.new(unpack(target))
                lookToward(door)
                local before = os.clock()
                waitPolice(door, id)
                start = start + (os.clock() - before)
            end
            -- ikuti jeda asli rekaman (mis. menunggu di satu tempat)
            while id == runId and os.clock() - start < f.t do task.wait() end
            if id == runId and f.i then
                doInput(f, id)
                log("Aksi di titik " .. i)
            end
        end
    end)
    if id == runId then
        playing = false
        aim = nil
        if ok then
            log("SELESAI: rekaman diputar sampai akhir")
        else
            log("ERROR di titik " .. step .. ": " .. tostring(err))
        end
    end
end

local function cleanup()
    stopAll()
    RunService:UnbindFromRenderStep(CAM)
    if savedType then workspace.CurrentCamera.CameraType = savedType end
    for _, c in ipairs(conns) do c:Disconnect() end
    gui:Destroy()
end

local lockBtn = make("TextButton", 8, 148, 244, 32, "KUNCI KAMERA: MATI")
lockBtn.Activated:Connect(function()
    local _, root = getChar()
    if locked then
        locked = nil
    elseif root then
        local cam = workspace.CurrentCamera.CFrame
        locked = cam - root.Position
    end
    lockBtn.Text = "KUNCI KAMERA: " .. (locked and "HIDUP" or "MATI")
end)

waitBtn.Activated:Connect(function()
    if not recording then log("Tekan REKAM dulu") return end
    addFrame()
    rec.frames[#rec.frames].wait = true
    log("Titik tunggu polisi ditandai")
end)

recBtn.Activated:Connect(function()
    if recording then stopRecord() return end
    if playing then log("Tekan STOP dulu") return end
    if not getChar() then log("ERROR: karakter belum siap") return end
    rec = {place = game.PlaceId, frames = {}}
    recStart, began, recording = os.clock(), {}, true
    recBtn.Text = "SELESAI REKAM"
    addFrame()
    log("Merekam...")
end)
playBtn.Activated:Connect(play)
stopBtn.Activated:Connect(function() stopAll() log("Dihentikan") end)
delBtn.Activated:Connect(function()
    stopAll()
    rec = nil
    pcall(function() delfile(FILE) end)
    log("Rekaman dihapus")
end)
logBtn.Activated:Connect(function()
    local ok = pcall(function() (setclipboard or toclipboard)(table.concat(logs, "\n")) end)
    log(ok and "Log tersalin" or "ERROR: clipboard tidak didukung")
end)
closeBtn.Activated:Connect(cleanup)

-- ===== update dari GitHub =====
local function number(v)
    local major, minor = tostring(v):match("(%d+)%.(%d+)")
    return (tonumber(major) or 0) * 1000 + (tonumber(minor) or 0)
end

updateBtn.Activated:Connect(function()
    log("Cek update...")
    local ok, err = pcall(function()
        local source = game:HttpGet(URL .. "?t=" .. os.time())
        local remote = source:match('VERSION%s*=%s*"([^"]+)"')
        assert(remote, "versi di GitHub tidak terbaca")
        if number(remote) <= number(VERSION) then
            log("Sudah versi terbaru (" .. VERSION .. ")")
            return
        end
        local fn = assert(loadstring(source))
        cleanup()
        task.spawn(fn)
    end)
    if not ok then log("ERROR update: " .. tostring(err)) end
end)

load()
