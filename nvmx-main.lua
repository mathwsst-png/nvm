-- Helicopter Keys Scanner (Police Station)
-- Riwayat versi:
--   v0.1.0 (23 Des 2026): cari Helicopter Keys; HIJAU kalau di area Police Station,
--                          kuning kalau di tempat lain; outline + titik + jarak + garis
local VERSION = "v0.1.0"
local BUILD_DATE = "23 Des 2026"

local CONFIG = {
    ItemName = "HelicopterKeys", -- nama item (abaikan spasi/huruf besar)
    AreaName = "Police",         -- nama model/folder area (mis. PoliceStation)
    AreaMargin = 12,             -- toleransi (stud) di sekitar kotak area
}

local function notify(title, text)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = title, Text = text, Duration = 6
        })
    end)
    print("[" .. title .. "] " .. text)
end
notify("Heli Key Scanner " .. VERSION, "Script JALAN (build " .. BUILD_DATE .. ")")

local function main()
    local genv = (getgenv and getgenv()) or _G
    if genv.HeliKeyKill then pcall(genv.HeliKeyKill) end

    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UIS = game:GetService("UserInputService")
    local lp = Players.LocalPlayer
    local alive = true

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
    for _, n in ipairs({"HeliKeyGui", "HeliKeyOverlay", "HeliKeyMarks"}) do
        local o = parentGui:FindFirstChild(n)
        if o then o:Destroy() end
    end

    local gui = Instance.new("ScreenGui")
    gui.Name = "HeliKeyGui"
    gui.ResetOnSpawn = false
    gui.Parent = parentGui

    local overlay = Instance.new("ScreenGui")
    overlay.Name = "HeliKeyOverlay"
    overlay.ResetOnSpawn = false
    overlay.IgnoreGuiInset = true
    overlay.DisplayOrder = 10
    overlay.Parent = parentGui

    local holder = Instance.new("Folder")
    holder.Name = "HeliKeyMarks"
    holder.Parent = parentGui

    -- ===== UI =====
    local WHITE = Color3.fromRGB(255, 255, 255)
    local GREEN = Color3.fromRGB(0, 255, 80)
    local YELLOW = Color3.fromRGB(255, 200, 0)
    local BLACK = Color3.fromRGB(0, 0, 0)
    local C_BTN = Color3.fromRGB(55, 55, 65)
    local C_ON = Color3.fromRGB(60, 110, 200)

    local function mk(class, parent, props)
        local o = Instance.new(class)
        for k, v in pairs(props) do o[k] = v end
        o.Parent = parent
        return o
    end

    local win = mk("Frame", gui, {
        Size = UDim2.new(0, 300, 0, 270), Position = UDim2.new(0, 20, 0.25, 0),
        BackgroundColor3 = Color3.fromRGB(22, 22, 26), BorderSizePixel = 0,
    })
    local title = mk("TextLabel", win, {
        Size = UDim2.new(1, -70, 0, 30), Position = UDim2.new(0, 8, 0, 0),
        BackgroundTransparency = 1, Text = "Heli Key Scanner " .. VERSION, TextColor3 = WHITE,
        TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBold,
        TextSize = 15, Active = true,
    })
    local function smallBtn(text, xOff)
        return mk("TextButton", win, {
            Size = UDim2.new(0, 28, 0, 24), Position = UDim2.new(1, xOff, 0, 3),
            Text = text, BackgroundColor3 = C_BTN, TextColor3 = WHITE,
            Font = Enum.Font.Gotham, TextSize = 13, BorderSizePixel = 0,
        })
    end
    local closeBtn = smallBtn("X", -32)
    local minBtn = smallBtn("-", -64)

    local function box(y, ph, text)
        return mk("TextBox", win, {
            Size = UDim2.new(1, -16, 0, 28), Position = UDim2.new(0, 8, 0, y),
            BackgroundColor3 = Color3.fromRGB(40, 40, 48), TextColor3 = WHITE,
            PlaceholderText = ph, Text = text, ClearTextOnFocus = false,
            Font = Enum.Font.Gotham, TextSize = 14, BorderSizePixel = 0,
        })
    end
    local itemBox = box(34, "Nama item", CONFIG.ItemName)
    local areaBox = box(66, "Nama area (mis. Police)", CONFIG.AreaName)

    local function rowBtn(text, i)
        return mk("TextButton", win, {
            Size = UDim2.new(1 / 3, -8, 0, 28),
            Position = UDim2.new((i - 1) / 3, 8, 0, 98),
            Text = text, BackgroundColor3 = C_BTN, TextColor3 = WHITE,
            Font = Enum.Font.GothamSemibold, TextSize = 13, BorderSizePixel = 0,
        })
    end
    local rescanBtn = rowBtn("Scan ulang", 1)
    local tracerBtn = rowBtn("Garis", 2)
    local otherBtn = rowBtn("Lainnya", 3)
    tracerBtn.BackgroundColor3 = C_ON
    otherBtn.BackgroundColor3 = C_ON

    local statusLbl = mk("TextLabel", win, {
        Size = UDim2.new(1, -16, 1, -136), Position = UDim2.new(0, 8, 0, 130),
        BackgroundColor3 = Color3.fromRGB(30, 30, 36), BorderSizePixel = 0,
        TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top, Font = Enum.Font.Gotham,
        TextSize = 13, TextWrapped = true, Text = "Memulai...",
    })

    do -- drag lewat judul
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

    -- ===== util posisi =====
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
        local ch = lp.Character
        local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
        return hrp and hrp.Position or nil
    end

    -- kotak (AABB) dari semua part di dalam sebuah model/folder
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

    -- ===== marker =====
    local MAX_HL = 30
    local marks = {}      -- instance -> data
    local tracerOn = true
    local showOther = true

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
        if m.hl then m.hl.FillColor = color m.hl.OutlineColor = color end
        if m.dot then m.dot.BackgroundColor3 = color end
        if m.lbl then m.lbl.TextColor3 = color end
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
        local m = {inst = inst, name = inst.Name, dist = 1e9, inside = false, color = color}
        local okH, hl = pcall(function()
            local h = Instance.new("Highlight")
            h.Adornee = inst
            h.FillTransparency = 0.4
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
            lbl.Size = UDim2.fromOffset(240, 20)
            lbl.AnchorPoint = Vector2.new(0.5, 0)
            lbl.BackgroundTransparency = 1
            lbl.TextStrokeColor3 = BLACK
            lbl.TextStrokeTransparency = 0
            lbl.Font = Enum.Font.GothamBold
            lbl.TextSize = 15
            lbl.Text = inst.Name
            lbl.Visible = false
            lbl.Parent = overlay
            m.lbl = lbl
        end)
        paint(m, color)
        marks[inst] = m
    end

    local function clearMarks()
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
    local renderConn = RunService.RenderStepped:Connect(function() pcall(drawStep) end)

    -- ===== cari area (Police Station) =====
    local areaInst, areaMin, areaMax
    local lastAreaSearch = -100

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
        if best then
            areaInst, areaMin, areaMax = best, bMin, bMax
        end
    end

    -- ===== cari item =====
    local function patterns()
        local q = norm(itemBox.Text or "")
        if q == "" then return {} end
        local list = {q}
        if string.find(q, "helicopter", 1, true) then
            list[#list + 1] = (string.gsub(q, "helicopter", "heli"))
        end
        return list
    end

    local known = {}  -- instance item yang cocok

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

    local addConn = workspace.DescendantAdded:Connect(function(d)
        pcall(track, d, patterns())
    end)
    local remConn = workspace.DescendantRemoving:Connect(function(d)
        if known[d] then
            known[d] = nil
            unmark(d)
        end
    end)

    -- ===== loop status & klasifikasi =====
    local notifiedInside = false
    local rescanFlag = true

    local function updateOnce()
        local me = myPos()

        if rescanFlag then
            rescanFlag = false
            for inst in pairs(known) do known[inst] = nil end
            clearMarks()
            areaInst, areaMin, areaMax = nil, nil, nil
            notifiedInside = false
            statusLbl.Text = "Scan ulang..."
            findArea()
            fullScan()
        elseif (not areaInst or not areaInst.Parent) and os.clock() - lastAreaSearch > 6 then
            areaInst, areaMin, areaMax = nil, nil, nil
            findArea()
        end

        -- area bisa bergeser/streaming: perbarui kotak sesekali
        local insideN, otherN = 0, 0
        local nearest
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
                    m.lbl.Text = string.format("%s  [%d]%s", m.name, math.floor(m.dist + 0.5), tag)
                else
                    m.lbl.Text = m.name .. tag
                end
            end
        end

        if insideN > 0 and not notifiedInside then
            notifiedInside = true
            notify("Heli Key Scanner", "Helicopter Keys ADA di Police Station! (" .. math.floor(nearest or 0) .. " stud)")
        elseif insideN == 0 then
            notifiedInside = false
        end

        local lines = {}
        if areaInst then
            lines[#lines + 1] = "Area: " .. areaInst:GetFullName()
        else
            lines[#lines + 1] = "Area '" .. tostring(areaBox.Text) .. "': belum ketemu (mencari ulang...)"
        end
        if insideN > 0 then
            lines[#lines + 1] = "HIJAU: ada " .. insideN .. " di area, terdekat " .. math.floor(nearest or 0) .. " stud"
        else
            lines[#lines + 1] = "Tidak ada di Police Station saat ini"
        end
        lines[#lines + 1] = "Di tempat lain (kuning): " .. otherN
        lines[#lines + 1] = "Dipantau terus: item baru ikut terdeteksi"
        statusLbl.Text = table.concat(lines, "\n")
    end

    task.spawn(function()
        while alive do
            local ok, err = pcall(updateOnce)
            if not ok then statusLbl.Text = "ERROR: " .. tostring(err) end
            task.wait(1)
        end
    end)

    -- ===== tombol =====
    rescanBtn.MouseButton1Click:Connect(function()
        rescanFlag = true
        notify("Heli Key Scanner", "Scan ulang")
    end)
    tracerBtn.MouseButton1Click:Connect(function()
        tracerOn = not tracerOn
        tracerBtn.BackgroundColor3 = tracerOn and C_ON or C_BTN
    end)
    otherBtn.MouseButton1Click:Connect(function()
        showOther = not showOther
        otherBtn.BackgroundColor3 = showOther and C_ON or C_BTN
    end)
    itemBox.FocusLost:Connect(function() rescanFlag = true end)
    areaBox.FocusLost:Connect(function() rescanFlag = true end)

    local minimized = false
    minBtn.MouseButton1Click:Connect(function()
        minimized = not minimized
        for _, o in ipairs({itemBox, areaBox, rescanBtn, tracerBtn, otherBtn, statusLbl}) do
            o.Visible = not minimized
        end
        win.Size = minimized and UDim2.new(0, 300, 0, 32) or UDim2.new(0, 300, 0, 270)
    end)

    local function shutdown()
        alive = false
        pcall(function() renderConn:Disconnect() end)
        pcall(function() addConn:Disconnect() end)
        pcall(function() remConn:Disconnect() end)
        clearMarks()
        pcall(function() holder:Destroy() end)
        pcall(function() overlay:Destroy() end)
        pcall(function() gui:Destroy() end)
    end
    closeBtn.MouseButton1Click:Connect(shutdown)
    genv.HeliKeyKill = shutdown

    notify("Heli Key Scanner " .. VERSION, "Siap, memindai...")
end

local ok, err = xpcall(main, function(e) return tostring(e) end)
if not ok then
    notify("Heli Key Scanner ERROR", string.sub(tostring(err), 1, 180))
    pcall(function() setclipboard(tostring(err)) end)
end
