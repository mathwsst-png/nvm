do
    local genv = (getgenv and getgenv()) or _G
    if genv.NVMXRec then pcall(genv.NVMXRec.shutdown) end
    local N = { alive = true }
    genv.NVMXRec = N
    local Players = game:GetService("Players")
    local UIS = game:GetService("UserInputService")
    local Http = game:GetService("HttpService")
    local PPS = game:GetService("ProximityPromptService")
    local lp = Players.LocalPlayer
    local FILE = "nvmx_rute.json"
    local VERSI = "v1.5 (31-12-2026)"
    local JARAK_PINTU = 8 -- stud; sedekat ini kamera dikunci ke prompt pintu
    local JEDA_PUKUL = 4 -- detik diam setelah memukul sebelum jalan lagi
    local Run = game:GetService("RunService")
    local CAM_BIND = "NVMXKamera"

    local parent
    pcall(function() if gethui then parent = gethui() end end)
    parent = parent or lp:WaitForChild("PlayerGui")
    local gui = Instance.new("ScreenGui")
    gui.Name = "NVMXRekam"
    gui.ResetOnSpawn = false
    gui.Parent = parent

    function N.mk(class, _, h, text, color)
        local o = Instance.new(class)
        o.Size = UDim2.fromOffset(220, h)
        o.BackgroundColor3 = color
        o.TextColor3 = Color3.new(1, 1, 1)
        o.BorderSizePixel = 0
        o.Font = Enum.Font.GothamBold
        o.TextSize = 13
        o.TextWrapped = true
        o.Text = text
        o.Parent = gui
        return o
    end

    function N.getChar()
        local ch = lp.Character
        if not ch then return nil end
        local hum = ch:FindFirstChildOfClass("Humanoid")
        local hrp = ch:FindFirstChild("HumanoidRootPart")
        if hum and hrp and hum.Health > 0 then return hum, hrp end
        return nil
    end

    local route = genv.NVMXRoute or {}
    local recording, playing = false, false
    local conns, charConns = {}, {}

    local GREEN, RED = Color3.fromRGB(60, 140, 70), Color3.fromRGB(170, 60, 60)
    local BLUE, DARK = Color3.fromRGB(60, 110, 200), Color3.fromRGB(22, 22, 26)

    -- ===== UI (di sebelah kanan panel utama) =====
    local function place(o, y)
        o.Position = UDim2.new(0, 250, 0.2, y)
        return o
    end
    place(N.mk("TextLabel", 0, 20, "NVMX Rekam " .. VERSI, DARK), -22)
    local recBtn = place(N.mk("TextButton", 0, 34, "REKAM", RED), 0)
    local playBtn = place(N.mk("TextButton", 0, 28, "PUTAR", GREEN), 38)
    local logBox = place(N.mk("TextLabel", 0, 130, "", DARK), 70)
    logBox.Font = Enum.Font.Gotham
    logBox.TextSize = 11
    logBox.TextXAlignment = Enum.TextXAlignment.Left
    logBox.TextYAlignment = Enum.TextYAlignment.Bottom
    logBox.ClipsDescendants = true

    local lines = {}
    local function log(s)
        lines[#lines + 1] = tostring(s)
        if #lines > 9 then table.remove(lines, 1) end
        logBox.Text = table.concat(lines, "\n")
        print("[NVMX rute] " .. tostring(s))
    end

    -- ===== simpan & muat =====
    local function counts(r)
        local points, actions = 0, 0
        for _, e in ipairs(r) do
            if e.k == "p" then points = points + 1 elseif e.k ~= "cam" then actions = actions + 1 end
        end
        return points, actions
    end

    -- simpan lalu baca ulang untuk memastikan isinya sama
    local function save(quiet)
        genv.NVMXRoute = route
        local ok = pcall(function()
            writefile(FILE, Http:JSONEncode(route))
            assert(#Http:JSONDecode(readfile(FILE)) == #route)
        end)
        local p, a = counts(route)
        if not ok then
            log("GAGAL simpan ke file! Rekaman hanya di memori")
        elseif not quiet then
            log("TERSIMPAN & dicek: " .. p .. " titik, " .. a .. " aksi")
        end
    end

    if #route == 0 then
        pcall(function() route = Http:JSONDecode(readfile(FILE)) end)
    end

    -- ===== rekam =====
    local ignored = {
        W = true, A = true, S = true, D = true, Up = true, Down = true,
        Left = true, Right = true, Space = true, Unknown = true,
    }

    local function add(entry, text)
        if not recording then return end
        entry.t = os.clock()
        route[#route + 1] = entry
        if text then log("#" .. #route .. " " .. text) end
    end

    local function watchChar(ch)
        for _, c in ipairs(charConns) do c:Disconnect() end
        charConns = {}
        local hum = ch:WaitForChild("Humanoid", 10)
        if not hum or not recording then return end

        local function watchTool(tool)
            if not tool:IsA("Tool") then return end
            charConns[#charConns + 1] = tool.Activated:Connect(function()
                add({ k = "use", name = tool.Name }, "pakai " .. tool.Name)
            end)
        end
        for _, t in ipairs(ch:GetChildren()) do watchTool(t) end

        charConns[#charConns + 1] = ch.ChildAdded:Connect(function(c)
            if c:IsA("Tool") then
                add({ k = "equip", name = c.Name }, "pegang " .. c.Name)
                watchTool(c)
            end
        end)
        charConns[#charConns + 1] = ch.ChildRemoved:Connect(function(c)
            if not c:IsA("Tool") then return end
            task.wait(0.2)
            local bag = lp:FindFirstChildOfClass("Backpack")
            if c.Parent ~= ch and c.Parent ~= bag and hum.Health > 0 then
                add({ k = "drop", name = c.Name }, "DROP " .. c.Name)
            end
        end)
        charConns[#charConns + 1] = hum.StateChanged:Connect(function(_, new)
            if new == Enum.HumanoidStateType.Jumping then add({ k = "jump" }, "lompat") end
        end)
    end

    local function stopRecording()
        if not recording then return end
        recording = false
        for _, c in ipairs(conns) do c:Disconnect() end
        for _, c in ipairs(charConns) do c:Disconnect() end
        conns, charConns = {}, {}
        recBtn.Text = "REKAM"
        save()
    end

    local function onKey(input, down)
        if input.UserInputType ~= Enum.UserInputType.Keyboard or UIS:GetFocusedTextBox() then return end
        local key = input.KeyCode.Name
        if ignored[key] or key == "E" then return end -- E dicatat lewat prompt
        add({ k = "key", key = key, down = down }, (down and "tekan " or "lepas ") .. key)
    end

    -- klik kiri di dunia game (klik di tombol GUI diabaikan)
    local function onPanel(p)
        for _, o in ipairs(gui:GetChildren()) do
            local a, s = o.AbsolutePosition, o.AbsoluteSize
            if p.X >= a.X and p.X <= a.X + s.X and p.Y >= a.Y and p.Y <= a.Y + s.Y then return true end
        end
        return false
    end

    local function onClick(input, down)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
        local p = input.Position
        if down and onPanel(p) then return end
        local e = { k = "click", down = down, x = p.X, y = p.Y }
        local _, hrp = N.getChar()
        if down and hrp then
            local f, c = hrp.CFrame.LookVector, workspace.CurrentCamera.CFrame.LookVector
            e.fx, e.fz = f.X, f.Z
            e.lx, e.ly, e.lz = c.X, c.Y, c.Z
        end
        add(e, down and "klik kiri" or nil)
    end

    local function startRecording()
        if recording or playing then return end
        local hum = N.getChar()
        if not hum then log("Karakter belum siap") return end
        recording, route, lines = true, {}, {}
        recBtn.Text = "STOP & SIMPAN"
        log("Merekam...")

        conns[#conns + 1] = UIS.InputBegan:Connect(function(i) onKey(i, true) onClick(i, true) end)
        conns[#conns + 1] = UIS.InputEnded:Connect(function(i) onKey(i, false) onClick(i, false) end)
        conns[#conns + 1] = PPS.PromptTriggered:Connect(function(prompt, who)
            local part = prompt.Parent
            if who ~= lp or not part then return end
            local pos = part:IsA("Attachment") and part.WorldPosition
                or (part:IsA("Model") and part:GetPivot().Position)
                or (part:IsA("BasePart") and part.Position)
            if pos then
                add({ k = "prompt", text = prompt.ActionText, x = pos.X, y = pos.Y, z = pos.Z },
                    "prompt '" .. prompt.ActionText .. "' di " .. part.Name)
            end
        end)
        conns[#conns + 1] = lp.CharacterAdded:Connect(watchChar)
        task.spawn(watchChar, lp.Character)

        local lastLook
        conns[#conns + 1] = Run.Heartbeat:Connect(function()
            local look = workspace.CurrentCamera.CFrame.LookVector
            if not lastLook or look:Dot(lastLook) < 0.9995 then
                lastLook = look
                add({ k = "cam", lx = look.X, ly = look.Y, lz = look.Z })
            end
        end)

        local baseSpeed = hum.WalkSpeed
        task.spawn(function()
            local last, lastSave, n = nil, os.clock(), 0
            while recording and N.alive do
                local h, hrp = N.getChar()
                if h and (not last or (hrp.Position - last).Magnitude >= 2) then
                    last, n = hrp.Position, n + 1
                    add({ k = "p", x = last.X, y = last.Y, z = last.Z, fast = h.WalkSpeed > baseSpeed * 1.15 },
                        n % 10 == 0 and (n .. " titik jalan") or nil)
                end
                if os.clock() - lastSave > 5 then
                    lastSave = os.clock()
                    save(true)
                end
                task.wait(0.1)
            end
        end)
    end

    -- ===== putar =====
    local function sendKey(name, down)
        local ok, err = pcall(function()
            game:GetService("VirtualInputManager"):SendKeyEvent(down, Enum.KeyCode[name], false, game)
        end)
        if not ok then log("GAGAL kirim tombol: " .. tostring(err)) end
    end

    local function sendClick(x, y, down)
        local ok, err = pcall(function()
            local inset = game:GetService("GuiService"):GetGuiInset()
            game:GetService("VirtualInputManager"):SendMouseButtonEvent(x, y + inset.Y, 0, down, game, 0)
        end)
        if not ok then log("GAGAL kirim klik: " .. tostring(err)) end
    end

    local function moveTo(pos, shift)
        local t0 = os.clock()
        local pressed = false
        while playing and os.clock() - t0 < 4 do
            local hum, hrp = N.getChar()
            if not hum then return false end
            local d = hrp.Position - pos
            if Vector3.new(d.X, 0, d.Z).Magnitude < 2 then return true end
            hum:MoveTo(pos)
            if os.clock() - t0 > 1.5 then hum.Jump = true end
            -- sebagian script lari hanya aktif kalau Shift ditekan saat sudah jalan
            if shift and not pressed and hum.MoveDirection.Magnitude > 0 then
                pressed = true
                sendKey(shift, false)
                sendKey(shift, true)
            end
            task.wait()
        end
        return false
    end

    local camLook = nil

    local function setCam(look)
        local cam = workspace.CurrentCamera
        local focus = cam.Focus.Position
        local dist = (cam.CFrame.Position - focus).Magnitude
        cam.CFrame = CFrame.lookAt(focus - look * dist, focus)
    end

    local opened = {} -- pintu yang sudah diproses saat putar ini

    local function promptPos(prompt)
        local part = prompt.Parent
        if not part then return nil end
        if part:IsA("Attachment") then return part.WorldPosition end
        if part:IsA("Model") then return part:GetPivot().Position end
        if part:IsA("BasePart") then return part.Position end
        return nil
    end

    local function doorPrompts()
        local list = {}
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("ProximityPrompt") then
                local name = string.lower(d:GetFullName() .. " " .. d.ObjectText .. " " .. d.ActionText)
                if name:find("door") or name:find("pintu") then list[#list + 1] = d end
            end
        end
        return list
    end

    local function nearestDoor(list)
        local _, hrp = N.getChar()
        if not hrp then return nil end
        local best, bestD = nil, JARAK_PINTU
        for _, d in ipairs(list) do
            local pos = d.Parent and d.Enabled and not opened[d] and promptPos(d)
            local dist = pos and (pos - hrp.Position).Magnitude
            if dist and dist <= bestD then best, bestD = d, dist end
        end
        return best
    end

    -- arah supaya target tepat di titik tengah layar
    local function lookTo(pos)
        return (pos - workspace.CurrentCamera.Focus.Position).Unit
    end

    -- tahan tombol prompt sampai benar-benar terpicu (pintu terkunci / lock pick)
    local function holdPrompt(prompt)
        local hum, hrp = N.getChar()
        if not hum then return false end
        hum:MoveTo(hrp.Position)
        local part = prompt.Parent
        local pos = part:IsA("Attachment") and part.WorldPosition
            or (part:IsA("Model") and part:GetPivot().Position) or part.Position
        camLook = lookTo(pos)
        setCam(camLook)
        task.wait(0.5) -- tunggu prompt muncul di layar

        local began, done = false, false
        local c1 = prompt.PromptButtonHoldBegan:Connect(function() began = true end)
        local c2 = prompt.Triggered:Connect(function() done = true end)
        local key = prompt.KeyboardKeyCode.Name
        for attempt = 1, 3 do
            if done or not playing or not prompt.Parent or not prompt.Enabled then break end
            log("tahan " .. key .. " " .. prompt.HoldDuration .. " dtk (percobaan " .. attempt .. ")")
            began = false
            sendKey(key, true)
            task.wait(0.3)
            local useKey = began
            if not useKey then -- tombol tidak diterima, pakai cara langsung
                sendKey(key, false)
                pcall(function() prompt:InputHoldBegin() end)
            end
            local t0 = os.clock()
            while playing and not done and os.clock() - t0 < prompt.HoldDuration + 1 do task.wait(0.1) end
            if useKey then sendKey(key, false) else pcall(function() prompt:InputHoldEnd() end) end
            task.wait(0.5)
        end
        c1:Disconnect()
        c2:Disconnect()
        log(done and "prompt berhasil ditahan" or "tahan prompt TIDAK terpicu")
        return done
    end

    local function findPromptAt(e)
        local target = Vector3.new(e.x, e.y, e.z)
        local best, bestD = nil, 8
        for _, d in ipairs(workspace:GetDescendants()) do
            local part = d:IsA("ProximityPrompt") and d.Parent
            if part and d.ActionText == e.text then
                local pos = part:IsA("Attachment") and part.WorldPosition
                    or (part:IsA("Model") and part:GetPivot().Position)
                    or (part:IsA("BasePart") and part.Position)
                local dist = pos and (pos - target).Magnitude
                if dist and dist < bestD then best, bestD = d, dist end
            end
        end
        return best
    end

    local function doPrompt(e)
        local prompt = findPromptAt(e)
        if not prompt or not prompt.Enabled then
            log("prompt '" .. e.text .. "' tidak ada / sudah terbuka, lewati")
            return
        end
        local target = promptPos(prompt)
        if target then
            camLook = lookTo(target)
            setCam(camLook)
            task.wait(0.3)
        end
        opened[prompt] = true
        if prompt.HoldDuration > 0 then
            if not holdPrompt(prompt) then return end
        elseif type(fireproximityprompt) == "function" then
            pcall(fireproximityprompt, prompt)
        else
            pcall(function() prompt:InputHoldBegin() end)
            task.wait(prompt.HoldDuration + 0.15)
            pcall(function() prompt:InputHoldEnd() end)
        end
        log("menunggu pintu/aksi (lock pick manual bila perlu)")
        local t0 = os.clock()
        while playing and os.clock() - t0 < 30 do
            if not prompt.Parent or not prompt.Enabled or prompt.ActionText ~= e.text then break end
            task.wait(0.2)
        end
    end

    local function stopPlaying()
        playing = false
    end

    local function play()
        if playing or recording then return end
        if #route == 0 then log("Belum ada rekaman") return end
        local first
        for _, e in ipairs(route) do
            if e.k == "p" then first = Vector3.new(e.x, e.y, e.z) break end
        end
        local _, hrp = N.getChar()
        if not first or not hrp then log("Karakter / titik awal belum ada") return end
        if (hrp.Position - first).Magnitude > 25 then
            log("Terlalu jauh dari titik awal (" .. math.floor((hrp.Position - first).Magnitude) .. " stud)")
            return
        end

        playing = true
        playBtn.Text = "STOP PUTAR"
        local hasShift, hasClick = false, false
        for _, e in ipairs(route) do
            if e.k == "key" and e.key:find("Shift") then hasShift = true end
            if e.k == "click" then hasClick = true end
        end

        task.spawn(function()
            local held, stuck, prevT = {}, 0, nil
            local mouse = nil -- posisi klik yang sedang ditahan
            local lastHit, needPress = nil, false
            camLook = nil
            opened = {}
            local doors, door, lastScan, lastPick = {}, nil, -10, 0
            -- dipasang setelah kamera bawaan supaya arahnya tidak ditimpa
            Run:BindToRenderStep(CAM_BIND, Enum.RenderPriority.Camera.Value + 1, function(dt)
                if os.clock() - lastScan > 3 then lastScan, doors = os.clock(), doorPrompts() end
                if os.clock() - lastPick > 0.2 then lastPick, door = os.clock(), nearestDoor(doors) end
                -- saat memukul, arah rekaman yang dipakai
                local fighting = mouse or (lastHit and os.clock() - lastHit < 1)
                local pos = door and not fighting and promptPos(door)
                if pos then
                    setCam(lookTo(pos))
                    return
                end
                if not camLook then return end
                local now = workspace.CurrentCamera.CFrame.LookVector
                local nextLook = now:Lerp(camLook, math.min(dt * 15, 1))
                if nextLook.Magnitude > 0.01 then setCam(nextLook.Unit) end
            end)
            for i, e in ipairs(route) do
                local hum = N.getChar()
                if not playing or not N.alive or not hum then break end
                if e.k == "p" then
                    -- kalau sprint direkam lewat tombol di layar, pakai Shift
                    if not hasShift and e.fast ~= (held.LeftShift or false) then
                        held.LeftShift = e.fast or nil
                        sendKey("LeftShift", e.fast)
                    end
                    if lastHit then
                        local _, root = N.getChar()
                        if root then hum:MoveTo(root.Position) end
                        while playing and os.clock() - lastHit < JEDA_PUKUL do task.wait(0.1) end
                        lastHit = nil
                        if not playing then break end
                    end
                    local shift = needPress and ((held.LeftShift and "LeftShift") or (held.RightShift and "RightShift"))
                    needPress = false
                    if moveTo(Vector3.new(e.x, e.y, e.z), shift) then stuck = 0 else stuck = stuck + 1 end
                    if stuck >= 3 then log("Macet di langkah #" .. i .. ", berhenti") break end
                else
                    local prev = route[i - 1]
                    -- kamera saat berjalan tidak perlu ditunggu, supaya jalan tidak tersendat
                    if prevT and not (e.k == "cam" and prev and prev.k == "p") then
                        task.wait(math.clamp(e.t - prevT, 0, 2))
                    end
                    if e.k == "cam" then
                        camLook = Vector3.new(e.lx, e.ly, e.lz)
                    elseif e.k == "key" then
                        if e.down and e.key:find("Shift") then needPress = true end
                        held[e.key] = e.down or nil
                        sendKey(e.key, e.down)
                    elseif e.k == "click" then
                        if e.down then
                            if e.lx then
                                camLook = Vector3.new(e.lx, e.ly, e.lz)
                                setCam(camLook)
                            end
                            local _, root = N.getChar()
                            if root and e.fx then
                                hum:MoveTo(root.Position)
                                root.CFrame = CFrame.lookAt(root.Position, root.Position + Vector3.new(e.fx, 0, e.fz))
                            end
                            task.wait(0.1)
                        end
                        sendClick(e.x, e.y, e.down)
                        lastHit = os.clock()
                        mouse = e.down and e or nil
                    elseif e.k == "jump" then
                        hum.Jump = true
                    elseif e.k == "equip" then
                        local bag = lp:FindFirstChildOfClass("Backpack")
                        local tool = bag and bag:FindFirstChild(e.name)
                        if tool then hum:EquipTool(tool) end
                        log("pegang " .. e.name)
                    elseif e.k == "use" and not hasClick then -- hindari pukul dua kali
                        local tool = lp.Character:FindFirstChild(e.name)
                        if tool then tool:Activate() lastHit = os.clock() end
                    elseif e.k == "drop" then
                        -- drop dijalankan oleh tombol yang ikut terekam
                        log("drop " .. e.name)
                    elseif e.k == "prompt" then
                        doPrompt(e)
                    end
                end
                prevT = e.t
            end
            for key in pairs(held) do sendKey(key, false) end
            if mouse then sendClick(mouse.x, mouse.y, false) end
            Run:UnbindFromRenderStep(CAM_BIND)
            playing = false
            playBtn.Text = "PUTAR"
            log("Putar selesai")
        end)
    end

    playBtn.MouseButton1Click:Connect(function()
        if playing then stopPlaying() else play() end
    end)
    recBtn.MouseButton1Click:Connect(function()
        if recording then stopRecording() else startRecording() end
    end)

    function N.shutdown()
        stopRecording()
        stopPlaying()
        N.alive = false
        gui:Destroy()
    end

    log("Versi " .. VERSI)
    local p, a = counts(route)
    log(p > 0 and ("Rekaman dimuat: " .. p .. " titik, " .. a .. " aksi") or "Belum ada rekaman")
end
