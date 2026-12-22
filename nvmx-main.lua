-- Auto JobBoard
-- Riwayat versi:
--   v0.3.0 (23 Des 2026): langkah 3 = klik "Start the night" (dicek sampai UI tertutup)
--   v0.2.0 (23 Des 2026): langkah 2 = klik tab "Towns" di UI Job Board (+ opsional pilih kota)
--   v0.1.0 (20 Des 2026): jalan otomatis ke JobBoard lalu tekan ProximityPrompt-nya
local VERSION = "v0.3.0"
local BUILD_DATE = "23 Des 2026"

local CONFIG = {
    TargetName = "JobBoard",   -- bisa diubah juga lewat kotak di UI
    TownName = "",             -- opsional: nama kota yang dipilih setelah tab Towns (mis. North Pole)
}

local function notify(title, text)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = title, Text = text, Duration = 5
        })
    end)
    print("[" .. title .. "] " .. text)
end
notify("Auto JobBoard " .. VERSION, "Script JALAN (build " .. BUILD_DATE .. ")")

local function main()
    -- matikan instance lama kalau dijalankan ulang
    local genv = (getgenv and getgenv()) or _G
    if genv.AutoJobBoardKill then pcall(genv.AutoJobBoardKill) end

    local Players = game:GetService("Players")
    local PFS = game:GetService("PathfindingService")
    local UIS = game:GetService("UserInputService")
    local lp = Players.LocalPlayer

    local alive = true
    local running = false

    local function norm(str)
        local r = string.gsub(string.lower(tostring(str)), "[%s_%-%.]", "")
        return r
    end

    -- ===== parent GUI =====
    local parentGui
    pcall(function() if gethui then parentGui = gethui() end end)
    if not parentGui then
        local ok, cg = pcall(function() return game:GetService("CoreGui") end)
        if ok and cg then parentGui = cg end
    end
    if not parentGui then parentGui = lp:WaitForChild("PlayerGui") end
    local old = parentGui:FindFirstChild("AutoJobBoardGui")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "AutoJobBoardGui"
    gui.ResetOnSpawn = false
    gui.Parent = parentGui

    -- ===== UI =====
    local WHITE = Color3.fromRGB(255, 255, 255)
    local function mk(class, parent, props)
        local o = Instance.new(class)
        for k, v in pairs(props) do o[k] = v end
        o.Parent = parent
        return o
    end

    local win = mk("Frame", gui, {
        Size = UDim2.new(0, 300, 0, 300), Position = UDim2.new(0, 20, 0.25, 0),
        BackgroundColor3 = Color3.fromRGB(22, 22, 26), BorderSizePixel = 0,
    })
    local title = mk("TextLabel", win, {
        Size = UDim2.new(1, -70, 0, 30), Position = UDim2.new(0, 8, 0, 0),
        BackgroundTransparency = 1, Text = "Auto JobBoard " .. VERSION, TextColor3 = WHITE,
        TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBold,
        TextSize = 15, Active = true,
    })
    local function smallBtn(text, xOff)
        return mk("TextButton", win, {
            Size = UDim2.new(0, 28, 0, 24), Position = UDim2.new(1, xOff, 0, 3),
            Text = text, BackgroundColor3 = Color3.fromRGB(55, 55, 65), TextColor3 = WHITE,
            Font = Enum.Font.Gotham, TextSize = 13, BorderSizePixel = 0,
        })
    end
    local closeBtn = smallBtn("X", -32)
    local minBtn = smallBtn("-", -64)

    local targetBox = mk("TextBox", win, {
        Size = UDim2.new(1, -16, 0, 28), Position = UDim2.new(0, 8, 0, 34),
        BackgroundColor3 = Color3.fromRGB(40, 40, 48), TextColor3 = WHITE,
        PlaceholderText = "Nama target (mis. JobBoard)", Text = CONFIG.TargetName,
        ClearTextOnFocus = false, Font = Enum.Font.Gotham, TextSize = 14, BorderSizePixel = 0,
    })
    local townBox = mk("TextBox", win, {
        Size = UDim2.new(1, -16, 0, 28), Position = UDim2.new(0, 8, 0, 66),
        BackgroundColor3 = Color3.fromRGB(40, 40, 48), TextColor3 = WHITE,
        PlaceholderText = "Kota (opsional, mis. North Pole)", Text = CONFIG.TownName,
        ClearTextOnFocus = false, Font = Enum.Font.Gotham, TextSize = 14, BorderSizePixel = 0,
    })
    local startBtn = mk("TextButton", win, {
        Size = UDim2.new(1, -16, 0, 32), Position = UDim2.new(0, 8, 0, 100),
        BackgroundColor3 = Color3.fromRGB(60, 140, 70), TextColor3 = WHITE, Text = "MULAI",
        Font = Enum.Font.GothamBold, TextSize = 15, BorderSizePixel = 0,
    })
    local status = mk("TextLabel", win, {
        Size = UDim2.new(1, -16, 0, 18), Position = UDim2.new(0, 8, 0, 136),
        BackgroundTransparency = 1, TextColor3 = Color3.fromRGB(170, 170, 180),
        TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Gotham,
        TextSize = 12, Text = "Status: siap",
    })
    local logBox = mk("TextLabel", win, {
        Size = UDim2.new(1, -16, 1, -162), Position = UDim2.new(0, 8, 0, 156),
        BackgroundColor3 = Color3.fromRGB(30, 30, 36), BorderSizePixel = 0,
        TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top, Font = Enum.Font.Gotham,
        TextSize = 12, TextWrapped = true, Text = "",
    })

    -- drag lewat judul
    do
        local dragging, dragStart, startPos
        title.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1
                or i.UserInputType == Enum.UserInputType.Touch then
                dragging, dragStart, startPos = true, i.Position, win.Position
            end
        end)
        UIS.InputChanged:Connect(function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement
                or i.UserInputType == Enum.UserInputType.Touch) then
                local d = i.Position - dragStart
                win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
                                         startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end)
        UIS.InputEnded:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1
                or i.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end)
    end

    local logLines = {}
    local function log(s)
        logLines[#logLines + 1] = tostring(s)
        local from = math.max(1, #logLines - 8)
        logBox.Text = table.concat(logLines, "\n", from, #logLines)
        print("[AutoJobBoard] " .. tostring(s))
    end
    local function setStatus(s) status.Text = "Status: " .. s end

    -- ===== util karakter =====
    local function getChar()
        local ch = lp.Character
        if not ch then return nil end
        local hum = ch:FindFirstChildOfClass("Humanoid")
        local hrp = ch:FindFirstChild("HumanoidRootPart")
        if hum and hrp and hum.Health > 0 then return hum, hrp end
        return nil
    end

    local function flatDist(a, b)
        return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
    end

    -- ===== cari prompt target =====
    local function promptPos(prompt)
        local p = prompt.Parent
        if p then
            if p:IsA("Attachment") then return p.WorldPosition end
            if p:IsA("BasePart") then return p.Position end
            if p:IsA("Model") then return p:GetPivot().Position end
        end
        local m = prompt:FindFirstAncestorOfClass("Model")
        if m then return m:GetPivot().Position end
        local bp = prompt:FindFirstAncestorWhichIsA("BasePart")
        return bp and bp.Position or nil
    end

    local function findPrompt()
        local q = norm(targetBox.Text or "")
        if q == "" then return nil end
        local _, hrp = getChar()
        local best, bestD = nil, math.huge
        local n = 0
        for _, d in ipairs(workspace:GetDescendants()) do
            n = n + 1
            if n % 1000 == 0 then task.wait() end
            if d:IsA("ProximityPrompt") then
                local hit = false
                local node = d
                for _ = 1, 4 do
                    if node and node ~= workspace and node ~= game then
                        if string.find(norm(node.Name), q, 1, true) then hit = true break end
                        node = node.Parent
                    end
                end
                if not hit then
                    if string.find(norm(d.ObjectText), q, 1, true)
                        or string.find(norm(d.ActionText), q, 1, true) then
                        hit = true
                    end
                end
                if hit then
                    local pp = promptPos(d)
                    local dist = (pp and hrp) and (pp - hrp.Position).Magnitude or 1e8
                    if dist < bestD then best, bestD = d, dist end
                end
            end
        end
        return best
    end

    -- ===== jalan =====
    -- return: true = sampai, false = macet/timeout, nil = dihentikan
    local function moveTo(pos, timeout)
        local hum, hrp = getChar()
        if not hum then return false end
        hum:MoveTo(pos)
        local t0 = os.clock()
        local lastPos, lastT = hrp.Position, os.clock()
        while os.clock() - t0 < timeout do
            if not running or not alive then return nil end
            hum, hrp = getChar()
            if not hum then return false end
            if flatDist(hrp.Position, pos) < 3.5 then return true end
            if os.clock() - lastT > 1 then
                if (hrp.Position - lastPos).Magnitude < 1.2 then
                    hum.Jump = true
                    hum:MoveTo(pos)
                end
                lastPos, lastT = hrp.Position, os.clock()
            end
            task.wait(0.1)
        end
        return false
    end

    local function reached(target, stopDist)
        local _, hrp = getChar()
        return hrp and (hrp.Position - target).Magnitude <= stopDist
    end

    local function walkTo(target, stopDist)
        for attempt = 1, 5 do
            if not running or not alive then return false end
            local hum, hrp = getChar()
            if not hum then
                setStatus("menunggu karakter...")
                task.wait(1)
            else
                if reached(target, stopDist) then return true end
                local path = PFS:CreatePath({
                    AgentRadius = 2, AgentHeight = 5, AgentCanJump = true, AgentCanClimb = true,
                })
                local okC = pcall(function() path:ComputeAsync(hrp.Position, target) end)
                if not (okC and path.Status == Enum.PathStatus.Success) then
                    local dir = Vector3.new(hrp.Position.X - target.X, 0, hrp.Position.Z - target.Z)
                    if dir.Magnitude > 1 then
                        okC = pcall(function()
                            path:ComputeAsync(hrp.Position, target + dir.Unit * 4)
                        end)
                    end
                end

                if okC and path.Status == Enum.PathStatus.Success then
                    local wps = path:GetWaypoints()
                    log("Jalur ok (" .. #wps .. " titik), percobaan " .. attempt)
                    setStatus("berjalan...")
                    for i, wp in ipairs(wps) do
                        if i > 1 then
                            local h = getChar()
                            if h and wp.Action == Enum.PathWaypointAction.Jump then h.Jump = true end
                            local r = moveTo(wp.Position, 4)
                            if r == nil then return false end
                            if r == false then break end -- macet, hitung ulang jalur
                            if reached(target, stopDist) then return true end
                        end
                    end
                else
                    log("Jalur gagal, jalan lurus ke target")
                    setStatus("jalan lurus...")
                    local r = moveTo(target, 15)
                    if r == nil then return false end
                end
                if reached(target, stopDist) then return true end
            end
        end
        return false
    end

    -- ===== tekan prompt =====
    local function pressPrompt(prompt)
        for attempt = 1, 3 do
            if not running or not alive then return false end
            local fired = false
            local conn = prompt.Triggered:Connect(function() fired = true end)
            if type(fireproximityprompt) == "function" then
                pcall(fireproximityprompt, prompt)
            else
                pcall(function() prompt:InputHoldBegin() end)
                task.wait((prompt.HoldDuration or 0) + 0.15)
                pcall(function() prompt:InputHoldEnd() end)
            end
            local t0 = os.clock()
            while not fired and os.clock() - t0 < 2 do task.wait(0.1) end
            conn:Disconnect()
            if fired then return true end
            log("Prompt belum terpicu (" .. attempt .. "/3)")
            task.wait(0.5)
        end
        return false
    end

    -- ===== util klik elemen GUI =====
    local GuiService = game:GetService("GuiService")

    local function guiVisible(obj)
        local cur = obj
        while cur and cur ~= game do
            if cur:IsA("GuiObject") and not cur.Visible then return false end
            if cur:IsA("ScreenGui") and not cur.Enabled then return false end
            cur = cur.Parent
        end
        return obj.AbsoluteSize.X > 0 and obj.AbsoluteSize.Y > 0
    end

    local function guiText(o)
        if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
            return (string.gsub(o.Text, "<[^>]+>", ""))
        end
        return nil
    end

    local function clickableOf(o)
        local cur = o
        for _ = 1, 5 do
            if not cur or cur:IsA("LayerCollector") then break end
            if cur:IsA("GuiButton") then return cur end
            cur = cur.Parent
        end
        return o
    end

    -- cari elemen GUI di PlayerGui: teks persis, nama persis, teks mengandung, nama mengandung
    local function findGui(q)
        local pg = lp:FindFirstChildOfClass("PlayerGui")
        if not pg then return nil end
        local desc = pg:GetDescendants()
        local passes = {
            function(d) local t = guiText(d) return t and norm(t) == q end,
            function(d) return d:IsA("GuiObject") and norm(d.Name) == q end,
            function(d) local t = guiText(d) return t and string.find(norm(t), q, 1, true) ~= nil end,
            function(d) return d:IsA("GuiObject") and string.find(norm(d.Name), q, 1, true) ~= nil end,
        }
        for _, test in ipairs(passes) do
            local first, firstBtn
            for _, d in ipairs(desc) do
                if d:IsA("GuiObject") and test(d) and guiVisible(d) then
                    first = first or d
                    if not firstBtn and clickableOf(d):IsA("GuiButton") then firstBtn = d end
                end
            end
            if firstBtn or first then return firstBtn or first end
        end
        return nil
    end

    local function dumpGui()
        local pg = lp:FindFirstChildOfClass("PlayerGui")
        local out = {}
        if pg then
            for _, d in ipairs(pg:GetDescendants()) do
                local t = guiText(d)
                if t and t ~= "" and #out < 14 and guiVisible(d) then
                    out[#out + 1] = string.sub(t, 1, 18)
                end
            end
        end
        log("Teks terlihat: " .. table.concat(out, " | "))
    end

    local function vimClick(obj)
        local ok, vim = pcall(function() return game:GetService("VirtualInputManager") end)
        if not ok or not vim then return false end
        local inset = GuiService:GetGuiInset()
        local sg = obj:FindFirstAncestorOfClass("ScreenGui")
        local oy = (sg and not sg.IgnoreGuiInset) and inset.Y or 0
        local c = obj.AbsolutePosition + obj.AbsoluteSize / 2
        local x, y = c.X, c.Y + oy
        pcall(function()
            vim:SendMouseMoveEvent(x, y, game)
            vim:SendMouseButtonEvent(x, y, 0, true, game, 0)
            task.wait(0.05)
            vim:SendMouseButtonEvent(x, y, 0, false, game, 0)
        end)
        return true
    end

    -- klik: handler langsung (getconnections/firesignal) dulu, mouse virtual sebagai cadangan
    local function clickGui(obj)
        if obj:IsA("GuiButton") then
            if type(getconnections) == "function" then
                for _, sig in ipairs({"MouseButton1Click", "Activated", "MouseButton1Down"}) do
                    local ok, conns = pcall(getconnections, obj[sig])
                    if ok and type(conns) == "table" and #conns > 0 then
                        for _, c in ipairs(conns) do
                            pcall(function() c:Fire() end)
                        end
                        return "handler " .. sig
                    end
                end
            end
            if type(firesignal) == "function" then
                pcall(firesignal, obj.MouseButton1Click)
                pcall(firesignal, obj.Activated)
                return "firesignal"
            end
        end
        if vimClick(obj) then return "mouse virtual" end
        return "gagal"
    end

    -- ===== DAFTAR LANGKAH =====
    -- Tiap langkah: {name = "...", run = function() ... return true/false end}
    -- Tambahkan langkah berikutnya di bawah langkah 1.
    local steps = {
        {
            name = "Jalan ke JobBoard & tekan prompt",
            run = function()
                log("Mencari '" .. tostring(targetBox.Text) .. "'...")
                setStatus("mencari target...")
                local prompt
                for _ = 1, 6 do
                    prompt = findPrompt()
                    if prompt or not running or not alive then break end
                    task.wait(1.5)
                end
                if not prompt then
                    log("Prompt target tidak ditemukan. Cek nama di kotak atas.")
                    return false
                end
                local pos = promptPos(prompt)
                if not pos then
                    log("Posisi prompt tidak diketahui")
                    return false
                end
                local _, hrp = getChar()
                local dist = hrp and (pos - hrp.Position).Magnitude or 0
                log(string.format("Target: %s (%d stud)", prompt.Parent and prompt.Parent.Name or "?", math.floor(dist + 0.5)))
                if dist > 2000 then
                    log("Peringatan: sangat jauh, mungkin di area lain")
                end
                if not prompt.Enabled then log("Catatan: prompt sedang nonaktif (Enabled=false)") end

                local stop = math.clamp((prompt.MaxActivationDistance or 10) - 2, 3, 8)
                if not walkTo(pos, stop) then
                    log("Gagal sampai ke target")
                    return false
                end
                log("Sampai. Menekan prompt...")
                setStatus("menekan prompt...")
                if pressPrompt(prompt) then
                    log("Prompt berhasil dipicu")
                    return true
                end
                log("Prompt tidak terpicu")
                return false
            end,
        },
        {
            name = "Pilih tab Towns",
            run = function()
                setStatus("menunggu UI Job Board...")
                local el
                for _ = 1, 20 do
                    el = findGui("towns")
                    if el or not running or not alive then break end
                    task.wait(0.3)
                end
                if not el then
                    log("Tombol 'Towns' tidak ditemukan")
                    dumpGui()
                    return false
                end
                local btn = clickableOf(el)
                log("Klik Towns (" .. btn.ClassName .. ") via " .. clickGui(btn))
                task.wait(0.7)

                local town = norm(townBox.Text or "")
                if town ~= "" then
                    local card
                    for _ = 1, 10 do
                        card = findGui(town)
                        if card or not running or not alive then break end
                        task.wait(0.3)
                    end
                    if not card then
                        log("Kota '" .. townBox.Text .. "' tidak ditemukan")
                        dumpGui()
                        return false
                    end
                    local cb = clickableOf(card)
                    log("Klik kota '" .. townBox.Text .. "' via " .. clickGui(cb))
                    task.wait(0.7)
                end
                return true
            end,
        },
        {
            name = "Klik Start the night",
            run = function()
                setStatus("mencari tombol Start...")
                local el
                for _ = 1, 20 do
                    el = findGui("startthenight")
                    if el or not running or not alive then break end
                    task.wait(0.3)
                end
                if not el then
                    log("Tombol 'Start the night' tidak ditemukan")
                    dumpGui()
                    return false
                end
                local btn = clickableOf(el)
                for attempt = 1, 3 do
                    if not running or not alive then return false end
                    local how
                    if attempt == 1 then
                        how = clickGui(btn)
                    else
                        how = vimClick(btn) and "mouse virtual" or "gagal"
                    end
                    log("Klik Start the night via " .. how .. " (" .. attempt .. "/3)")
                    -- tunggu: kalau tombolnya hilang/UI tertutup berarti berhasil
                    local t0 = os.clock()
                    while os.clock() - t0 < 2.5 do
                        if not btn.Parent or not guiVisible(btn) then
                            log("UI tertutup, malam dimulai")
                            return true
                        end
                        task.wait(0.2)
                    end
                end
                log("Tombol masih terlihat, mungkin belum berhasil")
                return false
            end,
        },
        -- {
        --     name = "Langkah 4 ...",
        --     run = function() ... return true end,
        -- },
    }

    local function runAll()
        running = true
        startBtn.Text = "BERHENTI"
        startBtn.BackgroundColor3 = Color3.fromRGB(170, 60, 60)
        notify("Auto JobBoard " .. VERSION, "Mulai")
        for i, step in ipairs(steps) do
            if not running or not alive then break end
            log("[" .. i .. "/" .. #steps .. "] " .. step.name)
            local ok, res = pcall(step.run)
            if not ok then
                log("ERROR: " .. tostring(res))
                notify("Auto JobBoard ERROR", string.sub(tostring(res), 1, 150))
                break
            end
            if not res then
                log("Langkah gagal, berhenti")
                break
            end
            if i == #steps then
                log("Semua langkah selesai")
                notify("Auto JobBoard " .. VERSION, "Selesai")
            end
        end
        running = false
        if alive then
            setStatus("siap")
            startBtn.Text = "MULAI"
            startBtn.BackgroundColor3 = Color3.fromRGB(60, 140, 70)
        end
    end

    startBtn.MouseButton1Click:Connect(function()
        if running then
            running = false
            setStatus("menghentikan...")
            local _, _ = getChar()
        else
            task.spawn(runAll)
        end
    end)

    local minimized = false
    minBtn.MouseButton1Click:Connect(function()
        minimized = not minimized
        targetBox.Visible = not minimized
        townBox.Visible = not minimized
        startBtn.Visible = not minimized
        status.Visible = not minimized
        logBox.Visible = not minimized
        win.Size = minimized and UDim2.new(0, 300, 0, 32) or UDim2.new(0, 300, 0, 300)
    end)

    local function shutdown()
        alive = false
        running = false
        pcall(function() gui:Destroy() end)
    end
    closeBtn.MouseButton1Click:Connect(shutdown)
    genv.AutoJobBoardKill = shutdown

    notify("Auto JobBoard " .. VERSION, "Siap. Tekan MULAI.")
end

local ok, err = xpcall(main, function(e) return tostring(e) end)
if not ok then
    notify("Auto JobBoard ERROR", string.sub(tostring(err), 1, 180))
    pcall(function() setclipboard(tostring(err)) end)
end
