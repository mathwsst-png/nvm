-- Auto take Helicopter Keys (jalankan berbarengan dengan script scan)
local Players = game:GetService("Players")
local lp = Players.LocalPlayer

local parent
pcall(function() parent = gethui() end)
parent = parent or lp:WaitForChild("PlayerGui")
local old = parent:FindFirstChild("HeliTakeGui")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "HeliTakeGui"
gui.ResetOnSpawn = false
gui.Parent = parent

local btn = Instance.new("TextButton")
btn.Size = UDim2.fromOffset(230, 40)
btn.Position = UDim2.fromOffset(10, 120)
btn.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
btn.TextColor3 = Color3.new(1, 1, 1)
btn.TextSize = 16
btn.Text = "AUTO TAKE: OFF"
btn.Active = true
btn.Draggable = true
btn.Parent = gui

local function isKeyName(name)
    local n = name:lower():gsub("[%s_%-%.]", "")
    return n:find("helicopterkey", 1, true) or n:find("helikey", 1, true)
end

-- abaikan yang sedang dipegang player/NPC
local function held(obj)
    local m = obj.Parent
    while m and m ~= workspace do
        if m:FindFirstChildOfClass("Humanoid") then return true end
        m = m.Parent
    end
    return false
end

local tries = {}

local function findKey()
    for _, d in ipairs(workspace:GetDescendants()) do
        if (d:IsA("Model") or d:IsA("Tool") or d:IsA("BasePart")) and isKeyName(d.Name)
            and not held(d) and (tries[d] or 0) < 3 then
            return d
        end
    end
end

local function posOf(obj)
    return obj:IsA("BasePart") and obj.Position or obj:GetPivot().Position
end

local function pressE()
    local ok = pcall(function()
        local vim = game:GetService("VirtualInputManager")
        vim:SendKeyEvent(true, Enum.KeyCode.E, false, game)
        task.wait(0.15)
        vim:SendKeyEvent(false, Enum.KeyCode.E, false, game)
    end)
    if not ok and keypress then
        keypress(0x45)
        task.wait(0.15)
        keyrelease(0x45)
    end
end

local function take(key)
    local char = lp.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    tries[key] = (tries[key] or 0) + 1

    local back = char:GetPivot()
    local start = posOf(key)
    char:PivotTo(CFrame.new(start + Vector3.new(0, 3, 3)))
    root.AssemblyLinearVelocity = Vector3.zero
    task.wait(0.6)

    -- arahkan kamera + kursor ke kunci supaya game menampilkan "[E] Put it in your inventory"
    local cam = workspace.CurrentCamera
    local oldType = cam.CameraType
    cam.CameraType = Enum.CameraType.Scriptable
    cam.CFrame = CFrame.lookAt(start + Vector3.new(0, 4, 3), start)
    task.wait(0.2)
    pcall(function()
        local p = cam:WorldToViewportPoint(posOf(key))
        game:GetService("VirtualInputManager"):SendMouseMoveEvent(p.X, p.Y, game)
    end)
    task.wait(0.3)
    pressE()
    task.wait(0.8)
    cam.CameraType = oldType

    local got = not key:IsDescendantOf(workspace) or key:IsDescendantOf(char)
    btn.Text = got and "AUTO TAKE: ON | terambil" or "AUTO TAKE: ON | gagal (" .. tries[key] .. "/3)"
    if char.Parent then char:PivotTo(back) end
end

local running = false
btn.Activated:Connect(function()
    running = not running
    btn.Text = running and "AUTO TAKE: ON" or "AUTO TAKE: OFF"
    if not running then return end
    tries = {}
    task.spawn(function()
        while running and gui.Parent do
            local key = findKey()
            if key then
                local ok, err = pcall(take, key)
                if not ok then
                    warn("[AutoTake] " .. tostring(err))
                    workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
                end
            end
            task.wait(1.5)
        end
    end)
end)
