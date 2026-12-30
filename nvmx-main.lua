-- ============================================================
-- PART 1: inti + jalan ke Job Board > Open > Towns > Start the night
-- Part berikutnya ditempel DI BAWAH file ini.
-- ============================================================
local genv = (getgenv and getgenv()) or _G
if genv.NVMX and genv.NVMX.shutdown then pcall(genv.NVMX.shutdown) end

local N = { steps = {}, running = false, alive = true }
genv.NVMX = N

do
    local Players = game:GetService("Players")
    local PFS = game:GetService("PathfindingService")
    local GuiService = game:GetService("GuiService")
    local lp = Players.LocalPlayer

    -- ===== UI =====
    local parent
    pcall(function() if gethui then parent = gethui() end end)
    parent = parent or lp:WaitForChild("PlayerGui")

    local gui = Instance.new("ScreenGui")
    gui.Name = "NVMXGui"
    gui.ResetOnSpawn = false
    gui.Parent = parent

    local function mk(class, y, h, text, color)
        local o = Instance.new(class)
        o.Size = UDim2.fromOffset(220, h)
        o.Position = UDim2.new(0, 20, 0.2, y)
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
    local GREEN, RED = Color3.fromRGB(60, 140, 70), Color3.fromRGB(170, 60, 60)
    local btn = mk("TextButton", 0, 34, "MULAI", GREEN)
    local status = mk("TextLabel", 38, 48, "Status: siap", Color3.fromRGB(22, 22, 26))

    function N.log(s)
        status.Text = tostring(s)
        print("[NVMX] " .. tostring(s))
    end

    function N.active() return N.running and N.alive end
    N.gui, N.mk = gui, mk

    -- ===== util =====
    local function norm(s)
        return (string.gsub(string.lower(tostring(s)), "[%s_%-%.]", ""))
    end

    function N.getChar()
        local ch = lp.Character
        if not ch then return nil end
        local hum = ch:FindFirstChildOfClass("Humanoid")
        local hrp = ch:FindFirstChild("HumanoidRootPart")
        if hum and hrp and hum.Health > 0 then return hum, hrp end
        return nil
    end

    -- tunggu sampai fn() menghasilkan nilai, atau timeout / dihentikan
    function N.waitFor(fn, timeout)
        local t0 = os.clock()
        repeat
            local r = fn()
            if r then return r end
            task.wait(0.3)
        until os.clock() - t0 > timeout or not N.active()
        return nil
    end

    -- ===== cari prompt Job Board =====
    local function promptPos(prompt)
        local p = prompt.Parent
        if not p then return nil end
        if p:IsA("Attachment") then return p.WorldPosition end
        if p:IsA("BasePart") then return p.Position end
        if p:IsA("Model") then return p:GetPivot().Position end
        return nil
    end

    function N.findPrompt()
        local _, hrp = N.getChar()
        local best, bestD = nil, math.huge
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("ProximityPrompt") then
                local par = d.Parent
                local hit = norm(d.ObjectText) == "jobboard"
                    or (par and string.find(norm(par:GetFullName()), "jobboard", 1, true))
                local pos = hit and promptPos(d)
                if pos then
                    local dist = hrp and (pos - hrp.Position).Magnitude or 0
                    if dist < bestD then best, bestD = d, dist end
                end
            end
        end
        return best, best and promptPos(best)
    end

    -- ===== jalan =====
    local function near(pos, range)
        local _, hrp = N.getChar()
        return hrp ~= nil and (hrp.Position - pos).Magnitude <= range
    end

    -- true = sampai titik, false = macet
    local function moveTo(pos, timeout)
        local hum, hrp = N.getChar()
        if not hum then return false end
        hum:MoveTo(pos)
        local t0, lastT, lastPos = os.clock(), os.clock(), hrp.Position
        while N.active() and os.clock() - t0 < timeout do
            hum, hrp = N.getChar()
            if not hum then return false end
            local d = hrp.Position - pos
            if Vector3.new(d.X, 0, d.Z).Magnitude < 3.5 then return true end
            if os.clock() - lastT > 1 then
                if (hrp.Position - lastPos).Magnitude < 1.2 then
                    hum.Jump = true
                    hum:MoveTo(pos)
                end
                lastT, lastPos = os.clock(), hrp.Position
            end
            task.wait(0.1)
        end
        return false
    end

    function N.walkTo(target, range)
        for _ = 1, 5 do
            if not N.active() then return false end
            if near(target, range) then return true end
            local _, hrp = N.getChar()
            if not hrp then
                task.wait(1)
            else
                local path = PFS:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
                local ok = pcall(function() path:ComputeAsync(hrp.Position, target) end)
                if ok and path.Status == Enum.PathStatus.Success then
                    for i, wp in ipairs(path:GetWaypoints()) do
                        if i > 1 then
                            local hum = N.getChar()
                            if hum and wp.Action == Enum.PathWaypointAction.Jump then hum.Jump = true end
                            if not moveTo(wp.Position, 4) or near(target, range) then break end
                        end
                    end
                else
                    moveTo(target, 15)
                end
            end
        end
        return near(target, range)
    end

    -- ===== prompt & GUI =====
    local function pressPrompt(prompt)
        if type(fireproximityprompt) == "function" then
            pcall(fireproximityprompt, prompt)
        else
            pcall(function() prompt:InputHoldBegin() end)
            task.wait(prompt.HoldDuration + 0.15)
            pcall(function() prompt:InputHoldEnd() end)
        end
    end

    local function visible(obj)
        local cur = obj
        while cur and cur ~= game do
            if cur:IsA("GuiObject") and not cur.Visible then return false end
            if cur:IsA("ScreenGui") and not cur.Enabled then return false end
            cur = cur.Parent
        end
        return obj.Parent ~= nil and obj.AbsoluteSize.X > 0
    end

    -- cari teks di PlayerGui, kembalikan tombol yang membungkusnya
    function N.findButton(text)
        local pg = lp:FindFirstChildOfClass("PlayerGui")
        if not pg then return nil end
        local q, partial = norm(text), nil
        for _, d in ipairs(pg:GetDescendants()) do
            if (d:IsA("TextLabel") or d:IsA("TextButton")) and visible(d) then
                local t = norm((string.gsub(d.Text, "<[^>]+>", "")))
                if string.find(t, q, 1, true) then
                    local b = d:IsA("TextButton") and d or d:FindFirstAncestorWhichIsA("GuiButton")
                    if b then
                        if t == q then return b end
                        partial = partial or b
                    end
                end
            end
        end
        return partial
    end

    local function vimClick(obj)
        pcall(function()
            local vim = game:GetService("VirtualInputManager")
            local sg = obj:FindFirstAncestorOfClass("ScreenGui")
            local oy = (sg and not sg.IgnoreGuiInset) and GuiService:GetGuiInset().Y or 0
            local c = obj.AbsolutePosition + obj.AbsoluteSize / 2
            vim:SendMouseButtonEvent(c.X, c.Y + oy, 0, true, game, 0)
            task.wait(0.05)
            vim:SendMouseButtonEvent(c.X, c.Y + oy, 0, false, game, 0)
        end)
    end

    function N.click(obj)
        if type(getconnections) == "function" then
            for _, name in ipairs({ "MouseButton1Click", "Activated", "MouseButton1Down" }) do
                local ok, conns = pcall(getconnections, obj[name])
                if ok and type(conns) == "table" and #conns > 0 then
                    for _, c in ipairs(conns) do
                        task.spawn(function() pcall(function() c:Fire() end) end)
                    end
                    return
                end
            end
        end
        vimClick(obj)
    end

    -- ===== langkah PART 1 =====
    table.insert(N.steps, { lobby = true, name = "Jalan ke Job Board", run = function()
        local prompt, pos
        N.waitFor(function()
            prompt, pos = N.findPrompt()
            return prompt
        end, 10)
        if not prompt then return false, "prompt Job Board tidak ditemukan" end
        genv.NVMXBoard = pos
        local range = math.clamp(prompt.MaxActivationDistance - 2, 3, 8)
        if not N.walkTo(pos, range) then return false, "tidak bisa sampai ke Job Board" end

        -- tekan sampai UI terbuka (tab Towns muncul)
        for _ = 1, 3 do
            if not N.active() then return false end
            pressPrompt(prompt)
            if N.waitFor(function() return N.findButton("towns") end, 3) then return true end
        end
        return false, "UI Job Board tidak terbuka"
    end })

    table.insert(N.steps, { lobby = true, name = "Pilih tab Towns", run = function()
        local b = N.findButton("towns")
        if not b then return false, "tombol Towns tidak ditemukan" end
        N.click(b)
        task.wait(0.7)
        return true
    end })

    table.insert(N.steps, { lobby = true, name = "Start the night", run = function()
        local b = N.waitFor(function() return N.findButton("start the night") end, 6)
        if not b then return false, "tombol Start the night tidak ditemukan" end
        if N.beforeStart then N.beforeStart() end
        for attempt = 1, 3 do
            if not N.active() then return false end
            if attempt == 1 then N.click(b) else vimClick(b) end
            -- berhasil kalau tombol hilang atau karakter sudah pindah jauh
            local done = N.waitFor(function()
                local _, hrp = N.getChar()
                return not visible(b) or (hrp and (hrp.Position - genv.NVMXBoard).Magnitude > 150)
            end, 5)
            if done then
                genv.NVMXNight = true
                return true
            end
        end
        return false, "Start the night belum berhasil"
    end })

    -- ===== kontrol =====
    local function reset()
        N.running = false
        btn.Text, btn.BackgroundColor3 = "MULAI", GREEN
    end

    local busy = false

    local function runOnce()
        local town = N.inTown and N.inTown()
        for i, step in ipairs(N.steps) do
            if not N.active() then return false end
            if not (town and step.lobby) then
                N.log(string.format("[%d/%d] %s", i, #N.steps, step.name))
                local ok, res, why = pcall(step.run)
                if not ok or not res then
                    if N.active() then
                        N.log("Gagal: " .. tostring((not ok and res) or why or step.name))
                    end
                    return false
                end
            end
        end
        return true
    end

    function N.start()
        if busy or not N.alive then return end
        busy, N.running = true, true
        btn.Text, btn.BackgroundColor3 = "BERHENTI", RED
        task.spawn(function()
            repeat
                N.again = false
                if not runOnce() then break end
            until not (N.again and N.active())
            if not N.running and N.alive then N.log("Dihentikan") end
            busy = false
            if N.alive then reset() end
        end)
    end

    btn.MouseButton1Click:Connect(function()
        if busy then
            N.running = false
        else
            genv.NVMXNight = false -- MULAI = alur penuh dari lobby
            N.start()
        end
    end)

    function N.shutdown()
        N.alive, N.running = false, false
        gui:Destroy()
    end

    N.log("Siap. Tekan MULAI.")
end

-- ============================================================
-- PART 2: scan Helicopter Keys di town + tombol Update
-- HIJAU = di Police Station, KUNING = tempat lain di town
-- ============================================================
do
    local CONFIG = {
        Version = "v0.3",
        ScriptUrl = "",     -- URL RAW GitHub file ini (bisa juga diisi lewat kotak di UI)
        BaseRadius = 40,    -- kunci sedekat ini (stud) dari Job Board dianggap milik base, disembunyikan
        AreaMargin = 12,
        ScanWait = 6,       -- detik sebelum memutuskan "tidak ada di Police"
        AutoRetry = true,   -- tidak ada di Police: respawn ke lobby lalu ulangi
    }

    local genv = (getgenv and getgenv()) or _G
    local N = genv.NVMX
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local lp = Players.LocalPlayer

    local GREEN, YELLOW = Color3.fromRGB(0, 255, 80), Color3.fromRGB(255, 200, 0)
    local BLUE, GRAY = Color3.fromRGB(60, 110, 200), Color3.fromRGB(55, 55, 65)

    local function norm(s)
        return (string.gsub(string.lower(tostring(s)), "[%s_%-%.]", ""))
    end

    -- ===== UI tambahan =====
    local retryOn = CONFIG.AutoRetry
    local retryBtn = N.mk("TextButton", 90, 28, retryOn and "Ulang: ON" or "Ulang: OFF", retryOn and BLUE or GRAY)
    retryBtn.MouseButton1Click:Connect(function()
        retryOn = not retryOn
        retryBtn.Text = retryOn and "Ulang: ON" or "Ulang: OFF"
        retryBtn.BackgroundColor3 = retryOn and BLUE or GRAY
    end)

    local url = genv.NVMXUrl or CONFIG.ScriptUrl
    if url == "" then
        pcall(function() url = readfile("nvmx_url.txt") end)
    end

    local urlBox = N.mk("TextBox", 122, 28, url or "", Color3.fromRGB(40, 40, 48))
    urlBox.PlaceholderText = "URL raw script (untuk Update)"
    urlBox.ClearTextOnFocus = false
    urlBox.TextWrapped = false
    urlBox.ClipsDescendants = true
    urlBox.TextSize = 11

    local function getUrl()
        return (string.gsub(urlBox.Text, "%s", ""))
    end

    urlBox.FocusLost:Connect(function()
        genv.NVMXUrl = getUrl()
        pcall(function() writefile("nvmx_url.txt", getUrl()) end)
    end)

    local updateBtn = N.mk("TextButton", 154, 28, "UPDATE SCRIPT (" .. CONFIG.Version .. ")", BLUE)
    local updating = false
    updateBtn.MouseButton1Click:Connect(function()
        if updating then return end
        local u = getUrl()
        if not string.find(u, "^https://") then
            N.log("Isi dulu URL raw (https://...)")
            return
        end
        updating = true
        N.log("Mengunduh update...")
        local ok, src = pcall(function() return game:HttpGet(u .. "?t=" .. os.time()) end)
        local fn = ok and loadstring(src)
        if fn and string.find(src, "NVMX", 1, true) then
            genv.NVMXUrl = u
            fn() -- script baru mematikan instance lama sendiri
        else
            N.log("Update gagal, script lama tetap dipakai")
            updating = false
        end
    end)

    -- auto-lanjut kalau town ada di server lain
    function N.beforeStart()
        local q = queue_on_teleport or (syn and syn.queue_on_teleport)
        local u = getUrl()
        if type(q) ~= "function" or not string.find(u, "^https://") then return end
        pcall(q, 'if not game:IsLoaded() then game.Loaded:Wait() end; task.wait(2); '
            .. 'local g = (getgenv and getgenv()) or _G; g.NVMXUrl = "' .. u .. '"; g.NVMXNight = true; '
            .. 'loadstring(game:HttpGet("' .. u .. '?t=" .. os.time()))()')
    end

    -- ===== deteksi lobby / town =====
    local function boardNear()
        local prompt, pos = N.findPrompt()
        local _, hrp = N.getChar()
        return prompt ~= nil and hrp ~= nil and (pos - hrp.Position).Magnitude < 150
    end

    function N.inTown()
        return genv.NVMXNight == true
    end

    -- ===== area Police Station =====
    local function bounds(inst)
        local mn, mx
        for _, d in ipairs(inst:GetDescendants()) do
            if d:IsA("BasePart") and d.Size.Magnitude <= 1500 then
                local cf, s = d.CFrame, d.Size / 2
                local r, u, l, p = cf.RightVector, cf.UpVector, cf.LookVector, cf.Position
                local e = Vector3.new(
                    math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z,
                    math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z,
                    math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z)
                local lo, hi = p - e, p + e
                if not mn then
                    mn, mx = lo, hi
                else
                    mn = Vector3.new(math.min(mn.X, lo.X), math.min(mn.Y, lo.Y), math.min(mn.Z, lo.Z))
                    mx = Vector3.new(math.max(mx.X, hi.X), math.max(mx.Y, hi.Y), math.max(mx.Z, hi.Z))
                end
            end
        end
        return mn, mx
    end

    local function findArea()
        local best, bestScore, bMin, bMax
        for _, d in ipairs(workspace:GetDescendants()) do
            if (d:IsA("Model") or d:IsA("Folder")) and string.find(norm(d.Name), "police", 1, true) then
                local mn, mx = bounds(d)
                if mn then
                    local s = mx - mn
                    local score = s.X * s.Y * s.Z
                    if string.find(norm(d.Name), "station", 1, true) then score = score * 10 end
                    if not bestScore or score > bestScore then
                        best, bestScore, bMin, bMax = d, score, mn, mx
                    end
                end
            end
        end
        return best, bMin, bMax
    end

    local function inBox(p, mn, mx)
        local m = CONFIG.AreaMargin
        return p.X >= mn.X - m and p.X <= mx.X + m
            and p.Y >= mn.Y - m and p.Y <= mx.Y + m
            and p.Z >= mn.Z - m and p.Z <= mx.Z + m
    end

    -- ===== cari kunci (hanya di town) =====
    local function posOf(inst)
        if inst:IsA("BasePart") then return inst.Position end
        if inst:IsA("Model") then return inst:GetPivot().Position end
        local part = inst:FindFirstChildWhichIsA("BasePart", true)
        return part and part.Position or nil
    end

    local function isKey(d)
        if not (d:IsA("Model") or d:IsA("BasePart") or d:IsA("Tool")) then return false end
        local n = norm(d.Name)
        return string.find(n, "helicopterkey", 1, true) ~= nil or string.find(n, "helikey", 1, true) ~= nil
    end

    -- buang: bagian dari kunci yang sama, dipegang pemain, atau ada di base
    local function skip(d, board, mn, mx)
        local cur = d.Parent
        while cur and cur ~= workspace do
            local n = norm(cur.Name)
            if isKey(cur) or n == "base" or n == "lobby" or Players:GetPlayerFromCharacter(cur) then
                return true
            end
            cur = cur.Parent
        end
        local p = posOf(d)
        if not p then return true end
        if mn and inBox(p, mn, mx) then return false end
        return board ~= nil and (p - board).Magnitude <= CONFIG.BaseRadius
    end

    -- ===== tanda di layar =====
    local overlay = Instance.new("ScreenGui")
    overlay.Name = "NVMXOverlay"
    overlay.ResetOnSpawn = false
    overlay.IgnoreGuiInset = true
    overlay.Parent = N.gui.Parent

    local marks = {}

    local function unmark(inst)
        local m = marks[inst]
        if not m then return end
        marks[inst] = nil
        m.hl:Destroy()
        m.line:Destroy()
        m.lbl:Destroy()
    end

    local function clearMarks()
        for inst in pairs(marks) do unmark(inst) end
    end

    local function mark(inst)
        local hl = Instance.new("Highlight")
        hl.Adornee = inst
        hl.FillTransparency = 0.4
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Parent = overlay

        local line = Instance.new("Frame")
        line.AnchorPoint = Vector2.new(0.5, 0.5)
        line.BorderSizePixel = 0
        line.Visible = false
        line.Parent = overlay

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.fromOffset(240, 20)
        lbl.AnchorPoint = Vector2.new(0.5, 0.5)
        lbl.BackgroundTransparency = 1
        lbl.TextStrokeTransparency = 0
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 15
        lbl.Visible = false
        lbl.Parent = overlay

        marks[inst] = { hl = hl, line = line, lbl = lbl }
    end

    local function draw()
        local cam = workspace.CurrentCamera
        if not cam then return end
        local vp = cam.ViewportSize
        local cx, cy = vp.X / 2, vp.Y / 2
        local _, hrp = N.getChar()
        for inst, m in pairs(marks) do
            local p = inst.Parent and posOf(inst)
            if p then
                local v = cam:WorldToViewportPoint(p)
                local px, py = v.X, v.Y
                if v.Z < 0 or px < 40 or px > vp.X - 40 or py < 40 or py > vp.Y - 40 then
                    -- di luar layar: tempelkan penanda di tepi
                    local dx, dy = px - cx, py - cy
                    if v.Z < 0 then dx, dy = -dx, -dy end
                    if math.abs(dx) < 1 and math.abs(dy) < 1 then dy = 1 end
                    local k = math.min((cx - 40) / math.max(math.abs(dx), 0.001), (cy - 40) / math.max(math.abs(dy), 0.001))
                    px, py = cx + dx * k, cy + dy * k
                end
                local color = m.inside and GREEN or YELLOW
                local dist = hrp and math.floor((p - hrp.Position).Magnitude + 0.5) or "?"
                m.hl.FillColor, m.hl.OutlineColor = color, color
                m.lbl.TextColor3, m.line.BackgroundColor3 = color, color
                m.lbl.Text = inst.Name .. " [" .. dist .. "]" .. (m.inside and " [POLICE]" or "")
                m.lbl.Position = UDim2.fromOffset(math.clamp(px, 125, math.max(125, vp.X - 125)), py)
                local tx, ty = px - cx, py - (vp.Y - 4)
                m.line.Size = UDim2.fromOffset(math.sqrt(tx * tx + ty * ty), 2)
                m.line.Position = UDim2.fromOffset(cx + tx / 2, vp.Y - 4 + ty / 2)
                m.line.Rotation = math.deg(math.atan2(ty, tx))
                m.lbl.Visible, m.line.Visible = true, true
            else
                m.lbl.Visible, m.line.Visible = false, false
            end
        end
    end

    local renderConn = RunService.RenderStepped:Connect(function() pcall(draw) end)

    -- satu putaran scan, mengembalikan jumlah kunci di Police dan di tempat lain
    local function scan(mn, mx)
        local found = {}
        local _, board = N.findPrompt()
        board = board or genv.NVMXBoard
        for i, d in ipairs(workspace:GetDescendants()) do
            if i % 1500 == 0 then task.wait() end
            if isKey(d) and d.Parent and not skip(d, board, mn, mx) then found[d] = true end
        end
        if not N.active() then return 0, 0 end
        for inst in pairs(marks) do
            if not found[inst] then unmark(inst) end
        end
        local inside, other = 0, 0
        for inst in pairs(found) do
            if inst.Parent then
                if not marks[inst] then mark(inst) end
                local p = posOf(inst)
                marks[inst].inside = (p and mn and inBox(p, mn, mx)) or false
                if marks[inst].inside then inside = inside + 1 else other = other + 1 end
            end
        end
        return inside, other
    end

    local function respawnToLobby()
        N.log("Tidak ada di Police, respawn ke lobby...")
        local old = lp.Character
        local hum = N.getChar()
        if hum then pcall(function() hum.Health = 0 end) end
        pcall(function() old:BreakJoints() end)
        local ok = N.waitFor(function()
            return lp.Character ~= old and N.getChar() and boardNear()
        end, 60)
        if ok then
            genv.NVMXNight = false
            task.wait(2)
        end
        return ok
    end

    -- ===== langkah PART 2 =====
    table.insert(N.steps, { name = "Scan Helicopter Keys", run = function()
        clearMarks()
        if not N.waitFor(N.getChar, 15) then return false, "karakter belum siap" end
        N.log("Memuat town...")
        task.wait(4)
        local area, mn, mx
        N.waitFor(function()
            area, mn, mx = findArea()
            return area
        end, 90)
        if not area then return false, "Police Station tidak ditemukan" end

        local t0, notified = os.clock(), false
        while N.active() do
            local inside, other = scan(mn, mx)
            N.log("Police: " .. inside .. " | tempat lain: " .. other)
            if inside > 0 and not notified then
                notified = true
                pcall(function()
                    game:GetService("StarterGui"):SetCore("SendNotification", {
                        Title = "NVMX", Text = "Helicopter Keys ADA di Police Station!", Duration = 8,
                    })
                end)
            end
            if not notified and retryOn and os.clock() - t0 >= CONFIG.ScanWait then
                clearMarks()
                if not respawnToLobby() then return false, "tidak kembali ke lobby" end
                N.again = true
                return true
            end
            task.wait(1)
        end
        clearMarks()
        return true
    end })

    local oldShutdown = N.shutdown
    function N.shutdown()
        renderConn:Disconnect()
        overlay:Destroy()
        oldShutdown()
    end

    local scanBtn = N.mk("TextButton", 186, 28, "SCAN SAJA (sudah di town)", GRAY)
    scanBtn.MouseButton1Click:Connect(function()
        genv.NVMXNight = true
        N.start()
    end)

    -- lanjut scan otomatis setelah Update
    task.spawn(function()
        task.wait(1)
        if N.alive and N.inTown() then N.start() end
    end)
end
