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
    local btn = mk("TextButton", 38, 34, "START", GREEN)

    function N.log(s)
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

    N.vimClick = vimClick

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
        btn.Text, btn.BackgroundColor3 = "START", GREEN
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
        btn.Text, btn.BackgroundColor3 = "STOP", RED
        task.spawn(function()
            local putaran = 0
            while N.active() do
                putaran = putaran + 1
                N.log("=== Putaran " .. putaran .. " ===")
                N.again = false
                local ok = runOnce()
                if not N.active() then break end
                -- selesai atau gagal: kembali ke lobby lalu ulangi
                if not N.again then
                    N.log(ok and "Putaran selesai, respawn..." or "Gagal, respawn lalu coba lagi...")
                    task.wait(5)
                    if N.active() and N.respawn then pcall(N.respawn) end
                end
                task.wait(1)
            end
            if not N.running and N.alive then N.log("Dihentikan") end
            busy = false
            if N.alive then reset() end
        end)
    end

    btn.MouseButton1Click:Connect(function()
        if busy then
            N.running = false
            if N.stopPlaying then N.stopPlaying() end
            return
        end
        if N.isRecording() then N.log("STOP & SIMPAN rekaman dulu") return end
        if not N.hasRoute() then N.log("Belum ada rekaman. REKAM dulu di town") return end
        -- kalau Job Board tidak ada di dekat karakter, anggap sudah di town
        local prompt, pos = N.findPrompt()
        local _, hrp = N.getChar()
        genv.NVMXNight = not (prompt and hrp and (pos - hrp.Position).Magnitude < 150)
        N.start()
    end)

    function N.shutdown()
        N.alive, N.running = false, false
        gui:Destroy()
    end

end

-- ============================================================
-- PART 2: scan Helicopter Keys di town + tombol Update
-- HIJAU = di Police Station, KUNING = tempat lain di town
-- ============================================================
do
    local CONFIG = {
        Version = "v0.4",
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

    local retryOn = CONFIG.AutoRetry

    -- URL raw (opsional), dipakai untuk lanjut otomatis setelah pindah server
    local function getUrl()
        local u = genv.NVMXUrl or CONFIG.ScriptUrl
        if u == "" then pcall(function() u = readfile("nvmx_url.txt") end) end
        return (string.gsub(u or "", "%s", ""))
    end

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

    -- kunci asli harus terlihat; titik spawn / tempat kunci yang kosong tidak dihitung
    local function realKey(d)
        local n = norm(d.Name)
        for _, w in ipairs({ "spawn", "holder", "stand", "slot", "door", "lock", "sound", "gui" }) do
            if string.find(n, w, 1, true) then return false end
        end
        if d:IsA("BasePart") then return d.Transparency < 0.95 end
        for _, p in ipairs(d:GetDescendants()) do
            if p:IsA("BasePart") and p.Transparency < 0.95 then return true end
        end
        return false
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
            if isKey(d) and d.Parent and realKey(d) and not skip(d, board, mn, mx) then found[d] = true end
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
        local old = lp.Character
        local hum = N.getChar()
        if hum then pcall(function() hum.Health = 0 end) end
        pcall(function() old:BreakJoints() end)
        local lastClick, tries = 0, 0
        local ok = N.waitFor(function()
            -- layar "YOU WENT DOWN": langsung tekan Continue (bukan REVIVE)
            if os.clock() - lastClick > 1 then
                local b = N.findButton("continue")
                if b then
                    lastClick, tries = os.clock(), tries + 1
                    N.log("Tekan Continue")
                    if tries == 1 then N.click(b) else N.vimClick(b) end
                end
            end
            return lp.Character ~= old and N.getChar() and boardNear()
        end, 60)
        if ok then
            genv.NVMXNight = false
            task.wait(2)
        end
        return ok
    end

    function N.respawn()
        clearMarks()
        return respawnToLobby()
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
        N.rescan = function() scan(mn, mx) end
        N.isKey = isKey
        N.keys = function()
            local list = {}
            for inst, m in pairs(marks) do
                if m.inside then list[#list + 1] = inst end
            end
            return list
        end

        local t0, hits = os.clock(), 0
        while N.active() do
            local inside, other = scan(mn, mx)
            N.log("Police: " .. inside .. " | tempat lain: " .. other)
            -- harus terdeteksi 2 kali berturut-turut
            hits = (inside > 0) and hits + 1 or 0 -- hanya kunci di Police
            if hits >= 2 then
                -- catat objek yang dianggap kunci, di layar dan di file nvmx_kunci.txt
                local report = {}
                local _, me = N.getChar()
                for inst, m in pairs(marks) do
                  if m.inside then
                    local p = posOf(inst)
                    local parentName = inst.Parent and inst.Parent.Name or "?"
                    N.log("Kunci: " .. parentName .. " > " .. inst.Name .. " (" .. inst.ClassName .. ")")
                    report[#report + 1] = inst:GetFullName() .. " | " .. inst.ClassName
                        .. " | posisi " .. tostring(p)
                        .. " | jarak " .. tostring(p and me and math.floor((p - me.Position).Magnitude))
                    print("[NVMX kunci] " .. report[#report])
                  end
                end
                pcall(function() writefile("nvmx_kunci.txt", table.concat(report, "\n")) end)
                N.log("Helikey ADA di Police, jalankan rekaman")
                return true
            end
            if retryOn and hits == 0 and os.clock() - t0 >= CONFIG.ScanWait then
                N.log("Tidak ada Helikey di Police, respawn ke lobby...")
                clearMarks()
                if not respawnToLobby() then return false, "tidak kembali ke lobby" end
                N.again = true
                return true
            end
            task.wait(1)
        end
        return false
    end })

    table.insert(N.steps, { name = "Jalankan rekaman", run = function()
        if N.again then return true end -- baru respawn, ulangi dari lobby
        return N.playRoute()
    end })

    local oldShutdown = N.shutdown
    function N.shutdown()
        renderConn:Disconnect()
        overlay:Destroy()
        oldShutdown()
    end

    -- lanjut otomatis setelah pindah server
    task.spawn(function()
        task.wait(1)
        if N.alive and N.inTown() then N.start() end
    end)
end

do
    local genv = (getgenv and getgenv()) or _G
    if genv.NVMXRec then pcall(genv.NVMXRec.shutdown) end
    local N = genv.NVMX
    local Players = game:GetService("Players")
    local UIS = game:GetService("UserInputService")
    local Http = game:GetService("HttpService")
    local PPS = game:GetService("ProximityPromptService")
    local lp = Players.LocalPlayer
    local FILE = "nvmx_rute.json"
    local VERSI = "v3.6 (01-01-2027)"
    local JARAK_KUNCI = 10 -- stud; sedekat ini Helikey diambil dulu
    local TOMBOL_JONGKOK = "LeftControl"
    local JONGKOK_DITAHAN = false -- false = CTRL sekali tekan (toggle), true = harus ditahan
    local JARAK_PINTU = 8 -- stud; sedekat ini kamera dikunci ke prompt pintu
    local JEDA_PUKUL = 4 -- detik diam setelah memukul sebelum jalan lagi
    local Run = game:GetService("RunService")
    local CAM_BIND = "NVMXKamera"

    local route = genv.NVMXRoute or {}
    local recording, playing = false, false
    local conns, charConns = {}, {}

    local GREEN, RED = Color3.fromRGB(60, 140, 70), Color3.fromRGB(170, 60, 60)
    local BLUE, DARK = Color3.fromRGB(60, 110, 200), Color3.fromRGB(22, 22, 26)

    -- ===== UI (di sebelah kanan panel utama) =====
    local function place(o, y)
        o.Position = UDim2.new(0, 20, 0.2, y)
        return o
    end
    place(N.mk("TextLabel", 0, 20, "NVMX " .. VERSI, DARK), -22)
    local recBtn = place(N.mk("TextButton", 0, 34, "REKAM", RED), 0)
    local logBox = place(N.mk("TextLabel", 0, 130, "", DARK), 76)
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
        for _, o in ipairs(N.gui:GetChildren()) do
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
                    add({ k = "p", x = last.X, y = last.Y, z = last.Z, fast = h.WalkSpeed > baseSpeed * 1.15,
                        shift = (UIS:IsKeyDown(Enum.KeyCode.LeftShift) and "LeftShift")
                            or (UIS:IsKeyDown(Enum.KeyCode.RightShift) and "RightShift") or false },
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
        local checkT, checkPos, side = os.clock(), nil, 1
        while playing and os.clock() - t0 < 2.5 do
            local hum, hrp = N.getChar()
            if not hum then return false end
            local d = hrp.Position - pos
            if Vector3.new(d.X, 0, d.Z).Magnitude < 2 then return true end
            hum:MoveTo(pos)
            -- terhalang (mis. daun pintu): mundur sedikit lalu geser, bergantian kiri/kanan
            checkPos = checkPos or hrp.Position
            if os.clock() - checkT > 0.5 then
                if (hrp.Position - checkPos).Magnitude < 0.8 then
                    log("terhalang, geser " .. (side > 0 and "kanan" or "kiri"))
                    local ahead = Vector3.new(-d.X, 0, -d.Z).Unit
                    local right = Vector3.new(-ahead.Z, 0, ahead.X)
                    hum:MoveTo(hrp.Position + right * side * 3.5 - ahead * 1.5)
                    task.wait(0.45)
                    side = -side
                end
                checkT, checkPos = os.clock(), nil
            end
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
    local holding = false -- true = sedang tahan E di pintu terkunci

    local function setCam(look)
        local cam = workspace.CurrentCamera
        local focus = cam.Focus.Position
        local dist = (cam.CFrame.Position - focus).Magnitude
        cam.CFrame = CFrame.lookAt(focus - look * dist, focus)
    end

    local opened = {} -- pintu yang sudah diproses saat putar ini

    local doneSpots = {} -- posisi pintu yang sudah dibuka

    local function isDone(prompt, pos)
        local text = string.lower(prompt.ActionText)
        if text:find("close") or text:find("tutup") then return true end -- pintu sudah terbuka
        for _, p in ipairs(doneSpots) do
            if (p - pos).Magnitude < 6 then return true end
        end
        return false
    end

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
                if d.Name == "DoorPrompt" or d.Name == "LockPrompt" then list[#list + 1] = d end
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
            if dist and dist <= bestD and not isDone(d, pos) then best, bestD = d, dist end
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
        task.wait(0.15) -- tunggu prompt muncul di layar

        local began, done = false, false
        local c1 = prompt.PromptButtonHoldBegan:Connect(function() began = true end)
        local c2 = prompt.Triggered:Connect(function() done = true end)
        local key = prompt.KeyboardKeyCode.Name
        for attempt = 1, 3 do
            if done or not playing or not prompt.Parent or not prompt.Enabled then break end
            log("tahan " .. key .. " " .. prompt.HoldDuration .. " dtk (percobaan " .. attempt .. ")")
            began = false
            sendKey(key, true)
            task.wait(0.15)
            local useKey = began
            if not useKey then -- tombol tidak diterima, pakai cara langsung
                sendKey(key, false)
                pcall(function() prompt:InputHoldBegin() end)
            end
            local t0 = os.clock()
            while playing and not done and os.clock() - t0 < prompt.HoldDuration + 0.4 do task.wait(0.03) end
            if useKey then sendKey(key, false) else pcall(function() prompt:InputHoldEnd() end) end
            if not done then task.wait(0.3) end
        end
        c1:Disconnect()
        c2:Disconnect()
        log(done and "prompt berhasil ditahan" or "tahan prompt TIDAK terpicu")
        return done
    end

    -- ===== ambil Helikey =====
    local keyTarget = nil -- kunci yang sedang dikunci kamera
    local tried = {}
    local leave = {} -- kunci yang sudah diambil / di-drop, jangan disentuh lagi
    local dropConn = nil

    local function keyPosSafe(k)
        if k:IsA("BasePart") then return k.Position end
        if k:IsA("Model") then return k:GetPivot().Position end
        local part = k:FindFirstChildWhichIsA("BasePart", true)
        return part and part.Position or nil
    end

    -- kunci yang tiba-tiba muncul di dekat karakter = hasil drop
    local function watchDrops()
        return workspace.DescendantAdded:Connect(function(d)
            if not (N.isKey and N.isKey(d)) then return end
            task.wait(0.1)
            local _, hrp = N.getChar()
            local pos = d.Parent and keyPosSafe(d)
            if hrp and pos and (pos - hrp.Position).Magnitude <= 15
                and not (lp.Character and d:IsDescendantOf(lp.Character)) then
                leave[d] = true
                log("Helikey di-drop, dibiarkan")
            end
        end)
    end

    local function keyPos(k)
        if k:IsA("BasePart") then return k.Position end
        if k:IsA("Model") then return k:GetPivot().Position end
        local part = k:FindFirstChildWhichIsA("BasePart", true)
        return part and part.Position or nil
    end

    -- sudah diambil = hilang dari dunia atau pindah ke karakter / tas
    local function taken(k)
        return not k:IsDescendantOf(workspace) or (lp.Character ~= nil and k:IsDescendantOf(lp.Character))
    end

    local function keyPrompt(k)
        local own = k:FindFirstChildWhichIsA("ProximityPrompt", true)
        if own then return own end
        local target, best, bestD = keyPos(k), nil, 5
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("ProximityPrompt") and d.Parent then
                local part = d.Parent
                local pos = part:IsA("Attachment") and part.WorldPosition
                    or (part:IsA("Model") and part:GetPivot().Position)
                    or (part:IsA("BasePart") and part.Position)
                local dist = pos and target and (pos - target).Magnitude
                if dist and dist < bestD then best, bestD = d, dist end
            end
        end
        return best
    end

    local function nearKey()
        local _, hrp = N.getChar()
        if not hrp or not N.keys then return nil end
        for _, k in ipairs(N.keys()) do
            local pos = not leave[k] and not taken(k) and keyPos(k)
            if pos and (pos - hrp.Position).Magnitude <= JARAK_KUNCI
                and os.clock() - (tried[k] or -100) > 10 then
                return k
            end
        end
        return nil
    end

    local function crouch(on)
        if JONGKOK_DITAHAN then
            sendKey(TOMBOL_JONGKOK, on)
        else
            sendKey(TOMBOL_JONGKOK, true)
            task.wait(0.1)
            sendKey(TOMBOL_JONGKOK, false)
        end
        task.wait(0.4)
    end

    -- atur jarak: cukup dekat untuk prompt, tapi jangan sampai di atas kunci
    local function standOff(target, reach)
        local t0 = os.clock()
        while playing and os.clock() - t0 < 5 do
            local hum, hrp = N.getChar()
            if not hum then return end
            local away = Vector3.new(hrp.Position.X - target.X, 0, hrp.Position.Z - target.Z)
            local dir = away.Magnitude > 0.1 and away.Unit or -hrp.CFrame.LookVector
            if (hrp.Position - target).Magnitude > reach and away.Magnitude > 4 then
                hum:MoveTo(Vector3.new(target.X, hrp.Position.Y, target.Z) + dir * 4)
            elseif away.Magnitude < 3 then -- terlalu di atas kunci, mundur
                hum:MoveTo(Vector3.new(target.X, hrp.Position.Y, target.Z) + dir * 4)
                if os.clock() - t0 > 1.5 then break end
            else
                break
            end
            task.wait(0.05)
        end
        local hum, hrp = N.getChar()
        if hum then hum:MoveTo(hrp.Position) end
    end

    local function pickupKey(k, held)
        local hum, hrp = N.getChar()
        if not hum then return end
        local back = hrp.Position
        tried[k] = os.clock()
        keyTarget = k
        log("Helikey dekat, ambil dulu")
        local prompt = keyPrompt(k)
        local reach = prompt and math.max(prompt.MaxActivationDistance - 1, 4) or 6
        local shift = (held.LeftShift and "LeftShift") or (held.RightShift and "RightShift")
        if shift then sendKey(shift, false) end -- jangan lari saat ambil kunci
        local target = keyPos(k)
        if target then standOff(target, reach) end
        local alreadyDown = held[TOMBOL_JONGKOK]
        if not alreadyDown then crouch(true) end

        for _ = 1, 3 do
            if not playing or taken(k) then break end
            local name = prompt and prompt.KeyboardKeyCode.Name or "E"
            local hold = (prompt and prompt.HoldDuration or 0) + 0.5
            sendKey(name, true)
            local t0 = os.clock()
            while playing and not taken(k) and os.clock() - t0 < hold do task.wait(0.1) end
            sendKey(name, false)
            task.wait(0.5)
            if not taken(k) and prompt and prompt.Parent then -- cadangan kalau tombol tidak masuk
                if type(fireproximityprompt) == "function" then
                    pcall(fireproximityprompt, prompt)
                else
                    pcall(function() prompt:InputHoldBegin() end)
                    task.wait(hold)
                    pcall(function() prompt:InputHoldEnd() end)
                end
                task.wait(0.5)
            end
        end

        if taken(k) then leave[k] = true end
        log(taken(k) and "Helikey SUDAH diambil" or "Helikey belum terambil, coba lagi nanti")
        keyTarget, camLook = nil, nil
        if not alreadyDown then crouch(false) end -- berdiri lagi
        if playing then N.walkTo(back, 3) end -- kembali ke rute
        if playing and shift then sendKey(shift, true) end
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

    -- susunan pintu di game: Model Door > (part Door > DoorPrompt) + (part Knob > LockPrompt)
    local function isCloseText(text)
        return string.lower(text):find("close") ~= nil
    end

    local DOOR_TEXT = { Open = true, Close = true, ["Pick Lock"] = true, Unlock = true }

    local function findDoorModel(e)
        if not DOOR_TEXT[e.text] then return nil end
        local target = Vector3.new(e.x, e.y, e.z)
        local best, bestD = nil, 6
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("ProximityPrompt") and (d.Name == "DoorPrompt" or d.Name == "LockPrompt") then
                local pos = promptPos(d)
                local dist = pos and (pos - target).Magnitude
                if dist and dist < bestD then best, bestD = d.Parent.Parent, dist end
            end
        end
        return best
    end

    -- "open" = sudah terbuka, "closed" = tidak terkunci, "locked" = harus di-pick
    local function doorState(model)
        local lock
        for _, d in ipairs(model:GetDescendants()) do
            if d:IsA("ProximityPrompt") and d.Enabled then
                if d.Name == "DoorPrompt" then
                    return isCloseText(d.ActionText) and "open" or "closed", d
                elseif d.Name == "LockPrompt" and (not lock or d.ActionText == "Pick Lock") then
                    lock = d
                end
            end
        end
        if lock then return "locked", lock end
        return nil
    end

    -- tekan E seperti pemain dulu; cara lain hanya kalau tidak masuk
    local function press(prompt)
        local hum, hrp = N.getChar()
        local pos = promptPos(prompt)
        if not hum or not pos then return end
        if (pos - hrp.Position).Magnitude > prompt.MaxActivationDistance - 1 then
            N.walkTo(pos, prompt.MaxActivationDistance - 2)
        end

        -- prompt yang harus ditahan tidak bisa dibuka dengan sekali tekan
        if prompt.HoldDuration > 0 then holdPrompt(prompt) return end

        local text, fired = prompt.ActionText, false
        local conn = prompt.Triggered:Connect(function() fired = true end)
        local function worked()
            local t0 = os.clock()
            repeat
                if fired or not prompt.Parent or not prompt.Enabled or prompt.ActionText ~= text then return true end
                task.wait(0.05)
            until os.clock() - t0 > 0.6
            return false
        end

        local key = prompt.KeyboardKeyCode.Name
        sendKey(key, true)
        task.wait(0.1)
        sendKey(key, false)
        local ok = worked()
        if not ok then
            log("tombol " .. key .. " tidak masuk, coba cara lain")
            pcall(function() prompt:InputHoldBegin() end)
            task.wait(0.15)
            pcall(function() prompt:InputHoldEnd() end)
            ok = worked()
        end
        if not ok and type(fireproximityprompt) == "function" then
            pcall(fireproximityprompt, prompt)
            ok = worked()
        end
        conn:Disconnect()
        if not ok then log("prompt '" .. text .. "' tidak terpicu") end
    end

    local function aimAt(prompt)
        local target = promptPos(prompt)
        if target then
            camLook = lookTo(target)
            setCam(camLook)
            task.wait(0.1)
        end
    end

    local function equipLockpick()
        local hum = N.getChar()
        local bag = lp:FindFirstChildOfClass("Backpack")
        if not hum then return end
        for _, t in ipairs(bag and bag:GetChildren() or {}) do
            local n = string.lower(t.Name):gsub("%s", "")
            if t:IsA("Tool") and n:find("lockpick") then
                local before = lp.Character:FindFirstChildOfClass("Tool")
                hum:EquipTool(t)
                log("pegang " .. t.Name)
                task.wait(0.15)
                return function() -- kembalikan barang sebelumnya
                    hum:UnequipTools()
                    if before and before.Parent == bag then hum:EquipTool(before) end
                end
            end
        end
    end

    -- pintu terkunci: E ditahan terus sampai status pintu berubah
    local function holdLock(model, prompt)
        local hum, hrp = N.getChar()
        local pos = promptPos(prompt)
        if not hum or not pos then return end
        if (pos - hrp.Position).Magnitude > prompt.MaxActivationDistance - 1 then
            N.walkTo(pos, prompt.MaxActivationDistance - 2)
        end
        hum, hrp = N.getChar()
        if not hum then return end
        hum:MoveTo(hrp.Position)
        holding = true
        aimAt(prompt)

        local text, key = prompt.ActionText, prompt.KeyboardKeyCode.Name
        local function changed()
            local state, now = doorState(model)
            return state ~= "locked" or now ~= prompt or prompt.ActionText ~= text
        end
        for attempt = 1, 3 do
            if not playing or changed() then break end
            log("tahan " .. key .. " sampai terbuka (percobaan " .. attempt .. ")")
            local began = false
            local conn = prompt.PromptButtonHoldBegan:Connect(function() began = true end)
            sendKey(key, true)
            task.wait(0.2)
            conn:Disconnect()
            local direct = not began and prompt.HoldDuration > 0
            if direct then pcall(function() prompt:InputHoldBegin() end) end
            local t0 = os.clock()
            while playing and not changed() and os.clock() - t0 < prompt.HoldDuration + 15 do task.wait(0.05) end
            sendKey(key, false)
            if direct then pcall(function() prompt:InputHoldEnd() end) end
            task.wait(0.3)
        end
        holding = false
    end

    local function handleDoor(model, wantClose)
        -- terkunci: pick dulu, kalau pintunya belum ikut terbuka baru tekan Open
        for _ = 1, 3 do
            if not playing then return end
            local state, prompt = doorState(model)
            if not state then log("pintu tidak punya prompt aktif") return end
            opened[prompt] = true
            if wantClose then
                if state == "open" then aimAt(prompt) press(prompt) end
                return
            end
            if state == "open" then log("pintu terbuka") return end

            aimAt(prompt)
            if state == "locked" then
                log("pintu TERKUNCI, pick lock")
                local restore = equipLockpick()
                holdLock(model, prompt)
                if restore then restore() end
            else
                log("pintu tidak terkunci, buka")
                press(prompt)
            end

            local t0, now = os.clock(), state
            while playing and now == state and os.clock() - t0 < 2 do
                task.wait(0.05)
                now = doorState(model)
            end
            if now == state then log("pintu tidak berubah") return end
            task.wait(0.4) -- beri waktu pintu mengayun sebelum jalan
        end
    end

    local function doPrompt(e)
        local model = findDoorModel(e)
        if model then
            handleDoor(model, isCloseText(e.text))
            return
        end

        local prompt = findPromptAt(e)
        if not prompt or not prompt.Enabled then
            log("prompt '" .. e.text .. "' tidak ada, lewati")
            return
        end
        opened[prompt] = true
        aimAt(prompt)
        if prompt.HoldDuration > 0 then holdPrompt(prompt) else press(prompt) end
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
        local hasShift, hasClick = false, false
        for _, e in ipairs(route) do
            if (e.k == "key" and e.key:find("Shift")) or e.shift then hasShift = true end
            if e.k == "click" then hasClick = true end
        end

        task.spawn(function()
            local held, stuck, prevT = {}, 0, nil
            local mouse = nil -- posisi klik yang sedang ditahan
            local lastHit, needPress = nil, false
            camLook = nil
            opened, doneSpots = {}, {}
            keyTarget, tried, leave = nil, {}, {}
            if dropConn then dropConn:Disconnect() end
            dropConn = watchDrops()
            task.spawn(function() -- kunci yang baru termuat ikut terdeteksi
                while playing and N.alive do
                    if N.rescan then pcall(N.rescan) end
                    task.wait(3)
                end
            end)
            local doors, door, lastScan, lastPick = {}, nil, -10, 0
            -- dipasang setelah kamera bawaan supaya arahnya tidak ditimpa
            Run:BindToRenderStep(CAM_BIND, Enum.RenderPriority.Camera.Value + 1, function(dt)
                -- jangan pindahkan kamera selagi E ditahan
                if holding and camLook then setCam(camLook) return end
                local kp = keyTarget and keyTarget:IsDescendantOf(workspace) and keyPos(keyTarget)
                if kp then
                    setCam(lookTo(kp))
                    return
                end
                if os.clock() - lastScan > 3 then lastScan, doors = os.clock(), doorPrompts() end
                if os.clock() - lastPick > 0.2 then lastPick, door = os.clock(), nearestDoor(doors) end
                -- saat memukul, arah rekaman yang dipakai
                local fighting = mouse or (lastHit and os.clock() - lastHit < 1)
                local pos = door and not fighting and not opened[door] and door.Enabled and promptPos(door)
                if pos and not isDone(door, pos) then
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
                local k = nearKey()
                if k then pickupKey(k, held) needPress = true end
                if not playing then break end
                if e.k == "p" then
                    -- kalau sprint direkam lewat tombol di layar, pakai Shift
                    if not hasShift and e.fast ~= (held.LeftShift or false) then
                        held.LeftShift = e.fast or nil
                        sendKey("LeftShift", e.fast)
                    end
                    -- samakan Shift dengan kondisi saat direkam (ditahan / dilepas)
                    if hasShift and e.shift ~= nil then
                        for _, name in ipairs({ "LeftShift", "RightShift" }) do
                            local want = e.shift == name
                            if want ~= (held[name] or false) then
                                held[name] = want or nil
                                sendKey(name, want)
                                if want then needPress = true end
                            end
                        end
                    end
                    if lastHit then
                        needPress = true
                        local _, root = N.getChar()
                        if root then hum:MoveTo(root.Position) end
                        while playing and os.clock() - lastHit < JEDA_PUKUL do task.wait(0.1) end
                        lastHit = nil
                        if not playing then break end
                    end
                    local shift = needPress and ((held.LeftShift and "LeftShift") or (held.RightShift and "RightShift"))
                    needPress = false
                    if moveTo(Vector3.new(e.x, e.y, e.z), shift) then stuck = 0 else stuck = stuck + 1 end
                    if stuck >= 5 then log("Macet di langkah #" .. i .. ", berhenti") break end
                else
                    local prev = route[i - 1]
                    -- kamera saat berjalan tidak perlu ditunggu, supaya jalan tidak tersendat
                    if prevT and e.k ~= "prompt" and not (e.k == "cam" and prev and prev.k == "p") then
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
                        needPress = true -- tekan ulang Shift setelah berhenti di pintu
                        -- lepas kamera, jangan dikunci lagi ke pintu ini
                        doneSpots[#doneSpots + 1] = Vector3.new(e.x, e.y, e.z)
                        camLook = nil
                    end
                end
                prevT = e.t
            end
            local lastKey = playing and nearKey()
            if lastKey then pickupKey(lastKey, held) end
            keyTarget = nil
            if dropConn then dropConn:Disconnect() dropConn = nil end
            for key in pairs(held) do sendKey(key, false) end
            if mouse then sendClick(mouse.x, mouse.y, false) end
            Run:UnbindFromRenderStep(CAM_BIND)
            playing = false
            log("Putar selesai")
        end)
    end

    N.log = log
    N.stopPlaying = stopPlaying
    function N.isRecording() return recording end
    function N.hasRoute()
        for _, e in ipairs(route) do
            if e.k == "p" then return Vector3.new(e.x, e.y, e.z) end
        end
        return nil
    end

    -- jalan ke titik awal, putar, tunggu sampai selesai
    function N.playRoute()
        local first = N.hasRoute()
        if not first then return false, "belum ada rekaman" end
        log("Menuju titik awal rekaman")
        if not N.walkTo(first, 6) then return false, "tidak bisa ke titik awal rekaman" end
        play()
        if not playing then return false, "rekaman tidak bisa diputar" end
        while playing do
            if not N.active() then stopPlaying() end
            task.wait(0.2)
        end
        return true
    end

    recBtn.MouseButton1Click:Connect(function()
        if N.running then log("Tekan STOP dulu") return end
        if recording then stopRecording() else startRecording() end
    end)

    local oldShutdown = N.shutdown
    function N.shutdown()
        stopRecording()
        stopPlaying()
        oldShutdown()
    end

    local p, a = counts(route)
    log(p > 0 and ("Rekaman dimuat: " .. p .. " titik, " .. a .. " aksi") or "Belum ada rekaman")
end
