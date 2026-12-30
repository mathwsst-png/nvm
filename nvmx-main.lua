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
    local recBtn = place(N.mk("TextButton", 0, 34, "REKAM", RED), 0)
    local logBox = place(N.mk("TextLabel", 0, 130, "", DARK), 38)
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
            if e.k == "p" then points = points + 1 else actions = actions + 1 end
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
        add({ k = "click", down = down, x = p.X, y = p.Y }, down and "klik kiri" or nil)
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

    recBtn.MouseButton1Click:Connect(function()
        if recording then stopRecording() else startRecording() end
    end)

    function N.shutdown()
        stopRecording()
        N.alive = false
        gui:Destroy()
    end

    local p, a = counts(route)
    log(p > 0 and ("Rekaman dimuat: " .. p .. " titik, " .. a .. " aksi") or "Belum ada rekaman")
end
