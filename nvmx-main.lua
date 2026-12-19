-- Loot Scanner (UI bertab)
-- Riwayat versi:
--   v2.5.0 (20 Des 2026): label versi; hasil di luar Workspace ditandai "[bukan di dunia]"
--   v2.4.0: Pantau (notifikasi + tanda otomatis), pencarian abaikan spasi, cari atribut/StringValue
--   v2.3.0: penanda di tepi layar diperbaiki, fallback posisi pivot, info area
--   v2.2.0: penanda kuning di layar + garis, outline Highlight
--   v2.0.0: UI bertab (Loot, Cari, Folder)
local VERSION = "v2.5.0"
local BUILD_DATE = "20 Des 2026"
-- Tab Loot  : daftar loot per nama + jumlah, search, detail posisi & jarak
-- Tab Cari  : cari nama apa saja di seluruh game (Workspace/ReplicatedStorage/Player)
-- Tab Folder: pilih folder sumber loot dari daftar folder, atau ketik namanya

local function notify(title, text)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = title, Text = text, Duration = 5
        })
    end)
    print("[" .. title .. "] " .. text)
end
notify("Loot Scanner " .. VERSION, "Script JALAN (build " .. BUILD_DATE .. ")")

local function main()
    -- matikan instance lama kalau skrip dijalankan ulang tanpa menutup
    local genv = (getgenv and getgenv()) or _G
    if genv.LootScannerKill then pcall(genv.LootScannerKill) end

    local Players = game:GetService("Players")
    local UIS = game:GetService("UserInputService")
    local RS = game:GetService("ReplicatedStorage")
    local lp = Players.LocalPlayer

    -- ===== parent GUI =====
    local parentGui
    pcall(function() if gethui then parentGui = gethui() end end)
    if not parentGui then
        local ok, cg = pcall(function() return game:GetService("CoreGui") end)
        if ok and cg then parentGui = cg end
    end
    if not parentGui then parentGui = lp:WaitForChild("PlayerGui") end

    local old = parentGui:FindFirstChild("LootScannerTabs")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "LootScannerTabs"
    gui.ResetOnSpawn = false
    gui.Parent = parentGui

    local alive = true

    -- ===== helper UI =====
    local WHITE = Color3.fromRGB(255, 255, 255)
    local C_BG = Color3.fromRGB(22, 22, 26)
    local C_LIST = Color3.fromRGB(30, 30, 36)
    local C_HEAD = Color3.fromRGB(48, 48, 58)
    local C_ROW = Color3.fromRGB(36, 36, 44)
    local C_BTN = Color3.fromRGB(55, 55, 65)
    local C_ACTIVE = Color3.fromRGB(60, 110, 200)
    local C_INPUT = Color3.fromRGB(40, 40, 48)

    local function mk(class, parent, props)
        local o = Instance.new(class)
        for k, v in pairs(props) do o[k] = v end
        o.Parent = parent
        return o
    end

    local function newList(page, top)
        local sf = mk("ScrollingFrame", page, {
            Size = UDim2.new(1, 0, 1, -top), Position = UDim2.new(0, 0, 0, top),
            BackgroundColor3 = C_LIST, BorderSizePixel = 0, ScrollBarThickness = 5,
            CanvasSize = UDim2.new(0, 0, 0, 0),
        })
        local lay = mk("UIListLayout", sf, {
            SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2),
        })
        lay:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
            sf.CanvasSize = UDim2.new(0, 0, 0, lay.AbsoluteContentSize.Y + 6)
        end)
        return sf
    end

    local function clear(sf)
        for _, c in ipairs(sf:GetChildren()) do
            if c:IsA("GuiObject") then c:Destroy() end
        end
    end

    local function row(sf, text, order, header, onClick, height)
        local b = mk("TextButton", sf, {
            Size = UDim2.new(1, -6, 0, height or (header and 28 or 22)),
            LayoutOrder = order,
            BackgroundColor3 = header and C_HEAD or C_ROW,
            BorderSizePixel = 0, TextColor3 = WHITE,
            TextXAlignment = Enum.TextXAlignment.Left,
            Font = header and Enum.Font.GothamSemibold or Enum.Font.Gotham,
            TextSize = header and 14 or 12, Text = text,
            AutoButtonColor = false, TextWrapped = true,
        })
        if onClick then b.MouseButton1Click:Connect(onClick) end
        return b
    end

    local function inputBox(page, ph, widthMinus)
        return mk("TextBox", page, {
            Size = UDim2.new(1, -widthMinus, 0, 28), Position = UDim2.new(0, 0, 0, 0),
            BackgroundColor3 = C_INPUT, TextColor3 = WHITE,
            PlaceholderText = ph, PlaceholderColor3 = Color3.fromRGB(150, 150, 150),
            Text = "", ClearTextOnFocus = false, Font = Enum.Font.Gotham,
            TextSize = 14, BorderSizePixel = 0,
        })
    end

    local function sideButton(page, text, xOff)
        return mk("TextButton", page, {
            Size = UDim2.new(0, 58, 0, 28), Position = UDim2.new(1, xOff or -58, 0, 0),
            BackgroundColor3 = C_BTN, TextColor3 = WHITE, Text = text,
            Font = Enum.Font.Gotham, TextSize = 13, BorderSizePixel = 0,
        })
    end

    local function infoLabel(page)
        return mk("TextLabel", page, {
            Size = UDim2.new(1, 0, 0, 18), Position = UDim2.new(0, 0, 0, 31),
            BackgroundTransparency = 1, TextColor3 = Color3.fromRGB(170, 170, 180),
            TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Gotham,
            TextSize = 12, Text = "", TextTruncate = Enum.TextTruncate.AtEnd,
        })
    end

    local function copy(s)
        if type(setclipboard) == "function" then
            pcall(setclipboard, s)
            notify("Disalin", s)
        else
            notify("Path", s)
        end
    end

    -- ===== jendela =====
    local win = mk("Frame", gui, {
        Size = UDim2.new(0, 340, 0, 420), Position = UDim2.new(0, 20, 0.15, 0),
        BackgroundColor3 = C_BG, BorderSizePixel = 0,
    })

    local title = mk("TextLabel", win, {
        Size = UDim2.new(1, -80, 0, 32), Position = UDim2.new(0, 8, 0, 0),
        BackgroundTransparency = 1, Text = "Loot Scanner " .. VERSION, TextColor3 = WHITE,
        TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBold,
        TextSize = 16, Active = true,
    })

    local function topBtn(text, xOff)
        return mk("TextButton", win, {
            Size = UDim2.new(0, 28, 0, 24), Position = UDim2.new(1, xOff, 0, 4),
            Text = text, BackgroundColor3 = C_BTN, TextColor3 = WHITE,
            Font = Enum.Font.Gotham, TextSize = 13, BorderSizePixel = 0,
        })
    end
    local closeBtn = topBtn("X", -32)
    local minBtn = topBtn("-", -64)

    -- drag lewat judul
    do
        local dragging, dragStart, startPos
        title.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = input.Position
                startPos = win.Position
            end
        end)
        UIS.InputChanged:Connect(function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
                or input.UserInputType == Enum.UserInputType.Touch) then
                local d = input.Position - dragStart
                win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
                                         startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end)
        UIS.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end)
    end

    -- ===== tab =====
    local tabNames = {"Loot", "Cari", "Folder"}
    local pages, tabBtns = {}, {}

    local function showTab(n)
        for k, p in pairs(pages) do p.Visible = (k == n) end
        for k, b in pairs(tabBtns) do
            b.BackgroundColor3 = (k == n) and C_ACTIVE or C_BTN
        end
    end

    for i, n in ipairs(tabNames) do
        tabBtns[n] = mk("TextButton", win, {
            Size = UDim2.new(1 / 3, -6, 0, 26),
            Position = UDim2.new((i - 1) / 3, 4, 0, 34),
            Text = n, BackgroundColor3 = C_BTN, TextColor3 = WHITE,
            Font = Enum.Font.GothamSemibold, TextSize = 13, BorderSizePixel = 0,
        })
        pages[n] = mk("Frame", win, {
            Size = UDim2.new(1, -16, 1, -70), Position = UDim2.new(0, 8, 0, 66),
            BackgroundTransparency = 1, Visible = false,
        })
        tabBtns[n].MouseButton1Click:Connect(function() showTab(n) end)
    end

    -- ===== isi tab Loot =====
    local lootSearch = inputBox(pages.Loot, "Cari nama loot...", 124)
    local tracerBtn = sideButton(pages.Loot, "Garis", -120)
    local clearBtn = sideButton(pages.Loot, "Hapus", -58)
    local lootInfo = infoLabel(pages.Loot)
    local lootList = newList(pages.Loot, 52)

    -- ===== isi tab Cari =====
    local cariBox = inputBox(pages.Cari, "Cari nama apa saja...", 124)
    local cariBtn = sideButton(pages.Cari, "Cari", -120)
    local pantauBtn = sideButton(pages.Cari, "Pantau", -58)
    local cariInfo = infoLabel(pages.Cari)
    local cariList = newList(pages.Cari, 52)

    -- ===== isi tab Folder =====
    local fBox = inputBox(pages.Folder, "Nama folder sumber (mis. Loot)", 64)
    local fBtn = sideButton(pages.Folder, "Set")
    local fInfo = infoLabel(pages.Folder)
    local fList = newList(pages.Folder, 52)

    showTab("Loot")
    notify("Loot Scanner", "UI dibuat")

    -- ===== util data =====
    local function posOf(inst)
        if inst:IsA("Model") then
            local ok, cf = pcall(function() return inst:GetPivot() end)
            if ok then return cf.Position end
        elseif inst:IsA("BasePart") then
            return inst.Position
        end
        return nil
    end

    local function myPos()
        local ch = lp.Character
        local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
        return hrp and hrp.Position or nil
    end

    -- huruf kecil, tanpa spasi/_/-/. : "Golden Sleigh Bell" cocok dengan "GoldenSleighBell"
    local function norm(str)
        local r = string.gsub(string.lower(tostring(str)), "[%s_%-%.]", "")
        return r
    end

    local function findByName(name)
        if name == "" then return nil end
        for _, root in ipairs({workspace, RS}) do
            local f = root:FindFirstChild(name) or root:FindFirstChild(name, true)
            if f then return f end
        end
        return nil
    end

    -- ===== MARKER =====
    -- 1) Highlight kuning (outline tembus tembok) untuk 30 item terdekat
    -- 2) Penanda di layar: titik + nama + jarak, menempel ke tepi layar kalau
    --    item di luar pandangan / di belakang, plus garis dari bawah layar (opsional)
    local YELLOW = Color3.fromRGB(255, 255, 0)
    local BLACK = Color3.fromRGB(0, 0, 0)
    local RunService = game:GetService("RunService")
    local MAX_SHOW, MAX_HL = 60, 30

    for _, n in ipairs({"LootMarks", "LootOverlay"}) do
        local o = parentGui:FindFirstChild(n)
        if o then o:Destroy() end
    end

    local holder = Instance.new("Folder")
    holder.Name = "LootMarks"
    holder.Parent = parentGui

    local overlay = Instance.new("ScreenGui")
    overlay.Name = "LootOverlay"
    overlay.ResetOnSpawn = false
    overlay.IgnoreGuiInset = true
    overlay.DisplayOrder = 10
    overlay.Parent = parentGui

    local marks = {}        -- instance -> data marker
    local markedNames = {}  -- nama loot yang ditandai (item baru ikut ditandai)
    local markCount = 0
    local tracerOn = true

    local function anchorPart(inst)
        if inst:IsA("BasePart") then return inst end
        if inst:IsA("Model") and inst.PrimaryPart then return inst.PrimaryPart end
        return inst:FindFirstChildWhichIsA("BasePart", true)
    end

    local function markPos(m)
        local pt = m.part
        if pt and pt.Parent then return pt.Position end
        if m.inst and m.inst.Parent then return posOf(m.inst) end
        return nil
    end

    local function unmark(inst)
        local m = marks[inst]
        if not m then return end
        marks[inst] = nil
        markCount = markCount - 1
        for _, k in ipairs({"hl", "dot", "lbl", "line"}) do
            if m[k] then pcall(function() m[k]:Destroy() end) end
        end
    end

    local function mark(inst)
        if marks[inst] or not inst.Parent then return end
        local m = {name = inst.Name, inst = inst, dist = 1e9, show = true}

        local okH, hl = pcall(function()
            local h = Instance.new("Highlight")
            h.Adornee = inst
            h.FillColor = YELLOW
            h.OutlineColor = YELLOW
            h.FillTransparency = 0.45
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
            line.BackgroundColor3 = YELLOW
            line.BackgroundTransparency = 0.25
            line.BorderSizePixel = 0
            line.Visible = false
            line.Parent = overlay
            m.line = line

            local dot = Instance.new("Frame")
            dot.Size = UDim2.fromOffset(14, 14)
            dot.AnchorPoint = Vector2.new(0.5, 0.5)
            dot.BackgroundColor3 = YELLOW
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
            lbl.Size = UDim2.fromOffset(200, 18)
            lbl.AnchorPoint = Vector2.new(0.5, 0)
            lbl.BackgroundTransparency = 1
            lbl.TextColor3 = YELLOW
            lbl.TextStrokeColor3 = BLACK
            lbl.TextStrokeTransparency = 0
            lbl.Font = Enum.Font.GothamBold
            lbl.TextSize = 14
            lbl.Text = inst.Name
            lbl.Visible = false
            lbl.Parent = overlay
            m.lbl = lbl
        end)

        marks[inst] = m
        markCount = markCount + 1
    end

    local function clearMarks()
        for inst in pairs(marks) do unmark(inst) end
        markedNames = {}
    end

    -- tiap 0.5 detik: hitung jarak, urutkan, hanya yang terdekat yang digambar
    task.spawn(function()
        while alive do
            local me = myPos()
            local arr = {}
            for inst, m in pairs(marks) do
                if not inst.Parent then
                    unmark(inst)
                else
                    local mp = markPos(m)
                    if mp and me then
                        m.dist = (mp - me).Magnitude
                    else
                        m.dist = 1e9
                    end
                    arr[#arr + 1] = m
                end
            end
            table.sort(arr, function(a, b) return a.dist < b.dist end)
            for i, m in ipairs(arr) do
                m.show = i <= MAX_SHOW
                if m.hl then m.hl.Enabled = i <= MAX_HL end
                if m.lbl then
                    if m.dist < 1e9 then
                        m.lbl.Text = string.format("%s  [%d]", m.name, math.floor(m.dist + 0.5))
                    else
                        m.lbl.Text = m.name
                    end
                end
            end
            task.wait(0.5)
        end
    end)

    -- tiap frame: posisikan penanda di layar
    local function drawStep()
        local cam = workspace.CurrentCamera
        if not cam then return end
        local vp = cam.ViewportSize
        local cx, cy = vp.X / 2, vp.Y / 2
        local margin = 40
        for _, m in pairs(marks) do
            local wp = markPos(m)
            if m.dot and m.show and wp then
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
                local sz = off and 22 or 14
                if m.dotSize ~= sz then
                    m.dotSize = sz
                    m.dot.Size = UDim2.fromOffset(sz, sz)
                end
                m.dot.Position = UDim2.fromOffset(px, py)
                m.dot.Visible = true
                -- label dijaga tetap di dalam layar
                local lx = math.clamp(px, 110, math.max(110, vp.X - 110))
                local ly = py + 14
                if py > vp.Y - 50 then ly = py - 32 end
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
    local renderConn = RunService.RenderStepped:Connect(function()
        pcall(drawStep)
    end)

    -- ===== TAB LOOT =====
    local source = nil
    local sourceName = "Loot"
    local conns = {}
    local expanded = {}
    local lootRender
    local setSource

    local function collect()
        local groups, total = {}, 0
        local function walk(parent)
            for _, c in ipairs(parent:GetChildren()) do
                if c:IsA("Folder") then
                    walk(c)
                else
                    local g = groups[c.Name]
                    if not g then
                        g = {}
                        groups[c.Name] = g
                    end
                    g[#g + 1] = c
                    total = total + 1
                end
            end
        end
        walk(source)
        return groups, total
    end

    local rendering = false
    lootRender = function()
        if rendering or not alive then return end
        rendering = true
        clear(lootList)

        if not source or not source.Parent then
            lootInfo.Text = "Folder '" .. sourceName .. "' belum ditemukan, mencari ulang... (atau pilih di tab Folder)"
            rendering = false
            return
        end

        local groups, total = collect()
        for n in pairs(markedNames) do
            local g = groups[n]
            if g then
                for _, it in ipairs(g) do mark(it) end
            end
        end
        local q = norm(lootSearch.Text or "")
        local me = myPos()

        local names = {}
        for n in pairs(groups) do
            if q == "" or string.find(norm(n), q, 1, true) then
                names[#names + 1] = n
            end
        end
        table.sort(names)

        local order, shown = 0, 0
        for _, n in ipairs(names) do
            local items = groups[n]
            shown = shown + #items
            order = order + 1
            local open = expanded[n]
            local on = markedNames[n]
            row(lootList, (open and "v " or "> ") .. (on and "[*] " or "") .. n .. "   x" .. #items, order, true, function()
                if markedNames[n] then
                    markedNames[n] = nil
                    expanded[n] = nil
                    for _, it in ipairs(items) do unmark(it) end
                else
                    markedNames[n] = true
                    expanded[n] = true
                    for _, it in ipairs(items) do mark(it) end
                    local me2 = myPos()
                    if me2 then
                        local best = math.huge
                        for _, it in ipairs(items) do
                            local pp = posOf(it)
                            if pp then
                                local d = (pp - me2).Magnitude
                                if d < best then best = d end
                            end
                        end
                        if best > 1500 and best < math.huge then
                            notify("Loot Scanner", n .. " terdekat " .. math.floor(best)
                                .. " stud (area lain). Ikuti titik di tepi layar.")
                        end
                    end
                end
                lootRender()
            end)

            if open then
                local rows = {}
                for _, it in ipairs(items) do
                    local p = posOf(it)
                    local dist = (p and me) and (p - me).Magnitude or math.huge
                    rows[#rows + 1] = {p = p, dist = dist, inst = it,
                        area = (it.Parent and it.Parent ~= source) and it.Parent.Name or nil}
                end
                table.sort(rows, function(a, b) return a.dist < b.dist end)
                for i, r in ipairs(rows) do
                    order = order + 1
                    local txt
                    if r.p then
                        txt = string.format("   %d) %d, %d, %d", i,
                            math.floor(r.p.X + 0.5), math.floor(r.p.Y + 0.5), math.floor(r.p.Z + 0.5))
                        if r.dist ~= math.huge then
                            txt = txt .. string.format("  (%d stud)", math.floor(r.dist + 0.5))
                        end
                    else
                        txt = "   " .. i .. ") posisi tidak diketahui"
                    end
                    if r.area then txt = txt .. "  <" .. r.area .. ">" end
                    if marks[r.inst] then txt = "[*]" .. txt end
                    row(lootList, txt, order, false, function()
                        if marks[r.inst] then unmark(r.inst) else mark(r.inst) end
                        lootRender()
                    end)
                end
            end
        end

        lootInfo.Text = source.Name .. " | " .. #names .. " jenis | " .. shown .. "/" .. total .. " item | outline " .. markCount
        rendering = false
    end

    local pending = false
    local function schedule()
        if pending or not alive then return end
        pending = true
        task.delay(1, function()
            pending = false
            if alive then lootRender() end
        end)
    end

    setSource = function(inst)
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        conns = {}
        source = inst
        sourceName = inst.Name
        conns[#conns + 1] = inst.DescendantAdded:Connect(schedule)
        conns[#conns + 1] = inst.DescendantRemoving:Connect(schedule)
        expanded = {}
        lootRender()
        notify("Loot Scanner", "Sumber: " .. inst:GetFullName())
    end

    lootSearch:GetPropertyChangedSignal("Text"):Connect(lootRender)
    tracerBtn.BackgroundColor3 = C_ACTIVE
    tracerBtn.MouseButton1Click:Connect(function()
        tracerOn = not tracerOn
        tracerBtn.BackgroundColor3 = tracerOn and C_ACTIVE or C_BTN
    end)
    clearBtn.MouseButton1Click:Connect(function()
        clearMarks()
        lootRender()
        notify("Loot Scanner", "Semua outline dihapus")
    end)

    -- cari folder sumber terus sampai ketemu (folder bisa dimuat belakangan)
    task.spawn(function()
        local warned = false
        while alive do
            if not source or not source.Parent then
                local f = findByName(sourceName)
                if f then
                    setSource(f)
                else
                    lootRender()
                    if not warned then
                        warned = true
                        notify("Loot Scanner", "Folder '" .. sourceName .. "' belum ada, mencari terus...")
                    end
                end
            end
            task.wait(3)
        end
    end)

    -- ===== TAB CARI =====
    local searchId = 0

    local function nameHit(str, q)
        return string.find(norm(str), q, 1, true) ~= nil
    end

    -- cocok lewat nama, nilai StringValue, atau atribut teks pada Model/Tool
    local function matchObj(d, q)
        if nameHit(d.Name, q) then return true end
        local c = d.ClassName
        if c == "StringValue" then
            return nameHit(d.Value, q)
        elseif c == "Model" or c == "Tool" then
            local ok, at = pcall(function() return d:GetAttributes() end)
            if ok then
                for _, v in pairs(at) do
                    if type(v) == "string" and nameHit(v, q) then return true end
                end
            end
        end
        return false
    end

    local function doSearch()
        searchId = searchId + 1
        local my = searchId
        local q = norm(cariBox.Text or "")
        clear(cariList)
        if q == "" then
            cariInfo.Text = "Ketik nama dulu"
            return
        end
        cariInfo.Text = "Mencari..."
        local me = myPos()
        local results, checked, order = 0, 0, 0
        local inWorldCount = 0
        local LIMIT = 200

        local function visit(d)
            checked = checked + 1
            if matchObj(d, q) and not d:IsDescendantOf(gui) and not d:IsDescendantOf(overlay) then
                results = results + 1
                if d:IsDescendantOf(workspace) then inWorldCount = inWorldCount + 1 end
                if results <= LIMIT then
                    order = order + 1
                    local full = d:GetFullName()
                    local inWorld = d:IsDescendantOf(workspace)
                    local line1 = d.Name .. " <" .. d.ClassName .. ">"
                    if inWorld then
                        local pp = posOf(d)
                        if pp and me then
                            line1 = line1 .. string.format("  (%d stud)", math.floor((pp - me).Magnitude + 0.5))
                        end
                    else
                        line1 = "[bukan di dunia] " .. line1
                    end
                    row(cariList, line1 .. "\n" .. full, order, false, function()
                        copy(full)
                        if inWorld then
                            mark(d)
                        else
                            notify("Loot Scanner", "Ini data/preview di luar Workspace, tidak ada di map. Tidak ditandai.")
                        end
                    end, 38)
                end
            end
            if checked % 400 == 0 then
                cariInfo.Text = "Mencari... " .. checked .. " diperiksa, " .. results .. " hasil"
                task.wait()
            end
        end

        local roots = {workspace, RS, lp, game:GetService("Lighting"), game:GetService("ReplicatedFirst")}
        for _, root in ipairs(roots) do
            for _, child in ipairs(root:GetChildren()) do
                if my ~= searchId or not alive then return end
                visit(child)
                local ok, desc = pcall(function() return child:GetDescendants() end)
                if ok then
                    for _, d in ipairs(desc) do
                        if my ~= searchId or not alive then return end
                        visit(d)
                    end
                end
            end
        end
        if type(getnilinstances) == "function" then
            local ok, nl = pcall(getnilinstances)
            if ok and type(nl) == "table" then
                for _, d in ipairs(nl) do
                    if my ~= searchId or not alive then return end
                    visit(d)
                end
            end
        end

        local extra = results > LIMIT and (" (ditampilkan " .. LIMIT .. ")") or ""
        if results == 0 then
            cariInfo.Text = "Tidak ada hasil | " .. checked .. " diperiksa | coba Pantau"
        else
            cariInfo.Text = results .. " hasil" .. extra .. " | " .. inWorldCount .. " di dunia | " .. checked .. " diperiksa"
        end
    end

    -- ===== PANTAU: beri tahu & tandai otomatis saat item dengan nama itu muncul =====
    local watch = {}
    local watchConn

    local function ancestorMarked(inst)
        local par = inst.Parent
        while par and par ~= workspace do
            if marks[par] then return true end
            par = par.Parent
        end
        return false
    end

    local function watchCheck(inst)
        if marks[inst] then return end
        if not (inst:IsA("Model") or inst:IsA("BasePart") or inst:IsA("Tool")) then return end
        if inst:IsDescendantOf(gui) then return end
        local nm = norm(inst.Name)
        for _, w in ipairs(watch) do
            if string.find(nm, w, 1, true) then
                if not ancestorMarked(inst) then
                    mark(inst)
                    notify("Loot Scanner", "DITEMUKAN: " .. inst.Name .. "  " .. inst:GetFullName())
                end
                return
            end
        end
    end

    watchConn = workspace.DescendantAdded:Connect(function(d)
        if #watch > 0 then pcall(watchCheck, d) end
    end)

    pantauBtn.MouseButton1Click:Connect(function()
        local q = norm(cariBox.Text or "")
        if q == "" then
            watch = {}
            cariInfo.Text = "Daftar pantauan dikosongkan"
            notify("Loot Scanner", "Pantauan dikosongkan")
            return
        end
        for _, w in ipairs(watch) do
            if w == q then
                notify("Loot Scanner", "Sudah dipantau")
                return
            end
        end
        watch[#watch + 1] = q
        cariInfo.Text = "Dipantau: " .. table.concat(watch, ", ")
        notify("Loot Scanner", "Memantau '" .. cariBox.Text .. "'. Ada notifikasi + penanda kalau muncul.")
        task.spawn(function()
            for i, d in ipairs(workspace:GetDescendants()) do
                if not alive then return end
                pcall(watchCheck, d)
                if i % 400 == 0 then task.wait() end
            end
        end)
    end)

    cariBtn.MouseButton1Click:Connect(function() task.spawn(doSearch) end)
    cariBox.FocusLost:Connect(function(enter) if enter then task.spawn(doSearch) end end)

    -- ===== TAB FOLDER =====
    local function refreshFolders()
        clear(fList)
        local order, n = 0, 0
        local function walk(parent, depth)
            if depth > 3 or n > 300 then return end
            for _, c in ipairs(parent:GetChildren()) do
                if c:IsA("Folder") then
                    n = n + 1
                    order = order + 1
                    row(fList, string.rep("   ", depth - 1) .. c.Name .. "  (" .. #c:GetChildren() .. ")",
                        order, false, function()
                            setSource(c)
                            showTab("Loot")
                        end)
                    walk(c, depth + 1)
                end
            end
        end
        order = order + 1
        row(fList, "Workspace", order, true)
        walk(workspace, 1)
        order = order + 1
        row(fList, "ReplicatedStorage", order, true)
        walk(RS, 1)
        fInfo.Text = n .. " folder | ketuk folder = jadikan sumber loot"
    end

    local function setByName()
        local name = string.gsub(fBox.Text or "", "^%s*(.-)%s*$", "%1")
        local f = findByName(name)
        if f then
            setSource(f)
            showTab("Loot")
        else
            notify("Loot Scanner", "Folder '" .. name .. "' tidak ditemukan")
        end
    end
    fBtn.MouseButton1Click:Connect(setByName)
    fBox.FocusLost:Connect(function(enter) if enter then setByName() end end)

    tabBtns.Folder.MouseButton1Click:Connect(refreshFolders)
    refreshFolders()

    -- ===== minimize & tutup =====
    local minimized = false
    minBtn.MouseButton1Click:Connect(function()
        minimized = not minimized
        for _, n in ipairs(tabNames) do
            tabBtns[n].Visible = not minimized
        end
        if minimized then
            for _, p in pairs(pages) do p.Visible = false end
            win.Size = UDim2.new(0, 340, 0, 34)
        else
            win.Size = UDim2.new(0, 340, 0, 420)
            showTab("Loot")
        end
    end)

    local function shutdown()
        alive = false
        for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
        pcall(function() renderConn:Disconnect() end)
        pcall(function() watchConn:Disconnect() end)
        clearMarks()
        pcall(function() holder:Destroy() end)
        pcall(function() overlay:Destroy() end)
        pcall(function() gui:Destroy() end)
    end
    closeBtn.MouseButton1Click:Connect(shutdown)
    genv.LootScannerKill = shutdown

    notify("Loot Scanner " .. VERSION, "Siap dipakai")
end

local ok, err = xpcall(main, function(e) return tostring(e) end)
if not ok then
    notify("Loot Scanner ERROR", string.sub(tostring(err), 1, 180))
    pcall(function() setclipboard(tostring(err)) end)
end
