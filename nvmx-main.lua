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
    local btn = mk("TextButton", 0, 34, "MULAI", GREEN)
    local status = mk("TextLabel", 38, 48, "Status: siap", Color3.fromRGB(22, 22, 26))

    function N.log(s)
        status.Text = tostring(s)
        print("[NVMX] " .. tostring(s))
    end

    function N.active() return N.running and N.alive end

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

    -- ===== langkah PART 1 =====
    local boardPos

    table.insert(N.steps, { name = "Jalan ke Job Board", run = function()
        local prompt, pos
        N.waitFor(function()
            prompt, pos = N.findPrompt()
            return prompt
        end, 10)
        if not prompt then return false, "prompt Job Board tidak ditemukan" end
        boardPos = pos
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

    table.insert(N.steps, { name = "Pilih tab Towns", run = function()
        local b = N.findButton("towns")
        if not b then return false, "tombol Towns tidak ditemukan" end
        N.click(b)
        task.wait(0.7)
        return true
    end })

    table.insert(N.steps, { name = "Start the night", run = function()
        local b = N.waitFor(function() return N.findButton("start the night") end, 6)
        if not b then return false, "tombol Start the night tidak ditemukan" end
        for attempt = 1, 3 do
            if not N.active() then return false end
            if attempt == 1 then N.click(b) else vimClick(b) end
            -- berhasil kalau tombol hilang atau karakter sudah pindah jauh
            local done = N.waitFor(function()
                local _, hrp = N.getChar()
                return not visible(b) or (hrp and (hrp.Position - boardPos).Magnitude > 150)
            end, 5)
            if done then return true end
        end
        return false, "Start the night belum berhasil"
    end })

    -- ===== kontrol =====
    local function reset()
        N.running = false
        btn.Text, btn.BackgroundColor3 = "MULAI", GREEN
    end

    local busy = false
    btn.MouseButton1Click:Connect(function()
        if busy then
            N.running = false
            return
        end
        busy, N.running = true, true
        btn.Text, btn.BackgroundColor3 = "BERHENTI", RED
        task.spawn(function()
            local finished = true
            for i, step in ipairs(N.steps) do
                if not N.active() then finished = false break end
                N.log(string.format("[%d/%d] %s", i, #N.steps, step.name))
                local ok, res, why = pcall(step.run)
                if not ok or not res then
                    finished = false
                    if N.running then
                        N.log("Gagal: " .. tostring((not ok and res) or why or step.name))
                    end
                    break
                end
            end
            if finished then N.log("Selesai") elseif not N.running then N.log("Dihentikan") end
            busy = false
            if N.alive then reset() end
        end)
    end)

    function N.shutdown()
        N.alive, N.running = false, false
        gui:Destroy()
    end

    N.log("Part 1 siap. Tekan MULAI.")
end
