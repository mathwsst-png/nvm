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
    for _, v in pairs(d:GetAttributes()) do
        if type(v) == "string" and match(v) then return true end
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

local found = {}

local function mark(d)
    -- cari objek 3D terdekat yang bisa diberi outline
    local obj = d
    while obj and obj ~= workspace and not (obj:IsA("Model") or obj:IsA("BasePart") or obj:IsA("Tool")) do
        obj = obj.Parent
    end
    if not obj or obj == workspace or found[obj] then return end
    found[obj] = true

    local h = Instance.new("Highlight")
    h.Name = "HeliKeyMark"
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
    print("[HeliKey] KETEMU (" .. owner .. "): " .. obj:GetFullName())
end

loadArea()
for _, d in ipairs(workspace:GetDescendants()) do
    pcall(function()
        if isKey(d) then mark(d) end
    end)
end

-- yang ter-load belakangan ikut ditandai
workspace.DescendantAdded:Connect(function(d)
    task.wait(0.5)
    pcall(function()
        if isKey(d) then mark(d) end
    end)
end)

local count = 0
for _ in pairs(found) do count = count + 1 end
print("[HeliKey] Selesai, ketemu: " .. count)
pcall(function()
    game:GetService("StarterGui"):SetCore("SendNotification", {
        Title = "Scan Helicopter Keys",
        Text = count > 0 and ("Ketemu: " .. count) or "Belum ketemu",
        Duration = 8,
    })
end)
