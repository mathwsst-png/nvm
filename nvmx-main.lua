-- Auto JobBoard
-- Riwayat versi:
--   v2.2 (24 Des 2026): semua kunci baru ditahan, sejauh apa pun dan di area mana pun
--   v2.1 (24 Des 2026): pulang lewat Job Board (tahan prompt), tidak respawn lagi;
--                          kunci sisa ronde sebelumnya tidak dihitung
--   v2.0 (24 Des 2026): langsung mulai di lobby tanpa menekan MULAI
--   v0.9.0 (24 Des 2026): kunci di Police Station ATAU dekat karakter ditahan sampai bergerak,
--                          termasuk kunci baru yang muncul belakangan
--   v0.8.0 (24 Des 2026): kalau kunci di Police Station bergerak/hilang: pulang ke lobby,
--                          tunggu 5 detik, lalu Start the night lagi (perlu Ulang:ON)
--   v0.7.0 (24 Des 2026): penanda kunci heli lebih mencolok (blok magenta, label kuning besar
--                          "KUNCI HELI" + jarak)
--   v0.6.0 (23 Des 2026): outline hijau untuk tool/item di area Police Station
--   v0.5.0 (23 Des 2026): siklus otomatis: scan town -> kalau Helicopter Keys tidak ada di
--                          Police Station, respawn ke lobby dan ulangi; berhenti kalau ketemu
--   v0.4.2 (23 Des 2026): tombol "Isi Police" = daftar nama objek di dalam area Police Station
--   v0.4.1 (23 Des 2026): perbaikan macet saat klik Start (klik tidak lagi memblokir), langsung
--                          lanjut scan setelah pindah ke town di server yang sama
--   v0.4.0 (23 Des 2026): setelah teleport ke town skrip lanjut sendiri (queue_on_teleport) dan
--                          scan Helicopter Keys: HIJAU kalau di Police Station + jarak
--   v0.3.0 (23 Des 2026): langkah 3 = klik "Start the night" (dicek sampai UI tertutup)
--   v0.2.0 (23 Des 2026): langkah 2 = klik tab "Towns" di UI Job Board (+ opsional pilih kota)
--   v0.1.0 (20 Des 2026): jalan otomatis ke JobBoard lalu tekan ProximityPrompt-nya
local VERSION = "v2.2"
local BUILD_DATE = "24 Des 2026"

local CONFIG = {
    TargetName = "JobBoard",   -- bisa diubah juga lewat kotak di UI
    TownName = "",             -- opsional: nama kota yang dipilih setelah tab Towns (mis. North Pole)
    ItemName = "HelicopterKeys", -- item yang discan di town
    AreaName = "Police",         -- area tempat item dianggap "ada" (model/folder PoliceStation)
    AutoStart = true,            -- di lobby langsung jalan ke JobBoard
    AreaMargin = 12,             -- toleransi (stud) di sekitar kotak area
    ScanWait = 6,                -- detik menunggu setelah scan awal selesai sebelum memutuskan "tidak ada"
    AutoRetry = true,            -- kalau tidak ada: respawn ke lobby lalu ulangi
    MaxAttempts = 100,           -- batas jumlah percobaan
    -- URL RAW skrip ini di GitHub, dipakai untuk menjalankan ulang otomatis setelah teleport.
    -- Boleh dikosongkan kalau Delta Anda sudah punya auto-execute untuk skrip ini.
    ScriptUrl = "",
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
    local RunService = game:GetService("RunService")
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
        Size = UDim2.new(0, 300, 0, 380), Position = UDim2.new(0, 20, 0.12, 0),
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
    local itemBox = mk("TextBox", win, {
        Size = UDim2.new(0.5, -12, 0, 28), Position = UDim2.new(0, 8, 0, 98),
        BackgroundColor3 = Color3.fromRGB(40, 40, 48), TextColor3 = WHITE,
        PlaceholderText = "Item scan", Text = CONFIG.ItemName,
        ClearTextOnFocus = false, Font = Enum.Font.Gotham, TextSize = 13, BorderSizePixel = 0,
    })
    local areaBox = mk("TextBox", win, {
        Size = UDim2.new(0.5, -12, 0, 28), Position = UDim2.new(0.5, 4, 0, 98),
        BackgroundColor3 = Color3.fromRGB(40, 40, 48), TextColor3 = WHITE,
        PlaceholderText = "Area (Police)", Text = CONFIG.AreaName,
        ClearTextOnFocus = false, Font = Enum.Font.Gotham, TextSize = 13, BorderSizePixel = 0,
    })
    local startBtn = mk("TextButton", win, {
        Size = UDim2.new(1, -16, 0, 32), Position = UDim2.new(0, 8, 0, 132),
        BackgroundColor3 = Color3.fromRGB(60, 140, 70), TextColor3 = WHITE, Text = "MULAI",
        Font = Enum.Font.GothamBold, TextSize = 15, BorderSizePixel = 0,
    })
    local tracerBtn = mk("TextButton", win, {
        Size = UDim2.new(0.25, -10, 0, 26), Position = UDim2.new(0, 8, 0, 168),
        BackgroundColor3 = Color3.fromRGB(60, 110, 200), TextColor3 = WHITE, Text = "Garis",
        Font = Enum.Font.GothamSemibold, TextSize = 13, BorderSizePixel = 0,
    })
    local otherBtn = mk("TextButton", win, {
        Size = UDim2.new(0.25, -8, 0, 26), Position = UDim2.new(0.25, 4, 0, 168),
        BackgroundColor3 = Color3.fromRGB(60, 110, 200), TextColor3 = WHITE, Text = "Lain",
        Font = Enum.Font.GothamSemibold, TextSize = 12, BorderSizePixel = 0,
    })
    local dumpBtn = mk("TextButton", win, {
        Size = UDim2.new(0.25, -8, 0, 26), Position = UDim2.new(0.5, 4, 0, 168),
        BackgroundColor3 = Color3.fromRGB(55, 55, 65), TextColor3 = WHITE, Text = "Isi",
        Font = Enum.Font.GothamSemibold, TextSize = 12, BorderSizePixel = 0,
    })
    local retryBtn = mk("TextButton", win, {
        Size = UDim2.new(0.25, -12, 0, 26), Position = UDim2.new(0.75, 4, 0, 168),
        BackgroundColor3 = CONFIG.AutoRetry and Color3.fromRGB(60, 110, 200) or Color3.fromRGB(55, 55, 65),
        TextColor3 = WHITE, Text = CONFIG.AutoRetry and "Ulang:ON" or "Ulang:OFF",
        Font = Enum.Font.GothamSemibold, TextSize = 12, BorderSizePixel = 0,
    })
    local status = mk("TextLabel", win, {
        Size = UDim2.new(1, -16, 0, 34), Position = UDim2.new(0, 8, 0, 198),
        TextWrapped = true,
        BackgroundTransparency = 1, TextColor3 = Color3.fromRGB(170, 170, 180),
        TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Gotham,
        TextSize = 12, Text = "Status: siap",
    })
    local logBox = mk("TextLabel", win, {
        Size = UDim2.new(1, -16, 1, -240), Position = UDim2.new(0, 8, 0, 236),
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

    -- ===== MODUL SCAN (Helicopter Keys di Police Station) =====
    local GREEN = Color3.fromRGB(0, 255, 80)
    local YELLOW = Color3.fromRGB(255, 200, 0)
    local BLACK = Color3.fromRGB(0, 0, 0)

    for _, n in ipairs({"AutoJobBoardOverlay", "AutoJobBoardMarks"}) do
        local o = parentGui:FindFirstChild(n)
        if o then o:Destroy() end
    end
    local overlay = Instance.new("ScreenGui")
    overlay.Name = "AutoJobBoardOverlay"
    overlay.ResetOnSpawn = false
    overlay.IgnoreGuiInset = true
    overlay.DisplayOrder = 10
    overlay.Parent = parentGui
    local holder = Instance.new("Folder")
    holder.Name = "AutoJobBoardMarks"
    holder.Parent = parentGui

    local marks = {}
    local known = {}
    local tracerOn = true
    local showOther = true
    local scanning = false
    local MAX_HL = 6
    local renderConn, addConn, remConn
    local areaInst, areaMin, areaMax
    local lastAreaSearch = -100
    local rescanFlag = false
    local notifiedInside = false
    local areaLogged = nil
    local boardPos = nil   -- posisi JobBoard (diisi langkah 1)
    local insideCount, scanReady, readyAt, scanOutcome = 0, false, 0, nil
    local retryOn = CONFIG.AutoRetry

    -- sudah jauh dari lobby (JobBoard) berarti sudah pindah ke town
    local function leftLobby()
        if not boardPos then return false end
        local _, hrp = getChar()
        return hrp ~= nil and (hrp.Position - boardPos).Magnitude > 150
    end

    local function posOf(inst)
        if inst:IsA("Model") then
            local ok, cf = pcall(function() return inst:GetPivot() end)
            if ok then return cf.Position end
        elseif inst:IsA("BasePart") then
            return inst.Position
        elseif inst:IsA("Tool") then
            local h = inst:FindFirstChildWhichIsA("BasePart", true)
            return h and h.Position or nil
        end
        return nil
    end

    local function myPos()
        local _, hrp = getChar()
        return hrp and hrp.Position or nil
    end

    local function bounds(inst)
        local mn, mx
        local count = 0
        local function add(part)
            local sz = part.Size
            if sz.Magnitude > 1500 then return end
            local cf = part.CFrame
            local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
            local ex = (math.abs(r.X) * sz.X + math.abs(u.X) * sz.Y + math.abs(l.X) * sz.Z) / 2
            local ey = (math.abs(r.Y) * sz.X + math.abs(u.Y) * sz.Y + math.abs(l.Y) * sz.Z) / 2
            local ez = (math.abs(r.Z) * sz.X + math.abs(u.Z) * sz.Y + math.abs(l.Z) * sz.Z) / 2
            local p = cf.Position
            local lo = Vector3.new(p.X - ex, p.Y - ey, p.Z - ez)
            local hi = Vector3.new(p.X + ex, p.Y + ey, p.Z + ez)
            if not mn then
                mn, mx = lo, hi
            else
                mn = Vector3.new(math.min(mn.X, lo.X), math.min(mn.Y, lo.Y), math.min(mn.Z, lo.Z))
                mx = Vector3.new(math.max(mx.X, hi.X), math.max(mx.Y, hi.Y), math.max(mx.Z, hi.Z))
            end
        end
        if inst:IsA("BasePart") then add(inst) end
        for _, d in ipairs(inst:GetDescendants()) do
            if d:IsA("BasePart") then
                add(d)
                count = count + 1
                if count % 300 == 0 then task.wait() end
                if count > 4000 then break end
            end
        end
        return mn, mx
    end

    local function inBox(p, mn, mx, m)
        return p.X >= mn.X - m and p.X <= mx.X + m
            and p.Y >= mn.Y - m and p.Y <= mx.Y + m
            and p.Z >= mn.Z - m and p.Z <= mx.Z + m
    end

    local function markPos(m)
        local pt = m.part
        if pt and pt.Parent then return pt.Position end
        if m.inst and m.inst.Parent then return posOf(m.inst) end
        return nil
    end

    local function anchorPart(inst)
        if inst:IsA("BasePart") then return inst end
        if inst:IsA("Model") and inst.PrimaryPart then return inst.PrimaryPart end
        return inst:FindFirstChildWhichIsA("BasePart", true)
    end

    local function paint(m, color)
        m.color = color
        if m.hl then
            m.hl.FillColor = Color3.fromRGB(255, 0, 255)
            m.hl.OutlineColor = Color3.fromRGB(255, 255, 0)
        end
        if m.dot then m.dot.BackgroundColor3 = color end
        if m.lbl then m.lbl.BackgroundColor3 = color end
        if m.line then m.line.BackgroundColor3 = color end
    end

    local function unmark(inst)
        local m = marks[inst]
        if not m then return end
        marks[inst] = nil
        for _, k in ipairs({"hl", "dot", "lbl", "line"}) do
            if m[k] then pcall(function() m[k]:Destroy() end) end
        end
    end

    local function mark(inst, color)
        if marks[inst] or not inst.Parent then return end
        local m = {inst = inst, name = inst.Name, dist = 1e9, inside = false}
        local okH, hl = pcall(function()
            local h = Instance.new("Highlight")
            h.Adornee = inst
            h.FillTransparency = 0.2
            h.OutlineTransparency = 0
            h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            h.Parent = holder
            return h
        end)
        if okH then m.hl = hl end
        m.part = anchorPart(inst)
        pcall(function()
            local line = Instance.new("Frame")
            line.AnchorPoint = Vector2.new(0.5, 0.5)
            line.BackgroundTransparency = 0.25
            line.BorderSizePixel = 0
            line.Visible = false
            line.Parent = overlay
            m.line = line

            local dot = Instance.new("Frame")
            dot.Size = UDim2.fromOffset(16, 16)
            dot.AnchorPoint = Vector2.new(0.5, 0.5)
            dot.BorderSizePixel = 0
            dot.Rotation = 45
            dot.Visible = false
            dot.Parent = overlay
            local st = Instance.new("UIStroke")
            st.Color = BLACK
            st.Thickness = 2
            st.Parent = dot
            m.dot = dot

            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.fromOffset(240, 28)
            lbl.AnchorPoint = Vector2.new(0.5, 0)
            lbl.BackgroundTransparency = 0
            lbl.BorderSizePixel = 0
            lbl.TextColor3 = BLACK
            lbl.Font = Enum.Font.GothamBold
            lbl.TextSize = 18
            lbl.Text = "KUNCI HELI"
            lbl.Visible = false
            lbl.Parent = overlay
            m.lbl = lbl
        end)
        paint(m, color)
        marks[inst] = m
    end

    -- ===== outline hijau semua tool/item di dalam area Police =====
    local toolMarks, lastToolScan = {}, 0

    local function clearToolMarks()
        for inst, h in pairs(toolMarks) do
            h:Destroy()
            toolMarks[inst] = nil
        end
        lastToolScan = 0
    end

    local function inToolFolder(d)
        local par = d.Parent
        if not par or not (d:IsA("Model") or d:IsA("BasePart") or d:IsA("Tool")) then return false end
        local nm = norm(par.Name)
        return nm == "tool" or nm == "tools"
    end

    local loggedTools = setmetatable({}, {__mode = "k"})

    local function isPickup(d)
        if d:IsA("Tool") or inToolFolder(d) then return true end
        if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d.ClassName == "DragDetector" then
            return false
        end
        if not d:IsA("Model") or d:FindFirstChildOfClass("Humanoid") then return false end
        local size = d:GetExtentsSize()
        if math.max(size.X, size.Y, size.Z) > 8 then return false end
        if d:FindFirstChildWhichIsA("ProximityPrompt", true)
            or d:FindFirstChildWhichIsA("ClickDetector", true)
            or d:FindFirstChild("DragDetector", true) then
            return true
        end
        local p = d.PrimaryPart or d:FindFirstChildWhichIsA("BasePart", true)
        return p ~= nil and not p.Anchored
    end

    local function scanTools()
        if not areaMin or os.clock() - lastToolScan < 3 then return end
        lastToolScan = os.clock()
        local found, list, n = {}, {}, 0
        local me = myPos()
        for _, d in ipairs(workspace:GetDescendants()) do
            n = n + 1
            if n % 1500 == 0 then task.wait() end
            if (d:IsA("Model") or d:IsA("Tool") or inToolFolder(d)) and isPickup(d) then
                local p = posOf(d)
                local par, skip = d, false
                while par and par ~= workspace do
                    if found[par] or known[par] or par:FindFirstChildOfClass("Humanoid") then
                        skip = true
                        break
                    end
                    par = par.Parent
                end
                if p and not skip and inBox(p, areaMin, areaMax, CONFIG.AreaMargin) then
                    found[d] = true
                    list[#list + 1] = {inst = d, dist = me and (p - me).Magnitude or 0}
                end
            end
        end
        if not scanning then return end
        table.sort(list, function(a, b) return a.dist < b.dist end)
        local keep = {}
        -- Roblox hanya menampilkan sekitar 31 Highlight sekaligus
        for i = 1, math.min(#list, 25) do
            local inst = list[i].inst
            keep[inst] = true
            if not toolMarks[inst] then
                local h = Instance.new("Highlight")
                h.Adornee = inst
                h.FillTransparency = 1
                h.OutlineColor = GREEN
                h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                h.Parent = holder
                toolMarks[inst] = h
            end
            if not loggedTools[inst] then
                loggedTools[inst] = true
                log("Item: " .. inst:GetFullName())
            end
        end
        for inst, h in pairs(toolMarks) do
            if not keep[inst] then
                h:Destroy()
                toolMarks[inst] = nil
            end
        end
    end

    local function clearMarks()
        clearToolMarks()
        for inst in pairs(marks) do unmark(inst) end
    end

    local function drawStep()
        local cam = workspace.CurrentCamera
        if not cam then return end
        local vp = cam.ViewportSize
        local cx, cy = vp.X / 2, vp.Y / 2
        local margin = 40
        for _, m in pairs(marks) do
            local wp = markPos(m)
            local visible = m.dot and wp and (m.inside or showOther)
            if visible then
                local v = cam:WorldToViewportPoint(wp)
                local px, py = v.X, v.Y
                local behind = v.Z < 0
                local off = behind or px < margin or px > vp.X - margin
                    or py < margin or py > vp.Y - margin
                if off then
                    local dx, dy = px - cx, py - cy
                    if behind then dx, dy = -dx, -dy end
                    if math.abs(dx) < 1 and math.abs(dy) < 1 then dy = -1 end
                    local kx = dx ~= 0 and (cx - margin) / math.abs(dx) or math.huge
                    local ky = dy ~= 0 and (cy - margin) / math.abs(dy) or math.huge
                    local k = math.min(kx, ky)
                    px, py = cx + dx * k, cy + dy * k
                end
                local sz = off and 24 or 16
                if m.dotSize ~= sz then
                    m.dotSize = sz
                    m.dot.Size = UDim2.fromOffset(sz, sz)
                end
                m.dot.Position = UDim2.fromOffset(px, py)
                m.dot.Visible = true
                local lx = math.clamp(px, 125, math.max(125, vp.X - 125))
                local ly = py + 14
                if py > vp.Y - 50 then ly = py - 34 end
                m.lbl.Position = UDim2.fromOffset(lx, ly)
                m.lbl.Visible = true
                if tracerOn then
                    local ax, ay = cx, vp.Y - 4
                    local tx, ty = px - ax, py - ay
                    local len = math.sqrt(tx * tx + ty * ty)
                    m.line.Size = UDim2.fromOffset(len, 2)
                    m.line.Position = UDim2.fromOffset(ax + tx / 2, ay + ty / 2)
                    m.line.Rotation = math.deg(math.atan2(ty, tx))
                    m.line.Visible = true
                else
                    m.line.Visible = false
                end
            elseif m.dot then
                m.dot.Visible = false
                m.lbl.Visible = false
                m.line.Visible = false
            end
        end
    end

    local function findArea()
        local q = norm(areaBox.Text or "")
        if q == "" then return end
        lastAreaSearch = os.clock()
        local cands, set, n = {}, {}, 0
        for _, d in ipairs(workspace:GetDescendants()) do
            n = n + 1
            if n % 1500 == 0 then task.wait() end
            if (d:IsA("Model") or d:IsA("Folder"))
                and string.find(norm(d.Name), q, 1, true) then
                cands[#cands + 1] = d
                set[d] = true
            end
        end
        local best, bestScore, bMin, bMax
        for _, c in ipairs(cands) do
            local top = true
            local par = c.Parent
            while par and par ~= workspace do
                if set[par] then top = false break end
                par = par.Parent
            end
            if top then
                local mn, mx = bounds(c)
                if mn then
                    local size = mx - mn
                    local score = size.X * size.Y * size.Z
                    if string.find(norm(c.Name), "station", 1, true) then score = score * 10 end
                    if not bestScore or score > bestScore then
                        best, bestScore, bMin, bMax = c, score, mn, mx
                    end
                end
            end
        end
        if best then areaInst, areaMin, areaMax = best, bMin, bMax end
    end

    local function patterns()
        local q = norm(itemBox.Text or "")
        if q == "" then return {} end
        local list = {q}
        if string.find(q, "helicopter", 1, true) then
            list[#list + 1] = (string.gsub(q, "helicopter", "heli"))
        end
        return list
    end

    local function isItem(inst, pats)
        if not (inst:IsA("Model") or inst:IsA("BasePart") or inst:IsA("Tool")) then return false end
        local nm = norm(inst.Name)
        for _, p in ipairs(pats) do
            if string.find(nm, p, 1, true) then return true end
        end
        return false
    end

    local function ancestorKnown(inst)
        local par = inst.Parent
        while par and par ~= workspace do
            if known[par] then return true end
            par = par.Parent
        end
        return false
    end

    local function track(inst, pats)
        if known[inst] or inst:IsDescendantOf(overlay) or inst:IsDescendantOf(gui) then return end
        if not isItem(inst, pats) or ancestorKnown(inst) then return end
        known[inst] = true
        mark(inst, YELLOW)
    end

    local function fullScan()
        local pats = patterns()
        if #pats == 0 then return end
        local n = 0
        for _, d in ipairs(workspace:GetDescendants()) do
            n = n + 1
            if n % 1500 == 0 then task.wait() end
            pcall(track, d, pats)
        end
    end

    local function scanTick()
        local me = myPos()
        if rescanFlag then
            rescanFlag = false
            for inst in pairs(known) do known[inst] = nil end
            clearMarks()
            areaInst, areaMin, areaMax = nil, nil, nil
            notifiedInside = false
            areaLogged = nil
            setStatus("scan ulang...")
            findArea()
            fullScan()
            scanReady = true
            readyAt = os.clock()
        elseif (not areaInst or not areaInst.Parent) and os.clock() - lastAreaSearch > 6 then
            areaInst, areaMin, areaMax = nil, nil, nil
            findArea()
        end

        if areaInst and areaLogged ~= areaInst then
            areaLogged = areaInst
            log("Area: " .. areaInst:GetFullName())
        end

        scanTools()

        local insideN, otherN, nearest = 0, 0, nil
        local arr = {}
        for inst, m in pairs(marks) do
            if not inst.Parent then
                known[inst] = nil
                unmark(inst)
            else
                local p = markPos(m)
                m.dist = (p and me) and (p - me).Magnitude or 1e9
                local inside = (p and areaMin) and inBox(p, areaMin, areaMax, CONFIG.AreaMargin) or false
                if inside ~= m.inside or not m.painted then
                    m.inside = inside
                    m.painted = true
                    paint(m, inside and GREEN or YELLOW)
                end
                if inside then
                    insideN = insideN + 1
                    if not nearest or m.dist < nearest then nearest = m.dist end
                else
                    otherN = otherN + 1
                end
                arr[#arr + 1] = m
            end
        end
        table.sort(arr, function(a, b) return a.dist < b.dist end)
        for i, m in ipairs(arr) do
            if m.hl then m.hl.Enabled = (i <= MAX_HL) and (m.inside or showOther) end
            if m.lbl then
                local tag = m.inside and "  [POLICE]" or ""
                if m.dist < 1e9 then
                    m.lbl.Text = string.format("KUNCI HELI  [%d]%s", math.floor(m.dist + 0.5), tag)
                else
                    m.lbl.Text = "KUNCI HELI" .. tag
                end
            end
        end

        insideCount = insideN
        if insideN > 0 and not notifiedInside then
            notifiedInside = true
            local msg = "Helicopter Keys ADA di Police Station! (" .. math.floor(nearest or 0) .. " stud)"
            log(msg)
            notify("Auto JobBoard", msg)
        elseif insideN == 0 then
            notifiedInside = false
        end

        local areaTxt = areaInst and "" or "Area belum ketemu. "
        if insideN > 0 then
            setStatus(areaTxt .. "HIJAU " .. insideN .. " di Police, terdekat " .. math.floor(nearest or 0) .. " stud | lain: " .. otherN)
        else
            setStatus(areaTxt .. "Tidak ada di Police Station | lain: " .. otherN)
        end
    end

    -- daftar nama objek (Model/Tool) yang posisinya di dalam area, di luar struktur bangunan
    local function dumpArea()
        if not areaInst or not areaMin then
            log("Area belum ketemu, tidak bisa membaca isinya")
            return
        end
        log("Membaca isi area...")
        task.spawn(function()
            local counts, names, n = {}, {}, 0
            local related = {}
            for _, d in ipairs(workspace:GetDescendants()) do
                n = n + 1
                if n % 1500 == 0 then task.wait() end
                if d:IsA("Model") or d:IsA("Tool") then
                    local nm = d.Name
                    local qn = norm(nm)
                    local underArea = d:IsDescendantOf(areaInst)
                    if underArea then
                        if string.find(qn, "key", 1, true) or string.find(qn, "heli", 1, true)
                            or string.find(qn, "spawn", 1, true) then
                            related[#related + 1] = nm
                        end
                    else
                        local p = posOf(d)
                        if p and inBox(p, areaMin, areaMax, CONFIG.AreaMargin) then
                            if not counts[nm] then
                                counts[nm] = 0
                                names[#names + 1] = nm
                            end
                            counts[nm] = counts[nm] + 1
                        end
                    end
                end
            end
            table.sort(names, function(a, b) return counts[a] > counts[b] end)
            local out = {}
            for i = 1, math.min(14, #names) do
                out[#out + 1] = names[i] .. " x" .. counts[names[i]]
            end
            if #out == 0 then
                log("Isi area: tidak ada objek lain di dalam kotak area")
            else
                log("Isi area (" .. #names .. " jenis): " .. table.concat(out, ", "))
            end
            if #related > 0 then
                local seen, rel = {}, {}
                for _, nm in ipairs(related) do
                    if not seen[nm] and #rel < 10 then
                        seen[nm] = true
                        rel[#rel + 1] = nm
                    end
                end
                log("Mirip key/heli/spawn di dalam model: " .. table.concat(rel, ", "))
            end
        end)
    end

    local function startScan()
        if scanning then return end
        scanning = true
        rescanFlag = true
        scanReady = false
        insideCount = 0
        renderConn = RunService.RenderStepped:Connect(function() pcall(drawStep) end)
        addConn = workspace.DescendantAdded:Connect(function(d)
            pcall(track, d, patterns())
        end)
        remConn = workspace.DescendantRemoving:Connect(function(d)
            if known[d] then
                known[d] = nil
                unmark(d)
            end
        end)
        task.spawn(function()
            while scanning and alive do
                local ok, err = pcall(scanTick)
                if not ok then log("ERR scan: " .. tostring(err)) end
                task.wait(1)
            end
        end)
    end

    local lastKeys = {}
    local function stopScan()
        lastKeys = {}
        for inst in pairs(known) do lastKeys[#lastKeys + 1] = inst end
        scanning = false
        scanReady = false
        insideCount = 0
        pcall(function() renderConn:Disconnect() end)
        pcall(function() addConn:Disconnect() end)
        pcall(function() remConn:Disconnect() end)
        for inst in pairs(known) do known[inst] = nil end
        clearMarks()
    end

    tracerBtn.MouseButton1Click:Connect(function()
        tracerOn = not tracerOn
        tracerBtn.BackgroundColor3 = tracerOn and Color3.fromRGB(60, 110, 200) or Color3.fromRGB(55, 55, 65)
    end)
    otherBtn.MouseButton1Click:Connect(function()
        showOther = not showOther
        otherBtn.BackgroundColor3 = showOther and Color3.fromRGB(60, 110, 200) or Color3.fromRGB(55, 55, 65)
    end)
    dumpBtn.MouseButton1Click:Connect(dumpArea)
    retryBtn.MouseButton1Click:Connect(function()
        retryOn = not retryOn
        retryBtn.Text = retryOn and "Ulang:ON" or "Ulang:OFF"
        retryBtn.BackgroundColor3 = retryOn and Color3.fromRGB(60, 110, 200) or Color3.fromRGB(55, 55, 65)
    end)
    itemBox.FocusLost:Connect(function() rescanFlag = true end)
    areaBox.FocusLost:Connect(function() rescanFlag = true end)

    -- ===== respawn & tunggu kembali ke lobby =====
    local function respawnChar()
        local hum = getChar()
        if hum then pcall(function() hum.Health = 0 end) end
        pcall(function()
            if lp.Character then lp.Character:BreakJoints() end
        end)
    end

    local function waitLobby()
        task.wait(2)
        for _ = 1, 40 do
            if not running or not alive then return false end
            local hum, hrp = getChar()
            if hum and hrp then
                local pr = findPrompt()
                if pr then
                    local pp = promptPos(pr)
                    if pp and (pp - hrp.Position).Magnitude < 400 then return true end
                end
            end
            task.wait(1.5)
        end
        return false
    end

    -- ===== pasang auto-jalan ulang setelah teleport =====
    local function armTeleport()
        local q = queue_on_teleport
            or (syn and syn.queue_on_teleport)
            or (fluxus and fluxus.queue_on_teleport)
        local url = genv.AutoJobBoardUrl or CONFIG.ScriptUrl
        if type(q) ~= "function" then
            log("queue_on_teleport tidak tersedia (pakai auto-execute Delta)")
            return false
        end
        if not url or url == "" then
            log("ScriptUrl kosong (tidak masalah kalau town di server yang sama)")
            return false
        end
        local code = 'local g = (getgenv and getgenv()) or _G; '
            .. 'g.AutoJobBoardPhase = "town"; '
            .. 'g.AutoJobBoardUrl = "' .. url .. '"; '
            .. 'if not game:IsLoaded() then game.Loaded:Wait() end; '
            .. 'task.wait(2); '
            .. 'loadstring(game:HttpGet("' .. url .. '?t=" .. os.time()))()'
        local ok, err = pcall(q, code)
        if ok then
            log("Auto-lanjut setelah teleport: terpasang")
        else
            log("Gagal memasang auto-lanjut: " .. tostring(err))
        end
        return ok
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
                boardPos = pos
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
                armTeleport()
                for attempt = 1, 3 do
                    if not running or not alive then return false end
                    log("Klik Start the night (" .. attempt .. "/3)")
                    -- klik di thread terpisah: handler game bisa menahan thread selama loading
                    task.spawn(function()
                        local how
                        if attempt == 1 then
                            how = clickGui(btn)
                        else
                            how = vimClick(btn) and "mouse virtual" or "gagal"
                        end
                        log("  via " .. how)
                    end)
                    -- berhasil kalau UI tertutup atau karakter sudah jauh dari lobby
                    local t0 = os.clock()
                    while os.clock() - t0 < 5 do
                        if not running or not alive then return false end
                        if not btn.Parent or not guiVisible(btn) then
                            log("UI tertutup, malam dimulai")
                            return true
                        end
                        if leftLobby() then
                            log("Sudah pindah ke town")
                            return true
                        end
                        task.wait(0.2)
                    end
                end
                log("Tombol masih terlihat, mungkin belum berhasil")
                return false
            end,
        },
    }

    -- kunci yang sudah ada di ronde sebelumnya (bukan kunci baru)
    genv.AutoJobBoardOldKeys = genv.AutoJobBoardOldKeys or setmetatable({}, {__mode = "k"})
    local oldKeys = genv.AutoJobBoardOldKeys

    local function isHeld(m)
        return not oldKeys[m.inst]
    end

    local function hasHeldKey()
        for _, m in pairs(marks) do
            if isHeld(m) then return true end
        end
        return false
    end

    -- tahan selama masih ada kunci yang diam; kunci baru ikut ditahan.
    -- true = semua kunci yang ditahan sudah bergerak/hilang (harus pulang)
    local function watchKeys()
        local keys = {} -- daftar {inst, pos}
        local function tracked(inst, pos)
            for _, k in ipairs(keys) do
                if k.inst == inst or (k.pos - pos).Magnitude <= 3 then return true end
            end
            return false
        end
        local function stillThere(k)
            if k.inst:IsDescendantOf(workspace) then
                local now = posOf(k.inst)
                if now and (now - k.pos).Magnitude <= 3 then return true end
            end
            -- game kadang memuat ulang kunci sebagai objek baru di tempat yang sama
            for inst, m in pairs(marks) do
                local now = markPos(m)
                if now and (now - k.pos).Magnitude <= 3 then
                    k.inst = inst
                    return true
                end
            end
            return false
        end
        local function addNew()
            for inst, m in pairs(marks) do
                local pos = isHeld(m) and markPos(m)
                if pos and not tracked(inst, pos) then
                    keys[#keys + 1] = {inst = inst, pos = pos}
                    local me = myPos()
                    log("Kunci ditahan (" .. (me and math.floor((pos - me).Magnitude) or "?") .. " stud), total " .. #keys)
                end
            end
        end
        while running and alive do
            addNew()
            for i = #keys, 1, -1 do
                local k = keys[i]
                if not stillThere(k) then
                    local me = myPos()
                    local mine = me and (me - k.pos).Magnitude <= 12
                    task.wait(1.5) -- pastikan bukan sekadar dimuat ulang
                    if not stillThere(k) then
                        if mine then
                            log("Kunci hilang saat kamu di dekatnya: dianggap kamu yang ambil")
                            while running and alive do task.wait(0.5) end
                            return false
                        end
                        table.remove(keys, i)
                        log("Satu kunci bergerak/hilang, sisa " .. #keys)
                    end
                end
            end
            if #keys == 0 then
                task.wait(1.5) -- beri kesempatan kunci baru muncul
                addNew()
                if #keys == 0 then return running and alive end
            end
            task.wait(0.3)
        end
        return false
    end

    -- pulang: jalan ke Job Board di town lalu tahan prompt-nya sampai pindah
    local function goHome()
        setStatus("pulang lewat Job Board...")
        local prompt = findPrompt()
        local pos = prompt and promptPos(prompt)
        if not pos then
            log("Job Board di town tidak ditemukan")
            return false
        end
        local range = math.max(3, prompt.MaxActivationDistance * 0.7)
        if not walkTo(pos, range) then
            log("Tidak sampai ke Job Board")
            return false
        end
        local char = lp.Character
        local function left()
            local me = myPos()
            return not prompt:IsDescendantOf(workspace) or lp.Character ~= char
                or (me ~= nil and (me - pos).Magnitude > 150)
        end
        for attempt = 1, 3 do
            if not running or not alive then return false end
            log("Tahan Job Board untuk pulang (" .. attempt .. "/3)")
            pcall(function() prompt:InputHoldBegin() end)
            local t0 = os.clock()
            while running and alive and not left() and os.clock() - t0 < prompt.HoldDuration + 8 do
                task.wait(0.2)
            end
            pcall(function() prompt:InputHoldEnd() end)
            if left() then return true end
            task.wait(1)
        end
        dumpGui()
        return false
    end

    -- langkah yang berjalan otomatis setelah teleport ke town
    local townSteps = {
        {
            name = "Scan Helicopter Keys (Police Station)",
            run = function()
                setStatus("menunggu karakter...")
                for _ = 1, 30 do
                    if getChar() or not running or not alive then break end
                    task.wait(0.5)
                end
                startScan()
                log("Scan aktif: HIJAU = di Police Station")
                local t0 = os.clock()
                local outcome = "stopped"
                while running and alive do
                    if hasHeldKey() then
                        outcome = "found"
                        break
                    end
                    if scanReady and areaInst and os.clock() - readyAt >= CONFIG.ScanWait then
                        outcome = "none"
                        break
                    end
                    if os.clock() - t0 > 90 then
                        outcome = "stalled"
                        break
                    end
                    task.wait(0.5)
                end

                if outcome == "found" then
                    scanOutcome = "found"
                    log("KETEMU: Helicopter Keys baru! Ditahan...")
                    notify("Auto JobBoard " .. VERSION, "KETEMU! Helicopter Keys")
                    if watchKeys() and running and alive then
                        if retryOn then
                            scanOutcome = "moved"
                        else
                            log("Kunci bergerak (Ulang:OFF, tidak pulang)")
                            while running and alive and not retryOn do task.wait(0.5) end
                            if running and alive then scanOutcome = "moved" end
                        end
                    end
                    stopScan()
                    return true
                elseif outcome == "none" then
                    scanOutcome = "none"
                    log("Tidak ada Helicopter Keys baru")
                    -- Ulang:OFF = scan dan outline tetap aktif sampai BERHENTI ditekan
                    while running and alive and not retryOn do task.wait(0.5) end
                    stopScan()
                    return true
                elseif outcome == "stalled" then
                    log("Area Police / scan tidak siap dalam 90 detik, berhenti")
                end
                stopScan()
                return false
            end,
        },
        -- {
        --     name = "Langkah berikutnya di town ...",
        --     run = function() ... return true end,
        -- },
    }

    local phase = "lobby"
    local detectPhase, applyPhase

    local function runAll()
        running = true
        startBtn.Text = "BERHENTI"
        startBtn.BackgroundColor3 = Color3.fromRGB(170, 60, 60)
        notify("Auto JobBoard " .. VERSION, "Mulai")
        local function runList(list)
            for i, step in ipairs(list) do
                if not running or not alive then return false end
                log("[" .. i .. "/" .. #list .. "] " .. step.name)
                local ok, res = pcall(step.run)
                if not ok then
                    log("ERROR: " .. tostring(res))
                    notify("Auto JobBoard ERROR", string.sub(tostring(res), 1, 150))
                    return false
                end
                if not res then
                    log("Langkah gagal, berhenti")
                    return false
                end
            end
            return true
        end

        local attempt = 0
        while running and alive do
            attempt = attempt + 1
            if attempt > CONFIG.MaxAttempts then
                log("Batas percobaan tercapai (" .. CONFIG.MaxAttempts .. ")")
                break
            end
            log("=== Percobaan #" .. attempt .. " ===")

            if phase == "lobby" then
                if not runList(steps) then break end
                log("Menunggu masuk town...")
                setStatus("menunggu masuk town...")
                local entered = false
                for _ = 1, 40 do
                    if not running or not alive then break end
                    if detectPhase() == "town" then
                        entered = true
                        break
                    end
                    task.wait(1.5)
                end
                if not entered then
                    log("Tidak berhasil masuk town, berhenti")
                    break
                end
                applyPhase("town")
                log("Fase town, lanjut scan")
            end

            scanOutcome = nil
            if not runList(townSteps) then break end

            if scanOutcome == "found" then
                notify("Auto JobBoard " .. VERSION, "KETEMU! Helicopter Keys (percobaan #" .. attempt .. ")")
                break
            elseif (scanOutcome == "none" or scanOutcome == "moved") and retryOn then
                if scanOutcome == "moved" then log("Kunci bergerak, pulang!") end
                if not goHome() then
                    log("Gagal pulang lewat Job Board, berhenti")
                    break
                end
                for _, inst in ipairs(lastKeys) do oldKeys[inst] = true end
                if not waitLobby() then
                    log("Tidak kembali ke lobby, berhenti")
                    break
                end
                applyPhase("lobby")
                log("Kembali di lobby")
                if scanOutcome == "moved" then
                    log("Tunggu 5 detik sebelum mulai lagi...")
                    setStatus("tunggu 5 detik...")
                    task.wait(5)
                end
            else
                break
            end
        end
        if scanOutcome ~= "found" then
            notify("Auto JobBoard " .. VERSION, "Selesai")
        end
        running = false
        if alive then
            setStatus("siap")
            startBtn.Text = "MULAI"
            startBtn.BackgroundColor3 = Color3.fromRGB(60, 140, 70)
        end
    end

    local function looksLikeTown()
        local q = norm(areaBox.Text or "")
        if q == "" then return false end
        for _, d in ipairs(workspace:GetDescendants()) do
            if (d:IsA("Model") or d:IsA("Folder")) and string.find(norm(d.Name), q, 1, true) then
                return true
            end
        end
        return false
    end

    detectPhase = function()
        if leftLobby() then return "town" end
        local pr = findPrompt()
        if pr then
            local pp = promptPos(pr)
            local _, hrp = getChar()
            -- JobBoard ada tapi jauh (>300 stud): kita bukan di lobby
            if not (pp and hrp and (pp - hrp.Position).Magnitude > 300) then
                return "lobby"
            end
        end
        if genv.AutoJobBoardPhase == "town" or looksLikeTown() then return "town" end
        return "lobby"
    end

    applyPhase = function(ph)
        phase = ph
        title.Text = "Auto JobBoard " .. VERSION .. " [" .. ph .. "]"
    end

    startBtn.MouseButton1Click:Connect(function()
        if running then
            running = false
            setStatus("menghentikan...")
        else
            task.spawn(function()
                applyPhase(detectPhase())
                runAll()
            end)
        end
    end)

    -- otomatis: kalau sudah di town (hasil teleport), langsung scan tanpa menekan MULAI
    task.spawn(function()
        if not game:IsLoaded() then game.Loaded:Wait() end
        task.wait(2.5)
        if not alive or running then return end
        local ph = detectPhase()
        applyPhase(ph)
        if ph == "town" then
            log("Fase town terdeteksi, lanjut otomatis")
            notify("Auto JobBoard " .. VERSION, "Di town: scan Helicopter Keys otomatis")
            task.wait(1)
            if alive and not running then task.spawn(runAll) end
        else
            if CONFIG.AutoStart then
                log("Fase lobby, mulai otomatis")
                task.spawn(runAll)
            else
                log("Fase lobby. Tekan MULAI.")
            end
        end
    end)

    local minimized = false
    minBtn.MouseButton1Click:Connect(function()
        minimized = not minimized
        targetBox.Visible = not minimized
        townBox.Visible = not minimized
        itemBox.Visible = not minimized
        areaBox.Visible = not minimized
        tracerBtn.Visible = not minimized
        otherBtn.Visible = not minimized
        dumpBtn.Visible = not minimized
        retryBtn.Visible = not minimized
        startBtn.Visible = not minimized
        status.Visible = not minimized
        logBox.Visible = not minimized
        win.Size = minimized and UDim2.new(0, 300, 0, 32) or UDim2.new(0, 300, 0, 380)
    end)

    local function shutdown()
        alive = false
        running = false
        stopScan()
        pcall(function() holder:Destroy() end)
        pcall(function() overlay:Destroy() end)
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
