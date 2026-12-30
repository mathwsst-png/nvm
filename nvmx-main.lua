-- Benteng Reaktor: hologram cetakan (hanya di layar kamu, tidak menaruh apa pun).
-- Cara pakai: berdiri di tengah base, hadap ke arah gerbang, jalankan.
-- 1) "Pilih rak" lalu klik satu rak yang sudah terpasang  2) "Cari petak"
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local lp = Players.LocalPlayer

local STOK = 241      -- jumlah rak yang kamu punya
local CARI = 80       -- radius pencarian dari posisimu (stud); kecilkan kalau base-mu kecil
local TOLERANSI = 1.0 -- beda tinggi tanah maksimum dalam satu petak (stud)
local KOTAK = 3       -- ketelitian peta (stud)
local CELAH = 0.1     -- jarak antar rak (stud)

--== DESAIN (hitungan murni) ==--
-- x = kanan, z = depan (arah gerbang), yaw = putaran searah jarum jam
local function desain(s, W, D)
    local list = {}
    local function add(bagian, lapis, x, z, yaw)
        list[#list + 1] = {bagian = bagian, lapis = lapis, x = x, z = z, yaw = yaw}
    end
    local function bulat(v) return math.floor(v + 0.5) end
    local nLuar = bulat(39 * s)
    local nDalam = bulat(20 * s)
    local tMenara = bulat(14 * s)
    local lLuar = s >= 0.6 and 3 or 2

    local tingkat
    if s >= 0.9 then tingkat = {16, 9, 3, 1}
    elseif s >= 0.65 then tingkat = {9, 4, 1}
    else tingkat = {4, 1} end
    local sisiDasar = math.sqrt(tingkat[1])

    local function radius(slot) return (W + CELAH) / (2 * math.tan(math.pi / slot)) + D / 2 end
    local slotD, slotL = nDalam + 3, nLuar + 3
    local rPir = math.sqrt((sisiDasar * (W + CELAH) / 2) ^ 2 + (sisiDasar * (D + CELAH) / 2) ^ 2)
    local rDalam = math.max(radius(slotD), rPir + D / 2 + 0.5)
    local setengah = math.sqrt(W * W + D * D) / 2
    local tepiDalam = math.sqrt((rDalam + D / 2) ^ 2 + (W / 2) ^ 2)
    local rMenara = tepiDalam + setengah + 0.5
    local rLuar = math.max(radius(slotL), rMenara + setengah + 0.5 + D / 2)

    -- piramida
    for t, jumlah in ipairs(tingkat) do
        local kolom, baris
        if jumlah == 3 then kolom, baris = 3, 1
        else kolom = math.floor(math.sqrt(jumlah) + 0.5); baris = kolom end
        local a = math.rad(45 * (t - 1))
        for i = 1, kolom do
            for j = 1, baris do
                local x = (i - (kolom + 1) / 2) * (W + CELAH)
                local z = (j - (baris + 1) / 2) * (D + CELAH)
                add("Piramida", t, x * math.cos(a) + z * math.sin(a), -x * math.sin(a) + z * math.cos(a), a)
            end
        end
    end
    -- ring dalam (lapis 2 menumpang di sambungan lapis 1)
    local function ring(bagian, lapis, r, slot, pertama, jumlah)
        local th = 2 * math.pi / slot
        for i = 0, jumlah - 1 do
            local a = th * (pertama + i)
            add(bagian, lapis, r * math.sin(a), r * math.cos(a), a)
        end
    end
    ring("Ring dalam", 1, rDalam, slotD, 2, nDalam)
    ring("Ring dalam", 2, rDalam, slotD, 2.5, nDalam - 1)
    -- menara DNA
    for m = 0, 3 do
        local a = math.rad(45 + 90 * m)
        for l = 1, tMenara do
            add("Menara", l, rMenara * math.sin(a), rMenara * math.cos(a), a + math.rad(15 * (l - 1)))
        end
    end
    -- tembok luar
    for l = 1, lLuar do ring("Tembok luar", l, rLuar, slotL, 2, nLuar) end

    return list, math.sqrt((rLuar + D / 2) ^ 2 + (W / 2) ^ 2)
end

--== BAGIAN ROBLOX ==--
local folder = Instance.new("Folder")
folder.Name = "HologramBenteng"
local lama = workspace.CurrentCamera:FindFirstChild(folder.Name)
if lama then lama:Destroy() end
folder.Parent = workspace.CurrentCamera

local gui = Instance.new("ScreenGui")
gui.Name = "BentengGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999 -- di atas panel game
local pg = lp:WaitForChild("PlayerGui")
if pg:FindFirstChild(gui.Name) then pg[gui.Name]:Destroy() end
gui.Parent = pg

local status = Instance.new("TextLabel")
status.Size = UDim2.new(0, 330, 0, 90)
status.Position = UDim2.new(0, 10, 0.3, 0)
status.BackgroundTransparency = 0.3
status.BackgroundColor3 = Color3.new(0, 0, 0)
status.TextColor3 = Color3.new(1, 1, 1)
status.TextSize = 14
status.TextWrapped = true
status.Text = "Tekan 'Pilih rak', lalu klik satu rak yang sudah terpasang."
status.Parent = gui
local function info(t) status.Text = t print("[Benteng] " .. t) end

local ukuran            -- Vector3(lebar, tinggi, dalam)
local sedangPilih = false
local rencana, pusat, hadap, tanah
local lapisAktif, lapisMax = 1, 1
local FILTER = {"Semua", "Piramida", "Ring dalam", "Menara", "Tembok luar"}
local filterKe = 1
local tandai = Instance.new("SelectionBox")
tandai.Parent = folder

local function params(tipe)
    local ignore = {folder}
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character then ignore[#ignore + 1] = p.Character end
    end
    local r = tipe.new()
    r.FilterType = Enum.RaycastFilterType.Exclude
    r.FilterDescendantsInstances = ignore
    r.RespectCanCollide = true
    return r
end

local function ukurRak(model)
    local cf, size = model:GetBoundingBox()
    local sumbu = {
        {v = cf.RightVector, s = size.X},
        {v = cf.UpVector, s = size.Y},
        {v = cf.LookVector, s = size.Z},
    }
    local atas = 1
    for i = 2, 3 do
        if math.abs(sumbu[i].v.Y) > math.abs(sumbu[atas].v.Y) then atas = i end
    end
    local t = table.remove(sumbu, atas)
    return Vector3.new(sumbu[1].s, t.s, sumbu[2].s)
end

local function pilih(ray)
    local p = params(RaycastParams)
    p.RespectCanCollide = false
    local hit = workspace:Raycast(ray.Origin, ray.Direction * 500, p)
    local m = hit and hit.Instance:FindFirstAncestorOfClass("Model")
    if not m then info("Itu bukan model. Klik raknya.") return end
    while m.Parent and m.Parent:IsA("Model") do
        local _, s = m.Parent:GetBoundingBox()
        if math.max(s.X, s.Y, s.Z) > 16 then break end
        m = m.Parent
    end
    local u = ukurRak(m)
    if math.max(u.X, u.Y, u.Z) > 16 then info("Terlalu besar untuk rak. Klik raknya.") return end
    ukuran, sedangPilih = u, false
    tandai.Adornee = m
    info(string.format("Rak '%s': %.2f x %.2f x %.2f (LxTxD). Kalau benar, tekan 'Cari petak'.",
        m.Name, u.X, u.Y, u.Z))
end

UIS.InputBegan:Connect(function(input, diproses)
    if not sedangPilih or diproses or not gui.Parent then return end
    if input.UserInputType ~= Enum.UserInputType.MouseButton1
        and input.UserInputType ~= Enum.UserInputType.Touch then return end
    pilih(workspace.CurrentCamera:ScreenPointToRay(input.Position.X, input.Position.Y))
end)

local function tampil()
    for _, c in ipairs(folder:GetChildren()) do
        if c:IsA("BasePart") then c:Destroy() end
    end
    if not rencana then return end
    local W, H, D = ukuran.X, ukuran.Y, ukuran.Z
    local base = CFrame.lookAt(pusat, pusat + hadap)
    local warna = {
        ["Piramida"] = Color3.fromRGB(255, 80, 80),
        ["Ring dalam"] = Color3.fromRGB(255, 200, 60),
        ["Menara"] = Color3.fromRGB(80, 255, 140),
        ["Tembok luar"] = Color3.fromRGB(70, 170, 255),
    }
    -- tinggi dasar: tiap rak bawah ikut tanahnya, piramida satu tinggi
    local dasarPir = -math.huge
    for _, r in ipairs(rencana) do
        local w = (base * CFrame.new(r.x, 0, -r.z)).Position
        r.y = tanah(w.X, w.Z) or pusat.Y
        if r.bagian == "Piramida" then dasarPir = math.max(dasarPir, r.y) end
    end
    local hitung = 0
    for _, r in ipairs(rencana) do
        local f = FILTER[filterKe]
        if r.lapis <= lapisAktif and (f == "Semua" or f == r.bagian) then
            local y = r.bagian == "Piramida" and dasarPir or r.y
            local p = Instance.new("Part")
            p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
            p.CastShadow = false
            p.Material = Enum.Material.Neon
            p.Color = warna[r.bagian]
            p.Transparency = r.lapis == lapisAktif and 0.55 or 0.88
            p.Size = Vector3.new(W, H, D)
            local cf = base * CFrame.new(r.x, 0, -r.z) * CFrame.Angles(0, -r.yaw, 0)
            p.CFrame = cf + Vector3.new(0, y + H / 2 + (r.lapis - 1) * H - cf.Position.Y, 0)
            p.Parent = folder
            if r.lapis == lapisAktif then hitung = hitung + 1 end
        end
    end
    info(string.format("Lapis %d/%d | %s | %d rak di lapis ini", lapisAktif, lapisMax, FILTER[filterKe], hitung))
end

local function cari()
    if not ukuran then info("Pilih rak dulu.") return end
    local char = lp.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then info("Karakter belum ada.") return end
    local ray, overlap = params(RaycastParams), params(OverlapParams)
    local awal = root.Position
    local lantai = workspace:Raycast(awal, Vector3.new(0, -30, 0), ray)
    if not lantai then info("Berdiri di tanah dulu.") return end
    local y0 = lantai.Position.Y
    local W, H, D = ukuran.X, ukuran.Y, ukuran.Z
    tanah = function(x, z)
        local hit = workspace:Raycast(Vector3.new(x, y0 + 12, z), Vector3.new(0, -40, 0), ray)
        return hit and hit.Position.Y
    end
    info("Memetakan tanah...")
    task.wait()
    local n = math.floor(CARI / KOTAK)
    local peta = {}
    for ix = -n, n do
        peta[ix] = {}
        for iz = -n, n do
            local x, z = awal.X + ix * KOTAK, awal.Z + iz * KOTAK
            local y = tanah(x, z)
            if y then
                local tinggi = H * 14
                local isi = workspace:GetPartBoundsInBox(CFrame.new(x, y + 0.6 + tinggi / 2, z),
                    Vector3.new(KOTAK, tinggi, KOTAK), overlap)
                if #isi == 0 then peta[ix][iz] = y end
            end
        end
        if ix % 6 == 0 then task.wait() end
    end

    local function petakTerbaik(R)
        local k = math.ceil(R / KOTAK)
        local best, bx, bz, by
        for cx = -n + k, n - k do
            for cz = -n + k, n - k do
                local lo, hi, ok = math.huge, -math.huge, true
                for dx = -k, k do
                    for dz = -k, k do
                        if (dx * dx + dz * dz) * KOTAK * KOTAK <= (R + 1) ^ 2 then
                            local y = peta[cx + dx][cz + dz]
                            if not y then ok = false break end
                            lo, hi = math.min(lo, y), math.max(hi, y)
                            if hi - lo > TOLERANSI then ok = false break end
                        end
                    end
                    if not ok then break end
                end
                -- paling rata; kalau seri, yang paling dekat
                if ok then
                    local skor = (hi - lo) * 1000 + math.sqrt(cx * cx + cz * cz)
                    if not best or skor < best then
                        best, bx, bz, by = skor, cx, cz, hi - lo
                    end
                end
            end
            if cx % 6 == 0 then task.wait() end
        end
        return bx, bz, by
    end

    for persen = 100, 35, -5 do
        local list, R = desain(persen / 100, W, D)
        if #list <= STOK then
            local bx, bz, beda = petakTerbaik(R)
            if bx then
                local x, z = awal.X + bx * KOTAK, awal.Z + bz * KOTAK
                pusat = Vector3.new(x, tanah(x, z), z)
                local lv = root.CFrame.LookVector
                hadap = Vector3.new(lv.X, 0, lv.Z).Unit
                rencana, lapisAktif, lapisMax = list, 1, 1
                local jml = {}
                for _, r in ipairs(list) do
                    lapisMax = math.max(lapisMax, r.lapis)
                    jml[r.bagian] = (jml[r.bagian] or 0) + 1
                end
                tampil()
                local lap = string.format(
                    "Skala %d%%, %d rak, diameter %.0f, beda tanah %.1f. Tembok %d/117, ring %d/39, menara %d/56, piramida %d/29.",
                    persen, #list, R * 2, beda, jml["Tembok luar"], jml["Ring dalam"], jml["Menara"], jml["Piramida"])
                info(lap)
                return
            end
        end
    end
    info("Tidak ada petak yang muat. Naikkan CARI/TOLERANSI, atau pindah ke tempat lain.")
end

local nomor = 0
local aksiTombol = {}
local function tombol(teks, aksi)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, 106, 0, 30)
    b.Position = UDim2.new(0, 10 + (nomor % 3) * 112, 0.3, 95 + math.floor(nomor / 3) * 35)
    b.Text, b.TextSize = teks, 14
    b.BackgroundColor3 = Color3.fromRGB(40, 40, 60)
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Parent = gui
    b.Activated:Connect(aksi)
    aksiTombol[teks] = aksi
    nomor = nomor + 1
end

local sibuk = false
tombol("Pilih rak", function() sedangPilih = true info("Klik satu rak yang sudah terpasang.") end)
tombol("Cari petak", function()
    if sibuk then return end
    sibuk = true
    local ok, err = pcall(cari)
    sibuk = false
    if not ok then info("Error: " .. tostring(err)) end
end)
tombol("Bagian", function() filterKe = filterKe % #FILTER + 1 tampil() end)
tombol("Lapis -", function() lapisAktif = math.max(1, lapisAktif - 1) tampil() end)
tombol("Lapis +", function() lapisAktif = math.min(lapisMax, lapisAktif + 1) tampil() end)
tombol("Putar 15°", function()
    if not rencana then return end
    hadap = CFrame.Angles(0, math.rad(15), 0):VectorToWorldSpace(hadap)
    tampil()
end)
local function geser(dx, dz)
    if not rencana then return end
    local r = Vector3.new(-hadap.Z, 0, hadap.X)
    pusat = pusat + r * dx + hadap * dz
    tampil()
end
tombol("Maju", function() geser(0, 1) end)
tombol("Mundur", function() geser(0, -1) end)
tombol("Hapus", function() folder:Destroy() gui:Destroy() end)
tombol("Kiri", function() geser(-1, 0) end)
tombol("Kanan", function() geser(1, 0) end)

--== TOMBOL KEYBOARD (untuk mode FPP, kursor terkunci) ==--
local bebas = Instance.new("TextButton") -- Modal = true melepas kunci mouse
bebas.Size, bebas.Text, bebas.BackgroundTransparency = UDim2.new(0, 1, 0, 1), "", 1
bebas.Modal = false
bebas.Parent = gui

local KUNCI = {
    Y = "Cari petak", B = "Bagian", N = "Lapis -", M = "Lapis +", V = "Putar 15°",
    T = "Maju", G = "Mundur", F = "Kiri", H = "Kanan",
}
UIS.InputBegan:Connect(function(input)
    if not gui.Parent or UIS:GetFocusedTextBox() then return end
    local k = input.KeyCode.Name
    if k == "P" then
        -- pilih rak yang ada di tengah layar (bidikan)
        local v = workspace.CurrentCamera.ViewportSize
        pilih(workspace.CurrentCamera:ViewportPointToRay(v.X / 2, v.Y / 2))
    elseif k == "K" then
        bebas.Modal = not bebas.Modal
    elseif KUNCI[k] then
        aksiTombol[KUNCI[k]]()
    end
end)

info("Arahkan tengah layar ke satu rak lalu tekan P (atau 'Pilih rak' lalu klik).")
