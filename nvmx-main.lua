-- n4th Surgery v7 (hemat alat)
-- Perubahan utama dari v6:
--  * Keputusan Auto sekarang dibaca dari STATE SERVER (JSON di remote masuk), bukan dari tebakan huruf-gambar.
--  * Urutan prioritas: bius ulang > vital darurat > (diagnosis) > Fix it/sayatan. Perawatan (clamp/antiseptic/sponge)
--    hanya dipakai jika benar-benar perlu, dengan batas pemakaian per operasi.
--  * Menunggu balasan server sebelum menekan lagi (bukan jeda buta), dan memblokir alat yang tidak mengubah state.
local G = (getgenv and getgenv()) or _G
if G.__n4thSurgery and G.__n4thSurgery.Cleanup then pcall(G.__n4thSurgery.Cleanup) end
local S = { Version = "v7.6", Build = "2026-12-15-triage", Wide = true, Conns = {}, Log = {}, Alive = true, Start = os.clock(), PressN = 0, Texts = {}, Active = false, LastPress = -99, SrvSeq = 0 }
G.__n4thSurgery = S

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RS = game:GetService("ReplicatedStorage")
local HS = game:GetService("HttpService")
local LP = Players.LocalPlayer
local clip = setclipboard or toclipboard or (syn and syn.write_clipboard)

local function add(line)
    local t = ("[%7.2f] %s"):format(os.clock() - S.Start, line)
    S.Log[#S.Log + 1] = t
    if #S.Log > 4000 then table.remove(S.Log, 1) end
    if S.Status then pcall(function() S.Status:SetDesc(S.StatusText()) end) end
end
local function conn(c) S.Conns[#S.Conns + 1] = c return c end
function S.Cleanup()
    S.Alive = false
    for _, c in ipairs(S.Conns) do pcall(function() c:Disconnect() end) end
    if S.Window then pcall(function() S.Window:Destroy() end) end
end

local function ser(v, d)
    d = d or 0
    local t = typeof(v)
    if t == "string" then return ('"%s"'):format(#v > 60 and v:sub(1, 60) .. "…" or v) end
    if t == "table" then
        if d >= 2 then return "{…}" end
        local out, n = {}, 0
        for k, x in pairs(v) do
            n += 1
            if n > 8 then out[#out + 1] = "…" break end
            out[#out + 1] = tostring(k) .. "=" .. ser(x, d + 1)
        end
        return "{" .. table.concat(out, ", ") .. "}"
    end
    if t == "Instance" then return "<" .. v.ClassName .. " " .. v.Name .. ">" end
    if t == "buffer" then
        local ok, str = pcall(function() return buffer.tostring(v) end)
        if ok then
            local hex = str:sub(1, 48):gsub(".", function(c) return ("%02x"):format(c:byte()) end)
            local txt = str:gsub("[^\32-\126]", "·")
            local cap = txt:find("{", 1, true) and 1200 or 90
            return ("buf[%d]=%s%s txt=%s%s"):format(#str, hex, #str > 48 and "…" or "", txt:sub(1, cap), #txt > cap and "…" or "")
        end
    end
    return tostring(v)
end

-- ===== teks layar =====
local function visible(o)
    local cur = o
    while cur and cur:IsA("GuiObject") do
        if not cur.Visible then return false end
        cur = cur.Parent
    end
    local sg = o:FindFirstAncestorWhichIsA("ScreenGui")
    return sg == nil or sg.Enabled
end
local function textOf(o)
    if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
        local t = (o.Text or ""):gsub("<[^>]+>", ""):gsub("%s+", " ")
        if t ~= "" then return t end
    end
end
local KEYS = { "operation site", "pulse", "incision", "are you sure", "surg", "anesthetic", "scalpel", "sponge", "antibiotic", "awake", "unsanitary" }
local function isSurgeryText(t)
    t = t:lower()
    for _, k in ipairs(KEYS) do if t:find(k, 1, true) then return true end end
end
local function path(o)
    local p, cur, n = {}, o, 0
    while cur and cur ~= game and n < 6 do p[#p + 1] = cur.Name cur = cur.Parent n += 1 end
    return table.concat(p, "<")
end

local function glyphKey(g)
    local o, z = g.ImageRectOffset, g.ImageRectSize
    return ("%d.%d.%d.%d"):format(o.X, o.Y, z.X, z.Y)
end
local function glyphSig(frame)
    local list = {}
    for _, g in ipairs(frame:GetChildren()) do
        if g:IsA("ImageLabel") then list[#list + 1] = g end
    end
    table.sort(list, function(a, b) return a.AbsolutePosition.X < b.AbsolutePosition.X end)
    local out = {}
    for _, g in ipairs(list) do out[#out + 1] = glyphKey(g) end
    return table.concat(out, ","), #list
end
local function btLines(root)
    local out = {}
    for _, o in ipairs(root:GetDescendants()) do
        if o:IsA("Frame") and o.Name == "BitmapText" and visible(o) then
            local sig, n = glyphSig(o)
            out[#out + 1] = ("bt@%d,%d n=%d [%s]"):format(o.AbsolutePosition.X, o.AbsolutePosition.Y, n, sig)
        end
    end
    return table.concat(out, " ; ")
end
S.btLines = btLines

local function scan()
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    if not pg then return end
    local now, any = {}, false
    for _, o in ipairs(pg:GetDescendants()) do
        local t = textOf(o)
        if t and visible(o) then
            if isSurgeryText(t) then any = true end
            now[o] = t
        end
    end
    do
        local sf = pg:FindFirstChild("Surgery", true)
        if sf and sf:IsA("GuiObject") and visible(sf) then any = true end
    end
    S.Real = any
    if S.Wide then any = true end
    if any ~= S.Active then
        S.Active = any
        add(any and "=== LAYAR SURGERY TERDETEKSI ===" or "=== layar surgery hilang ===")
        if any then S.Texts = {} end
    end
    if not S.Active then return end
    for o, t in pairs(now) do
        S.Chg = S.Chg or {}
        if S.Texts[o] ~= t and (S.Chg[o] or 0) < 4 then
            S.Chg[o] = (S.Chg[o] or 0) + 1
            add(("TEKS %s: %s%s"):format(path(o), S.Texts[o] and ('"' .. S.Texts[o] .. '" -> ') or "baru ", '"' .. t .. '"'))
        end
    end
    for o, t in pairs(S.Texts) do
        if now[o] == nil and (S.Chg and (S.Chg[o] or 0) < 4) then add(("TEKS hilang %s: \"%s\""):format(path(o), t)) end
    end
    S.Texts = now
end

-- ===== alat yang ditekan =====
local function collectTexts(root, acc, limit)
    for _, o in ipairs(root:GetDescendants()) do
        local t = textOf(o)
        if t then
            acc[#acc + 1] = t
            if #acc >= limit then break end
        end
    end
    local t = textOf(root)
    if t then acc[#acc + 1] = t end
end
local function onPress(input)
    if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
    if not S.Active then return end
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    if not pg then return end
    local pos = input.Position
    local inset = GuiService:GetGuiInset()
    local ok, objs = pcall(function() return pg:GetGuiObjectsAtPosition(pos.X, pos.Y) end)
    if not ok then return end
    S.PressN += 1
    S.LastPress = os.clock()
    S.LastPressId = S.PressN
    local parts = {}
    for i, o in ipairs(objs) do
        if i > 4 then break end
        local acc = {}
        local slot = o
        for _ = 1, 2 do if slot.Parent and slot.Parent:IsA("GuiObject") then slot = slot.Parent end end
        collectTexts(slot, acc, 6)
        local bt = ""
        local btn = o:IsA("TextButton") and o or o:FindFirstAncestorWhichIsA("TextButton")
        if btn then bt = " ALAT{" .. btLines(btn) .. "} pos=" .. ("%d,%d"):format(btn.AbsolutePosition.X, btn.AbsolutePosition.Y) end
        parts[#parts + 1] = ("%s(%s) teks=[%s]%s"):format(path(o), o.ClassName, table.concat(acc, " | "), bt)
    end
    add(("TEKAN #%d pos=(%d,%d) inset=%d: %s"):format(S.PressN, pos.X, pos.Y, inset.Y, #parts > 0 and table.concat(parts, " ;; ") or "(tidak ada GUI)"))
end

-- ===== STATE SERVER (JSON dari remote masuk) =====
-- Format game: {"t":[k1,v1,k2,v2,...]} = tabel datar kunci/nilai. Kita bongkar jadi tabel Lua biasa.
local function untag(v)
    if type(v) == "table" and type(v.t) == "table" then
        local m, t = {}, v.t
        for i = 1, #t, 2 do m[t[i]] = untag(t[i + 1]) end
        return m
    end
    return v
end
local function onSrv(r, ...)
    for i = 1, select("#", ...) do
        local a = select(i, ...)
        if typeof(a) == "buffer" then
            local s = buffer.tostring(a)
            local p = s:find('{"t":', 1, true)
            if p then
                local js = s:sub(p):match("^(.*})")
                if js then
                    local ok, data = pcall(HS.JSONDecode, HS, js)
                    if ok then
                        local m = untag(data)
                        if type(m) == "table" and type(m.state) == "table" then
                            S.Srv, S.SrvAt, S.SrvSeq = m.state, os.clock(), S.SrvSeq + 1
                            S.SrvRemote = r.Name
                        end
                    end
                end
            end
        end
    end
end

-- ===== remote =====
local Rate = {}
local function noisy(name)
    -- remote surgery sendiri jangan pernah dibisukan (v6 kehilangan log OUT karena ini)
    if S.SrvRemote and (name == S.SrvRemote or name == "IN:" .. S.SrvRemote) then return false end
    local r = Rate[name]
    local now = os.clock()
    if not r then r = { t0 = now, n = 0, muted = false } Rate[name] = r end
    if now - r.t0 > 10 then
        r.muted = r.n > 8
        r.t0, r.n = now, 0
        if r.muted and not r.told then r.told = true add("NOISE diabaikan (>8 panggilan/10 dtk): " .. name) end
    end
    r.n += 1
    return r.muted or (r.n > 8 and now - r.t0 < 10 and r.n > 12)
end
local function tag() return (os.clock() - S.LastPress < 1.5) and (" <-tekan#" .. tostring(S.LastPressId)) or "" end
S.HookOK = false
if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
    pcall(function()
        local old
        old = hookmetamethod(game, "__namecall", function(self, ...)
            local m = getnamecallmethod()
            if S.Alive and (m == "FireServer" or m == "InvokeServer") and typeof(self) == "Instance" then
                local args = table.pack(...)
                task.defer(function()
                    if noisy(self.Name) then return end
                    local parts = {}
                    for i = 1, args.n do parts[i] = ser(args[i]) end
                    add(("REMOTE OUT %s:%s(%s)%s"):format(self:GetFullName(), m, table.concat(parts, ", "), tag()))
                end)
            end
            return old(self, ...)
        end)
        S.HookOK = true
    end)
end
local function watchRemote(r)
    if r:IsA("RemoteEvent") then
        conn(r.OnClientEvent:Connect(function(...) pcall(onSrv, r, ...) end))
        conn(r.OnClientEvent:Connect(function(...)
            if noisy("IN:" .. r.Name) then return end
            if r.Name == S.SrvRemote then -- remote surgery: catat hanya paket state (buang denyut posisi/chat)
                local js = false
                for i = 1, select("#", ...) do
                    local a = select(i, ...)
                    if typeof(a) == "buffer" then
                        local ok, str = pcall(buffer.tostring, a)
                        if ok and str:find('{"t":', 1, true) then js = true break end
                    end
                end
                if not js then return end
            end
            local args, parts = table.pack(...), {}
            for i = 1, args.n do parts[i] = ser(args[i]) end
            add(("REMOTE IN  %s(%s)%s"):format(r:GetFullName(), table.concat(parts, ", "), tag()))
        end))
    end
end
for _, r in ipairs(RS:GetDescendants()) do watchRemote(r) end
conn(RS.DescendantAdded:Connect(watchRemote))

-- ===== dump struktur GUI =====
local function dumpGui()
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    add("--- DUMP GUI (yang terlihat) ---")
    for _, o in ipairs(pg:GetDescendants()) do
        if o:IsA("GuiObject") and visible(o) then
            local t = textOf(o)
            if t or o:IsA("ImageButton") or o:IsA("TextButton") then
                add(("GUI %s (%s)%s"):format(path(o), o.ClassName, t and (' "' .. t .. '"') or ""))
            end
        end
    end
    add("--- selesai dump ---")
end

local function dumpSurgery()
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    local root = pg and pg:FindFirstChild("Surgery", true)
    if not root then add("DUMP SURGERY: frame 'Surgery' tidak ditemukan di PlayerGui") return end
    add("--- DUMP SURGERY: " .. root:GetFullName() .. " ---")
    local n = 0
    for _, o in ipairs(root:GetDescendants()) do
        if o:IsA("GuiObject") then
            local inBT = o.Parent and o.Parent.Name == "BitmapText"
            if not inBT then
                n += 1
                local bits = { o.ClassName, o.Name, o.Visible and "vis" or "hid" }
                local p, sz = o.AbsolutePosition, o.AbsoluteSize
                bits[#bits + 1] = ("pos=%d,%d size=%dx%d"):format(p.X, p.Y, sz.X, sz.Y)
                if o:IsA("ImageLabel") or o:IsA("ImageButton") then
                    bits[#bits + 1] = "img=" .. tostring(o.Image):gsub("rbxassetid://", "")
                end
                if o.Name == "BitmapText" then
                    local sig, cnt = glyphSig(o)
                    local dec = S.decodeFrame and S.decodeFrame(o) or "?"
                    bits[#bits + 1] = ("n=%d teks=%s glyph=[%s]"):format(cnt, dec, sig)
                end
                local at = {}
                for k, v in pairs(o:GetAttributes()) do at[#at + 1] = k .. "=" .. tostring(v) end
                if #at > 0 then bits[#bits + 1] = "attr{" .. table.concat(at, ",") .. "}" end
                add("  " .. table.concat(bits, " | "))
            end
        end
    end
    add(("--- selesai dump surgery (%d objek) ---"):format(n))
end

conn(UIS.InputBegan:Connect(onPress))
task.spawn(function()
    while S.Alive do
        pcall(scan)
        task.wait(0.25)
    end
end)

-- ===== AUTO SURGERY v7 =====
local Auto = { On = false, Delay = 0.3, Done = 0, Step = 0, Why = "mati" }
S.Auto = Auto
-- Batas pemakaian per operasi (bisa diubah di menu)
local Cfg = { ClampBleed = 2, SpongePool = 2, MaxAntiseptic = 4, MaxPer = 2, FeverMid = 102 }
Auto.Cfg = Cfg
local VIM = nil
pcall(function() VIM = game:GetService("VirtualInputManager") end)

local GL = {
    ["703.57.30.45"] = "t", ["402.113.33.46"] = "h", ["302.113.37.37"] = "e", ["658.113.37.46"] = "p",
    ["150.113.37.37"] = "a", ["789.113.24.45"] = "t", ["436.113.19.46"] = "i", ["586.113.33.37"] = "n",
    ["759.113.29.37"] = "s", ["620.113.37.37"] = "o", ["188.113.37.46"] = "b", ["264.113.37.46"] = "d",
    ["364.113.37.47"] = "g", ["390.0.18.18"] = ".", ["670.57.32.47"] = "s", ["814.113.33.37"] = "u",
    ["734.113.24.37"] = "r", ["367.0.22.16"] = "-", ["162.57.29.45"] = "e", ["555.57.31.45"] = "p",
    ["517.113.17.46"] = "l", ["778.0.18.37"] = ":", ["972.113.38.45"] = "y", ["0.57.44.45"] = "a",
    ["885.113.48.36"] = "w", ["480.113.36.46"] = "k", ["535.113.50.37"] = "m", ["469.57.38.45"] = "n",
    ["508.57.46.47"] = "o", ["0.170.32.36"] = "z", ["304.57.17.45"] = "i", ["221.57.46.47"] = "g",
    ["848.113.36.36"] = "v", ["0.0.19.46"] = "!", ["734.57.34.46"] = "u", ["226.113.37.37"] = "c",
    ["389.57.27.45"] = "l", ["352.57.36.45"] = "k", ["340.113.23.46"] = "f",
    ["192.57.28.45"] = "f", ["934.113.37.36"] = "x",
    ["441.0.35.47"] = "0", ["477.0.24.45"] = "1", ["502.0.34.46"] = "2", ["537.0.34.47"] = "3",
    ["572.0.35.46"] = "4", ["608.0.34.46"] = "5", ["643.0.32.47"] = "6", ["676.0.33.46"] = "7",
    ["710.0.34.47"] = "8", ["745.0.32.47"] = "9",
}
S.Glyph = GL
local TOOLNAMES = { "ultrasound", "labkit", "scalpel", "anesthetic", "stitches", "clamp", "sponge",
    "antiseptic", "antibiotics", "transfusion", "pins", "splint", "defibrillator" }

local function decode(frame)
    local list = {}
    for _, g in ipairs(frame:GetChildren()) do
        if g:IsA("ImageLabel") then list[#list + 1] = g end
    end
    table.sort(list, function(a, b) return a.AbsolutePosition.X < b.AbsolutePosition.X end)
    local out, keys = {}, {}
    for _, g in ipairs(list) do
        local k = glyphKey(g)
        keys[#keys + 1] = k
        out[#out + 1] = GL[k] or "?"
    end
    return table.concat(out), keys
end

local function has(text, word)
    if not text or #text < #word then return false end
    for i = 1, #text - #word + 1 do
        local ok = true
        for j = 1, #word do
            local c = text:sub(i + j - 1, i + j - 1)
            if c ~= word:sub(j, j) and c ~= "?" then ok = false break end
        end
        if ok then return true end
    end
    return false
end

local function toolOf(name)
    local found
    for _, t in ipairs(TOOLNAMES) do
        if #t == #name then
            local ok = true
            for j = 1, #t do
                local c = name:sub(j, j)
                if c ~= t:sub(j, j) and c ~= "?" then ok = false break end
            end
            if ok then
                if found then return nil end
                found = t
            end
        end
    end
    return found
end

-- UI sekarang HANYA dipakai untuk menemukan tombol (alat + Fix it). Keputusan diambil dari state server.
local function readSurgery()
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    local root = pg and pg:FindFirstChild("Surgery", true)
    local body = root and root:FindFirstChild("Body", true)
    if not body or not visible(body) then return nil end
    local r = { lines = {}, slots = {}, buttons = {} }
    local ly = {}
    for _, o in ipairs(body:GetChildren()) do
        if o:IsA("Frame") and o.Name == "BitmapText" and visible(o) then
            ly[#ly + 1] = { y = o.AbsolutePosition.Y, t = (decode(o)) }
        end
    end
    table.sort(ly, function(a, b) return a.y < b.y end)
    for _, e in ipairs(ly) do r.lines[#r.lines + 1] = e.t end
    r.full = table.concat(r.lines, "|")
    for _, b in ipairs(body:GetDescendants()) do
        if b:IsA("TextButton") and visible(b) then
            local bts = {}
            for _, d in ipairs(b:GetDescendants()) do
                if d:IsA("Frame") and d.Name == "BitmapText" and visible(d) then
                    bts[#bts + 1] = { y = d.AbsolutePosition.Y, f = d }
                end
            end
            table.sort(bts, function(x, y) return x.y < y.y end)
            if #bts >= 2 then
                local cnt = decode(bts[1].f)
                local nm, keys = decode(bts[2].f)
                local tool = toolOf(nm)
                if tool and nm:find("?", 1, true) then
                    for j = 1, #nm do
                        if nm:sub(j, j) == "?" then GL[keys[j]] = tool:sub(j, j) end
                    end
                end
                r.slots[#r.slots + 1] = { btn = b, name = nm, tool = tool, count = tonumber((cnt:gsub("%D", ""))) or 0 }
            elseif #bts == 1 then
                r.buttons[#r.buttons + 1] = { btn = b, text = (decode(bts[1].f)) }
            end
        end
    end
    local full = r.full
    r.pulse = full:match("pulse:(.-)status:") or ""
    r.status = full:match("status:([^|]*)") or ""
    r.temp = tonumber(full:match("temp:([%d%.]+)") or "")
    r.site = full:match("operationsite:([^|]*)") or full:match("site:([^|]*)") or ""
    r.inc = tonumber(full:match("incisions:(%d+)") or "")
    return r
end
S.readSurgery = readSurgery
S.decodeFrame = function(f) return (decode(f)) end

local function clickBtn(o)
    if not o or not o.Parent then return false end
    if type(getconnections) == "function" then
        local fired = false
        for _, sig in ipairs({ "Activated", "MouseButton1Click", "MouseButton1Down" }) do
            local ok, cs = pcall(function() return getconnections(o[sig]) end)
            if ok and cs then
                for _, c in ipairs(cs) do if pcall(function() c:Fire() end) then fired = true end end
            end
            if fired then break end
        end
        if fired then return true end
    end
    if VIM then
        local inset = GuiService:GetGuiInset()
        local sg = o:FindFirstAncestorWhichIsA("ScreenGui")
        local dy = (sg and sg.IgnoreGuiInset) and 0 or inset.Y
        local pos, size = o.AbsolutePosition, o.AbsoluteSize
        local x, y = pos.X + size.X / 2, pos.Y + size.Y / 2 + dy
        return pcall(function()
            VIM:SendMouseButtonEvent(x, y, 0, true, game, 0)
            task.wait(0.05)
            VIM:SendMouseButtonEvent(x, y, 0, false, game, 0)
        end)
    end
    return false
end

local function slotFor(st, tool)
    for _, sl in ipairs(st.slots) do
        if sl.tool == tool then return sl end
    end
end

-- batas pakai per alat per operasi
local function capOf(t)
    if t == "antiseptic" then return Cfg.MaxAntiseptic end
    if t == "scalpel" or t == "stitches" then return 12 end
    if t == "anesthetic" then return 3 end
    if t == "antibiotics" then return 8 end
    if t == "transfusion" then return 4 end
    if t == "labkit" or t == "ultrasound" then return 1 end
    if t == "pins" or t == "splint" then return 6 end
    return Cfg.MaxPer
end
-- berapa kali alat boleh "tidak mengubah apa pun" sebelum diblokir
local STALL = { scalpel = 3, stitches = 3, pins = 2, splint = 2 }

-- tanda tangan state (tanpa pool/log) untuk mendeteksi apakah tekanan tadi berpengaruh
local function sigOf(sv)
    local b = sv.bones or {}
    return table.concat({ tostring(sv.status), tostring(sv.bleed), tostring(sv.dirt), tostring(sv.incisions),
        tostring(sv.fixed), tostring(sv.canFix), tostring(sv.diagnosis), tostring(sv.pulse), tostring(b[1]), tostring(b[2]) }, "|")
end

-- Satu keputusan dari state server, mengikuti tutorial World Surgery:
-- Tahap 1 persiapan (diagnosa, bersih, pendarahan, pulse, demam) -> Tahap 2 bius + sayatan + Fix it
-- -> Tahap 3 tulang (Pins lalu Splint) -> Tahap 4 jahit. Mengembalikan: alat, alasan, fatal(bool)
-- alat "done" = operasi selesai.
local function decideSrv(sv, mem, st)
    local u = sv.usable or {}
    local function can(t)
        return u[t] == true and not mem.blocked[t] and (mem.used[t] or 0) < capOf(t)
    end
    local status = (tostring(sv.status or ""):lower():gsub("%s", ""))
    local inc = tonumber(sv.incisions) or 0
    if inc > 0 then mem.sawInc = true end
    local need = tonumber(sv.need) or 1
    local pool = tonumber(sv.pool) or 0
    local bleed = tonumber(sv.bleed) or 0
    local dirt = tonumber(sv.dirt) or 0
    local temp = tonumber(sv.temp) or 98.6
    local pulse = tostring(sv.pulse or ""):lower()
    local bones = sv.bones or {}
    local fixed = sv.fixed == true
    local nb1, nb2 = tonumber(bones[1]) or 0, tonumber(bones[2]) or 0
    local bonesLeft = (nb1 + nb2) > 0
    -- pasien trauma (mis. "Run over by a truck") bisa fixed=true sejak awal; tulang rusak tetap perlu sayatan + Pins/Splint
    local preop = (inc == 0 and (not fixed or bonesLeft))
    local PULSE_OK = { steady = true, good = true, strong = true, normal = true }
    local pulseBad = false
    if pulse ~= "" and not PULSE_OK[pulse] then
        for _, w in ipairs({ "weak", "faint", "thready", "irregular", "erratic", "racing", "fast", "slow", "low", "poor" }) do
            if pulse:find(w, 1, true) then pulseBad = true break end
        end
        if not pulseBad and mem.seenPulse ~= pulse then
            mem.seenPulse = pulse
            add("AUTO nadi tidak dikenal: " .. pulse .. " (tidak di-Transfusion; kabari saya nilainya)")
        end
    end
    -- teks layar "It is becoming hard to see your work." = perlu Sponge (terkonfirmasi dari screenshot)
    local hard = st ~= nil and has(st.full or "", "hardtosee")

    if status ~= "unconscious" and status ~= "awake" and status ~= "comingto" and mem.seenStatus ~= status then
        mem.seenStatus = status
        add("AUTO status lain: " .. status .. " (lanjut)")
    end

    -- Lab Kit membuka Antibiotics; Antibiotics menurunkan demam (tutorial)
    local function feverTool(minTemp)
        if temp < minTemp then return end
        if can("antibiotics") then return "antibiotics", ("demam %.1f"):format(temp) end
        if can("labkit") then return "labkit", "buka Antibiotics (demam)" end
    end
    local function vitalTool()
        if (pulse:find("stop") or pulse:find("flat")) and can("defibrillator") then return "defibrillator", "jantung berhenti" end
        if pulseBad and can("transfusion") then return "transfusion", "nadi " .. pulse end
    end
    local function wakeTool()
        if status == "awake" or status == "comingto" then
            if can("anesthetic") then return "anesthetic", "pasien " .. status end
            return nil, "pasien " .. status .. " tapi Anesthetic tidak tersedia", true
        end
    end
    local a, b, c

    -- selesai = sudah di-Fix, sayatan 0, TIDAK ada tulang rusak, tidak berdarah, demam turun,
    -- dan memang pernah ada sayatan di operasi ini (fixed=true saja tidak cukup)
    if fixed and inc == 0 and not bonesLeft then
        if not mem.sawInc then
            return nil, "state fixed=true tapi belum pernah ada sayatan: tidak jelas selesai atau belum; berhenti (kirim log)", true
        end
        if bleed > 0 and can("stitches") then return "stitches", ("pendarahan %.1f"):format(bleed) end
        if temp < 99.0 then return "done", "operasi selesai" end
        a, b = feverTool(99.0)
        if a then return a, b end
        return nil, ("sayatan tertutup tapi demam belum turun (temp %.1f), Antibiotics/Lab Kit tidak tersedia; berhenti"):format(temp), true
    end

    -- sedang membedah: pasien bangun = bius ulang dulu
    if not preop then
        a, b, c = wakeTool()
        if a or c then return a, b, c end
    end
    a, b = vitalTool()
    if a then return a, b end

    if preop then
        -- TAHAP 1: persiapan sebelum operasi
        if (sv.diagnosis == nil or sv.diagnosis == "") and can("ultrasound") then return "ultrasound", "tahap 1: diagnosa" end
        if hard and can("sponge") then return "sponge", "tahap 1: visibilitas rendah" end
        if dirt > 0 and can("antiseptic") then return "antiseptic", "tahap 1: bersihkan area" end
        if bleed > 0 and can("stitches") then return "stitches", ("tahap 1: pendarahan %.1f"):format(bleed) end
        a, b = feverTool(99.0)
        if a then return a, b end
        -- TAHAP 2: bius, lalu sayatan
        a, b, c = wakeTool()
        if a or c then return a, b, c end
        if can("scalpel") then return "scalpel", ("sayatan 1/%d"):format(need) end
        return nil, "Scalpel tidak tersedia / diblokir", true
    end

    if not fixed then
        a, b = feverTool(Cfg.FeverMid)
        if a then return a, b end
        -- Clamp tidak ada di tutorial; dipakai hanya untuk pendarahan di tengah sayatan sebelum Fix it
        if inc > 0 and bleed >= Cfg.ClampBleed and can("clamp") then return "clamp", ("pendarahan %.1f"):format(bleed) end
        if hard and can("sponge") then return "sponge", "visibilitas rendah" end
        if dirt > 0 and can("antiseptic") then return "antiseptic", "area tidak steril" end
        if sv.canFix then
            if dirt > 0 and can("antiseptic") then return "antiseptic", "sterilkan sekali sebelum Fix it" end
            return "fix", "tekan Fix it"
        end
        if inc < need then
            if can("scalpel") then return "scalpel", ("sayatan %d/%d"):format(inc + 1, need) end
            return nil, "Scalpel tidak tersedia / diblokir", true
        end
        return nil, "sayatan cukup tapi canFix=false (cek log)", true
    end

    -- sudah Fix it, sayatan masih terbuka: TAHAP 3 tulang, TAHAP 4 jahit
    a, b = feverTool(Cfg.FeverMid)
    if a then return a, b end
    if hard and can("sponge") then return "sponge", "visibilitas rendah" end
    if dirt > 0 and can("antiseptic") then return "antiseptic", "area tidak steril" end
    -- bones[1] = Broken bones, bones[2] = Shattered bones (urutan sama dengan layar). Pins: hancur -> patah; Splint: patah.
    local b1, b2 = tonumber(bones[1]) or 0, tonumber(bones[2]) or 0
    if b2 > 0 then
        if can("pins") then return "pins", ("tahap 3: tulang hancur (%d)"):format(b2) end
        if inc < need and can("scalpel") then return "scalpel", ("buka akses tulang: sayatan %d/%d"):format(inc + 1, need) end
        return nil, ("tulang hancur %d tapi Pins tidak tersedia / diblokir; berhenti"):format(b2), true
    end
    if b1 > 0 then
        if can("splint") then return "splint", ("tahap 3: tulang patah (%d)"):format(b1) end
        if inc < need and can("scalpel") then return "scalpel", ("buka akses tulang: sayatan %d/%d"):format(inc + 1, need) end
        return nil, ("tulang patah %d tapi Splint tidak tersedia / diblokir; berhenti"):format(b1), true
    end
    if can("stitches") then return "stitches", ("tahap 4: jahit sayatan (%d tersisa)"):format(inc) end
    return nil, "Stitches tidak tersedia / diblokir", true
end

-- Tombol "Fix it!" dari log: bentuknya slot (angka "1" + nama 6 huruf "fixit!"), BUKAN tombol 1-baris.
local function findFix(st)
    for _, sl in ipairs(st.slots) do
        if #sl.name == 6 and has(sl.name, "fixit!") then return sl.btn end
    end
    for _, b in ipairs(st.buttons) do
        if #b.text == 6 and has(b.text, "fixit!") then return b.btn end
    end
end

-- Mengembalikan: "acted" | "wait" | "done" | "stop"
function Auto.step(mem)
    local st = readSurgery()
    if not st then Auto.Why = "layar Surgery tidak terbaca" return "wait" end
    local sv = S.Srv

    -- evaluasi tekanan sebelumnya: kalau tidak mengubah state, blokir alatnya (anti-spam)
    if sv and mem.lastTool and mem.before then
        local lt = mem.lastTool
        local moved
        if lt == "sponge" then moved = (tonumber(sv.pool) or 0) < mem.before.pool
        elseif lt == "antibiotics" then moved = (tonumber(sv.temp) or 0) < mem.before.temp
        elseif lt == "labkit" then moved = (sv.usable and sv.usable.antibiotics) == true
        else moved = sigOf(sv) ~= mem.before.sig end
        if moved then
            mem.stall[lt] = 0
        else
            mem.stall[lt] = (mem.stall[lt] or 0) + 1
            if mem.stall[lt] >= (STALL[lt] or 2) then
                mem.blocked[lt] = true
                add(("AUTO blokir %s: %dx ditekan tanpa perubahan state"):format(lt, mem.stall[lt]))
            end
        end
    end
    mem.lastTool, mem.before = nil, nil

    local tool, why, fatal
    if sv then
        tool, why, fatal = decideSrv(sv, mem, st)
    elseif has(st.status, "awake") or has(st.status, "comingto") then
        tool, why = "anesthetic", "pasien " .. st.status .. " (state server belum ada)"
        if not slotFor(st, "anesthetic") then tool = nil why = "Anesthetic tidak terbaca di layar" fatal = true end
    else
        mem.nostate = (mem.nostate or 0) + 1
        Auto.Why = "menunggu state server: pakai 1 alat manual dulu"
        return mem.nostate > 60 and "stop" or "wait"
    end

    if tool == "done" then
        Auto.Why = why
        if mem.lastWhy ~= "done" then
            mem.lastWhy = "done"
            local bn = sv and sv.bones or {}
            add(("AUTO selesai karena: fixed=%s inc=%s bones=%s/%s temp=%s bleed=%s"):format(
                sv and tostring(sv.fixed) or "?", sv and tostring(sv.incisions) or "?", tostring(bn[1]), tostring(bn[2]),
                sv and tostring(sv.temp) or "?", sv and tostring(sv.bleed) or "?"))
        end
        return "done"
    end
    if not tool then
        Auto.Why = tostring(why)
        if mem.lastWhy ~= why then
            mem.lastWhy = why
            add("AUTO tidak ada aksi: " .. tostring(why))
        end
        return fatal and "stop" or "wait"
    end

    local btn
    if tool == "fix" then
        if mem.blocked.fix then Auto.Why = "Fix it tidak berpengaruh 2x" add("AUTO berhenti: " .. Auto.Why) return "stop" end
        btn = findFix(st)
        if not btn then
            local tl = {}
            for _, b in ipairs(st.buttons) do tl[#tl + 1] = b.text end
            for _, sl in ipairs(st.slots) do tl[#tl + 1] = "slot:" .. sl.name end
            add("AUTO tombol Fix it tidak ketemu; terbaca: " .. table.concat(tl, " | "))
            Auto.Why = "tombol Fix it tidak ketemu"
            return "stop"
        end
    else
        local sl = slotFor(st, tool)
        btn = sl and sl.btn
        if not btn then
            mem.blocked[tool] = true
            add("AUTO tombol alat tidak ketemu, diblokir: " .. tool)
            return "wait"
        end
    end

    mem.used[tool] = (mem.used[tool] or 0) + 1
    mem.lastTool = tool
    if sv then mem.before = { sig = sigOf(sv), pool = tonumber(sv.pool) or 0, temp = tonumber(sv.temp) or 0 } end
    Auto.Step += 1
    Auto.Why = ("%s (%s)"):format(tool, why)
    add(("AUTO #%d %s: %s | status=%s pool=%s bleed=%s dirt=%s inc=%s/%s canFix=%s"):format(
        Auto.Step, tool, why, sv and tostring(sv.status) or "?", sv and tostring(sv.pool) or "?", sv and tostring(sv.bleed) or "?",
        sv and tostring(sv.dirt) or "?", sv and tostring(sv.incisions) or "?", sv and tostring(sv.need) or "?", sv and tostring(sv.canFix) or "?"))
    if sv then
        local bn = sv.bones or {}
        add(("   state: fixed=%s temp=%s pulse=%s bones=%s/%s diag=%s need=%s"):format(
            tostring(sv.fixed), tostring(sv.temp), tostring(sv.pulse), tostring(bn[1]), tostring(bn[2]), tostring(sv.diagnosis), tostring(sv.need)))
    end
    local seq = S.SrvSeq
    if not clickBtn(btn) then add("AUTO klik gagal untuk " .. tool) end
    -- tunggu balasan server (bukan jeda buta): keputusan berikutnya selalu dari state terbaru
    local t0 = os.clock()
    while S.Alive and S.SrvSeq == seq and os.clock() - t0 < 1.5 do task.wait(0.03) end
    return "acted"
end

local function stopAuto(reason)
    Auto.On = false
    if Auto.Toggle then pcall(function() Auto.Toggle:Set(false) end) end
    add("AUTO dimatikan: " .. tostring(reason))
end

local function autoLoop()
    local mem
    while S.Alive do
        task.wait(0.1)
        if Auto.On then
            if not S.Real then
                if mem and not mem.doneLogged then Auto.Done += 1 add("AUTO layar surgery hilang (selesai ke-" .. Auto.Done .. ")") end
                mem = nil
                S.Srv = nil
                Auto.Why = "menunggu layar surgery (buka Surg-E)"
                task.wait(0.5)
            else
                mem = mem or { used = {}, blocked = {}, stall = {} }
                local ok, res = pcall(Auto.step, mem)
                if not ok then
                    add("AUTO ERROR: " .. tostring(res))
                    stopAuto("error")
                elseif res == "acted" then
                    task.wait(Auto.Delay)
                elseif res == "done" then
                    if not mem.doneLogged then
                        mem.doneLogged = true
                        Auto.Done += 1
                        add("AUTO operasi selesai (selesai ke-" .. Auto.Done .. ")")
                    end
                    task.wait(0.5)
                elseif res == "stop" then
                    stopAuto(Auto.Why)
                else
                    task.wait(0.3)
                end
            end
        end
    end
end
task.spawn(autoLoop)

-- ===== menu =====
local function loadWindUI()
    for _, url in ipairs({
        "https://raw.githubusercontent.com/Footagesus/WindUI/1.6.66/dist/main.lua",
        "https://github.com/Footagesus/WindUI/releases/download/1.6.66/main.lua",
    }) do
        local ok, src = pcall(function() return game:HttpGet(url) end)
        if ok and type(src) == "string" and #src > 100 then
            local f = loadstring(src)
            if f then return f() end
        end
    end
end
local okUI, WindUI = pcall(loadWindUI)
S.StatusText = function()
    return ("Versi: " .. S.Version .. " | Layar surgery: %s | Hook remote: %s | State server: %s | Clipboard: %s | Baris log: %d | Tekan: %d"):format(
        S.Active and "YA" or "tidak", S.HookOK and "ya" or "TIDAK", S.Srv and "ya" or "belum", clip and "ya" or "TIDAK", #S.Log, S.PressN)
end
if okUI and WindUI then
    S.Window = WindUI:CreateWindow({
        Title = "n4th Surgery", Icon = "stethoscope", Author = "Surg-E " .. S.Version,
        Folder = "n4thSurgery", Size = UDim2.fromOffset(520, 340), Theme = "Dark",
        ToggleKey = Enum.KeyCode.Insert,
    })
    pcall(function() S.Window:EditOpenButton({ Title = "Surgery Spy", Icon = "stethoscope", Draggable = true, OnlyMobile = false }) end)
    local tab = S.Window:Tab({ Title = "Detektor", Icon = "search" })
    S.Status = tab:Paragraph({ Title = "Status", Desc = S.StatusText() })
    local function out(text, label)
        if clip then
            clip(text)
            pcall(function() WindUI:Notify({ Title = "Surgery Spy", Content = label .. " disalin", Duration = 3 }) end)
        elseif writefile then
            pcall(writefile, "n4thSurgery_log.txt", text)
            pcall(function() WindUI:Notify({ Title = "Surgery Spy", Content = "Disimpan ke n4thSurgery_log.txt", Duration = 4 }) end)
        end
    end
    tab:Toggle({ Title = "Mode lebar (catat semua teks UI baru)", Desc = "Nyalakan kalau layar surgery tidak terdeteksi. Matikan setelah ketemu", Default = true,
        Callback = function(v) S.Wide = v and true or false end })
    tab:Button({ Title = "Salin 60 baris terakhir", Callback = function()
        local from = math.max(1, #S.Log - 59)
        out(table.concat(S.Log, "\n", from), "60 baris")
    end })
    tab:Button({ Title = "Salin semua log", Callback = function() out(table.concat(S.Log, "\n"), "Semua log") end })
    tab:Button({ Title = "Simpan ke file", Callback = function()
        if writefile then pcall(writefile, "n4thSurgery_log.txt", table.concat(S.Log, "\n")) end
    end })
    tab:Button({ Title = "Dump Surgery lengkap", Desc = "Buka layar Surg-E (pasien + alat terlihat), lalu tekan", Callback = dumpSurgery })
    tab:Button({ Title = "Baca layar + state server (tes)", Desc = "Mencatat slot alat, tombol, dan state server terakhir tanpa menekan apa pun", Callback = function()
        local st = readSurgery()
        if not st then add("BACA: layar Surgery tidak terlihat") return end
        for _, sl in ipairs(st.slots) do add(("BACA slot: nama=%s alat=%s jumlah=%d"):format(sl.name, tostring(sl.tool), sl.count)) end
        for _, b in ipairs(st.buttons) do add("BACA tombol: " .. b.text) end
        local sv = S.Srv
        if sv then
            add(("BACA server: status=%s pulse=%s pool=%s bleed=%s dirt=%s inc=%s/%s canFix=%s fixed=%s temp=%s diag=%s"):format(
                tostring(sv.status), tostring(sv.pulse), tostring(sv.pool), tostring(sv.bleed), tostring(sv.dirt),
                tostring(sv.incisions), tostring(sv.need), tostring(sv.canFix), tostring(sv.fixed), tostring(sv.temp), tostring(sv.diagnosis)))
            local us = {}
            for k, v in pairs(sv.usable or {}) do if v then us[#us + 1] = k end end
            add("BACA usable: " .. table.concat(us, ","))
        else
            add("BACA server: belum ada state (pakai 1 alat manual dulu)")
        end
    end })
    tab:Button({ Title = "Dump struktur GUI", Desc = "Buka layar Surg-E dulu, lalu tekan ini", Callback = dumpGui })
    tab:Button({ Title = "Hapus log", Callback = function() S.Log = {} S.PressN = 0 end })
    local atab = S.Window:Tab({ Title = "Auto Surgery", Icon = "heart-pulse" })
    Auto.Info = atab:Paragraph({ Title = "Status Auto", Desc = "mati" })
    Auto.Toggle = atab:Toggle({
        Title = "Auto Surgery (Surg-E)",
        Desc = "Buka layar Surg-E dulu, nyalakan. Kalau belum ada state server, tekan 1 alat manual (mis. Anesthetic)",
        Default = false,
        Callback = function(v)
            Auto.On = v and true or false
            add(Auto.On and "AUTO dinyalakan" or "AUTO dimatikan")
        end,
    })
    atab:Slider({ Title = "Jeda setelah balasan server (detik)", Step = 0.1,
        Value = { Min = 0.1, Max = 2, Default = 0.3 }, Callback = function(v) Auto.Delay = tonumber(v) or 0.3 end })
    atab:Slider({ Title = "Maks Antiseptic per operasi", Step = 1,
        Value = { Min = 0, Max = 6, Default = 4 }, Callback = function(v) Cfg.MaxAntiseptic = tonumber(v) or 4 end })
    atab:Slider({ Title = "Clamp bila bleed >=", Step = 0.5,
        Value = { Min = 0.5, Max = 5, Default = 2 }, Callback = function(v) Cfg.ClampBleed = tonumber(v) or 2 end })
    atab:Slider({ Title = "Sponge bila pool >=", Step = 0.5,
        Value = { Min = 1, Max = 4, Default = 2 }, Callback = function(v) Cfg.SpongePool = tonumber(v) or 2 end })
    task.spawn(function()
        while S.Alive do
            task.wait(0.5)
            pcall(function() Auto.Info:SetDesc(("%s | langkah: %d | selesai: %d | %s"):format(Auto.On and "JALAN" or "mati", Auto.Step, Auto.Done, tostring(Auto.Why))) end)
        end
    end)
end
add(("n4th Surgery %s (%s) aktif. Auto membaca state server; lakukan 1 alat manual dulu kalau status 'belum'."):format(S.Version, S.Build))
print("[n4th Surgery] " .. S.Version .. " aktif; menu: Insert")
