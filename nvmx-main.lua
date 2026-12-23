
local VERSION = "v1.3"
-- Scan khusus Helicopter Keys (item, tool, NPC). Jalankan saat sudah di town.
local Players = game:GetService("Players")
local lp = Players.LocalPlayer
local PATTERNS = {"helicopterkey", "helikey"}
local GREEN = Color3.fromRGB(0, 255, 0)

local function norm(v)
    return (tostring(v):lower():gsub("[%s_%-%.]", ""))
end

local function match(v)
    local n = norm(v)
    for _, p in ipairs(PATTERNS) do
        if n:find(p, 1, true) then return true end
    end
    return false
end

-- cocok lewat nama, atribut, value, atau teks prompt/label
local function isKey(d)
    if match(d.Name) then return true end
    for k, v in pairs(d:GetAttributes()) do
        -- "Keeps" cuma daftar nama item (mis. di Dumpster), bukan key-nya
        if k ~= "Keeps" and type(v) == "string" and match(v) then return true end
    end
    if d:IsA("StringValue") then return match(d.Value) end
    if d:IsA("ProximityPrompt") then return match(d.ObjectText) or match(d.ActionText) end
    if d:IsA("TextLabel") then return match(d.Text) end
    return false
end

-- minta server mengirim map di sekitar Police Station (kalau StreamingEnabled)
local function loadArea()
    local town = workspace:FindFirstChild("Town")
    local station = town and town:FindFirstChild("PoliceStation")
    if not station then
        warn("[HeliKey] Workspace.Town.PoliceStation belum ada")
        return
    end
    local center = station:GetPivot().Position
    for _, x in ipairs({0, -60, 60}) do
        for _, z in ipairs({0, -60, 60}) do
            pcall(function()
                lp:RequestStreamAroundAsync(center + Vector3.new(x, 0, z), 5)
            end)
        end
    end
end

local found, results = {}, {}

-- ===== UI =====
local parent
pcall(function() parent = gethui() end)
parent = parent or lp:WaitForChild("PlayerGui")
local old = parent:FindFirstChild("HeliKeyGui")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "HeliKeyGui"
gui.ResetOnSpawn = false
gui.Parent = parent

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(320, 250)
frame.Position = UDim2.new(1, -330, 0, 60)
frame.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
frame.Active = true
frame.Draggable = true
frame.Parent = gui

local function make(class, x, y, w, h, text)
    local o = Instance.new(class)
    o.Position = UDim2.fromOffset(x, y)
    o.Size = UDim2.fromOffset(w, h)
    o.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
    o.TextColor3 = Color3.new(1, 1, 1)
    o.Font = Enum.Font.SourceSans
    o.TextSize = 16
    o.Text = text
    o.Parent = frame
    return o
end

make("TextLabel", 8, 8, 270, 26, "Scan Helicopter Keys " .. VERSION)
local closeBtn = make("TextButton", 284, 8, 28, 26, "X")
local scanBtn = make("TextButton", 8, 40, 150, 32, "SCAN")
local copyBtn = make("TextButton", 162, 40, 150, 32, "SALIN HASIL")
local status = make("TextLabel", 8, 78, 304, 22, "Siap")

local scroll = Instance.new("ScrollingFrame")
scroll.Position = UDim2.fromOffset(8, 104)
scroll.Size = UDim2.fromOffset(304, 138)
scroll.BackgroundColor3 = Color3.fromRGB(32, 32, 38)
scroll.CanvasSize = UDim2.new()
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.Parent = frame

local list = make("TextLabel", 0, 0, 290, 0, "")
list.Parent = scroll
list.AutomaticSize = Enum.AutomaticSize.Y
list.BackgroundTransparency = 1
list.TextWrapped = true
list.TextXAlignment = Enum.TextXAlignment.Left
list.TextYAlignment = Enum.TextYAlignment.Top

local function report()
    if #results == 0 then return "[HeliKey] Belum ketemu" end
    return table.concat(results, "\n")
end

local function copy()
    local ok = pcall(function() (setclipboard or toclipboard)(report()) end)
    status.Text = "Ketemu: " .. #results .. (ok and " | tersalin" or " | clipboard tidak didukung")
end

local function reason(d)
    local why
    if match(d.Name) then why = "nama"
    else
        for k, v in pairs(d:GetAttributes()) do
            if type(v) == "string" and match(v) then why = "atribut " .. k .. "=" .. v end
        end
    end
    if not why then
        if d:IsA("StringValue") then why = "value=" .. d.Value
        elseif d:IsA("ProximityPrompt") then why = "prompt=" .. d.ObjectText .. " " .. d.ActionText
        elseif d:IsA("TextLabel") then why = "teks=" .. d.Text end
    end
    return d.ClassName .. " " .. d:GetFullName() .. " (" .. tostring(why) .. ")"
end

local function mark(d)
    -- cari objek 3D terdekat yang bisa diberi outline
    local obj = d
    while obj and obj ~= workspace and not (obj:IsA("Model") or obj:IsA("BasePart") or obj:IsA("Tool")) do
        obj = obj.Parent
    end
    if not obj or obj == workspace or found[obj] then return end
    found[obj] = true

    local h = Instance.new("Highlight")
    h.Name = "KeyOutline"
    h.FillTransparency = 1
    h.OutlineColor = GREEN
    h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    h.Adornee = obj
    h.Parent = obj

    local owner = "item"
    local m = obj
    while m and m ~= workspace do
        if m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") then
            owner = Players:GetPlayerFromCharacter(m) and "dipegang player" or ("di NPC " .. m.Name)
            break
        end
        m = m.Parent
    end
    local line = "[HeliKey] KETEMU (" .. owner .. "): " .. obj:GetFullName() .. " | cocok: " .. reason(d)
    results[#results + 1] = line
    list.Text = report()
    print(line)
end

local busy = false
local function scan()
    if busy then return end
    busy = true
    status.Text = "Scanning..."
    pcall(function()
        loadArea()
        for _, d in ipairs(workspace:GetDescendants()) do
            pcall(function()
                if isKey(d) then mark(d) end
            end)
        end
    end)
    list.Text = report()
    copy()
    busy = false
end

-- yang ter-load belakangan ikut ditandai dan disalin
local conn = workspace.DescendantAdded:Connect(function(d)
    task.wait(0.5)
    pcall(function()
        if isKey(d) then
            local before = #results
            mark(d)
            if #results > before then copy() end
        end
    end)
end)

scanBtn.Activated:Connect(scan)
copyBtn.Activated:Connect(copy)
closeBtn.Activated:Connect(function()
    conn:Disconnect()
    for obj in pairs(found) do
        local h = obj:FindFirstChild("KeyOutline")
        if h then h:Destroy() end
    end
    gui:Destroy()
end)

scan()
