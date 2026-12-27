
local VERSION = "loot-2.0"
local URL = "https://raw.githubusercontent.com/mathwsst-png/nvm/refs/heads/main/nvmx-main.lua"

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local lp = Players.LocalPlayer
local genv = (getgenv and getgenv()) or _G
if genv.DetStop then pcall(genv.DetStop) end

local alive = true
local lines = {}

local function posOf(o)
    if o:IsA("BasePart") then return o.Position end
    if o:IsA("Model") or o:IsA("Tool") then return o:GetPivot().Position end
end

local function distance(o)
    local p = posOf(o)
    local c = lp.Character
    return p and c and math.floor((p - c:GetPivot().Position).Magnitude) or "?"
end

-- ===== UI =====
local parent
pcall(function() parent = gethui() end)
parent = parent or lp:WaitForChild("PlayerGui")
local old = parent:FindFirstChild("DetektorGui")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "DetektorGui"
gui.ResetOnSpawn = false
gui.Parent = parent

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(300, 340)
frame.Position = UDim2.new(1, -310, 0, 60)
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

make("TextLabel", 8, 8, 248, 26, "Loot " .. VERSION)
local closeBtn = make("TextButton", 264, 8, 28, 26, "X")
local autoBtn = make("TextButton", 8, 40, 284, 36, "AUTO AMBIL: OFF")
local lootBtn = make("TextButton", 8, 80, 140, 32, "SCAN LOOT")
local grabBtn = make("TextButton", 152, 80, 140, 32, "AMBIL TERDEKAT")
local copyBtn = make("TextButton", 8, 116, 92, 28, "SALIN")
local clearBtn = make("TextButton", 104, 116, 92, 28, "HAPUS")
local updateBtn = make("TextButton", 200, 116, 92, 28, "UPDATE")
local status = make("TextLabel", 8, 148, 284, 22, "Siap")
local box = make("TextLabel", 8, 174, 284, 158, "")
box.TextSize = 13
box.TextWrapped = true
box.ClipsDescendants = true
box.TextXAlignment = Enum.TextXAlignment.Left
box.TextYAlignment = Enum.TextYAlignment.Top

local lootMarks = Instance.new("Folder")
lootMarks.Name = "LootMarks"
lootMarks.Parent = gui

local function stop()
    alive = false
    RunService:UnbindFromRenderStep("DetAim")
    gui:Destroy()
end
genv.DetStop = stop
closeBtn.Activated:Connect(stop)

copyBtn.Activated:Connect(function()
    local ok = pcall(function() (setclipboard or toclipboard)(table.concat(lines, "\n")) end)
    status.Text = ok and ("Tersalin " .. #lines .. " baris") or "Clipboard tidak didukung"
end)
clearBtn.Activated:Connect(function()
    lines = {}
    box.Text = ""
    lootMarks:ClearAllChildren()
    status.Text = "Dihapus"
end)
updateBtn.Activated:Connect(function()
    status.Text = "Mengambil versi terbaru..."
    local ok, err = pcall(function()
        local source = game:HttpGet(URL .. "?t=" .. os.time())
        local fn = assert(loadstring(source))
        stop()
        task.spawn(fn)
    end)
    if not ok then status.Text = "Update gagal: " .. tostring(err) end
end)

-- ===== loot =====
local function lootList()
    local found, seen = {}, {}
    local function add(obj, how)
        if not obj or seen[obj] or obj == workspace then return end
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl.Character and obj:IsDescendantOf(pl.Character) then return end
        end
        if not (obj:IsA("BasePart") or obj:IsA("Model") or obj:IsA("Tool")) then return end
        seen[obj] = true
        found[#found + 1] = {obj = obj, how = how, dist = tonumber(distance(obj)) or 0}
    end
    local loot = workspace:FindFirstChild("Loot")
    if loot then
        for _, c in ipairs(loot:GetChildren()) do add(c, "Loot") end
    end
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("Tool") then
            add(d, "Tool")
        elseif d:IsA("ProximityPrompt") then
            local a = d.ActionText:lower()
            if a:find("pick up") or a:find("take") or a:find("grab") or a:find("steal") or a:find("collect") then
                local part = d.Parent
                if part and part:IsA("Attachment") then part = part.Parent end
                add(part, "prompt " .. d.ActionText)
            end
        end
    end
    table.sort(found, function(a, b) return a.dist < b.dist end)
    return found
end

lootBtn.Activated:Connect(function()
    local ok, err = pcall(function()
        lootMarks:ClearAllChildren()
        local found = lootList()
        local out = {"===== LOOT: " .. #found .. " ====="}
        for i, t in ipairs(found) do
            out[#out + 1] = string.format("%d. %s | $%s | %d stud | %s | %s", i, t.obj.Name, tostring(t.obj:GetAttribute("Value") or "?"), t.dist, t.how, t.obj:GetFullName())
            if i <= 30 then
                local h = Instance.new("Highlight")
                h.Adornee = t.obj
                h.FillColor = Color3.fromRGB(255, 0, 255)
                h.OutlineColor = Color3.fromRGB(255, 255, 0)
                h.FillTransparency = 0.4
                h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                h.Parent = lootMarks
                local part = t.obj:IsA("BasePart") and t.obj or t.obj:FindFirstChildWhichIsA("BasePart", true)
                if part then
                    local tag = Instance.new("BillboardGui")
                    tag.Adornee = part
                    tag.Size = UDim2.fromOffset(160, 20)
                    tag.AlwaysOnTop = true
                    tag.Parent = lootMarks
                    local text = Instance.new("TextLabel")
                    text.Size = UDim2.fromScale(1, 1)
                    text.BackgroundTransparency = 1
                    text.TextColor3 = Color3.fromRGB(255, 255, 0)
                    text.TextStrokeTransparency = 0
                    text.TextSize = 14
                    text.Text = t.obj.Name .. " [" .. t.dist .. "]"
                    text.Parent = tag
                end
            end
        end
        for _, line in ipairs(out) do lines[#lines + 1] = line end
        box.Text = table.concat(out, "\n", 1, math.min(#out, 12))
        status.Text = "Loot: " .. #found .. " | tekan SALIN untuk menyalin"
    end)
    if not ok then status.Text = "Error: " .. tostring(err) end
end)

-- ambil satu item terdekat: LootGrab lalu Stash, sama seperti menekan E
local GRAB_RANGE = 10
local grabbing = false
grabBtn.Activated:Connect(function()
    if grabbing then return end
    grabbing = true
    local ok, err = pcall(function()
        local remotes = game:GetService("ReplicatedStorage").Remotes
        local loot = workspace:FindFirstChild("Loot")
        local best, bestDist
        for _, c in ipairs(loot and loot:GetChildren() or {}) do
            local dist = tonumber(distance(c))
            if dist and dist <= GRAB_RANGE and (not bestDist or dist < bestDist) then
                best, bestDist = c, dist
            end
        end
        if not best then
            status.Text = "Tidak ada loot dalam " .. GRAB_RANGE .. " stud"
            return
        end
        local name = best.Name
        status.Text = "Mengambil " .. name .. "..."
        remotes.LootGrab:FireServer(best)
        task.wait(0.4)
        remotes.Hotbar:FireServer("Stash")
        task.wait(0.8)
        if best.Parent == loot then
            status.Text = name .. " belum masuk tas (penuh / terlalu jauh?)"
        else
            status.Text = name .. " diambil"
        end
    end)
    if not ok then status.Text = "Error: " .. tostring(err) end
    grabbing = false
end)

-- AUTO AMBIL: arahkan titik tengah ke loot terdekat lalu ambil
local auto = false

local function visible(item, pos)
    local cam = workspace.CurrentCamera
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {lp.Character}
    local hit = workspace:Raycast(cam.CFrame.Position, pos - cam.CFrame.Position, params)
    return not hit or hit.Instance == item or hit.Instance:IsDescendantOf(item)
end

local function aim(pos)
    RunService:BindToRenderStep("DetAim", Enum.RenderPriority.Camera.Value + 1, function()
        local cam = workspace.CurrentCamera
        cam.CFrame = CFrame.lookAt(cam.CFrame.Position, pos)
    end)
    task.wait(0.35)
end

local function autoLoop()
    local skip, fails = {}, 0
    while auto and alive do
        local loot = workspace:FindFirstChild("Loot")
        local best, bestDist, bestPos
        for _, c in ipairs(loot and loot:GetChildren() or {}) do
            local dist = tonumber(distance(c))
            local pos = posOf(c)
            if not skip[c] and pos and dist and dist <= GRAB_RANGE and (not bestDist or dist < bestDist)
                and visible(c, pos) then
                best, bestDist, bestPos = c, dist, pos
            end
        end
        if best and not grabbing then
            grabbing = true
            status.Text = "Auto: " .. best.Name
            aim(bestPos)
            if auto and alive and best.Parent == loot then
                local remotes = game:GetService("ReplicatedStorage").Remotes
                remotes.LootGrab:FireServer(best)
                task.wait(0.4)
                remotes.Hotbar:FireServer("Stash")
                task.wait(0.8)
                if best.Parent == loot then
                    skip[best] = true
                    fails = fails + 1
                    remotes.LootRelease:FireServer()
                else
                    fails = 0
                end
            end
            RunService:UnbindFromRenderStep("DetAim")
            grabbing = false
            if fails >= 3 then
                auto = false
                status.Text = "Auto berhenti: 3x gagal (tas penuh?)"
            end
        end
        task.wait(0.3)
    end
    autoBtn.Text = "AUTO AMBIL: OFF"
end

autoBtn.Activated:Connect(function()
    auto = not auto
    autoBtn.Text = auto and "AUTO AMBIL: ON" or "AUTO AMBIL: OFF"
    if auto then
        task.spawn(function()
            local ok, err = pcall(autoLoop)
            if not ok then
                auto, grabbing = false, false
                RunService:UnbindFromRenderStep("DetAim")
                autoBtn.Text = "AUTO AMBIL: OFF"
                status.Text = "Error: " .. tostring(err)
            end
        end)
    end
end)
