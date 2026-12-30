-- Menara DNA (2 untai): hologram cetakan (hanya di layar kamu) + auto build.
-- Cara pakai: berdiri di tengah base, hadap ke arah gerbang, jalankan.
-- 1) Pilih rak (P)  2) Cari petak (Y)  3) Jalankan / Stop (X)
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local lp = Players.LocalPlayer

local TINGGI = 20     -- jumlah lapis (2 rak per lapis)
local PUTARAN = 15    -- derajat putaran tiap lapis
local STOK = 241      -- dihitung ulang otomatis dari rak yang terpasang di base
local CARI = 80       -- radius pencarian dari posisimu (stud); kecilkan kalau base-mu kecil
local TOLERANSI = 1.0 -- beda tinggi tanah maksimum dalam satu petak (stud)
local KOTAK = 3       -- ketelitian peta (stud)
local CELAH = 0.1     -- jarak antar rak (stud)

--== DESAIN (hitungan murni) ==--
-- x = kanan, z = depan, yaw = putaran searah jarum jam
local function desain(lapisan, W, D)
    local list = {}
    local jari = (W + D) / 2 -- jarak tengah rak dari poros menara
    for l = 1, lapisan do
        for u, nama in ipairs({"Untai A", "Untai B"}) do
            local a = math.rad(PUTARAN * (l - 1)) + math.pi * (u - 1)
            list[#list + 1] = {bagian = nama, lapis = l, x = jari * math.sin(a), z = jari * math.cos(a),
                yaw = a + math.pi / 2} -- sisi panjang menghadap poros
        end
    end
    return list, math.sqrt((jari + W / 2) ^ 2 + (D / 2) ^ 2)
end

--== BAGIAN ROBLOX ==--
local folder = Instance.new("Folder")
folder.Name = "HologramBenteng"
local lama = workspace.CurrentCamera:FindFirstChild(folder.Name)
if lama then lama:Destroy() end
folder.Parent = workspace.CurrentCamera

local gui = Instance.new("ScreenGui")
gui.Name = "BentengGui" -- nama sama supaya GUI lama terganti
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
local function info(t) status.Text = t print("[DNA] " .. t) end

local ukuran            -- Vector3(lebar, tinggi, dalam)
local relatif           -- posisi pivot rak terhadap tengah kotaknya
local jalan = false     -- auto build sedang berjalan

local function perabot()
    local h = workspace:FindFirstChild("Hideout")
    return h and h:FindFirstChild("Furniture")
end

local function daftarRak()
    local r, f = {}, perabot()
    for _, d in ipairs(f and f:GetChildren() or {}) do
        if d:GetAttribute("FurnitureKey") == "MiningRack" and d:GetAttribute("FurnitureId") then r[#r + 1] = d end
    end
    return r
end
local sedangPilih = false
local rencana, pusat, hadap, tanah
local lapisAktif, lapisMax = 1, 1
local FILTER = {"Semua", "Untai A", "Untai B"}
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
    relatif = m:GetBoundingBox():ToObjectSpace(m:GetPivot())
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
        ["Untai A"] = Color3.fromRGB(60, 230, 160),
        ["Untai B"] = Color3.fromRGB(160, 140, 255),
    }
    -- tinggi dasar: satu untuk seluruh menara (tanah tertinggi di bawahnya)
    local dasarPir = -math.huge
    for _, r in ipairs(rencana) do
        local w = (base * CFrame.new(r.x, 0, -r.z)).Position
        r.y = tanah(w.X, w.Z) or pusat.Y
        dasarPir = math.max(dasarPir, r.y)
    end
    local hitung = 0
    for _, r in ipairs(rencana) do
        local dasar = dasarPir
        local c = base * CFrame.new(r.x, 0, -r.z) * CFrame.Angles(0, -r.yaw, 0)
        r.cf = c + Vector3.new(0, dasar + H / 2 + (r.lapis - 1) * H - c.Position.Y, 0)
    end
    for _, r in ipairs(rencana) do
        local f = FILTER[filterKe]
        if r.lapis <= lapisAktif and (f == "Semua" or f == r.bagian) then
            local p = Instance.new("Part")
            p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
            p.CastShadow = false
            p.Material = Enum.Material.Neon
            p.Color = warna[r.bagian]
            p.Transparency = r.lapis == lapisAktif and 0.55 or 0.88
            p.Size = Vector3.new(W, H, D)
            p.CFrame = r.cf
            p.Parent = folder
            if r.lapis == lapisAktif then hitung = hitung + 1 end
        end
    end
    info(string.format("Lapis %d/%d | %s | %d rak di lapis ini", lapisAktif, lapisMax, FILTER[filterKe], hitung))
end

local function cari()
    if jalan then info("Stop dulu (X).") return end
    STOK = #daftarRak()
    if not ukuran then info("Pilih rak dulu.") return end
    local char = lp.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then info("Karakter belum ada.") return end
    local ray, overlap = params(RaycastParams), params(OverlapParams)
    local awal = root.Position
    -- tinggi tanah tidak boleh ikut perabot yang sudah terpasang
    local abaikan = ray.FilterDescendantsInstances
    abaikan[#abaikan + 1] = perabot()
    ray.FilterDescendantsInstances = abaikan
    -- rak yang akan dipindah tidak dianggap penghalang
    local lewati = overlap.FilterDescendantsInstances
    for _, m in ipairs(daftarRak()) do lewati[#lewati + 1] = m end
    overlap.FilterDescendantsInstances = lewati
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
                local tinggi = H * TINGGI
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

    for lapisan = TINGGI, 4, -1 do
        local list, R = desain(lapisan, W, D)
        if #list <= STOK then
            local bx, bz, beda = petakTerbaik(R)
            if bx then
                local x, z = awal.X + bx * KOTAK, awal.Z + bz * KOTAK
                pusat = Vector3.new(x, tanah(x, z), z)
                local lv = root.CFrame.LookVector
                hadap = Vector3.new(lv.X, 0, lv.Z).Unit
                rencana, lapisAktif, lapisMax = list, 1, 1
                for _, r in ipairs(list) do
                    lapisMax = math.max(lapisMax, r.lapis)
                end
                tampil()
                info(string.format("Menara DNA %d lapis, %d rak. Rak %.1f x %.1f x %.1f. Beda tanah %.1f.",
                    lapisan, #list, W, H, D, beda))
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
    if not rencana or jalan then return end
    hadap = CFrame.Angles(0, math.rad(15), 0):VectorToWorldSpace(hadap)
    tampil()
end)
local function geser(dx, dz)
    if not rencana or jalan then return end
    local r = Vector3.new(-hadap.Z, 0, hadap.X)
    pusat = pusat + r * dx + hadap * dz
    tampil()
end
tombol("Maju", function() geser(0, 1) end)
tombol("Mundur", function() geser(0, -1) end)
tombol("Hapus", function() jalan = false folder:Destroy() gui:Destroy() end)
tombol("Kiri", function() geser(-1, 0) end)
tombol("Kanan", function() geser(1, 0) end)

--== AUTO BUILD ==--
local URUT = {["Untai A"] = 1, ["Untai B"] = 2}

local function cocok(rak, target)
    local c = rak:GetPivot()
    return (c.Position - target.Position).Magnitude < 0.6 and c.LookVector:Dot(target.LookVector) > 0.995
end

local function cariId(id)
    for _, m in ipairs(daftarRak()) do
        if m:GetAttribute("FurnitureId") == id then return m end
    end
end

local function adaDiAtas(rak, semua)
    local a = rak:GetPivot().Position
    for _, m in ipairs(semua) do
        local d = m:GetPivot().Position - a
        if m ~= rak and d.Y > 1 and math.abs(d.X) < ukuran.X * 0.8 and math.abs(d.Z) < ukuran.Z * 0.8 then
            return true
        end
    end
    return false
end

local function akar()
    return lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
end

-- rak terdekat dari tujuan (penghalang dipindah dulu) yang belum ada di posisi hologram dan tidak menopang rak lain
local function rakSumber(terpakai, gagal, tujuan)
    local semua, terbaik, jarak = daftarRak(), nil, math.huge
    for _, m in ipairs(semua) do
        local id = m:GetAttribute("FurnitureId")
        if not terpakai[id] and not gagal[id] and not adaDiAtas(m, semua) then
            local d = (m:GetPivot().Position - tujuan).Magnitude
            if d < jarak then terbaik, jarak = m, d end
        end
    end
    return terbaik
end

local function tekanF(rak)
    local prompt
    for _, d in ipairs(rak:GetDescendants()) do
        if d:IsA("ProximityPrompt") and d.ActionText == "Reposition furniture" then prompt = d end
    end
    local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
    if not prompt or not hum or not fireproximityprompt then return false end
    local tujuan, mulai = rak:GetPivot().Position, os.clock()
    while jalan and (akar().Position - tujuan).Magnitude > prompt.MaxActivationDistance - 1 do
        if os.clock() - mulai > 10 then return false end
        hum:MoveTo(tujuan)
        task.wait(0.2)
    end
    if not jalan then return false end
    hum:MoveTo(akar().Position)
    fireproximityprompt(prompt)
    task.wait(0.6)
    return true
end

local function taruh(rak, target)
    local remote = game:GetService("ReplicatedStorage").Remotes.Furniture
    local id = rak:GetAttribute("FurnitureId")
    local ok, a, b = pcall(remote.InvokeServer, remote, "Place", id, target)
    for _ = 1, 10 do
        task.wait(0.15)
        local m = cariId(id)
        if m and cocok(m, target) then return true end
    end
    return false, tostring(ok) .. " " .. tostring(a) .. " " .. tostring(b)
end

-- ada rak lain di posisi ini?
local function rakDi(pos, kecuali)
    for _, m in ipairs(daftarRak()) do
        local d = m:GetPivot().Position - pos
        if m ~= kecuali and math.abs(d.Y) < ukuran.Y * 0.5
            and math.abs(d.X) < ukuran.X * 0.8 and math.abs(d.Z) < ukuran.Z * 0.8 then
            return true
        end
    end
    return false
end

-- lapis atas butuh rak di bawahnya
local function adaTumpuan(pos)
    for _, m in ipairs(daftarRak()) do
        local d = m:GetPivot().Position - pos
        if d.Y < -ukuran.Y * 0.5 and d.Y > -ukuran.Y * 1.5
            and Vector3.new(d.X, 0, d.Z).Magnitude < math.max(ukuran.X, ukuran.Z) * 0.9 then
            return true
        end
    end
    return false
end

local function dekati(pos)
    local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
    local mulai = os.clock()
    while jalan and hum and akar() and os.clock() - mulai < 6 do
        local d = akar().Position - pos
        if Vector3.new(d.X, 0, d.Z).Magnitude < 8 then break end
        hum:MoveTo(pos)
        task.wait(0.2)
    end
    if hum and akar() then hum:MoveTo(akar().Position) end
end

-- coba langsung, lalu dari dekat tujuan, lalu lewat prompt "Reposition"
local function pasang(rak, target)
    local berhasil, pesan = taruh(rak, target)
    if berhasil or not jalan then return berhasil, pesan end
    dekati(target.Position)
    if not jalan then return false, pesan end
    berhasil, pesan = taruh(rak, target)
    if berhasil or not jalan or not tekanF(rak) then return berhasil, pesan end
    berhasil, pesan = taruh(rak, target)
    if not berhasil then
        local remote = game:GetService("ReplicatedStorage").Remotes.Furniture
        task.spawn(pcall, remote.InvokeServer, remote, "Cancel", rak:GetAttribute("FurnitureId"))
    end
    return berhasil, pesan
end

local function bangun()
    local urutan = {}
    for _, r in ipairs(rencana) do urutan[#urutan + 1] = r end
    table.sort(urutan, function(a, b)
        if a.lapis ~= b.lapis then return a.lapis < b.lapis end
        return URUT[a.bagian] < URUT[b.bagian]
    end)

    -- rak yang sudah pas di posisi hologram dianggap selesai
    local terpakai, selesai = {}, {}
    for _, r in ipairs(urutan) do
        for _, m in ipairs(daftarRak()) do
            if cocok(m, r.cf * relatif) then
                terpakai[m:GetAttribute("FurnitureId")] = true
                selesai[r] = true
            end
        end
    end

    -- yang ditolak dicoba lagi di putaran berikutnya (mungkin tadinya terhalang)
    for putaran = 1, 4 do
        local maju, beruntun, gagalRak = 0, 0, {}
        local tolak, terisi, atas, miring = 0, 0, 0, 0
        for i, r in ipairs(urutan) do
            if not jalan then info("Dihentikan.") return end
            local target = r.cf * relatif
            if not selesai[r] and (r.lapis == 1 or adaTumpuan(target.Position)) then
                local lewati = {}
                for id, n in pairs(gagalRak) do
                    if n >= 2 then lewati[id] = true end
                end
                local rak = akar() and rakSumber(terpakai, lewati, target.Position)
                if not rak then break end
                local id = rak:GetAttribute("FurnitureId")
                lapisAktif = r.lapis
                tampil()
                info(string.format("Putaran %d: %d/%d (lapis %d, %s)", putaran, i, #urutan, r.lapis, r.bagian))

                local berhasil, pesan = pasang(rak, target)
                if not jalan then info("Dihentikan.") return end
                if berhasil then
                    terpakai[id], selesai[r] = true, true
                    maju, beruntun = maju + 1, 0
                else
                    gagalRak[id] = (gagalRak[id] or 0) + 1
                    beruntun, tolak = beruntun + 1, tolak + 1
                    local isi = rakDi(target.Position, rak)
                    local serong = math.abs(math.deg(r.yaw) % 90 - 45) < 44
                    if isi then terisi = terisi + 1 end
                    if r.lapis > 1 then atas = atas + 1 end
                    if serong then miring = miring + 1 end
                    warn(string.format("[DNA] ditolak #%d lapis %d %s yaw=%.0f terisi=%s jawaban=%s",
                        i, r.lapis, r.bagian, math.deg(r.yaw), tostring(isi), tostring(pesan)))
                    if beruntun >= 12 then break end
                end
                task.wait(0.8)
            end
        end

        local sisa = 0
        for _, r in ipairs(urutan) do
            if not selesai[r] then sisa = sisa + 1 end
        end
        if sisa == 0 then info("Selesai, semua terpasang.") return end
        if maju == 0 then
            info(string.format("Berhenti, sisa %d. Ditolak %d: terisi %d, lapis atas %d, serong %d.",
                sisa, tolak, terisi, atas, miring))
            return
        end
    end
    info("4 putaran selesai. Tekan X untuk mengulang sisanya.")
end

local tombolJalan
local function jalankan()
    if jalan then jalan = false return end
    if not rencana or not relatif then info("Pilih rak (P) dan Cari petak (Y) dulu.") return end
    jalan = true
    tombolJalan.Text = "Stop"
    task.spawn(function()
        local ok, err = pcall(bangun)
        jalan = false
        if gui.Parent then tombolJalan.Text = "Jalankan" end
        if not ok then info("Error: " .. tostring(err)) end
    end)
end
tombol("Jalankan", jalankan)
for _, b in ipairs(gui:GetChildren()) do
    if b:IsA("TextButton") and b.Text == "Jalankan" then tombolJalan = b end
end

--== TOMBOL KEYBOARD (untuk mode FPP, kursor terkunci) ==--
local bebas = Instance.new("TextButton") -- Modal = true melepas kunci mouse
bebas.Size, bebas.Text, bebas.BackgroundTransparency = UDim2.new(0, 1, 0, 1), "", 1
bebas.Modal = false
bebas.Parent = gui

local KUNCI = {
    Y = "Cari petak", B = "Bagian", N = "Lapis -", M = "Lapis +", V = "Putar 15°",
    X = "Jalankan", T = "Maju", G = "Mundur", F = "Kiri", H = "Kanan",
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
