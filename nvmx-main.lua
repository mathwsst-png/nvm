-- Loot Scanner UI (Workspace.Loot)
-- Fitur: daftar loot per nama + jumlah, kolom search, ketuk nama untuk lihat
-- posisi & jarak tiap item, tombol Refresh, auto-update saat loot muncul/hilang.

local function notify(title, text)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = title, Text = text, Duration = 5
        })
    end)
    print("[" .. title .. "] " .. text)
end
notify("Loot Scanner", "Script JALAN")

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local lp = Players.LocalPlayer

-- ===== cari folder Loot =====
local lootFolder = workspace:FindFirstChild("Loot") or workspace:FindFirstChild("Loot", true)
if not lootFolder then
    notify("Loot Scanner", "Folder 'Loot' tidak ditemukan di Workspace")
    return
end

-- ===== parent GUI =====
local parentGui
pcall(function() if gethui then parentGui = gethui() end end)
if not parentGui then
    local ok, cg = pcall(function() return game:GetService("CoreGui") end)
    if ok and cg then parentGui = cg end
end
if not parentGui then parentGui = lp:WaitForChild("PlayerGui") end

local old = parentGui:FindFirstChild("LootScannerGui")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "LootScannerGui"
gui.ResetOnSpawn = false
gui.Parent = parentGui

-- ===== kerangka UI =====
local main = Instance.new("Frame", gui)
main.Size = UDim2.new(0, 320, 0, 380)
main.Position = UDim2.new(0, 20, 0.2, 0)
main.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
main.BorderSizePixel = 0

local title = Instance.new("TextLabel", main)
title.Size = UDim2.new(1, -150, 0, 32)
title.Position = UDim2.new(0, 8, 0, 0)
title.BackgroundTransparency = 1
title.Text = "Loot Scanner"
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Font = Enum.Font.GothamBold
title.TextSize = 16

local function mkBtn(text, xOff, w)
    local b = Instance.new("TextButton", main)
    b.Size = UDim2.new(0, w, 0, 24)
    b.Position = UDim2.new(1, xOff, 0, 4)
    b.Text = text
    b.BackgroundColor3 = Color3.fromRGB(55, 55, 65)
    b.TextColor3 = Color3.fromRGB(255, 255, 255)
    b.Font = Enum.Font.Gotham
    b.TextSize = 13
    b.BorderSizePixel = 0
    return b
end
local closeBtn = mkBtn("X", -32, 28)
local minBtn = mkBtn("-", -64, 28)
local refreshBtn = mkBtn("Refresh", -134, 66)

local search = Instance.new("TextBox", main)
search.Size = UDim2.new(1, -16, 0, 28)
search.Position = UDim2.new(0, 8, 0, 36)
search.BackgroundColor3 = Color3.fromRGB(40, 40, 48)
search.TextColor3 = Color3.fromRGB(255, 255, 255)
search.PlaceholderText = "Cari nama loot..."
search.PlaceholderColor3 = Color3.fromRGB(150, 150, 150)
search.Text = ""
search.ClearTextOnFocus = false
search.Font = Enum.Font.Gotham
search.TextSize = 14
search.BorderSizePixel = 0

local info = Instance.new("TextLabel", main)
info.Size = UDim2.new(1, -16, 0, 18)
info.Position = UDim2.new(0, 8, 0, 68)
info.BackgroundTransparency = 1
info.TextColor3 = Color3.fromRGB(170, 170, 180)
info.TextXAlignment = Enum.TextXAlignment.Left
info.Font = Enum.Font.Gotham
info.TextSize = 12
info.Text = ""

local list = Instance.new("ScrollingFrame", main)
list.Size = UDim2.new(1, -16, 1, -96)
list.Position = UDim2.new(0, 8, 0, 90)
list.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
list.BorderSizePixel = 0
list.ScrollBarThickness = 5
list.CanvasSize = UDim2.new(0, 0, 0, 0)

local layout = Instance.new("UIListLayout", list)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, 2)
layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    list.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 6)
end)

-- ===== geser jendela (drag lewat judul) =====
do
    local dragging, dragStart, startPos
    title.Active = true
    title.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = main.Position
        end
    end)
    UIS.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - dragStart
            main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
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

-- ===== logika scan =====
local expanded = {}   -- nama -> true kalau detailnya dibuka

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

-- kumpulkan item loot (Folder di dalam Loot ikut ditelusuri)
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
    walk(lootFolder)
    return groups, total
end

local function clearList()
    for _, c in ipairs(list:GetChildren()) do
        if c:IsA("GuiObject") then c:Destroy() end
    end
end

local function mkRow(text, order, isHeader)
    local r = Instance.new(isHeader and "TextButton" or "TextLabel")
    r.Size = UDim2.new(1, -6, 0, isHeader and 28 or 20)
    r.LayoutOrder = order
    r.BackgroundColor3 = isHeader and Color3.fromRGB(48, 48, 58) or Color3.fromRGB(34, 34, 40)
    r.BorderSizePixel = 0
    r.TextColor3 = Color3.fromRGB(255, 255, 255)
    r.TextXAlignment = Enum.TextXAlignment.Left
    r.Font = isHeader and Enum.Font.GothamSemibold or Enum.Font.Gotham
    r.TextSize = isHeader and 14 or 12
    r.Text = text
    r.Parent = list
    return r
end

local busy = false
local function render()
    if busy then return end
    busy = true

    local groups, total = collect()
    local q = string.lower(search.Text or "")
    local me = myPos()

    local names = {}
    for n in pairs(groups) do
        if q == "" or string.find(string.lower(n), q, 1, true) then
            names[#names + 1] = n
        end
    end
    table.sort(names)

    clearList()
    local order = 0
    local shownItems = 0

    for _, n in ipairs(names) do
        local items = groups[n]
        shownItems = shownItems + #items
        order = order + 1
        local open = expanded[n]
        local header = mkRow((open and "v " or "> ") .. n .. "   x" .. #items, order, true)
        header.MouseButton1Click:Connect(function()
            expanded[n] = not expanded[n]
            render()
        end)

        if open then
            local rows = {}
            for _, it in ipairs(items) do
                local p = posOf(it)
                local dist = (p and me) and (p - me).Magnitude or math.huge
                rows[#rows + 1] = {p = p, dist = dist}
            end
            table.sort(rows, function(a, b) return a.dist < b.dist end)
            for i, r in ipairs(rows) do
                order = order + 1
                local txt
                if r.p then
                    txt = string.format("   %d) %d, %d, %d", i,
                        math.floor(r.p.X + 0.5), math.floor(r.p.Y + 0.5), math.floor(r.p.Z + 0.5))
                    if r.dist ~= math.huge then
                        txt = txt .. string.format("   (%d stud)", math.floor(r.dist + 0.5))
                    end
                else
                    txt = "   " .. i .. ") posisi tidak diketahui"
                end
                mkRow(txt, order, false)
            end
        end
    end

    info.Text = #names .. " jenis | " .. shownItems .. " dari " .. total .. " item"
    busy = false
end

-- ===== interaksi =====
refreshBtn.MouseButton1Click:Connect(function()
    render()
    notify("Loot Scanner", "Di-refresh")
end)
search:GetPropertyChangedSignal("Text"):Connect(render)

local minimized = false
minBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    list.Visible = not minimized
    search.Visible = not minimized
    info.Visible = not minimized
    main.Size = minimized and UDim2.new(0, 320, 0, 34) or UDim2.new(0, 320, 0, 380)
end)

local alive = true
closeBtn.MouseButton1Click:Connect(function()
    alive = false
    gui:Destroy()
end)

-- auto-update saat ada loot baru / hilang (ditunda agar tidak berat)
local pending = false
local function schedule()
    if pending or not alive then return end
    pending = true
    task.delay(1, function()
        pending = false
        if alive and gui.Parent then render() end
    end)
end
lootFolder.DescendantAdded:Connect(schedule)
lootFolder.DescendantRemoving:Connect(schedule)

render()
notify("Loot Scanner", "Siap: " .. info.Text)
