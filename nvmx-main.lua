-- Rekam 1x pindah rak (60 detik). Jalankan, lalu pindahkan SATU Mining Rack: tekan F, taruh.
local RS = game:GetService("RunService")
local PPS = game:GetService("ProximityPromptService")
local LAMA = 60
if not (hookmetamethod and getnamecallmethod) then
    warn("[Rekam] executor ini tidak punya hookmetamethod/getnamecallmethod")
    game:GetService("StarterGui"):SetCore("SendNotification", {Title = "Rekam", Text = "Executor tidak mendukung perekaman", Duration = 8})
    return
end

local log, aktif, mulai = {}, true, os.clock()
local hitung = {}
local function catat(t) log[#log + 1] = string.format("[%.2f] %s", os.clock() - mulai, t) end

local function teks(v, dalam)
    local t = typeof(v)
    if t == "Instance" then return "Instance<" .. v.ClassName .. " " .. v:GetFullName() .. ">" end
    if t == "CFrame" then return "CFrame(" .. table.concat({v:GetComponents()}, ", ") .. ")" end
    if t == "Vector3" then return "Vector3(" .. tostring(v) .. ")" end
    if t == "string" then return string.format("%q", v) end
    if t == "buffer" then
        return "buffer(" .. buffer.tostring(v):gsub(".", function(c) return string.format("%02x", c:byte()) end) .. ")"
    end
    if t == "table" then
        if (dalam or 0) >= 4 then return "{...}" end
        local r = {}
        for k, x in pairs(v) do r[#r + 1] = "[" .. tostring(k) .. "]=" .. teks(x, (dalam or 0) + 1) end
        return "{" .. table.concat(r, ", ") .. "}"
    end
    return t .. ":" .. tostring(v)
end

local function atribut(o)
    local r = {}
    for k, v in pairs(o:GetAttributes()) do r[#r + 1] = k .. "=" .. tostring(v) end
    return table.concat(r, ", ")
end

local function semuaRak()
    local r = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("Model") and d:GetAttribute("FurnitureKey") == "MiningRack" then r[d] = d:GetPivot() end
    end
    return r
end
local awal = semuaRak()

local c1 = PPS.PromptTriggered:Connect(function(p)
    local m = p:FindFirstAncestorOfClass("Model")
    catat("PROMPT " .. p:GetFullName() .. " | " .. p.ActionText)
    if m then catat("  model: " .. m:GetFullName() .. " | pivot " .. teks(m:GetPivot()) .. " | " .. atribut(m)) end
end)

local BUANG = {Punch = true, AimPitch = true}
local function rekam(self, m, ...)
    if not aktif or (checkcaller and checkcaller()) then return end
    local args = table.pack(...)
    task.defer(function()
        if BUANG[self.Name] then return end
        local nama = self:GetFullName()
        hitung[nama] = (hitung[nama] or 0) + 1
        if hitung[nama] > 15 then return end
        local r = {}
        for i = 1, args.n do r[i] = teks(args[i]) end
        catat(m .. " " .. nama .. " (" .. table.concat(r, " ; ") .. ")")
    end)
end

-- cara panggil 1: remote:FireServer(...)
local lamaHook
lamaHook = hookmetamethod(game, "__namecall", function(self, ...)
    local m = getnamecallmethod()
    if m == "FireServer" or m == "InvokeServer" then rekam(self, m, ...) end
    return lamaHook(self, ...)
end)

-- cara panggil 2: remote.FireServer(remote, ...), tidak tertangkap di rekaman pertama
if hookfunction then
    for kelas, m in pairs({RemoteEvent = "FireServer", RemoteFunction = "InvokeServer", UnreliableRemoteEvent = "FireServer"}) do
        local ok, err = pcall(function()
            local lama
            lama = hookfunction(Instance.new(kelas)[m], function(self, ...)
                rekam(self, m .. " (titik)", ...)
                return lama(self, ...)
            end)
        end)
        if not ok then catat("gagal hook " .. kelas .. ": " .. tostring(err)) end
    end
else
    catat("tidak ada hookfunction")
end

print("[Rekam] mulai, pindahkan satu rak sekarang")
game:GetService("StarterGui"):SetCore("SendNotification", {Title = "Rekam", Text = "Pindahkan 1 rak sekarang (60 detik)", Duration = 8})
task.wait(LAMA)
aktif = false
c1:Disconnect()

local akhir = semuaRak()
for m, cf in pairs(akhir) do
    if not awal[m] then catat("RAK BARU " .. m:GetFullName() .. " " .. teks(cf) .. " | " .. atribut(m))
    elseif awal[m] ~= cf then catat("RAK PINDAH " .. m:GetFullName() .. " dari " .. teks(awal[m]) .. " ke " .. teks(cf)) end
end
for m, cf in pairs(awal) do
    if not akhir[m] then catat("RAK HILANG, posisi lama " .. teks(cf)) end
end

catat("=== DAFTAR REMOTE ===")
for _, d in ipairs(game:GetService("ReplicatedStorage"):GetDescendants()) do
    if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") or d:IsA("UnreliableRemoteEvent") then
        catat(d.ClassName .. " " .. d:GetFullName())
    end
end

catat("=== SCRIPT PENEMPATAN ===")
local jumlah = 0
for _, d in ipairs(game:GetDescendants()) do
    local ok, cocok = pcall(function()
        local n = d.Name:lower()
        return (d:IsA("LocalScript") or d:IsA("ModuleScript")) and not d:FindFirstAncestor("CoreGui")
            and not d:FindFirstAncestor("CorePackages")
            and (n:find("furni") or n:find("placement") or n:find("reposition") or n:find("hideout"))
    end)
    if ok and cocok and jumlah < 120 then
        catat("SCRIPT " .. d:GetFullName())
        local bisa, isi = pcall(function() return decompile(d) end)
        if bisa and type(isi) == "string" then
            for baris in isi:gmatch("[^\n]+") do
                if jumlah < 120 and (baris:find("FireServer") or baris:find("InvokeServer") or baris:find("Remotes")) then
                    catat("   " .. baris:sub(1, 160))
                    jumlah = jumlah + 1
                end
            end
        end
    end
end

local hasil = table.concat(log, "\n")
print(hasil)
local salin = pcall(function() (setclipboard or toclipboard)(hasil) end)
pcall(function() writefile("rekam_pindah.txt", hasil) end)
game:GetService("StarterGui"):SetCore("SendNotification", {Title = "Rekam selesai", Text = salin and "Hasil tersalin, tempel ke chat" or "Lihat rekam_pindah.txt", Duration = 8})
