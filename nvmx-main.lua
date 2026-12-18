-- T-0R | Auto Plant Cycle
-- N4TH_VERSION = "1.5.51"
--   * v1.5.51: Farmable: Seed>Box OFF bawaan; catatan aksi terakhir ke file T0R_farm_<UserId>.log; kalau terputus < 2 menit setelah mulai, Farmable tidak jalan sendiri lagi
--   * v1.5.50: info versi & catatan update (ketuk versi di header); cek GitHub otomatis tiap 10 menit, tampil "TERSEDIA" kalau ada versi baru
--   * v1.5.49: tab Farmable: auto farm grid + seed 200 ke Donation Box + isi ulang block dari tile isi-ulang; pindah mode farm/tanam bersih
--   * v1.5.48: lanjut otomatis setelah rejoin hanya ditentukan saklar di tab Lain; alasan tampil di status
--   * v1.5.47: simpanan terpisah per akun (2 akun tidak saling menimpa)
--   * v1.5.46: banyak titik drop block & seed, maks 4000 per titik; pindah titik otomatis kalau penuh
--   * v1.5.45: seed 200 saat panen di-drop ke titik seed; START setelah rejoin dicoba terus sampai siap
--   * v1.5.44: tempat tanam penuh & seed masih sisa -> sisa seed di-drop di titik seed (lalu tunggu panen); fase tanam: kalau masih ada blok di titik drop -> break dulu, jangan tanam
-- Dibuat ulang dari nol (hanya bagian penting dari n4th-main.lua v6.7.42-fix71)
--   * Cari data game lewat getgc: World, Inventori, State (posisi), Hud (jangkauan), ItemDB, SetTile
--   * plantScan (port farmerScan): pindai SELURUH world, pilih baris yang sedang dikerjakan / terdekat
--   * Penanam paralel: tile yang masuk jangkauan langsung ditanam SAMBIL berjalan (tombol buatan WorldMenu.isDown)
--   * A* + followPath (port dari n4th-main.lua): pindah segmen / pindah baris otomatis, tidak berhenti
--     hanya karena segmen tempat berdiri sudah penuh; hanya di atas Dirt / Wooden Platform (bisa diatur)
--   * Seed habis -> respawn lewat handler tombol Respawn (tanpa klik menu), lalu lanjut tanam
--   * Fokus seed pilihan (tombol Seed): tanam & panen hanya seed itu. Semua pohon terpanen -> langsung respawn
--   * Blok hasil panen >= DropAt (200) -> jalan ke titik drop (tombol "Set titik drop"), drop, lalu lanjut kerja
--   * v1.4.0: panen selesai -> AMBIL drop hasil panen (blok/seed baru saja, bukan tumpukan lama) sampai blok 200 -> respawn
--             -> jalan ke titik drop -> berdiri di tengah tile + hadap arah yang sama seperti saat ditandai -> drop
--   * v1.5.0: setelah drop -> FASE BREAK: jalan ke posisi break, place + break di grid tile (seperti Auto Farm referensi),
--             blok habis -> isi ulang dari titik drop, ulangi sampai stok di titik drop habis -> lanjut tanam
--   * v1.5.9: AUTO COLLECT ala n4th-main (fix71): collector radius jalan terus di semua fase, gems + seed + block
--             diambil, drop di sekitar titik drop tidak diambil, backoff remote cepat (0.2s .. 1.5s)
--   * v1.5.12: blok penuh (200) saat ambil drop panen -> respawn, drop di titik drop, balik & lanjut ambil sisa drop (ala Auto Route Drop main)
--   * v1.5.13: STOP lalu LANJUT meneruskan tahap terakhir; tombol MULAI DARI AWAL; blok penuh -> respawn dulu baru ke titik drop
--   * v1.5.30: tombol DUMP DIAGNOSA (tab Lain): cek fungsi executor, data game yang terbaca, ketergantungan pada fungsi internal game, setelan berisiko, penghitung cache, log error; error loop utama kini dicatat
--   * v1.5.29: tab baru Wings: pilih wings dari katalog ItemDB (slot back) untuk dipakai di layar sendiri; DETEKSI tabel equip karakter lewat memori, LEPAS mengembalikan wings asli
--   * v1.5.28: DUMP WINGS: isi panel MenuGui (WingsPanel, LegendaryWizard, Gacha, Store) + handler tombolnya (konstanta & upvalue = katalog wings / remote equip), ItemDB dicoba scan ulang bila kosong, daftar remote & Skin diringkas
--   * v1.5.27: DUMP WINGS: hasil dump tampil di jendela layar (bisa dipilih & disalin manual, per halaman), tombol SALIN HALAMAN / SALIN SEMUA, lebih banyak cadangan clipboard, status menyebut fungsi clipboard yang ada
--   * v1.5.26: DUMP WINGS: clipboard dicoba lewat setclipboard/toclipboard/set_clipboard/Clipboard.set (dipotong bila terlalu besar), hasil juga disimpan ke file T0R_wings_dump.txt
--   * v1.5.25: DUMP TAG & TITLE diganti DUMP WINGS: katalog semua wings (ItemDB, kind/slot sekategori, rarity, atribut, remote, GUI, memori), ditandai ada/tidak di backpack
--   * v1.5.24: fix "Mulai dari awal" hanya mendeteksi pohon baru: pencari data pohon disamakan dengan n4th-main (struktur tileChanged + validasi bentuk tabel), tabel usang dicari ulang otomatis
--   * v1.5.23: rebrand T-0R + UI baru (5 tab: Utama, Titik, Break, Title, Lain), lebih ringan & rapi
--   * v1.5.22: tombol minimize (- / +) untuk membuka/menutup isi UI
--   * v1.5.21: pemilih title tampilan (Legendary, Dr., dst + ketik sendiri), hanya di layar sendiri
--   * v1.5.20: tag nama dicari di seluruh GameGui (tanpa Camera): cocokkan jumlah huruf GameName + terdekat ke tengah layar
--   * v1.5.19: dump diperluas: struktur Camera, kandidat tag, isi TitleList/BadgeList/TitleState, konteks tabel GC
--   * v1.5.18: tombol DUMP TAG & TITLE (isi tag nama + pencarian title Dr./Legendary di GUI, ReplicatedStorage, memori)
--   * v1.5.17: watermark nama @T-0R (panel + tag di atas karakter), dijaga tiap frame agar tidak balik ke nama asli
--   * v1.5.16: watermark nama @T-0R (panel kiri atas + tag di atas karakter)
--   * v1.5.14: titik drop SEED: seed hasil break 200 -> drop di titik seed, lanjut break; selesai break seed diambil lagi untuk tanam
--   * v1.5.31: fase break dipercepat (place 60ms, pukul 110ms, jeda pecah 30ms); semua fitur dump (wings, diagnosa, ekonomi) + jendela hasil + log error dihapus
--   * v1.5.32: state (tahap terakhir, titik, grid, setelan) disimpan ke T0R_state.json; setelah disconnect + script dijalankan ulang -> lanjut otomatis dari tahap terakhir
--   * v1.5.33: AUTO RECONNECT dirombak (terlempar dari world / di luar world -> langsung masuk lagi tanpa batas percobaan, script tetap jalan & lanjut dari tahap terakhir) + ANTI AFK / ANTI DISCONNECT
--   * v1.5.34: Auto Reconnect juga membaca layar pilih world (kolom World Name / Enter World) dan mengisinya langsung
--   * v1.5.35: script dijalankan ulang OTOMATIS setelah terlempar / pindah place (queue_on_teleport) + auto rejoin saat layar error disconnect, tanpa executor lagi
--   * v1.5.37: script yang jalan ulang di layar pilih world tidak berhenti di "Data belum lengkap": world terakhir dibaca dari state, langsung masuk, lalu data game dicari ulang & kerja dilanjutkan
--   * v1.5.43: tombol X (header, ketuk dua kali) menutup SELURUH script sampai Roblox ditutup; tab Lain: tombol REFRESH (muat ulang data game) dan HAPUS CACHE (hapus T0R_state.json / T0R_main.lua / T0R_boot.log + reset titik, grid, progres)
--   * v1.5.42: start-up lebih cepat setelah keluar dari world (tunggu GameReady maks 8 dtk kalau state tersimpan punya world, tadinya 30 dtk di layar pilih world); tab Lain menampilkan waktu tiap tahap start-up (tunggu game / UI / data siap)
--   * v1.5.41: tidak ada lagi UI ganda (salinan yang sudah dibersihkan salinan lain berhenti sebelum membuat UI); penjaga jalan ganda diperpanjang jadi 40 dtk; layar pilih world tanpa teks (huruf gambar) dikenali dari kolom ketiknya
--   * v1.5.40: layar pilih world dikenali lebih longgar (teks "World Name" di placeholder kolom ikut dicek); pesan gagal masuk lebih jelas + daftar kolom/tombol yang terlihat di layar saat lobby tidak terbaca
--   * v1.5.39: penjaga jalan ganda (Auto Execute + queue_on_teleport tidak saling menghancurkan); unduhan salinan lokal T0R_main.lua ditunda 20 dtk supaya tidak bersaing dengan start-up
--   * v1.5.38: jalan ulang lebih kuat (coba ulang unduh 6x, cadangan salinan lokal T0R_main.lua, catatan T0R_boot.log tampil di tab Lain)
-- Kontrol: tombol di layar, atau getgenv().N4TH_Plant.Start() / .Stop() / .Config

local G = (getgenv and getgenv()) or _G
local N4TH_VERSION = "1.5.51"
local UPDATE_URL = "https://raw.githubusercontent.com/mathwsst-png/nvm/main/nvmx-main.lua"
-- v1.5.43: ditutup lewat tombol X -> semua jalan ulang (Auto Execute / queue_on_teleport) berhenti di sini
if G.N4TH_Closed then
    warn("[T-0R] script sedang DITUTUP (tombol X). Untuk membuka lagi: tutup & buka ulang Roblox, atau jalankan getgenv().N4TH_Closed = nil lalu execute lagi.")
    return
end
-- v1.5.39: kalau salinan lain baru mulai < 15 dtk lalu dan belum selesai boot (Auto Execute + queue_on_teleport
-- jalan bersamaan), salinan ini dilewati; kalau tidak, yang lama dibersihkan lalu mulai ulang seperti biasa.
do
    local prev = G.N4TH_Plant
    if type(prev) == "table" and not prev.Booted and type(prev.StartedAt) == "number"
        and os.clock() - prev.StartedAt < 40 then
        warn("[T-0R] salinan lain masih memuat; salinan ini dilewati")
        return
    end
end
if G.N4TH_Plant and G.N4TH_Plant.Cleanup then pcall(G.N4TH_Plant.Cleanup) end

local P = {
    Version = N4TH_VERSION,
    StartedAt = os.clock(),
    UpdateStatus = "Siap",
    Running = false,
    Planted = 0,
    Respawns = 0,
    Harvested = 0,
    Phase = "PLANT",
    Got = {},              -- seed yang pernah dipanen (untuk cari blok hasil panen)
    Dropped = 0,
    Collected = 0,         -- jumlah drop hasil panen yang berhasil diambil
    Broken = 0, Placed = 0, -- statistik fase break
    Post = nil,            -- siklus pasca panen: "DROP" -> "BREAK" -> nil
    CollectDone = false,   -- sudah mengambil drop pada siklus panen ini
    DropOffUntil = 0,
    HarvestMark = 0,
    DropPoint = G.N4TH_PlantDrop, -- { x, y, world }: titik drop blok (tahan sampai script dijalankan ulang)
    BreakPoint = G.N4TH_PlantBreak, -- { x, y, world }: posisi break (tahan sampai script dijalankan ulang)
    SeedPoint = G.N4TH_PlantSeed,   -- { x, y, face, world }: titik drop SEED (seed hasil break penuh -> di-drop di sini)
    Grid = G.N4TH_PlantGrid or {},  -- { ["dx,dy"] = true }: tile break relatif dari posisi break
    Status = "Menyiapkan...",
    Config = {
        SeedId = nil,          -- nil = pakai seed pertama yang ada di inventori
        PlantMs = 250,
        HarvestMs = 350,         -- jeda tiap tanam (minimal 140)
        RespawnRetrySec = 60,  -- seed masih kosong setelah respawn: ulangi respawn tiap sekian detik
        AutoStart = false,
        AutoResume = true,     -- script dijalankan ulang setelah disconnect: lanjut otomatis dari tahap terakhir
        AutoReconnect = true,  -- terlempar dari world / di luar world: langsung masuk lagi lalu lanjut
        ReconnectWorld = "",   -- world tujuan reconnect (kosong = world terakhir yang dimasuki)
        AntiAfk = true,        -- cegah kick idle Roblox (Player.Idled + ping berkala)
        GroundFilter = true,   -- true = tanam HANYA di atas tanah pilihan di bawah; false = semua tanah padat
        PlantDirt = true,      -- Dirt (termasuk Grass)
        PlantWood = true,      -- Wooden Platform
        DropAt = 200,          -- blok hasil panen sebanyak ini -> pergi drop (maksimal inventori 200)
        CollectFirst = true,   -- panen selesai: ambil dulu drop hasil panen sebelum respawn
        CollectMaxSec = 180,   -- batas waktu mengambil drop per siklus
        TileCap = 4000,        -- isi maksimal satu titik drop (20 tumpukan x 200)
        SeedDropAt = 200,      -- seed hasil break sebanyak ini -> pergi drop di titik seed
        RespawnBeforeDrop = true, -- blok penuh (200): respawn dulu, baru jalan ke titik drop (lebih cepat)
        RouteDrop = true,      -- blok penuh (200) saat ambil drop panen: respawn -> drop di titik drop -> lanjut ambil sisanya (ala Auto Route Drop main)
        BreakPhase = true,     -- setelah drop: place + break di grid, isi ulang dari titik drop
        PlaceMs = 60,          -- jeda setelah tiap place (fase break, minimal 40)
        BreakMs = 110,         -- jeda tiap pukulan (minimal 90)
        AfterBreakMs = 30,     -- jeda setelah block pecah
        BreakMaxSec = 3600,    -- batas waktu satu fase break
        AutoCollect = true,    -- collector radius jalan terus (port collectTick/remoteTick n4th-main)
        CollectGems = true,    -- gems (id 112) ikut diambil
        CollectRadius = 3,     -- jari-jari collect (tile) di sekitar karakter
        CollectMaxDist = 4,    -- batas keras jarak collect dari karakter (tile); 0 = tanpa batas
    },
}
G.N4TH_Plant = P
G.N4TH_PlantGrid = P.Grid
-- v1.5.46: banyak titik drop, block dan seed terpisah
G.N4TH_BlockPts, G.N4TH_SeedPts = G.N4TH_BlockPts or {}, G.N4TH_SeedPts or {}
P.BlockPts, P.SeedPts = G.N4TH_BlockPts, G.N4TH_SeedPts
local function alive() return G.N4TH_Plant == P end

local floor, abs, min, max = math.floor, math.abs, math.min, math.max
local getgc_ = getgc or get_gc_objects

---------------------------------------------------------------------
-- SERVICES & TUNGGU GAME SIAP
---------------------------------------------------------------------
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer
do
    local t0 = os.clock()
    while not LocalPlayer and os.clock() - t0 < 15 do task.wait(0.1) LocalPlayer = Players.LocalPlayer end
    assert(LocalPlayer, "[T-0R] LocalPlayer belum ada")
end
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui", 15)
assert(PlayerGui, "[T-0R] PlayerGui tidak ketemu")
if not game:IsLoaded() then game.Loaded:Wait() end
do
    -- v1.5.42: di layar pilih world GameReady tidak pernah menyala, jadi menunggu 30 dtk percuma. Kalau state tersimpan
    -- sudah punya world (jalan ulang setelah keluar dari world), tunggu maks 8 dtk; data yang belum lengkap tetap
    -- dicari ulang tiap 2 dtk oleh loop di bagian INIT sampai ketemu.
    local waitCap = 30
    pcall(function()
        if type(isfile) == "function" and type(readfile) == "function" and isfile("T0R_state.json") then
            local d = game:GetService("HttpService"):JSONDecode(readfile("T0R_state.json"))
            if type(d) == "table" and type(d.world) == "string" and d.world ~= "" then waitCap = 8 end
        end
    end)
    local t0 = os.clock()
    while alive() and os.clock() - t0 < waitCap do
        if LocalPlayer:GetAttribute("GameReady") == true and PlayerGui:FindFirstChild("GameGui") then break end
        task.wait(0.25)
    end
    task.wait(0.5)
    P.Tm = { wait = os.clock() - P.StartedAt }
end
-- v1.5.41: salinan ini sudah digantikan/dibersihkan salinan lain selama menunggu -> berhenti, jangan bikin UI kedua
if not alive() then return end

---------------------------------------------------------------------
-- CARI DATA & FUNGSI GAME (getgc)
---------------------------------------------------------------------
local Refs = {}   -- World, Inv, State, Hud, SetTile, Net, Punch, Trees
local ItemDB = {}

local function consts(fn)
    for _, api in ipairs({ (debug and debug.getconstants) or false, getconstants or false }) do
        if type(api) == "function" then
            local ok, v = pcall(api, fn)
            if ok and type(v) == "table" and next(v) ~= nil then return v end
        end
    end
    return {}
end

local function upvalues(fn)
    for _, api in ipairs({ (debug and debug.getupvalues) or false, getupvalues or false }) do
        if type(api) == "function" then
            local ok, v = pcall(api, fn)
            if ok and type(v) == "table" and next(v) ~= nil then return v end
        end
    end
    return {}
end

local function isInventory(v)
    if type(rawget(v, "slots")) ~= "table" or type(rawget(v, "capacity")) ~= "number" then return false end
    if type(v.count) ~= "function" or type(v.remove) ~= "function" or type(v.add) ~= "function"
        or type(v.used) ~= "function" or type(v.select) ~= "function" or type(v.room) ~= "function" then return false end
    for _, slot in pairs(rawget(v, "slots")) do
        if type(slot) ~= "table" or type(slot.id) ~= "number" or type(slot.n) ~= "number" then return false end
    end
    return true
end

local function isWorld(v)
    return type(rawget(v, "fg")) == "table" and type(rawget(v, "bg")) == "table"
        and type(rawget(v, "w")) == "number" and type(rawget(v, "h")) == "number" and rawget(v, "spawn") ~= nil
end

local function isStateHolder(v)
    local fn = rawget(v, "state")
    if type(fn) ~= "function" then return false end
    local ok, s = pcall(fn)
    return ok and type(s) == "table" and type(s.x) == "number" and type(s.y) == "number"
        and s.facing ~= nil and s.vx ~= nil
end

-- ItemDB: key = id angka, value = { name=, hits=/solid=/kind="seed" ... }
local function itemDbSize(v)
    local checked, entries, named, meta, seeds, solids = 0, 0, 0, 0, 0, 0
    for id, item in pairs(v) do
        checked = checked + 1
        if type(id) == "number" and id >= 0 and id % 1 == 0 then
            entries = entries + 1
            if type(item) == "table" and type(rawget(item, "name")) == "string" and rawget(item, "name") ~= "" then
                named = named + 1
                if type(rawget(item, "hits")) == "number" or type(rawget(item, "solid")) == "boolean"
                    or rawget(item, "kind") == "seed" then meta = meta + 1 end
                if rawget(item, "kind") == "seed" then seeds = seeds + 1 end
                if rawget(item, "solid") == true then solids = solids + 1 end
            end
        end
        if checked >= 160 or entries >= 64 then break end
    end
    if entries >= 12 and named / entries >= 0.85 and meta >= 8 and (seeds > 0 or solids >= 4) then
        local n = 0
        for id in pairs(v) do if type(id) == "number" then n = n + 1 end end
        return n
    end
    return 0
end

local function isNet(v)
    for _, k in ipairs({ "call", "on", "worldTag" }) do if type(rawget(v, k)) ~= "function" then return false end end
    local punch = rawget(v, "punch")
    return type(rawget(v, "CALLS")) == "table" and type(rawget(v, "EVENTS")) == "table"
        and type(punch) == "table" and type(rawget(punch, "send")) == "function"
end

-- WorldMenu: modul input game (isDown dibaca untuk tombol kiri / kanan / lompat)
local function isMenu(v)
    return type(rawget(v, "mount")) == "function" and type(rawget(v, "isDown")) == "function"
        and type(rawget(v, "SKINS")) == "table" and type(rawget(v, "KEYS")) == "table"
        and type(rawget(v, "DEFAULT_SKIN")) == "number"
end

local isSetTileFn
function isSetTileFn(fn)
    local a, b, c = false, false, false
    for _, k in pairs(consts(fn)) do
        if k == "tile" or k == "SetTile" then a = true
        elseif k == "placedAt" then b = true
        elseif k == "flips" then c = true end
    end
    return a and b and c
end

-- Fungsi pukul game, mengikuti pengenal dari n4th-main.lua.
local function isPunchFn(fn)
    if type(fn) ~= "function" then return false end
    local c = consts(fn)
    local vend, mark, evt, miss, build, fg, bg = false, false, false, false, false, false, false
    for _, v in pairs(c) do
        if type(v) == "string" then
            local low = v:lower()
            if low:find("vending", 1, true) and (low:find("empty", 1, true) or low:find("first", 1, true)) then vend = true end
            if v == "newCrack" or v == "HarvestProvider" or low:find("crack", 1, true) then mark = true end
            if v == "punchEvent" then evt = true elseif v == "punch_miss" then miss = true
            elseif v == "mayBuild" then build = true elseif v == "fg" then fg = true elseif v == "bg" then bg = true end
        end
    end
    return (vend and mark) or (evt and miss and build and fg and bg)
end

local function scanGame()
    if type(getgc_) ~= "function" then return false, "executor tidak punya getgc()" end
    local ok, objects = pcall(getgc_, true)
    if not ok or type(objects) ~= "table" then ok, objects = pcall(getgc_) end
    if not ok or type(objects) ~= "table" then return false, "getgc gagal" end
    local bestDb, bestN, seen = nil, 0, 0
    for _, v in pairs(objects) do
        seen = seen + 1
        local tv = type(v)
        if tv == "table" then
            if not Refs.World and pcall(isWorld, v) and isWorld(v) then Refs.World = v end
            if not Refs.Inv then local o, y = pcall(isInventory, v) if o and y then Refs.Inv = v end end
            if not Refs.State then
                local o, y = pcall(isStateHolder, v)
                if o and y then Refs.State = rawget(v, "state") end
            end
            if not Refs.Hud then
                local o, y = pcall(function()
                    return type(rawget(v, "punchRange")) == "function" and type(rawget(v, "handPower")) == "function"
                end)
                if o and y then Refs.Hud = v end
            end
            if not Refs.Gems then
                local o, y = pcall(function() return type(rawget(v, "addGems")) == "function" end)
                if o and y then Refs.Gems = v end
            end
            if not Refs.Net then local o, y = pcall(isNet, v) if o and y then Refs.Net = v end end
            if not Refs.Menu then local o, y = pcall(isMenu, v) if o and y then Refs.Menu = v end end
            if not Refs.GMenu then
                local o, y = pcall(function()
                    return type(rawget(v, "openBackpack")) == "function" and type(rawget(v, "ui")) == "table"
                end)
                if o and y then Refs.GMenu = v end -- menu game: enter(nama world) / openPicker (sama dengan n4th-main)
            end
            local o, n = pcall(itemDbSize, v)
            if o and n > bestN then bestDb, bestN = v, n end
        elseif tv == "function" and (not Refs.SetTile or not Refs.Punch) and v ~= isSetTileFn and v ~= isPunchFn then
            if not Refs.Punch and isPunchFn(v) then Refs.Punch = v end
            local own = false
            if isexecutorclosure then
                local o, r = pcall(isexecutorclosure, v)
                own = o and r or false
            end
            if not own and isSetTileFn(v) then Refs.SetTile = v end
        end
        if seen % 2000 == 0 then task.wait() end
    end
    if bestDb then ItemDB = bestDb end
    return Refs.World ~= nil and Refs.Inv ~= nil and Refs.State ~= nil and Refs.Menu ~= nil and bestDb ~= nil
end

-- Data pohon: [y * worldWidth + x] = { p = waktu tanam server }.
-- Dicari lewat struktur kode game (sama dengan n4th-main): World.tileChanged memegang tabel pohon
-- + fungsi simpan pohon; tabel yang dipegang KEDUANYA = tabel pohon. Kalau gagal, cadangan:
-- telusuri upvalue lebih dalam dan validasi bentuk tabel terhadap seed yang benar-benar ada di world.
local Tree = { mode = "idx", key = "p", scanAt = 0 }

function Tree.treeConnFn(c)
    if type(c) == "function" then return c end
    local ok, fn = pcall(function() return c.Function end)
    if ok and type(fn) == "function" then return fn end
    if type(getconnectionfunction) == "function" then
        ok, fn = pcall(getconnectionfunction, c)
        if ok and type(fn) == "function" then return fn end
    end
end

-- Tabel ini cocok jadi data pohon? Kosong = boleh (world tanpa pohon).
function Tree.treeTableOk(t)
    local w = Refs.World
    if type(t) ~= "table" or t == w or getmetatable(t) ~= nil or rawget(t, "fg") ~= nil then return false end
    local n = 0
    for k, v in pairs(t) do
        n = n + 1
        if n > 6 then break end
        if type(k) ~= "number" or type(v) ~= "table" or type(rawget(v, "p")) ~= "number" then return false end
        if w and type(w.w) == "number" and type(w.h) == "number" and (k < 0 or k >= w.w * w.h) then return false end
    end
    return true
end

-- Tabel ini data pohon? Hasil: mode ("idx" / "xy" / "rows"), nama field waktu tanam.
-- Dicek terhadap seed yang ada di world, jadi tabel lain yang kebetulan mirip tidak ikut terpilih.
function Tree.treeShape(t)
    local w = Refs.World
    if type(t) ~= "table" or not w or t == w or rawget(t, "fg") ~= nil then return nil end
    local W, H = w.w, w.h
    if type(W) ~= "number" or type(H) ~= "number" then return nil end
    local okT, st = pcall(function() return workspace:GetServerTimeNow() end)
    if not okT then st = os.time() end
    local function timeKey(e)
        if type(e) == "number" then
            return (abs(e - st) < 86400 * 90) and "#" or nil
        end
        if type(e) ~= "table" then return nil end
        local pv = rawget(e, "p")
        if type(pv) == "number" and abs(pv - st) < 86400 * 90 then return "p" end
        for fk, fv in pairs(e) do
            if type(fv) == "number" and abs(fv - st) < 86400 * 90 then return fk end
        end
        return nil
    end
    local function seedAt(x, y)
        local row = w.fg[y]
        local id = row and row[x]
        local it = id and ItemDB[id]
        return it ~= nil and it.kind == "seed"
    end
    local checked, good, bad, mode, pk = 0, 0, 0, nil, nil
    for k, v in pairs(t) do
        checked = checked + 1
        if checked > 10 then break end
        local x, y, e, m = nil, nil, nil, nil
        if type(k) == "number" and k % 1 == 0 and k >= 0 then
            if type(v) == "table" and k < H and timeKey(v) == nil then
                local kx, ve = next(v)
                if type(kx) == "number" and kx >= 0 and kx < W then x, y, e, m = kx, k, ve, "rows" end
            elseif k < W * H then
                x, y, e, m = k % W, k // W, v, "idx"
            end
        elseif type(k) == "string" then
            local a, b = string.match(k, "^(%d+),(%d+)$")
            if a then x, y, e, m = tonumber(a), tonumber(b), v, "xy" end
        end
        if not x then return nil end
        if mode and mode ~= m then return nil end
        mode = m
        local tk = timeKey(e)
        if tk and seedAt(x, y) then
            good = good + 1
            pk = (tk == "#") and "p" or tk
        else
            bad = bad + 1 -- data lama (pohon sudah dipanen) masih tersimpan: boleh sedikit
        end
    end
    if good == 0 or bad > good then return nil end
    return mode, pk
end

function Tree.findTreesStruct()
    local w = Refs.World
    if not w then return false end
    local roots = {}
    for _, name in ipairs({ "tileChanged", "treeChanged", "setTree" }) do
        local f = rawget(w, name)
        if type(f) == "function" then roots[#roots + 1] = f end
    end
    for _, root in ipairs(roots) do
        local ups = upvalues(root)
        local tset = {}
        for _, u in pairs(ups) do
            if type(u) == "table" and u ~= w then tset[u] = true end
        end
        for _, g in pairs(ups) do
            if type(g) == "function" then
                local gu = upvalues(g)
                local hasW, nT, shared = false, 0, {}
                for _, v in pairs(gu) do
                    if rawequal(v, w) then
                        hasW = true
                    elseif type(v) == "table" then
                        nT = nT + 1
                        if tset[v] then shared[#shared + 1] = v end
                    end
                end
                -- fungsi simpan pohon: upvalue sedikit (World + 2 tabel), satu tabel sama dengan tileChanged
                if hasW and nT <= 3 and #shared == 1 and Tree.treeTableOk(shared[1]) then
                    Refs.Trees, Tree.mode, Tree.key = shared[1], "idx", "p"
                    return true
                end
            end
        end
        -- cadangan: tabel milik tileChanged yang isinya jelas data pohon
        for t in pairs(tset) do
            if next(t) ~= nil and Tree.treeTableOk(t) and Tree.treeShape(t) == "idx" then
                Refs.Trees, Tree.mode, Tree.key = t, "idx", "p"
                return true
            end
        end
    end
    return false
end

-- Telusuri upvalue fungsi game (isi World, handler remote world, RunService) sampai ketemu tabel pohon.
function Tree.findTreesDeep()
    local w = Refs.World
    if not w then return false end
    local queue, seenF, seenT, nF = {}, {}, {}, 0
    local function addFn(fn)
        if type(fn) == "function" and not seenF[fn] then queue[#queue + 1] = fn end
    end
    local function tryTable(t)
        if seenT[t] then return false end
        seenT[t] = true
        local mode, pk = Tree.treeShape(t)
        if mode then
            Refs.Trees, Tree.mode, Tree.key = t, mode, pk
            return true
        end
        return false
    end
    for _, v in pairs(w) do
        if type(v) == "table" then
            if tryTable(v) then return true end
        elseif type(v) == "function" then
            addFn(v)
        end
    end
    if type(getconnections) == "function" then
        local wr = ReplicatedStorage:FindFirstChild("WorldRemotes")
        for _, ev in ipairs(wr and wr:GetChildren() or {}) do
            if ev:IsA("RemoteEvent") then
                local ok, conns = pcall(getconnections, ev.OnClientEvent)
                if ok and type(conns) == "table" then
                    for _, c in pairs(conns) do addFn(Tree.treeConnFn(c)) end
                end
            end
        end
        local RS = game:GetService("RunService")
        for _, name in ipairs({ "RenderStepped", "Heartbeat", "Stepped" }) do
            local okS, sig = pcall(function() return RS[name] end)
            if okS and sig then
                local ok, conns = pcall(getconnections, sig)
                if ok and type(conns) == "table" then
                    for _, c in pairs(conns) do addFn(Tree.treeConnFn(c)) end
                end
            end
        end
    end
    local i = 1
    while i <= #queue and nF < 1500 do
        local fn = queue[i]
        i = i + 1
        if not seenF[fn] then
            seenF[fn] = true
            nF = nF + 1
            for _, u in pairs(upvalues(fn)) do
                if type(u) == "table" then
                    if tryTable(u) then return true end
                elseif type(u) == "function" then
                    addFn(u)
                end
            end
        end
    end
    return false
end

local function findTreeRefs()
    Refs.Trees, Tree.mode, Tree.key = nil, "idx", "p"
    local w = Refs.World
    if not w then return false end
    -- 1) cara utama: struktur World.tileChanged (jalan walau world belum punya pohon)
    local okS, foundS = pcall(Tree.findTreesStruct)
    if okS and foundS == true then return true end
    Refs.Trees, Tree.mode, Tree.key = nil, "idx", "p"
    -- 2) cadangan: telusuri upvalue lebih dalam (butuh world yang sudah ada pohonnya)
    pcall(Tree.findTreesDeep)
    if Refs.Trees then return true end
    -- 3) cadangan terakhir: getgc, tapi divalidasi dengan treeShape (bukan sekadar tabel angka)
    if type(getgc_) == "function" then
        local ok, objects = pcall(getgc_, true)
        if ok and type(objects) == "table" then
            local n = 0
            for _, t in pairs(objects) do
                if type(t) == "table" and t ~= w and rawget(t, "fg") == nil then
                    local mode, pk = Tree.treeShape(t)
                    if mode then Refs.Trees, Tree.mode, Tree.key = t, mode, pk return true end
                end
                n = n + 1
                if n % 4000 == 0 then task.wait() end
            end
        end
    end
    return false
end

local function treeEntry(x, y)
    local w, t = Refs.World, Refs.Trees
    if not w or not t then return nil end
    local e
    if Tree.mode == "xy" then
        e = t[x .. "," .. y]
    elseif Tree.mode == "rows" then
        local r = t[y]
        e = type(r) == "table" and r[x] or nil
    else
        e = t[y * w.w + x]
    end
    if type(e) == "number" then return { p = e } end
    if type(e) ~= "table" then return nil end
    if Tree.key ~= "p" then return { p = rawget(e, Tree.key) } end
    return e
end

---------------------------------------------------------------------
-- DASAR: posisi, tile, inventori
---------------------------------------------------------------------
local function playerState()
    if not Refs.State then return nil end
    local ok, s = pcall(Refs.State)
    if ok and type(s) == "table" and type(s.x) == "number" and type(s.y) == "number" and s.active ~= false then
        return s
    end
end

local function fgIdAt(x, y)
    local w = Refs.World
    local row = w and w.fg[y]
    return (row and row[x]) or 0
end

local function invCount(id)
    if not Refs.Inv then return 0 end
    local ok, n = pcall(function() return Refs.Inv:count(id) end)
    return ok and n or 0
end

local function itemName(id)
    local it = ItemDB[id]
    return type(it) == "table" and it.name or ("Item #" .. tostring(id))
end

-- seed yang dipakai: pilihan manual, atau seed pertama di inventori
local function pickSeed()
    local want = P.Config.SeedId
    if want then return invCount(want) > 0 and want or nil end
    local best
    for _, slot in ipairs(Refs.Inv.slots) do
        if slot.id and (slot.n or 0) > 0 then
            local it = ItemDB[slot.id]
            if type(it) == "table" and it.kind == "seed" and (not best or slot.id < best) then best = slot.id end
        end
    end
    return best
end

-- daftar id seed yang ada di inventori (urut id), untuk tombol pilih seed
function P.seedList()
    local out = {}
    if Refs.Inv then
        for _, slot in ipairs(Refs.Inv.slots) do
            if slot.id and (slot.n or 0) > 0 then
                local it = ItemDB[slot.id]
                if type(it) == "table" and it.kind == "seed" and not table.find(out, slot.id) then out[#out + 1] = slot.id end
            end
        end
    end
    table.sort(out)
    return out
end

local function hudRange(name, def)
    local f = Refs.Hud and Refs.Hud[name]
    if type(f) == "function" then
        local ok, r = pcall(f)
        if ok and type(r) == "number" and r > 0 then return r end
    end
    return def
end

local function reach() return min(hudRange("punchRange", 2.5), hudRange("buildRange", 2.5)) - 0.08 end

local function stateReaches(s, tx, ty, R)
    return abs(tx + 0.5 - s.x) <= R and abs(ty + 0.5 - (s.y - 0.475)) <= R
end

local function solidAt(x, y)
    local w = Refs.World
    if x < 0 or x >= w.w or y >= w.h then return true end
    if y < 0 then return false end
    local id = fgIdAt(x, y)
    if id == 0 then return false end
    local it = ItemDB[id]
    if type(it) ~= "table" then return false end
    if it.combiner then
        local ok, shut = pcall(w.combinerShut, x, y)
        return (not ok) or (shut and true or false)
    end
    if it.vip then
        local ok, may = pcall(w.vipMay, x, y)
        return not (ok and may)
    end
    if it.entrance then
        local sw = w.switches and w.switches[y * w.w + x]
        if it.gate then return not (sw and sw.off == true) end
        if sw and sw.public then return false end
        local ok, may = pcall(function() return w.areas.mayBuild(w.lock, x, y) end)
        return not (ok and may)
    end
    return it.solid == true
end

-- tanah yang boleh dipakai (dikenali dari nama item): Dirt/Grass dan/atau Wooden Platform
local groundCache = {}
local function groundOk(id)
    local key = id .. (P.Config.PlantDirt and "d" or "-") .. (P.Config.PlantWood and "w" or "-")
    local c = groundCache[key]
    if c ~= nil then return c end
    local n = tostring(itemName(id)):lower()
    c = (P.Config.PlantDirt and (n:find("dirt", 1, true) ~= nil or n:find("grass", 1, true) ~= nil))
        or (P.Config.PlantWood and n:find("wooden platform", 1, true) ~= nil) or false
    groundCache[key] = c
    return c
end

-- boleh tanam seed di (x,y)? tile kosong, di bawahnya tanah padat / platform (bukan seed), dan area boleh dibangun
local function plantSpotOk(x, y, seedId)
    local w = Refs.World
    if x < 0 or y < 0 or x >= w.w or y + 1 >= w.h then return false end
    if fgIdAt(x, y) ~= 0 then return false end
    local below = fgIdAt(x, y + 1)
    if below == 0 then return false end
    local it = ItemDB[below]
    if type(it) ~= "table" or it.kind == "seed" then return false end
    if not (solidAt(x, y + 1) or it.platform) then return false end
    if P.Config.GroundFilter and not groundOk(below) then return false end
    local ok, res = pcall(function()
        if w.areas and type(w.areas.canEdit) == "function" and not w.areas.canEdit(x, y) then return false end
        if type(w.builderOk) == "function" and not w.builderOk(x, y, true) then return false end
        local seed = ItemDB[seedId]
        if seed and type(w.needsWay) == "function" and w.needsWay(seed)
            and type(w.wayBlocked) == "function" and w.wayBlocked(x, y) then
            return false
        end
        return true
    end)
    return (not ok) or res
end

-- place tile: fungsi game dulu, cadangan Net.tile / remote SetTile
local function sendSetTile(x, y, id)
    if Refs.SetTile then
        local ok = pcall(Refs.SetTile, "fg", x, y, id, false, false)
        if ok then return true end
    end
    if type(Refs.Net) == "table" and type(Refs.Net.tile) == "table" and type(Refs.Net.tile.send) == "function" then
        local ok = pcall(Refs.Net.tile.send, { layer = 1, x = x, y = y, id = id, flip = false })
        if not ok then return false end
    else
        local wr = ReplicatedStorage:FindFirstChild("WorldRemotes")
        local rem = wr and wr:FindFirstChild("SetTile")
        if not rem then return false end
        rem:FireServer("fg", x, y, id, false)
    end
    local row = Refs.World.fg[y]
    if row then row[x] = id end
    return true
end

local function plantSeed(x, y, id)
    if invCount(id) <= 0 then return false end
    if not sendSetTile(x, y, id) then return false end
    pcall(function() Refs.Inv:remove(id, 1) end)
    P.Planted = P.Planted + 1
    P.Status = ("Tanam %s (%d,%d)"):format(itemName(id), x, y)
    return true
end

---------------------------------------------------------------------
-- RESPAWN: jalankan handler tombol "Respawn" langsung (tanpa buka menu, tanpa klik mouse)
---------------------------------------------------------------------
local function fnHasConst(fn, name, depth)
    if type(fn) ~= "function" then return false end
    for _, c in pairs(consts(fn)) do if c == name then return true end end
    if depth < 2 then
        for _, v in pairs(upvalues(fn)) do
            if type(v) == "function" and fnHasConst(v, name, depth + 1) then return true end
        end
    end
    return false
end

local function connFunction(c)
    if type(c) == "function" then return c end
    local ok, fn = pcall(function() return c.Function end)
    if ok and type(fn) == "function" then return fn end
    if type(getconnectionfunction) == "function" then
        ok, fn = pcall(getconnectionfunction, c)
        if ok and type(fn) == "function" then return fn end
    end
end

local RespawnBtn, RespawnWhy
local function findRespawnButton()
    if RespawnBtn and RespawnBtn.Parent and RespawnBtn:IsDescendantOf(PlayerGui) then return RespawnBtn end
    RespawnBtn = nil
    if type(getconnections) ~= "function" then return nil, "getconnections tidak tersedia" end
    local root = PlayerGui:FindFirstChild("MenuGui")
    if not root then return nil, "MenuGui tidak ketemu" end
    local found = {}
    for _, o in ipairs(root:GetDescendants()) do
        if o:IsA("GuiButton") then
            local okS, sig = pcall(function() return o.Activated end)
            local okC, conns = false, nil
            if okS and sig then okC, conns = pcall(getconnections, sig) end
            if okC and type(conns) == "table" then
                for _, c in ipairs(conns) do
                    local fn = connFunction(c)
                    if fn and fnHasConst(fn, "respawn", 0) then found[#found + 1] = o break end
                end
            end
        end
    end
    if #found == 0 then return nil, "tombol Respawn tidak ketemu lewat isi handler" end
    if #found > 1 then return nil, #found .. " tombol cocok 'respawn' (ambigu), dibatalkan" end
    RespawnBtn = found[1]
    return RespawnBtn
end

local function respawnDirect()
    local btn, why = findRespawnButton()
    if not btn then RespawnWhy = why return false end
    for _, sigName in ipairs({ "Activated", "MouseButton1Click" }) do
        local okS, sig = pcall(function() return btn[sigName] end)
        if okS and sig then
            local okC, conns = pcall(getconnections, sig)
            if okC and type(conns) == "table" then
                local fired = false
                for _, c in ipairs(conns) do
                    if pcall(function() c:Fire() end) then fired = true end
                end
                if fired then return true end
            end
        end
    end
    RespawnWhy = "koneksi tombol Respawn tidak bisa dijalankan"
    return false
end

local function respawn()
    if respawnDirect() then return true end
    -- cadangan: matikan karakter Roblox biasa (kalau game memakainya)
    local ch = LocalPlayer.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if hum then hum.Health = 0 return true end
    return false
end

-- respawn lalu tunggu sampai karakter benar-benar respawn, hidup, dan berdiri
local function respawnAndWait(live)
    local p0 = playerState()
    local x0, y0 = p0 and p0.x, p0 and p0.y
    if not respawn() then return false end
    local t0 = os.clock()
    while live() and os.clock() - t0 < 4 do
        local st = playerState()
        if st and (st.dead or (x0 and (abs(st.x - x0) > 4 or abs(st.y - y0) > 4))) then break end
        task.wait(0.1)
    end
    t0 = os.clock()
    while live() and os.clock() - t0 < 20 do
        local st = playerState()
        if st and not st.dead and st.grounded then break end
        task.wait(0.2)
    end
    task.wait(1)
    return true
end

---------------------------------------------------------------------
-- GERAK: tombol buatan lewat WorldMenu.isDown, lari menyusuri 1 baris
---------------------------------------------------------------------
local Input = { active = false, left = false, right = false, jump = false, down = false }
local OrigIsDown

local function isDownWrapper(saved, key, ...)
    if Input.active then
        if key == "keyLeft" then return Input.left end
        if key == "keyRight" then return Input.right end
        if key == "keyJump" then return Input.jump end
        if key == "keyDown" then return Input.down end
    end
    return OrigIsDown(saved, key, ...)
end

local function hookInput()
    if OrigIsDown then return true end
    local m = Refs.Menu
    if m and type(rawget(m, "isDown")) == "function" then
        OrigIsDown = rawget(m, "isDown")
        m.isDown = isDownWrapper
        return true
    end
    return false
end

local function unhookInput()
    local m = Refs.Menu
    if m and OrigIsDown and rawget(m, "isDown") == isDownWrapper then m.isDown = OrigIsDown end
    OrigIsDown = nil
end

local function releaseInput()
    Input.left, Input.right, Input.jump, Input.down = false, false, false, false
end

-- jalan ke targetX, lepas tombol saat cukup dekat untuk berhenti
local function steerX(s, targetX, tol)
    local dx = targetX - s.x
    local vx = s.vx or 0
    local decel = s.grounded and 48 or 17
    local dir = 0
    if abs(dx) > tol then
        dir = dx > 0 and 1 or -1
        if vx * dir > 0 and (vx * vx) / (2 * decel) >= abs(dx) - tol * 0.5 then dir = 0 end
    end
    Input.left = dir < 0
    Input.right = dir > 0
end

local function hazardAt(x, y)
    local it = ItemDB[fgIdAt(x, y)]
    return type(it) == "table" and (it.deadly or it.hurts or it.laser) and true or false
end

-- tile (x,y) bisa diinjak & dilewati: kosong (bukan block padat / bahaya) dan ada pijakan aman di bawahnya
local function standable(x, y)
    local w = Refs.World
    if x < 0 or x >= w.w or y < 0 or y + 1 >= w.h then return false end
    if solidAt(x, y) or hazardAt(x, y) or hazardAt(x, y + 1) then return false end
    local below = ItemDB[fgIdAt(x, y + 1)]
    return type(below) == "table" and (below.solid == true or below.platform == true)
end

-- Jalan sampai berdiri di tengah tile cx. true kalau sampai.
local function walkTo(cx, y, cond)
    local s0 = playerState()
    if not s0 then return false end
    local limit = 2 + abs(cx - s0.x) * 0.5
    local t0, lastX, lastT = os.clock(), s0.x, os.clock()
    while cond() do
        task.wait()
        local s = playerState()
        if not s or s.dead then return false end
        if s.grounded and floor(s.y - 0.475) ~= y then return false end -- jatuh / naik ke baris lain
        local dx = cx - s.x
        if abs(dx) > 1.2 then
            Input.left, Input.right = dx < 0, dx > 0   -- lari penuh
        else
            steerX(s, cx, 0.1)
        end
        if abs(dx) <= 0.3 and s.grounded and abs(s.vx or 0) < 2 then
            Input.left, Input.right = false, false
            return true
        end
        if os.clock() - lastT > 1.2 then                -- macet (tersangkut block)
            if abs(s.x - lastX) < 0.2 then return false end
            lastX, lastT = s.x, os.clock()
        end
        if os.clock() - t0 > limit then return false end
    end
    return false
end

local function live() return alive() and P.Running and not P.Reconnecting end

---------------------------------------------------------------------
-- PATHFINDING A* + GERAK ANTAR-TILE
-- Port dari n4th-main.lua: astar() + followPath() + execWalk/Fall/Jump/Gap/Stair
-- (tanpa block pijakan: hanya jalan, jatuh, lompat, lompati lubang, tangga lahan)
---------------------------------------------------------------------
local BadEdge = {}        -- [kunci langkah] = waktu habis (langkah yang gagal dihindari sementara)
local MoveCond = live     -- syarat gerak: false -> A* dan followPath berhenti
local Reach = nil         -- cache area yang bisa dijangkau dari posisi sekarang
local MAX_EXPAND = 8000

local function moveOk() return MoveCond() end

local function platformAt(x, y)
    local it = ItemDB[fgIdAt(x, y)]
    return type(it) == "table" and it.platform and true or false
end

local function openAt(x, y)
    return not solidAt(x, y) and not hazardAt(x, y)
end

-- ada pijakan aman di bawah tile ini?
local function realSupport(x, y)
    if hazardAt(x, y + 1) then return false end
    return solidAt(x, y + 1) or platformAt(x, y + 1)
end

-- tile tempat karakter berdiri (utamakan tile yang punya pijakan)
local function startNode(s)
    local ny = floor(s.y - 0.475)
    local nx = floor(s.x)
    if realSupport(nx, ny) then return nx, ny end
    local a, b = floor(s.x - 0.3), floor(s.x + 0.3 - 0.0001)
    for _, c in ipairs({ a, b }) do
        if c ~= nx and realSupport(c, ny) then return c, ny end
    end
    return nx, ny
end

local function heapPush(hf, hi, n, f, i)
    n = n + 1
    local k = n
    while k > 1 do
        local p = floor(k / 2)
        if hf[p] <= f then break end
        hf[k], hi[k] = hf[p], hi[p]
        k = p
    end
    hf[k], hi[k] = f, i
    return n
end

local function heapPop(hf, hi, n)
    local top = hi[1]
    local lf, li = hf[n], hi[n]
    hf[n], hi[n] = nil, nil
    n = n - 1
    if n > 0 then
        local k = 1
        while true do
            local c = k * 2
            if c > n then break end
            if c < n and hf[c + 1] < hf[c] then c = c + 1 end
            if lf <= hf[c] then break end
            hf[k], hi[k] = hf[c], hi[c]
            k = c
        end
        hf[k], hi[k] = lf, li
    end
    return top, n
end

local function reachOffsets(R)
    return floor(R), math.ceil(-R + 0.025), floor(R + 0.025)
end

-- Cari jalan termurah ke tile yang masuk "goals" (set indeks y*W+x).
-- Hasil: path | nil, exhausted (seluruh area sudah diperiksa, tidak ada jalan), closed
local function astar(sx, sy, goals, gx, gy, R)
    local w = Refs.World
    if not w then return nil, false, {} end
    local W, H = w.w, w.h
    local grid, worldName = w.fg, w.name
    local WH = W * H
    local dxm, dyLo, dyHi = reachOffsets(R)
    local oC, sC = {}, {}

    local function open(x, y)
        if x < 0 or x >= W or y >= H then return false end
        if y < 0 then return true end
        local i = y * W + x
        local v = oC[i]
        if v == nil then
            v = openAt(x, y)
            oC[i] = v
        end
        return v
    end

    local function sup(x, y)
        if x < 0 or x >= W or y < 0 or y >= H then return false end
        local i = y * W + x
        local v = sC[i]
        if v == nil then
            v = realSupport(x, y)
            sC[i] = v
        end
        return v
    end

    local function h(x, y)
        local dx = abs(gx - x) - R
        local dyRaw = gy - y
        local dy = abs(dyRaw) - R
        local vw = (dyRaw < 0) and 1.5 or 0.5
        return (dx > 0 and dx or 0) + vw * (dy > 0 and dy or 0)
    end

    local function isGoal(nx, ny)
        for ty = ny + dyLo, ny + dyHi do
            if ty >= 0 and ty < H then
                local base = ty * W
                for tx = nx - dxm, nx + dxm do
                    if tx >= 0 and tx < W and goals[base + tx] and not (tx == nx and ty == ny + 1) then
                        return true
                    end
                end
            end
        end
        return false
    end

    local ex, ey, ek, ec = {}, {}, {}, {}
    local n = 0
    local function add(x, y, kind, cost)
        n = n + 1
        ex[n], ey[n], ek[n], ec[n] = x, y, kind, cost
    end

    local function expand(x, y)
        n = 0
        for s = -1, 1, 2 do
            local ax = x + s
            if open(ax, y) then
                if sup(ax, y) then
                    add(ax, y, "walk", 1)
                else
                    -- jatuh sampai ketemu pijakan
                    local fy = y + 1
                    while fy < H and fy - y <= 40 and open(ax, fy) and not sup(ax, fy) do
                        fy = fy + 1
                    end
                    if fy < H and open(ax, fy) and sup(ax, fy) then
                        add(ax, fy, "fall", 1 + 0.5 * (fy - y))
                    end
                    -- lompati lubang 1-2 tile
                    if open(x, y - 1) and open(x, y - 2) then
                        for dist = 2, 3 do
                            local mx = x + (dist - 1) * s
                            if not (open(mx, y) and open(mx, y - 1) and open(mx, y - 2)) then break end
                            if dist == 3 and sup(mx, y) then break end
                            local bx = x + dist * s
                            if open(bx, y - 1) and open(bx, y - 2) then
                                for k = 0, 2 do
                                    if not open(bx, y + k) then break end
                                    if sup(bx, y + k) then
                                        add(bx, y + k, "gap", dist + 0.5 + 0.5 * k)
                                        break
                                    end
                                end
                            end
                        end
                    end
                end
            end
            -- lompat naik 1-3 tile (atas kepala harus kosong)
            for dy = 1, 3 do
                if not open(x, y - dy) then break end
                if open(x, y - dy - 1) and open(ax, y - dy) and sup(ax, y - dy) and open(ax, y - dy - 1) then
                    add(ax, y - dy, "jump", 1 + 1.5 * dy)
                end
            end
            -- tangga lahan: naik 1-2 tile ke lorong setinggi 1 tile
            for dy = 1, 2 do
                if open(x, y - 1) and (dy == 1 or open(x, y - 2)) and open(ax, y - dy) and sup(ax, y - dy)
                    and not (open(x, y - dy - 1) and open(ax, y - dy - 1)) then
                    add(ax, y - dy, "stair", 3 + 1.5 * dy)
                end
            end
        end
        return n
    end

    local startI = sy * W + sx
    local g, came, kind, closed = { [startI] = 0 }, {}, {}, {}
    local hf, hi, hn = {}, {}, 0
    hn = heapPush(hf, hi, hn, h(sx, sy), startI)
    local expanded, popped = 0, 0
    local now = os.clock()
    local nextSlice = now + 0.001

    while hn > 0 do
        popped = popped + 1
        if popped % 8 == 0 and os.clock() >= nextSlice then
            task.wait()
            if not moveOk() or Refs.World ~= w or w.fg ~= grid or w.name ~= worldName then
                return nil, false, closed
            end
            nextSlice = os.clock() + 0.001
        end
        local cur
        cur, hn = heapPop(hf, hi, hn)
        if not closed[cur] then
            closed[cur] = true
            local cx, cy = cur % W, floor(cur / W)
            if isGoal(cx, cy) then
                local path = {}
                local i = cur
                while i ~= startI do
                    local p = came[i]
                    path[#path + 1] = {
                        fx = p % W, fy = floor(p / W), x = i % W, y = floor(i / W),
                        kind = kind[i], key = p * WH + i,
                    }
                    i = p
                end
                for left = 1, floor(#path / 2) do
                    local right = #path - left + 1
                    path[left], path[right] = path[right], path[left]
                end
                return path, false, closed
            end
            expanded = expanded + 1
            if expanded > MAX_EXPAND then return nil, false, closed end
            local gc = g[cur]
            local cnt = expand(cx, cy)
            for k = 1, cnt do
                local ni = ey[k] * W + ex[k]
                if not closed[ni] then
                    local bad = BadEdge[cur * WH + ni]
                    if not (bad and bad > now) then
                        local ng = gc + ec[k]
                        local old = g[ni]
                        if old == nil or ng < old then
                            g[ni], came[ni], kind[ni] = ng, cur, ek[k]
                            hn = heapPush(hf, hi, hn, ng + h(ex[k], ey[k]), ni)
                        end
                    end
                end
            end
        end
    end
    return nil, true, closed -- tidak ada jalan sama sekali
end

-- tile (x,y) berdekatan dengan area yang bisa dijangkau?
local function reachNear(set, x, y, W)
    for dy = -1, 1 do
        local ty = y + dy
        if ty >= 0 then
            for dx = -1, 1 do
                local tx = x + dx
                if tx >= 0 and tx < W and set[ty * W + tx] then return true end
            end
        end
    end
    return false
end

-- daftar area terjangkau (hanya kalau startI ada di dalamnya, umur < 30 dtk)
local function reachFilter(startI)
    local c = Reach
    if c and c.world == Refs.World and os.clock() - c.at < 30 and c.set[startI] then return c.set end
    return nil
end

-- ---------- gerak ----------
local function frame()
    task.wait()
    return moveOk()
end

-- jalan sampai berdiri di tengah tile tujuan
local function execWalk(tx, ty, tolerance)
    tolerance = tolerance or 0.2
    local cx = tx + 0.5
    local s0 = playerState()
    if not s0 then return false end
    local limit = 1.5 + abs(cx - s0.x) * 0.35
    local t0 = os.clock()
    while frame() do
        local s = playerState()
        if not s or s.dead then return false end
        local nx, ny = floor(s.x), floor(s.y - 0.475)
        if s.grounded and ny ~= ty then return false end
        steerX(s, cx, min(0.1, tolerance * 0.5))
        if nx == tx and abs(s.x - cx) <= tolerance and s.grounded and abs(s.vx or 0) < 2 then
            Input.left, Input.right = false, false
            return true
        end
        if os.clock() - t0 > limit then return false end
    end
    return false
end

-- jalan ke pinggir lalu jatuh ke tile tujuan
local function execFall(e)
    local cx = e.x + 0.5
    local limit = 1.5 + 0.3 * (e.y - e.fy)
    local t0 = os.clock()
    while frame() do
        local s = playerState()
        if not s or s.dead then return false end
        steerX(s, cx, 0.1)
        if s.grounded then
            local nx, ny = floor(s.x), floor(s.y - 0.475)
            if ny == e.y then
                if nx == e.x and abs(s.x - cx) <= 0.25 then return true end
            elseif ny ~= e.fy then
                return false
            end
        end
        if os.clock() - t0 > limit then return false end
    end
    return false
end

-- lompat naik ke tile sebelah
local function execJump(e)
    if not execWalk(e.fx, e.fy) then return false end
    local dy = e.fy - e.y
    local top = e.y + 1
    local releaseY = top - ((dy == 1) and 0 or 0.4)
    local cx = e.x + 0.5
    releaseInput()
    if not frame() then return false end
    Input.jump = true
    local t0 = os.clock()
    local airborne = false
    while frame() do
        local s = playerState()
        if not s or s.dead then return false end
        if not s.grounded then airborne = true end
        if Input.jump and (s.y <= releaseY or (airborne and (s.vy or 0) >= 0)) then
            Input.jump = false
        end
        if s.y <= top + 0.25 then
            steerX(s, cx, 0.1)
        else
            steerX(s, e.fx + 0.5, 0.15)
        end
        if airborne and s.grounded then
            local nx, ny = floor(s.x), floor(s.y - 0.475)
            if ny == e.y then
                if nx == e.x and abs(s.x - cx) <= 0.25 then
                    Input.jump = false
                    return true
                end
            else
                return false
            end
        end
        if not airborne and os.clock() - t0 > 0.35 then return false end
        if os.clock() - t0 > 1.8 then return false end
    end
    return false
end

-- lompati lubang: ancang-ancang, lompat di ujung, rem di udara
local function execGap(e)
    if not execWalk(e.fx, e.fy) then return false end
    local s0 = playerState()
    if not s0 then return false end
    local dir = (e.x > e.fx) and 1 or -1
    local takeoff = e.fx + 0.5 + dir * 0.6
    local startY = s0.y
    local cx = e.x + 0.5
    releaseInput()
    local t0 = os.clock()
    local jumped, airborne, jumpAt = false, false, 0
    while frame() do
        local s = playerState()
        if not s or s.dead then return false end
        if not jumped then
            Input.left, Input.right = dir < 0, dir > 0
            if (s.x - takeoff) * dir >= 0 or not s.grounded then
                jumped, jumpAt = true, os.clock()
                Input.jump = s.grounded
            end
        else
            if not s.grounded then airborne = true end
            if Input.jump and (s.y <= startY - 1 or (airborne and (s.vy or 0) >= 0)) then
                Input.jump = false
            end
            steerX(s, cx, 0.1)
            if airborne and s.grounded then
                local nx, ny = floor(s.x), floor(s.y - 0.475)
                if ny == e.y then
                    if nx == e.x and abs(s.x - cx) <= 0.25 then return true end
                else
                    return false
                end
            end
            if not airborne and os.clock() - jumpAt > 0.35 then return false end
        end
        if os.clock() - t0 > 2.2 then return false end
    end
    return false
end

-- tangga lahan: naik 1-2 tile ke lorong setinggi 1 tile (3 cara dicoba)
local function execStair(e)
    if not execWalk(e.fx, e.fy) then return false end
    local dir = (e.x > e.fx) and 1 or -1
    local top = e.y + 1
    local hug = e.fx + 0.5 + dir * 0.17
    for try = 1, 3 do
        local t0 = os.clock()
        while frame() do
            local s = playerState()
            if not s or s.dead then return false end
            steerX(s, hug, 0.03)
            if abs(s.x - hug) <= 0.06 and abs(s.vx or 0) < 1 then break end
            if os.clock() - t0 > 0.8 then break end
        end
        releaseInput()
        if not frame() then return false end
        local s0 = playerState()
        if not s0 then return false end
        local y0 = s0.y
        Input.jump = true
        t0 = os.clock()
        local airborne, landed = false, nil
        while frame() do
            local s = playerState()
            if not s or s.dead then return false end
            if not s.grounded then airborne = true end
            if Input.jump and (s.y <= top - 0.1 or (airborne and (s.vy or 0) >= 0)) then
                Input.jump = false
            end
            local press = (try == 1 and s.y <= top + 0.02) or (try == 2 and s.y <= y0 - 0.15) or (try == 3 and s.y <= top + 0.25)
            if airborne and press then
                Input.right, Input.left = dir > 0, dir < 0
            else
                steerX(s, hug, 0.03)
            end
            if airborne and s.grounded then
                landed = floor(s.y - 0.475)
                break
            end
            if not airborne and os.clock() - t0 > 0.35 then break end
            if os.clock() - t0 > 1.8 then break end
        end
        releaseInput()
        if landed == e.y then
            return execWalk(e.x, e.y)
        end
        if landed ~= nil and landed ~= e.fy then return false end
        if not execWalk(e.fx, e.fy) then return false end
    end
    return false
end

-- jalankan seluruh path hasil A*; false kalau ada langkah yang gagal
local function followPath(path)
    local i = 1
    while i <= #path do
        if not moveOk() then return false end
        local e = path[i]
        local last, ok = i, false
        if e.kind == "walk" then
            -- langkah searah digabung jadi satu gerakan
            local dir = e.x - e.fx
            while path[last + 1] and path[last + 1].kind == "walk" and (path[last + 1].x - path[last + 1].fx) == dir do
                last = last + 1
            end
            P.Status = ("Jalan ke (%d,%d)"):format(path[last].x, path[last].y)
            ok = execWalk(path[last].x, path[last].y)
        elseif e.kind == "fall" then
            P.Status = ("Turun ke (%d,%d)"):format(e.x, e.y)
            ok = execFall(e)
        elseif e.kind == "jump" then
            P.Status = ("Lompat ke (%d,%d)"):format(e.x, e.y)
            ok = execJump(e)
        elseif e.kind == "gap" then
            P.Status = ("Lompati lubang ke (%d,%d)"):format(e.x, e.y)
            ok = execGap(e)
        elseif e.kind == "stair" then
            P.Status = ("Naik tangga ke (%d,%d)"):format(e.x, e.y)
            ok = execStair(e)
        end
        releaseInput()
        if not ok then
            BadEdge[e.key] = os.clock() + ((e.kind == "stair") and 5 or 20)
            return false
        end
        i = last + 1
    end
    return true
end

-- Pindah ke tile (tx,ty) lewat A*. true = sampai (atau sudah cukup dekat).
local function travelTo(tx, ty)
    local cur = playerState()
    if not cur or cur.dead then return false end
    local w = Refs.World
    local W = w.w
    local cx, cy = startNode(cur)
    local goal = { [ty * W + tx] = true }
    local path, exhausted, closed = astar(cx, cy, goal, tx, ty, 0.5)
    if not path and moveOk() then
        path, exhausted, closed = astar(cx, cy, goal, tx, ty, 1.2)
    end
    if not path then
        -- seluruh area sudah diperiksa dan tidak ada jalan: ingat area ini supaya
        -- tile di seberang jurang / di pulau lain tidak dicari berulang-ulang
        if exhausted then Reach = { set = closed, at = os.clock(), world = w } end
        return false
    end
    if #path == 0 then return execWalk(cx, cy, 0.3) end
    return followPath(path)
end

---------------------------------------------------------------------
-- AUTO PLANT
---------------------------------------------------------------------
local lastRespawn, emptyDone = 0, false
local Skip = {}    -- [y*W+x] = waktu habis (tile yang dilewati sementara)
local Tries = {}   -- [y*W+x] = berapa kali lewat tanpa berhasil ditanam
local Row = { y = nil }   -- baris yang sedang dikerjakan (dikunci sampai selesai)

-- Port farmerScan(): pindai SELURUH world mencari tile kosong yang punya pijakan.
-- Pilih baris yang sedang dikerjakan dulu, kalau tidak ada: baris terdekat dengan karakter.
-- Hasil: y baris, daftar tile (urut kiri -> kanan), jumlah baris kandidat. nil = tidak ada.
local function plantScan(px, py, startI, seedId)
    local w = Refs.World
    local W, H = w.w, w.h
    local now = os.clock()
    local filter = reachFilter(startI)
    local rows, scanned = {}, 0
    for y = 0, H - 2 do
        local frow, below = w.fg[y], w.fg[y + 1]
        if below then
            for x = 0, W - 1 do
                local id = frow and frow[x] or 0
                if id == 0 then
                    local b = below[x] or 0
                    if b ~= 0 then
                        local idx = y * W + x
                        local sk = Skip[idx]
                        if (not sk or sk < now)
                            and (not P.Config.GroundFilter or groundOk(b))
                            and (not filter or reachNear(filter, x, y, W)) then
                            local r = rows[y]
                            if not r then r = {} rows[y] = r end
                            r[#r + 1] = { x = x, y = y, idx = idx }
                        end
                    end
                end
            end
        end
        scanned = scanned + W
        if scanned >= 6000 then
            scanned = 0
            task.wait()
            if not live() then return nil end
        end
    end
    local order = {}
    for y in pairs(rows) do order[#order + 1] = y end
    local lock = Row.y
    local function rowKey(y) return (y == lock) and -1 or abs(y - py) end
    table.sort(order, function(a, b)
        local ka, kb = rowKey(a), rowKey(b)
        if ka ~= kb then return ka < kb end
        return a < b
    end)
    for _, y in ipairs(order) do
        local list = rows[y]
        table.sort(list, function(a, b) return a.x < b.x end)
        local ok = {}
        for _, t in ipairs(list) do
            if plantSpotOk(t.x, t.y, seedId) then
                ok[#ok + 1] = t
            else
                Skip[t.idx] = now + 120
            end
        end
        if #ok > 0 then
            Row.y = y
            return y, ok, #order
        end
    end
    Row.y = nil
    return nil
end

-- Satu putaran tanam: scan world -> pilih baris -> tanam sambil jalan (A* antar segmen / antar baris).
local function plantStep(s, id)
    local w = Refs.World
    local W = w.w
    local px, py = floor(s.x), floor(s.y - 0.475)
    local sx0, sy0 = startNode(s)
    P.Status = "Mencari tempat tanam di seluruh world..."
    local rowY, list, rowsLeft = plantScan(px, py, sy0 * W + sx0, id)
    if not live() then return end
    if not rowY then
        P.Status = "Tidak ada tempat tanam yang terjangkau di world"
        task.wait(1)
        return "full" -- v1.5.44: step() menyimpan sisa seed di titik seed
    end
    if not hookInput() then
        P.Status = "WorldMenu.isDown tidak ketemu: tidak bisa berjalan"
        task.wait(1)
        return
    end

    -- urutan kunjungan: dari ujung terdekat menuju ujung satunya
    local order = list
    if #list > 1 and abs(px - list[#list].x) < abs(px - list[1].x) then
        order = {}
        for i = #list, 1, -1 do order[#order + 1] = list[i] end
    end

    -- penanam berjalan paralel dengan gerakan: tiap tile yang masuk jangkauan langsung ditanam
    local R = reach()
    local per = max(P.Config.PlantMs, 140) / 1000
    local active, done = true, {}
    task.spawn(function()
        while active and live() do
            local cur = playerState()
            if cur and not cur.dead then
                local sid = pickSeed()
                local bt, bd
                if sid then
                    for _, t in ipairs(list) do
                        if not done[t.idx] and stateReaches(cur, t.x, t.y, R) and fgIdAt(t.x, t.y) == 0 then
                            local d = abs(t.x + 0.5 - cur.x)
                            if not bd or d < bd then bt, bd = t, d end
                        end
                    end
                end
                if bt then
                    done[bt.idx] = true
                    plantSeed(bt.x, bt.y, sid)
                    task.wait(per)
                else
                    task.wait()
                end
            else
                task.wait(0.05)
            end
        end
    end)

    local function cond() return live() and pickSeed() ~= nil end
    local function pendingInReach(cur)
        local n = 0
        for _, t in ipairs(list) do
            if not done[t.idx] and fgIdAt(t.x, t.y) == 0 and stateReaches(cur, t.x, t.y, R) then n = n + 1 end
        end
        return n
    end

    P.Status = ("Tanam baris y %d: %d tempat (x %d..%d)"):format(rowY, #list, list[1].x, list[#list].x)
    MoveCond = cond
    Input.active = true
    local fails = 0
    for _, t in ipairs(order) do
        if not cond() then break end
        if not done[t.idx] and fgIdAt(t.x, t.y) == 0 then
            local cur = playerState()
            if not cur or cur.dead then break end
            if stateReaches(cur, t.x, t.y, R) then
                -- sudah terjangkau: biarkan penanam menyelesaikan, jangan lari meninggalkannya
                local lim = per * (pendingInReach(cur) + 1) + 0.3
                local t0 = os.clock()
                while cond() and not done[t.idx] and fgIdAt(t.x, t.y) == 0 and os.clock() - t0 < lim do
                    task.wait()
                end
            else
                -- di luar jangkauan (segmen lain / beda ketinggian): cari jalan A* ke sana
                P.Status = ("Pindah ke segmen berikutnya (%d,%d) baris y %d"):format(t.x, t.y, rowY)
                if not travelTo(t.x, t.y) then
                    Skip[t.idx] = os.clock() + 60
                    fails = fails + 1
                    if fails >= 3 then break end
                end
            end
        end
    end
    MoveCond = live
    releaseInput()
    Input.active = false
    task.wait(per + 0.1) -- tile terakhir sempat ditanam
    active = false

    -- hitung hasil: tile yang tetap kosong ditandai, setelah 4 kali gagal dilewati 60 detik
    local planted, hasSeed = 0, pickSeed() ~= nil
    for _, t in ipairs(list) do
        if fgIdAt(t.x, t.y) ~= 0 then
            Tries[t.idx] = nil
            planted = planted + 1
        elseif hasSeed then
            local n = (Tries[t.idx] or 0) + 1
            if n >= 4 then
                Skip[t.idx] = os.clock() + 60
                Tries[t.idx] = nil
            else
                Tries[t.idx] = n
            end
        end
    end
    if planted == 0 then task.wait(0.5) end
end

---------------------------------------------------------------------
-- BLOK HASIL PANEN PENUH -> DROP KE TITIK DROP
-- Blok hasil panen = id seed - 1 (sama dengan referensi). Inventori maksimal 200 per item,
-- jadi begitu blok >= DropAt, karakter jalan (A*) ke titik drop yang ditandai, drop, lalu lanjut kerja.
---------------------------------------------------------------------
local function blockOfSeed(seed)
    if not seed then return nil end
    local b = seed - 1
    local it = ItemDB[b]
    if type(it) == "table" and it.kind ~= "seed" and (it.seedId == nil or it.seedId == seed) then return b end
    return nil
end

function P.Pts(list)
    local out = {}
    for _, p in ipairs(list) do
        if Refs.World and p.world == Refs.World.name then out[#out + 1] = p end
    end
    return out
end

local function dropPointOk()
    P.DropPoint = P.Pts(P.BlockPts)[1]
    return P.DropPoint ~= nil
end

-- blok yang sudah >= DropAt. Seed fokus dipilih -> hanya blok seed itu;
-- Auto (semua seed) -> blok dari seed yang pernah dipanen.
local function dropList(limitArg)
    local ids = {}
    local focus = P.Config.SeedId
    if focus then
        ids[focus] = true
    else
        for sid in pairs(P.Got) do ids[sid] = true end
    end
    local out, seen = {}, {}
    local limit = limitArg or P.Config.DropAt or 190
    for sid in pairs(ids) do
        local b = blockOfSeed(sid)
        if b and not seen[b] then
            seen[b] = true
            local n = invCount(b)
            if n >= limit then out[#out + 1] = { id = b, n = n } end
        end
    end
    return out
end

local dropCheckAt, dropCached = 0, false
local function dropDue()
    local now = os.clock()
    if now - dropCheckAt < 0.3 then return dropCached end
    dropCheckAt = now
    dropCached = dropPointOk() and now >= (P.DropOffUntil or 0) and #dropList() > 0
    return dropCached
end

-- drop pakai fungsi drop game (item jatuh di depan karakter)
local function dropItems(id, n, cond, noFlip)
    local f = Refs.Hud and rawget(Refs.Hud, "onDrop")
    if type(f) ~= "function" then return 0, "fungsi drop game tidak ketemu" end
    local left, flipped = n, false
    while left > 0 and cond() do
        local before = invCount(id)
        local amount = min(left, 200, before)
        if amount <= 0 then return n - left, nil end
        local ok, err = pcall(f, id, amount)
        if not ok then return n - left, tostring(err) end
        task.wait(0.7) -- game menolak drop yang terlalu cepat
        local got = before - invCount(id)
        if got > 0 then
            left = left - got
        elseif not flipped and not noFlip then
            -- di depan tembok / tidak boleh drop: hadap ke arah lain lalu coba lagi
            flipped = true
            local st = playerState()
            local right = st and (st.facing or 1) < 0
            Input.active = true
            Input.right, Input.left = right, not right
            task.wait(0.06)
            Input.right, Input.left = false, false
            task.wait(0.3)
        else
            return n - left, "tidak bisa drop di posisi ini"
        end
    end
    return n - left, nil
end

-- jalan sampai berdiri di tile (tx,ty): ulangi A* sampai sampai atau waktu habis
local function walkToTile(tx, ty, maxSec, cond)
    local w = Refs.World
    if not w or tx < 0 or ty < 0 or tx >= w.w or ty >= w.h then return false end
    local goal = { [ty * w.w + tx] = true }
    local t0, ok = os.clock(), false
    local alive_ = cond or live
    while alive_() and os.clock() - t0 < (maxSec or 60) do
        local s = playerState()
        if not s or s.dead then
            task.wait(0.3)
        else
            local sx, sy = startNode(s)
            if sx == tx and sy == ty and s.grounded then
                execWalk(tx, ty, 0.3)
                ok = true
                break
            end
            local path = astar(sx, sy, goal, tx, ty, 0.5)
            if not path then break end -- tidak ada jalan
            if #path > 0 then followPath(path) end
            releaseInput()
            task.wait(0.15)
        end
    end
    releaseInput()
    return ok
end

---------------------------------------------------------------------
-- POSISI & ARAH DROP: berdiri di tengah tile titik drop, hadap arah yang sama seperti saat ditandai
---------------------------------------------------------------------
local function facingNow()
    local st = playerState()
    return st and ((st.facing or 1) < 0 and -1 or 1) or 0
end

local function dropCentered(dx, dy)
    local st = playerState()
    return st ~= nil and st.grounded and floor(st.x) == dx and floor(st.y - 0.475) == dy
        and abs(st.x - (dx + 0.5)) <= 0.15
end

local function dropAligned(dx, dy, face)
    return dropCentered(dx, dy) and (face == nil or facingNow() == face)
end

-- face = -1 / 1 (nil = arah bebas). Masuk ke tile dari sisi belakang supaya karakter otomatis
-- menghadap arah tujuan, lalu berhenti di tengah tile.
local function alignDrop(dx, dy, face, cond)
    if dropAligned(dx, dy, face) then return true end
    if not hookInput() then return false end
    local prevCond = MoveCond
    MoveCond = cond
    Input.active = true
    if face and cond() and standable(dx - face, dy) then
        local st = playerState()
        if st and not (floor(st.x) == dx - face and floor(st.y - 0.475) == dy) then
            walkToTile(dx - face, dy, 10, cond)
        end
    end
    if cond() then execWalk(dx, dy, 0.12) end
    if face and cond() and facingNow() ~= face then
        -- cadangan: tekan arah tujuan sebentar
        Input.left, Input.right = face < 0, face > 0
        task.wait(0.05)
        Input.left, Input.right = false, false
        task.wait(0.2)
    end
    releaseInput()
    task.wait(0.15)
    MoveCond = prevCond
    return dropAligned(dx, dy, face)
end

-- Baca & verifikasi titik yang akan ditandai: karakter diam di tanah, tile punya pijakan, lalu posisi
-- (+ arah hadap kalau withFace) diselaraskan dengan fungsi yang SAMA dengan yang dipakai saat dipakai nanti.
-- Hasil: x, y, face   ATAU   nil, alasan
local function readMark(withFace)
    if P.Running then return nil, "Tekan STOP dulu, lalu tandai titiknya" end
    local w = Refs.World
    if not w then return nil, "Data game belum siap" end
    if not hookInput() then return nil, "WorldMenu.isDown tidak tersedia" end
    local st, stable, t0 = nil, 0, os.clock()
    while os.clock() - t0 < 3 do
        st = playerState()
        if not st or st.dead then return nil, "Posisi karakter belum terbaca" end
        if st.grounded and abs(st.vx or 0) < 0.05 and abs(st.vy or 0) < 0.05 then
            stable = stable + 1
            if stable >= 3 then break end
        else
            stable = 0
        end
        task.wait(0.1)
    end
    if stable < 3 then return nil, "Berdiri diam di tanah dulu (jangan lompat / jalan), lalu klik lagi" end
    local face = withFace and ((st.facing or 1) < 0 and -1 or 1) or nil
    local x, y = floor(st.x), floor(st.y - 0.475)
    if not realSupport(x, y) then return nil, ("Tile (%d,%d) tidak punya pijakan; berdiri di tengah block"):format(x, y) end
    if solidAt(x, y) then return nil, "Tile berdiri tertutup block" end -- block di atas kepala boleh (karakter 1 tile)
    P.Status = "Menyelaraskan posisi..."
    local cond = function() return alive() end
    local ok = false
    for _ = 1, 3 do
        ok = alignDrop(x, y, face, cond)
        if ok or not alive() then break end
        task.wait(0.2)
    end
    releaseInput()
    Input.active = false
    if not ok then
        return nil, "Gagal menyelaraskan posisi / arah di tile ini (tengah tile atau hadap tidak tercapai). Coba tile lain"
    end
    return x, y, face
end

function P.AddPoint(list, name)
    local x, y, face = readMark(true)
    if not x then P.Status = tostring(y) return end
    if #list >= 8 then P.Status = "Maksimal 8 titik" return end
    for _, other in ipairs({ P.BlockPts, P.SeedPts }) do
        for _, p in ipairs(P.Pts(other)) do
            if abs((x + face) - (p.x + (p.face or 0))) < 2 and abs(y - p.y) < 2 then
                P.Status = "Terlalu dekat dengan titik lain, geser minimal 2 tile"
                return
            end
        end
    end
    list[#list + 1] = { x = x, y = y, face = face, world = Refs.World.name }
    P.Status = ("Titik %s %d disimpan (%d,%d)%s"):format(name, #list, x, y,
        solidAt(x + face, y) and " | PERINGATAN: tile depan tertutup block" or "")
end

local function markDropPoint() P.AddPoint(P.BlockPts, "block") end
local function markSeedPoint() P.AddPoint(P.SeedPts, "seed") end

local function markBreakPoint()
    local x, y = readMark(false)
    if not x then P.Status = tostring(y) return end
    P.BreakPoint = { x = x, y = y, world = Refs.World.name }
    G.N4TH_PlantBreak = P.BreakPoint
    P.Status = ("Posisi break disimpan (%d,%d)"):format(x, y)
end

---------------------------------------------------------------------
-- AMBIL DROP HASIL PANEN (blok / seed yang BARU jatuh), sebelum respawn
-- Cara B: sebelum panen dimulai, semua drop yang sudah ada di world dicatat (Snap). Yang diambil
-- hanya drop yang TIDAK ada di catatan itu, jadi tumpukan lama tidak ikut diambil. Tambahan
-- pengaman: drop di sekitar titik drop (hasil drop sendiri) tidak pernah diambil.
---------------------------------------------------------------------
local Drops = { list = nil, update = nil }
local DropFail = {}   -- [uid] = waktu boleh dicoba lagi (drop yang ditolak server)
local CSkip, CTry = {}, {}   -- drop yang dilewati sementara / berapa kali dicoba
local Snap = nil      -- { world = nama, uids = { [uid] = true } }

local function isDropList(t)
    if type(t) ~= "table" or t == Refs.World then return false end
    local first = rawget(t, 1)
    if first == nil then return next(t) == nil end
    return type(first) == "table" and rawget(first, "uid") ~= nil and rawget(first, "frame") ~= nil
end

-- fungsi game yang mengurangi / menghapus drop (upvalue World.dropTaken yang memegang daftar drop yang sama)
local function findDropUpdate()
    local w, list = Refs.World, Drops.list
    local wd = w and rawget(w, "dropTaken")
    if type(wd) ~= "function" or not list then return false end
    for _, u in pairs(upvalues(wd)) do
        if type(u) == "function" then
            for _, uu in pairs(upvalues(u)) do
                if rawequal(uu, list) then Drops.update = u return true end
            end
        end
    end
    return false
end

local function findDropList()
    local w = Refs.World
    local dl = w and rawget(w, "dropList")
    if type(dl) == "function" then
        local ok, l = pcall(dl)
        if ok and isDropList(l) then
            if Drops.list ~= l then Drops.update = nil end
            Drops.list = l
            if not Drops.update then findDropUpdate() end
            return true
        end
    end
    if Drops.list then return true end
    local wd = w and rawget(w, "dropTaken")
    if type(wd) == "function" then
        for _, u in pairs(upvalues(wd)) do
            if not Drops.list and isDropList(u) then Drops.list = u
            elseif not Drops.update and type(u) == "function" then Drops.update = u end
        end
    end
    return Drops.list ~= nil
end

-- terapkan hasil ambil drop ke tampilan, sama seperti game (sisa > 0 -> dikurangi; 0 -> dihapus)
local function applyTaken(d, left)
    local list = Drops.list
    if not list or not table.find(list, d) then return end
    if not Drops.update then findDropUpdate() end
    if Drops.update then
        local ok = pcall(Drops.update, d, left)
        if ok then
            if left > 0 then
                d.flown = nil
                if typeof(d.frame) == "Instance" then pcall(function() d.frame.Visible = not d.culled end) end
            end
            return
        end
    end
    d.n = left
    if left > 0 then
        d.flown = nil
        if typeof(d.frame) == "Instance" then pcall(function() d.frame.Visible = not d.culled end) end
    else
        local i = table.find(list, d)
        if i then table.remove(list, i) end
        if typeof(d.frame) == "Instance" then pcall(function() d.frame:Destroy() end) end
    end
end

local function takeDrop(d)
    local w = Refs.World
    local worldTake = w and rawget(w, "takeDrop")
    if type(worldTake) ~= "function" then return false end
    if d.taking or d.pending or d.display or (d.n or 0) <= 0 then return false end
    local isGem = d.id == 112
    if d.armed == false and not isGem then return false end
    local now = os.clock()
    if DropFail[d.uid] and now < DropFail[d.uid] then return false end
    local amount = d.n
    if Refs.Inv and not isGem then
        local okr, room = pcall(function() return Refs.Inv:room(d.id) end)
        if okr and type(room) == "number" then amount = min(amount, room) end
    end
    if amount <= 0 then DropFail[d.uid] = now + 1 return false end
    d.taking = true
    if typeof(d.frame) == "Instance" then pcall(function() d.frame.Visible = false end) end
    local ok, taken = pcall(worldTake, d.uid, amount)
    d.taking = false
    if not (ok and type(taken) == "number" and taken > 0) then
        P.CollectFail = (P.CollectFail or 0) + 1
        P.CollectInfo = ("%s x%s di (%.1f,%.1f) balasan: %s"):format(tostring(itemName(d.id)), tostring(amount),
            tonumber(d.x) or 0, tonumber(d.y) or 0, ok and tostring(taken) or ("error " .. tostring(taken)))
        d.refused = os.clock()
        d.failN = (d.failN or 0) + 1
        DropFail[d.uid] = os.clock() + min(1.5, 0.2 * d.failN) -- mode Remote n4th-main: coba lagi cepat
        d.flown = nil
        if typeof(d.frame) == "Instance" then pcall(function() d.frame.Visible = not d.culled end) end
        return false
    end
    DropFail[d.uid] = nil
    if isGem then
        if Refs.Gems then pcall(function() Refs.Gems.addGems(taken) end) end
    elseif Refs.Inv then
        pcall(function() Refs.Inv:add(d.id, taken) end)
    end
    applyTaken(d, max(0, (d.n or 0) - taken))
    P.Collected = P.Collected + taken
    return true
end

-- catat semua drop yang sudah ada di world (dipanggil sebelum panen dimulai)
local function takeSnap()
    local w = Refs.World
    findDropList()
    local uids = {}
    for _, d in ipairs(Drops.list or {}) do
        if type(d) == "table" and d.uid ~= nil then uids[d.uid] = true end
    end
    Snap = { world = w and w.name, uids = uids, ok = Drops.list ~= nil }
end

-- id block hasil panen dari seed yang dipanen
local function harvestBlocks()
    local ids, seeds = {}, {}
    if P.Config.SeedId then seeds[P.Config.SeedId] = true
    else for sid in pairs(P.Got) do seeds[sid] = true end end
    for sid in pairs(seeds) do
        local b = blockOfSeed(sid)
        if b then ids[b] = true end
    end
    return ids
end

local function isHarvestDrop(d, blocks)
    if d.id == 112 then return P.Config.CollectGems ~= false end -- gems ikut diambil (fix69 n4th-main)
    if blocks[d.id] then return true end
    local it = ItemDB[d.id]
    return type(it) == "table" and it.kind == "seed"
end

-- drop di sekitar titik drop = hasil drop sendiri, tidak pernah diambil
local function inZone(p, d)
    if not p or not Refs.World or p.world ~= Refs.World.name then return false end
    local fx = p.x + 0.5 + (p.face or 0)
    return abs(d.x - fx) <= 3 and d.y >= p.y - 3 and d.y <= p.y + 10
end

-- zona titik drop blok DAN titik drop seed: tidak pernah diambil collector biasa
local function inDropZone(d)
    for _, list in ipairs({ P.BlockPts, P.SeedPts }) do
        for _, p in ipairs(list) do
            if inZone(p, d) then return true end
        end
    end
    return false
end

function P.InSeed(d)
    for _, p in ipairs(P.SeedPts) do
        if inZone(p, d) then return true end
    end
    return false
end

-- titik yang "memiliki" sebuah drop = titik terdekat (supaya titik berdekatan tidak terhitung dobel)
function P.Owner(d)
    local best, dist
    for _, list in ipairs({ P.BlockPts, P.SeedPts }) do
        for _, p in ipairs(list) do
            if inZone(p, d) then
                local v = abs(d.x - (p.x + 0.5 + (p.face or 0))) + abs(d.y - (p.y + 0.5))
                if not dist or v < dist then best, dist = p, v end
            end
        end
    end
    return best
end

-- jumlah item yang sudah ada di satu titik
function P.Stack(p)
    local n = 0
    for _, d in ipairs(Drops.list or {}) do
        if type(d) == "table" and d.id ~= 112 and type(d.x) == "number" and type(d.y) == "number"
            and (d.n or 0) > 0 and P.Owner(d) == p then n = n + d.n end
    end
    return n
end

-- drop yang memenuhi syarat dasar + filter(d). includeUnarmed = ikut hitung drop buangan sendiri
-- yang belum boleh dipungut (aturan game).
local function matchDrops(filter, now, includeUnarmed)
    local out, list = {}, Drops.list
    if not list then return out end
    for _, d in ipairs(list) do
        if type(d) == "table" and type(d.x) == "number" and type(d.y) == "number" and (d.n or 0) > 0
            and d.uid ~= nil and not d.taking and (includeUnarmed or d.armed ~= false or d.id == 112)
            and not (CSkip[d.uid] and now < CSkip[d.uid]) and filter(d) then
            out[#out + 1] = d
        end
    end
    return out
end

-- drop hasil panen BARU: tidak ada di catatan Snap, blok/seed, bukan di sekitar titik drop
local function freshFilter(blocks)
    return function(d)
        return Snap ~= nil and not Snap.uids[d.uid] and isHarvestDrop(d, blocks) and not inDropZone(d)
    end
end

-- tile tempat berdiri supaya badan menyentuh drop (drop yang masih jatuh: cari lantai di bawahnya)
local function dropStandTile(d)
    local w = Refs.World
    local fx, fy = floor(d.x), floor(d.y)
    if standable(fx, fy) then return fx, fy end
    if standable(fx, fy - 1) then return fx, fy - 1 end
    for k = 1, 8 do
        if fy + k < w.h - 1 and standable(fx, fy + k) then return fx, fy + k end
    end
    return nil
end

local function blockFull(blocks)
    for b in pairs(blocks) do
        if invCount(b) >= 200 then return true end
    end
    return false
end

-- Pengambil drop umum. opts: filter(d), full() -> berhenti kalau true, maxSec, label, emptyRounds,
-- waitPending (tunggu drop buangan sendiri jadi bisa dipungut). Hasil: true, alasan  /  false, pesan
local function collectLoop(opts)
    if not findDropList() then return false, "daftar drop game tidak ketemu" end
    if not hookInput() then return false, "WorldMenu.isDown tidak tersedia" end
    local t0, empty, pendingSince, nudged = os.clock(), 0, nil, false
    local maxSec = opts.maxSec or 60
    local label = opts.label or "Ambil drop"
    local result = "waktu habis"
    MoveCond = live
    Input.active = true
    while live() and os.clock() - t0 < maxSec do
        if opts.full and opts.full() then result = "penuh" break end
        local now = os.clock()
        local s = playerState()
        if not s or s.dead then
            task.wait(0.3)
        else
            findDropList()
            local fresh = matchDrops(opts.filter, now, false)
            -- v1.5.45: item yang inventorinya penuh tidak didatangi (dulu: bolak-balik terus)
            if Refs.Inv then
                for i = #fresh, 1, -1 do
                    local id = fresh[i].id
                    if id ~= 112 then
                        local okr, room = pcall(function() return Refs.Inv:room(id) end)
                        if okr and type(room) == "number" and room <= 0 then table.remove(fresh, i) end
                    end
                end
            end
            if #fresh == 0 then
                if opts.waitPending and (not pendingSince or now - pendingSince < 6)
                    and #matchDrops(opts.filter, now, true) > 0 then
                    pendingSince = pendingSince or now
                    if not nudged and now - pendingSince > 1.5 then
                        -- drop buangan sendiri belum aktif: menjauh beberapa tile, lalu loop ini kembali memungutnya
                        nudged = true
                        local pend = matchDrops(opts.filter, now, true)[1]
                        if pend then
                            for _, off in ipairs({ -3, 3, -4, 4 }) do
                                local tx2, ty2 = dropStandTile({ x = floor(pend.x) + off + 0.5, y = pend.y })
                                if tx2 and walkToTile(tx2, ty2, 8) then break end
                            end
                        end
                        pendingSince = os.clock()
                    end
                    task.wait(0.3)
                else
                    empty = empty + 1
                    if empty >= (opts.emptyRounds or 3) then result = "habis" break end
                    task.wait(0.5)
                end
            else
                empty, pendingSince = 0, nil
                local cy = s.y - 0.475
                table.sort(fresh, function(a, b)
                    return abs(a.x - s.x) + abs(a.y - cy) < abs(b.x - s.x) + abs(b.y - cy)
                end)
                -- 1) yang sudah dekat: ambil langsung lewat fungsi game
                local took, target = false, nil
                for _, d in ipairs(fresh) do
                    local near = abs(d.x - s.x) <= 3.5 and abs(d.y - cy) <= 3.5
                    local backoff = DropFail[d.uid] and now < DropFail[d.uid]
                    if near and (d.failN or 0) < 2 and not backoff and not inDropZone(d) then -- tumpukan titik drop: sentuhan saja (remote ditolak server, fix66 main)
                        if takeDrop(d) then took = true end
                        task.wait(0.05)
                    elseif not target and not d.pending and not d.display then
                        target = d
                    end
                end
                -- 2) sisanya (jauh / ditolak server): jalan sampai badan menyentuhnya
                if not took and target then
                    local d = target
                    CTry[d.uid] = (CTry[d.uid] or 0) + 1
                    if CTry[d.uid] > 3 then
                        CSkip[d.uid] = os.clock() + 30
                    else
                        local tx, ty = dropStandTile(d)
                        if not tx then
                            CSkip[d.uid] = os.clock() + 15
                        else
                            P.Status = ("%s: %s (%d,%d), sisa %d"):format(label, itemName(d.id), tx, ty, #fresh)
                            local ok = walkToTile(tx, ty, 15)
                            if live() then
                                task.wait(0.25) -- game memungut sendiri saat badan menyentuh
                                if ok and (d.n or 0) > 0 and table.find(Drops.list or {}, d) and not inDropZone(d) then
                                    DropFail[d.uid] = nil
                                    takeDrop(d)
                                end
                            end
                            if not ok then CSkip[d.uid] = os.clock() + 10 end
                        end
                    end
                elseif not took then
                    task.wait(0.2)
                end
                if took then P.Status = ("%s: diambil %d"):format(label, P.Collected) end
                task.wait(0.05)
            end
        end
    end
    releaseInput()
    Input.active = false
    MoveCond = live
    return true, result
end

local doDrop -- didefinisikan setelah collectHarvest (dipakai siklus route drop)

-- Blok penuh di tengah ambil drop panen (ala Auto Route Drop n4th-main):
-- catat posisi -> respawn -> jalan ke titik drop dari spawn -> drop semua blok panen -> balik ke posisi tadi.
-- true = siap lanjut mengambil sisa drop; false = gagal (pakai alur lama: respawn biasa).
local function routeDropCycle()
    local s = playerState()
    if not s or s.dead then return false end
    local rx, ry = startNode(s)
    P.Status = "Blok penuh (200): respawn, drop di titik drop, lalu lanjut ambil drop panen"
    if not respawnAndWait(live) then return false end
    P.Respawns = P.Respawns + 1
    -- bersihkan cache rute / skip (Snap tetap dipertahankan supaya drop lama tidak ikut diambil)
    table.clear(BadEdge) table.clear(CSkip) table.clear(CTry) table.clear(DropFail)
    Reach = nil
    if not live() then return false end
    doDrop(1)
    if not live() then return false end
    if blockFull(harvestBlocks()) then return false end -- drop gagal, blok masih penuh
    P.Status = "Drop selesai: kembali ke area drop panen"
    if rx and hookInput() then
        MoveCond = live
        Input.active = true
        walkToTile(rx, ry, 60)
        releaseInput()
        Input.active = false
    end
    return true
end

-- Ambil drop hasil panen sampai tidak ada lagi. Blok penuh (200) -> routeDropCycle lalu lanjut.
local function collectHarvest()
    if not Snap or not Snap.ok then P.Status = "Daftar drop lama belum tercatat; ambil drop dilewati (aman)" return false end
    local blocks = harvestBlocks()
    P.Status = "Panen selesai: menunggu drop jatuh..."
    task.wait(1.0)
    local cycles, tStart = 0, os.clock()
    while live() do
        local ok, result = collectLoop({
            filter = freshFilter(blocks), full = function() return blockFull(blocks) or P.SeedFull() end,
            maxSec = P.Config.CollectMaxSec or 180, label = "Ambil drop hasil panen",
        })
        if not ok then P.Status = tostring(result) .. "; ambil drop dilewati" return false end
        if result == "habis" then
            P.Status = "Semua drop hasil panen sudah diambil"
            return true
        end
        if result ~= "penuh" then return true end -- waktu habis
        -- v1.5.45: seed penuh -> drop di titik seed, lalu lanjut ambil
        if P.SeedFull() then
            cycles = cycles + 1
            if cycles > 40 then return true end
            P.DropSeeds()
            if not live() then return true end
            if not blockFull(blocks) then continue end
        end
        -- blok penuh: masih ada drop panen yang tertinggal di world?
        local canRoute = P.Config.RouteDrop ~= false and dropPointOk() and os.clock() >= (P.DropOffUntil or 0)
        local remaining = #matchDrops(freshFilter(blocks), os.clock(), true)
        if not canRoute or remaining == 0 then
            P.Status = "Blok penuh (200): respawn..."
            return true
        end
        cycles = cycles + 1
        if cycles > 40 or os.clock() - tStart > 1800 then return true end
        if not routeDropCycle() then
            P.Status = "Route drop gagal; lanjut respawn biasa"
            return true
        end
    end
    return true
end

-- Pergi ke titik drop, jatuhkan blok yang penuh.
function doDrop(limitArg, point, itemsOverride)
    local items = itemsOverride or dropList(limitArg)
    if #items == 0 then return end
    local offKey = point and "SeedOffUntil" or "DropOffUntil"
    local s = playerState()
    if not s or s.dead then return end
    if not hookInput() then
        P.Status = "WorldMenu.isDown tidak ketemu: tidak bisa jalan ke titik drop"
        P[offKey] = os.clock() + 60
        return
    end
    local pts = P.Pts(point and P.SeedPts or P.BlockPts)
    local kind = point and "seed" or "block"
    findDropList()
    P.Dropping = true -- collector radius berhenti selama proses drop
    MoveCond = live
    Input.active = true
    local ok, why, at = true, nil, nil
    for _, it in ipairs(items) do
        for i, d in ipairs(pts) do
            if not ok or not live() or invCount(it.id) <= 0 then break end
            local room = (P.Config.TileCap or 4000) - P.Stack(d)
            if room > 0 and os.clock() >= (d.fullUntil or 0) then
                local face = d.face
                if at ~= d or not dropAligned(d.x, d.y, face) then
                    P.Status = ("Jalan ke titik %s %d (%d,%d)"):format(kind, i, d.x, d.y)
                    local tx = d.x
                    if face and standable(d.x - face, d.y) then tx = d.x - face end
                    Input.active = true
                    local arrived = walkToTile(tx, d.y, 60)
                    local aligned = false
                    for _ = 1, 3 do
                        if not arrived or not live() then break end
                        aligned = alignDrop(d.x, d.y, face, live)
                        if aligned then break end
                        task.wait(0.2)
                    end
                    if not aligned then
                        ok, why = false, ("tidak bisa berdiri di titik %s %d"):format(kind, i)
                        break
                    end
                    at = d
                    task.wait(0.3)
                end
                Input.active = true
                local got, err = dropItems(it.id, min(invCount(it.id), room), live, face ~= nil)
                if point then P.SeedDropped = (P.SeedDropped or 0) + got else P.Dropped = P.Dropped + got end
                if got > 0 then P.Status = ("Drop %s x%d di titik %s %d"):format(itemName(it.id), got, kind, i) end
                if err then d.fullUntil = os.clock() + 300 end -- ditolak game: anggap penuh, pindah titik
                task.wait(0.3)
            end
        end
        if ok and live() and invCount(it.id) > 0 then
            ok, why = false, ("semua titik %s penuh, tambah titik baru"):format(kind)
        end
    end
    releaseInput()
    Input.active = false
    MoveCond = live
    P.Dropping = false
    if not ok and live() then
        P.Status = "Drop gagal: " .. tostring(why)
        P[offKey] = os.clock() + 60 -- jangan dicoba terus-menerus
    end
    dropCheckAt = 0
end

---------------------------------------------------------------------
-- TITIK DROP SEED: seed hasil break yang sudah 200 di-drop di titik seed khusus,
-- lalu setelah fase break selesai seed itu diambil lagi untuk ditanam.
---------------------------------------------------------------------
local function seedPointOk()
    P.SeedPoint = P.Pts(P.SeedPts)[1]
    return P.SeedPoint ~= nil
end

-- seed yang relevan: seed fokus, atau seed yang pernah dipanen + seed dari blok yang sedang di-break
local function relevantSeeds(blockId)
    local ids = {}
    if P.Config.SeedId then
        ids[P.Config.SeedId] = true
    else
        for sid in pairs(P.Got) do ids[sid] = true end
        if blockId then
            local it = ItemDB[blockId + 1]
            if type(it) == "table" and it.kind == "seed" then ids[blockId + 1] = true end
        end
    end
    return ids
end

local function seedDropList(limit, blockId)
    local out = {}
    for sid in pairs(relevantSeeds(blockId)) do
        local n = invCount(sid)
        if n >= limit then out[#out + 1] = { id = sid, n = n } end
    end
    return out
end

-- v1.5.45: mode HARVEST, seed sudah penuh -> harus di-drop ke titik seed (dipasang di P: batas 200 local)
function P.SeedOverList()
    local limit = P.Config.SeedDropAt or 200
    local out = seedDropList(limit)
    if not P.Config.SeedId and #out == 0 then -- Auto: belum ada catatan panen, cek seed di inventori
        for _, sid in ipairs(P.seedList()) do
            local n = invCount(sid)
            if n >= limit then out[#out + 1] = { id = sid, n = n } end
        end
    end
    return out
end

function P.SeedFull()
    if P.Phase ~= "HARVEST" or P.Post or not seedPointOk() or os.clock() < (P.SeedOffUntil or 0) then return false end
    if os.clock() - (P.SeedCheckAt or 0) >= 0.3 then
        P.SeedCheckAt, P.SeedCached = os.clock(), #P.SeedOverList() > 0
    end
    return P.SeedCached
end

function P.DropSeeds()
    doDrop(nil, P.SeedPoint, P.SeedOverList())
    P.SeedCheckAt = 0
    P.SeedParked = true -- diambil lagi setelah siklus panen selesai
end

-- jumlah seed (relevan) yang tergeletak di titik seed
local function seedStockAt()
    if not seedPointOk() or not findDropList() then return 0 end
    local focus, n = P.Config.SeedId, 0
    for _, d in ipairs(Drops.list or {}) do
        if type(d) == "table" and type(d.x) == "number" and type(d.y) == "number" and (d.n or 0) > 0
            and P.InSeed(d) then
            local it = ItemDB[d.id]
            if type(it) == "table" and it.kind == "seed" and (not focus or d.id == focus) then n = n + d.n end
        end
    end
    return n
end

-- ambil seed dari titik seed (jalan menyentuh tumpukan) sampai 200 / habis
local function fetchSeeds()
    if not seedPointOk() then return false end
    local focus = P.Config.SeedId
    P.Status = "Ambil seed dari titik seed..."
    local ok = collectLoop({
        filter = function(d)
            if not P.InSeed(d) then return false end
            local it = ItemDB[d.id]
            return type(it) == "table" and it.kind == "seed" and (not focus or d.id == focus)
        end,
        full = function()
            for sid in pairs(relevantSeeds(nil)) do
                if invCount(sid) >= 200 then return true end
            end
            return false
        end,
        maxSec = 120, waitPending = true, label = "Ambil seed dari titik seed",
    })
    return ok
end

-- Tunggu sebentar sampai drop di sekitar badan selesai diambil collector (port waitNearDrops n4th-main)
local function settleNear(maxSec)
    if P.Config.AutoCollect == false or not findDropList() then return end
    local t0 = os.clock()
    local R = (P.Config.CollectRadius or 3) + 0.2
    while live() and os.clock() - t0 < maxSec do
        local s = playerState()
        if not s or s.dead then return end
        local cy, now, busy = s.y - 0.475, os.clock(), false
        for _, d in ipairs(Drops.list or {}) do
            if type(d) == "table" and type(d.x) == "number" and type(d.y) == "number" and (d.n or 0) > 0
                and abs(d.x - s.x) <= R and abs(d.y - cy) <= R and (d.armed ~= false or d.id == 112)
                and not inDropZone(d) and (d.failN or 0) < 3
                and not (DropFail[d.uid] and now < DropFail[d.uid]) then
                busy = true
                break
            end
        end
        if not busy then return end
        task.wait(0.1)
    end
end

-- Boleh panen di sini? (cek izin area)
local function canWorkAt(x, y)
    local w = Refs.World
    local ok, res = pcall(function()
        if w.areas and type(w.areas.mayBuild) == "function" and not w.areas.mayBuild(w.lock, x, y) then
            return false
        end
        if type(w.builderOk) == "function" and not w.builderOk(x, y, false) then
            return false
        end
        return true
    end)
    return (not ok) or res
end

local HSkip = {}   -- [y*W+x] = waktu habis (pohon yang dilewati sementara)
local HTries = {}  -- [y*W+x] = berapa kali lewat tanpa berhasil dipanen
local HRow = { y = nil }

-- Pindai SELURUH world mencari pohon yang sudah siap panen
-- (waktu server >= waktu tanam + durasi grow dari ItemDB).
-- Pilih baris yang sedang dikerjakan dulu, kalau tidak ada: baris terdekat dengan karakter.
-- Hasil: y baris, daftar pohon (urut kiri -> kanan), detik sampai pohon berikutnya matang,
--        jumlah semua pohon seed fokus di world (siap + masih tumbuh).
local function harvestScan(px, py, startI)
    local w = Refs.World
    local W, H = w.w, w.h
    local now = os.clock()
    local st = workspace:GetServerTimeNow()
    local filter = reachFilter(startI)
    local focus = P.Config.SeedId -- nil = semua seed
    local rows, nextReady, scanned, total = {}, nil, 0, 0
    local withEntry = 0
    for y = 0, H - 1 do
        local frow = w.fg[y]
        if frow then
            for x = 0, W - 1 do
                local id = frow[x]
                if id and id ~= 0 then
                    local item = ItemDB[id]
                    if type(item) == "table" and item.kind == "seed" and (not focus or id == focus) then
                        total = total + 1
                        local entry = treeEntry(x, y)
                        if entry and type(entry.p) == "number" then
                            withEntry = withEntry + 1
                            local readyAt = entry.p + (item.grow or 0)
                            if st >= readyAt then
                                local idx = y * W + x
                                local sk = HSkip[idx]
                                if (not sk or sk < now) and (not filter or reachNear(filter, x, y, W)) then
                                    local r = rows[y]
                                    if not r then r = {} rows[y] = r end
                                    r[#r + 1] = { x = x, y = y, idx = idx, id = id }
                                end
                            elseif not nextReady or readyAt - st < nextReady then
                                nextReady = readyAt - st
                            end
                        end
                    end
                end
            end
        end
        scanned = scanned + W
        if scanned >= 6000 then
            scanned = 0
            task.wait()
            if not live() then return nil, nil, nextReady, total end
        end
    end
    -- Ada seed di world tapi tidak satu pun punya data tanam: tabel pohon salah/usang -> cari ulang
    if total > 0 and withEntry == 0 and os.clock() >= Tree.scanAt then
        Tree.scanAt = os.clock() + 5
        Refs.Trees = nil
        pcall(findTreeRefs)
    end
    local order = {}
    for y in pairs(rows) do order[#order + 1] = y end
    local lock = HRow.y
    local function rowKey(y) return (y == lock) and -1 or abs(y - py) end
    table.sort(order, function(a, b)
        local ka, kb = rowKey(a), rowKey(b)
        if ka ~= kb then return ka < kb end
        return a < b
    end)
    for _, y in ipairs(order) do
        local list = rows[y]
        table.sort(list, function(a, b) return a.x < b.x end)
        local ok = {}
        for _, t in ipairs(list) do
            if canWorkAt(t.x, t.y) then
                ok[#ok + 1] = t
            else
                HSkip[t.idx] = now + 120
            end
        end
        if #ok > 0 then
            HRow.y = y
            return y, ok, nextReady, total
        end
    end
    HRow.y = nil
    return nil, nil, nextReady, total
end

-- Satu putaran panen: scan world -> pilih baris -> jalan (A*) ke pohon siap -> pukul yang terjangkau.
-- Hasil: "work" | "idle" (tidak ada pohon siap) | "wait"
local function harvestStep(s)
    if not Refs.Trees and not findTreeRefs() then
        P.Status = "Data pohon belum terbaca; harvest ditahan"
        task.wait(2)
        return "wait"
    end
    if not Refs.Punch then
        P.Status = "Fungsi pukul belum terbaca; harvest ditahan"
        task.wait(2)
        return "wait"
    end
    local w = Refs.World
    local W = w.w
    local px, py = floor(s.x), floor(s.y - 0.475)
    local sx0, sy0 = startNode(s)
    P.Status = "Mencari pohon siap panen di seluruh world..."
    local rowY, list, nextReady, total = harvestScan(px, py, sy0 * W + sx0)
    if not live() then return "wait" end
    if not rowY then
        if nextReady then
            P.Status = ("Menunggu pohon matang (%ds)"):format(max(0, math.ceil(nextReady)))
        else
            P.Status = "Tidak ada pohon siap panen / data pohon kosong"
        end
        task.wait(1)
        return "idle", total, nextReady
    end
    if not hookInput() then
        P.Status = "WorldMenu.isDown tidak tersedia"
        task.wait(1)
        return "wait"
    end

    -- urutan kunjungan: dari ujung terdekat menuju ujung satunya
    local order = list
    if #list > 1 and abs(px - list[#list].x) < abs(px - list[1].x) then
        order = {}
        for i = #list, 1, -1 do order[#order + 1] = list[i] end
    end

    -- pemanen berjalan paralel dengan gerakan: tiap pohon yang masuk jangkauan langsung dipukul
    local R = reach()
    local per = max(P.Config.HarvestMs or 350, 180) / 1000
    local active, done = true, {}
    task.spawn(function()
        while active and live() do
            local cur = playerState()
            if cur and not cur.dead then
                local target, dist
                for _, t in ipairs(list) do
                    if not done[t.idx] and fgIdAt(t.x, t.y) == t.id and stateReaches(cur, t.x, t.y, R) then
                        local d = abs(t.x + 0.5 - cur.x)
                        if not dist or d < dist then target, dist = t, d end
                    end
                end
                if target then
                    done[target.idx] = true
                    local before = fgIdAt(target.x, target.y)
                    local ok = pcall(Refs.Punch, target.x, target.y, nil, nil)
                    if ok then
                        local deadline = os.clock() + 1.2
                        repeat task.wait(0.05) until not live() or fgIdAt(target.x, target.y) ~= before or os.clock() >= deadline
                        if fgIdAt(target.x, target.y) ~= before then
                            P.Harvested = P.Harvested + 1
                            P.Got[target.id] = true
                            P.Status = ("Panen %s (%d,%d)"):format(itemName(target.id), target.x, target.y)
                        else
                            P.Status = ("Pohon belum berhasil dipanen (%d,%d)"):format(target.x, target.y)
                        end
                    end
                    task.wait(per)
                else
                    task.wait()
                end
            else
                task.wait(0.05)
            end
        end
    end)

    -- berhenti kalau blok hasil panen sudah penuh (step() yang membawa ke titik drop)
    local function cond() return live() and not dropDue() and not P.SeedFull() end
    local function pendingInReach(cur)
        local n = 0
        for _, t in ipairs(list) do
            if not done[t.idx] and fgIdAt(t.x, t.y) == t.id and stateReaches(cur, t.x, t.y, R) then n = n + 1 end
        end
        return n
    end

    P.Status = ("Panen baris y %d: %d pohon siap (x %d..%d)"):format(rowY, #list, list[1].x, list[#list].x)
    MoveCond = cond
    Input.active = true
    local fails = 0
    for _, t in ipairs(order) do
        if not cond() then break end
        if not done[t.idx] and fgIdAt(t.x, t.y) == t.id then
            local cur = playerState()
            if not cur or cur.dead then break end
            if stateReaches(cur, t.x, t.y, R) then
                -- sudah terjangkau: biarkan pemanen menyelesaikan, jangan lari meninggalkannya
                local lim = (per + 0.4) * (pendingInReach(cur) + 1) + 0.3
                local t0 = os.clock()
                while cond() and not done[t.idx] and fgIdAt(t.x, t.y) == t.id and os.clock() - t0 < lim do
                    task.wait()
                end
            else
                -- di luar jangkauan (segmen lain / baris lain): cari jalan A* ke pohon itu
                P.Status = ("Menuju pohon siap panen (%d,%d)"):format(t.x, t.y)
                if not travelTo(t.x, t.y) then
                    HSkip[t.idx] = os.clock() + 60
                    fails = fails + 1
                    if fails >= 3 then break end
                end
            end
        end
    end
    MoveCond = live
    releaseInput()
    Input.active = false
    task.wait(per + 0.3) -- pohon terakhir sempat dipukul
    active = false
    settleNear(1.5)      -- drop panen di dekat badan diambil dulu

    -- pohon yang tetap berdiri ditandai, setelah 4 kali gagal dilewati 60 detik
    local got = 0
    for _, t in ipairs(list) do
        if fgIdAt(t.x, t.y) ~= t.id then
            HTries[t.idx] = nil
            got = got + 1
        else
            local n = (HTries[t.idx] or 0) + 1
            if n >= 4 then
                HSkip[t.idx] = os.clock() + 60
                HTries[t.idx] = nil
            else
                HTries[t.idx] = n
            end
        end
    end
    if got == 0 then task.wait(0.5) end
    return "work"
end

---------------------------------------------------------------------
-- FASE BREAK (port Auto Farm referensi): setelah drop di titik drop, jalan ke posisi break, lalu
-- place + break di grid tile. Blok habis -> isi ulang dari titik drop. Selesai kalau stok di titik drop habis.
---------------------------------------------------------------------
local PlacedAt, BreakSkip = {}, {}

local function breakReady()
    local bp = P.BreakPoint
    if type(bp) ~= "table" or not Refs.World or bp.world ~= Refs.World.name then
        return false, "posisi break belum diatur (tekan Set posisi break)"
    end
    if next(P.Grid) == nil then return false, "grid tile belum dipilih" end
    if not Refs.Punch then return false, "fungsi pukul belum terbaca" end
    return true
end

-- tile grid mutlak = posisi break + offset (selalu dihitung dari posisi break, bukan posisi karakter)
local function gridTiles()
    local bp, out = P.BreakPoint, {}
    for key in pairs(P.Grid) do
        local dx, dy = string.match(key, "^(-?%d+),(-?%d+)$")
        if dx then out[#out + 1] = { x = bp.x + tonumber(dx), y = bp.y + tonumber(dy), dx = tonumber(dx), dy = tonumber(dy) } end
    end
    table.sort(out, function(a, b)
        if a.dy ~= b.dy then return a.dy < b.dy end
        return a.dx < b.dx
    end)
    return out
end

-- drop hasil break jatuh ke bawah tile: area ikut kolom di bawah tile (maks 8 tile)
local function inGridArea(d, tiles)
    for _, t in ipairs(tiles) do
        if d.x >= t.x - 0.9 and d.x < t.x + 1.9 and d.y >= t.y - 3.9 and d.y < t.y + 1.9 + 8 then return true end
    end
    return false
end

-- sama seperti referensi: SEMUA drop (block, seed, gems, apa pun) di area tile grid diambil,
-- kecuali yang ada di sekitar titik drop. blockId tidak dipakai lagi (dipertahankan demi kompatibilitas).
local function gridFilter(blockId, tiles)
    return function(d)
        if inDropZone(d) then return false end
        return inGridArea(d, tiles)
    end
end

-- ambil cepat drop yang sudah dekat (tanpa jalan)
local function quickTake(filter)
    local s = playerState()
    if not s or s.dead then return 0 end
    local cy, n = s.y - 0.475, 0
    for _, d in ipairs(matchDrops(filter, os.clock(), false)) do
        if abs(d.x - s.x) <= 3.5 and abs(d.y - cy) <= 3.5 and (d.failN or 0) < 3 then
            DropFail[d.uid] = nil
            if takeDrop(d) then n = n + 1 end
        end
    end
    return n
end

-- port forceTakeTiles referensi: paksa ambil (remote) semua drop di area tile grid sampai habis / waktu habis.
-- Abaikan backoff; kalau ditolak terus (>3 putaran) cadangan: jalan / sentuhan badan lewat collectLoop.
local function forceTakeTiles(tiles, maxSec, quick)
    local t0, rounds = os.clock(), 0
    while live() and os.clock() - t0 < maxSec do
        if not findDropList() then return end
        local pending = {}
        for _, d in ipairs(Drops.list or {}) do
            if type(d) == "table" and type(d.x) == "number" and type(d.y) == "number" and (d.n or 0) > 0
                and not d.taking and (d.armed ~= false or d.id == 112) and not inDropZone(d)
                and not (quick and (d.failN or 0) >= 3) and inGridArea(d, tiles) then
                pending[#pending + 1] = d
            end
        end
        if #pending == 0 then return end
        rounds = rounds + 1
        if rounds > 2 then
            collectLoop({
                filter = function(d) return not inDropZone(d) and inGridArea(d, tiles) end,
                maxSec = 6, emptyRounds = 1, label = "Ambil drop grid",
            })
            return
        end
        for _, d in ipairs(pending) do
            DropFail[d.uid] = nil
            task.spawn(takeDrop, d)
        end
        task.wait(0.12)
    end
end

-- port Drops.waitSpawn referensi: tile baru pecah -> drop datang dari server (sesuai ping).
-- Tunggu sampai ada drop di area grid (atau batas waktu), lalu ambil paksa; sapu lagi sebentar
-- untuk drop kedua (seed / gems datang terpisah dari block).
local function takeAfterBreak(tiles)
    local ping = 0.1
    pcall(function() ping = game:GetService("Players").LocalPlayer:GetNetworkPing() end)
    local limit = math.clamp(0.25 + 2.5 * ping, 0.4, 1.0)
    local t0 = os.clock()
    while live() and os.clock() - t0 < limit do
        local found = false
        if findDropList() then
            for _, d in ipairs(Drops.list or {}) do
                if type(d) == "table" and type(d.x) == "number" and type(d.y) == "number" and (d.n or 0) > 0
                    and not d.taking and not inDropZone(d) and inGridArea(d, tiles) then
                    found = true
                    break
                end
            end
        end
        if found then break end
        task.wait(0.03)
    end
    forceTakeTiles(tiles, 1.0)
    task.wait(0.2)
    forceTakeTiles(tiles, 0.6)
    -- port Drops.touchAll / visitDrop referensi: aturan game memungut lewat SENTUHAN badan (< 0.6 tile mendatar,
    -- setinggi badan). Kalau remote ditolak server, drop yang tersisa didatangi; yang di atas kepala dikenai lompat kecil.
    if not live() then return end
    local left = {}
    for _, d in ipairs(Drops.list or {}) do
        if type(d) == "table" and type(d.x) == "number" and type(d.y) == "number" and (d.n or 0) > 0
            and not inDropZone(d) and inGridArea(d, tiles) and (d.armed ~= false or d.id == 112) then
            left[#left + 1] = d
        end
    end
    if #left == 0 then return end
    P.Status = ("Remote ditolak (%d drop): ambil dengan sentuhan badan"):format(#left)
    collectLoop({
        filter = function(d) return not inDropZone(d) and inGridArea(d, tiles) end,
        maxSec = 8, emptyRounds = 1, label = "Sentuh drop grid",
    })
    -- drop di atas kepala: lompat sekali supaya kena badan
    local cur = playerState()
    if live() and cur and cur.grounded then
        for _, d in ipairs(Drops.list or {}) do
            if type(d) == "table" and type(d.x) == "number" and (d.n or 0) > 0 and not inDropZone(d)
                and abs(d.x - cur.x) <= 0.9 and d.y < cur.y - 0.9 and d.y > cur.y - 2.6 then
                Input.active = true
                Input.jump = true
                task.wait(0.25)
                Input.jump = false
                local t1 = os.clock()
                repeat
                    task.wait(0.05)
                    local c = playerState()
                until not c or c.grounded or os.clock() - t1 > 1.5
                releaseInput()
                Input.active = false
                break
            end
        end
    end
end

-- block yang dipakai fase break = blok hasil panen: yang masih ada di inventori, atau stok di titik drop
local function pickBreakBlock()
    local blocks, best = harvestBlocks(), nil
    for b in pairs(blocks) do
        if invCount(b) > 0 and (not best or b < best) then best = b end
    end
    if best then return best end
    if dropPointOk() and findDropList() then
        for _, d in ipairs(Drops.list or {}) do
            if type(d) == "table" and blocks[d.id] and (d.n or 0) > 0 and type(d.x) == "number"
                and type(d.y) == "number" and inDropZone(d) and (not best or d.id < best) then
                best = d.id
            end
        end
    end
    return best
end

-- balik persis ke posisi break (tile sama + tengah tile)
local function breakHome(cond)
    local bp = P.BreakPoint
    if not bp then return false end
    if dropCentered(bp.x, bp.y) then return true end
    if not hookInput() then return false end
    local s = playerState()
    if not s or s.dead then return false end
    local ok = true
    if not (floor(s.x) == bp.x and floor(s.y - 0.475) == bp.y and s.grounded) then
        local prev = MoveCond
        MoveCond = cond
        Input.active = true
        ok = walkToTile(bp.x, bp.y, 45, cond)
        MoveCond = prev
    end
    if ok then
        for _ = 1, 2 do
            if alignDrop(bp.x, bp.y, nil, cond) then break end
        end
    end
    releaseInput()
    Input.active = false
    return dropCentered(bp.x, bp.y)
end

-- isi ulang: ambil blok dari titik drop sampai inventori penuh / stok habis. Hasil: jumlah yang didapat
local function refillFromDrop(blockId)
    if not dropPointOk() then return 0 end
    local before = invCount(blockId)
    P.Status = "Blok habis: isi ulang dari titik drop..."
    collectLoop({
        filter = function(d) return d.id == blockId and inDropZone(d) end,
        full = function() return invCount(blockId) >= 200 end,
        maxSec = 90, waitPending = true, label = "Isi ulang blok dari titik drop",
    })
    return invCount(blockId) - before
end

-- satu putaran: ambil sisa drop, place semua tile kosong, lalu pukul semua tile sampai pecah. true kalau ada aksi
local function breakRound(blockId, tiles, gf)
    local acted = false
    local R = reach()
    local first = playerState()
    if not first or first.dead then return false end
    if P.NeedSweep then
        P.NeedSweep = false
        takeAfterBreak(tiles) -- sapu penuh SEKALI per ronde (seperti Drops.waitSpawn main)
    else
        forceTakeTiles(tiles, 1.5)
    end
    -- 1) place
    for _, t in ipairs(tiles) do
        if not live() then break end
        local cur = playerState()
        if not cur or cur.dead or invCount(blockId) <= 0 then break end
        local key = t.x .. "," .. t.y
        if fgIdAt(t.x, t.y) == 0 and stateReaches(cur, t.x, t.y, R) and canWorkAt(t.x, t.y)
            and not (BreakSkip[key] and os.clock() < BreakSkip[key]) then
            if sendSetTile(t.x, t.y, blockId) then
                pcall(function() Refs.Inv:remove(blockId, 1) end)
                PlacedAt[key] = os.clock()
                P.Placed = P.Placed + 1
                acted = true
                P.Status = ("Place %s (%d,%d)"):format(itemName(blockId), t.x, t.y)
                task.wait(max(P.Config.PlaceMs or 60, 40) / 1000)
            end
        end
    end
    -- 2) break (bergantian, 1 pukulan tiap jeda)
    local active = {}
    for _, t in ipairs(tiles) do
        local id = fgIdAt(t.x, t.y)
        local key = t.x .. "," .. t.y
        if id ~= 0 and not (BreakSkip[key] and os.clock() < BreakSkip[key]) then
            local it = ItemDB[id]
            if not (type(it) == "table" and (it.lock or it.area or it.vend or it.display)) then
                active[#active + 1] = { x = t.x, y = t.y, n = 0, id = id }
            end
        end
    end
    local gap = max(P.Config.BreakMs or 110, 90) / 1000
    while live() and #active > 0 do
        local a = table.remove(active, 1)
        local key = a.x .. "," .. a.y
        if fgIdAt(a.x, a.y) == a.id then
            local placed = PlacedAt[key]
            if placed then
                local age = os.clock() - placed
                if age < 0.15 then task.wait(0.15 - age) end -- game abaikan pukulan ke tile yang baru di-place
                PlacedAt[key] = nil
            end
            local cur = playerState()
            if not cur or cur.dead then break end
            if stateReaches(cur, a.x, a.y, R) then
                pcall(Refs.Punch, a.x, a.y, nil, nil)
                acted = true
                a.n = a.n + 1
                P.Status = ("Break %s (%d,%d)"):format(itemName(a.id), a.x, a.y)
                task.wait(gap)
                if fgIdAt(a.x, a.y) ~= a.id then
                    P.Broken = P.Broken + 1
                    P.NeedSweep = true
                    task.wait((P.Config.AfterBreakMs or 30) / 1000)
                    forceTakeTiles(tiles, 0.15, true) -- sapu cepat; collector latar yang mengambil sisanya
                elseif a.n > 60 then
                    BreakSkip[key] = os.clock() + 30
                    P.Status = ("Pukulan tidak memecahkan (%d,%d), dilewati (akses lock?)"):format(a.x, a.y)
                else
                    active[#active + 1] = a
                end
            else
                BreakSkip[key] = os.clock() + 10 -- di luar jangkauan
            end
        elseif a.n > 0 then
            P.Broken = P.Broken + 1
            P.NeedSweep = true
            forceTakeTiles(tiles, 0.3, true)
        end
    end
    if acted then forceTakeTiles(tiles, 1.5) end
    return acted
end

-- port collectTick/remoteTick referensi (mode Remote): selama fase break, thread terpisah memeriksa
-- daftar drop tiap 0.1 dtk dan langsung mengambil (paralel, maks 24 per tick) semua drop di area
-- tile grid (block / seed / gems) + non-gems di sekitar karakter (radius 3.2). Tidak menunggu putaran break.
local function startGridCollector(tiles)
    local token = {}
    P.GridCollect = token
    task.spawn(function()
        while P.GridCollect == token and live() do
            local ok, err = pcall(function()
                if not findDropList() then return end
                local s = playerState()
                if not s or s.dead then return end
                local cx, cy, now, n = s.x, s.y - 0.475, os.clock(), 0
                local list = Drops.list
                local inArea, blocked = 0, 0
                for i = #list, 1, -1 do
                    local d = list[i]
                    if type(d) == "table" and type(d.x) == "number" and type(d.y) == "number" and (d.n or 0) > 0
                        and not inDropZone(d) and inGridArea(d, tiles) then
                        inArea = inArea + 1
                        if d.armed == false or d.pending or d.display then blocked = blocked + 1 end
                    end
                    P.AreaInfo = ("drop di area grid: %d (terkunci: %d)"):format(inArea, blocked)
                    if type(d) == "table" and type(d.x) == "number" and type(d.y) == "number" and (d.n or 0) > 0
                        and not d.taking and not d.pending and not d.display and (d.armed ~= false or d.id == 112)
                        and not inDropZone(d) and not (DropFail[d.uid] and now < DropFail[d.uid]) then
                        local hit = inGridArea(d, tiles)
                        if not hit and d.id ~= 112 and abs(d.x - cx) <= 3.2 and abs(d.y - cy) <= 3.2 then hit = true end
                        if hit then
                            task.spawn(takeDrop, d)
                            n = n + 1
                            if n >= 24 then break end
                        end
                    end
                end
            end)
            if not ok then warn("[T-0R] collector: " .. tostring(err)) end
            task.wait(0.1)
        end
        if P.GridCollect == token then P.GridCollect = nil end
    end)
    return function() if P.GridCollect == token then P.GridCollect = nil end end
end

-- Port collectTick / Drops.remoteTick n4th-main (mode Remote): thread terpisah memeriksa daftar drop
-- tiap 0.1 dtk dan langsung mengambil (paralel, maks 24 per tick) semua drop di radius karakter:
-- block, seed, dan gems. Jalan di SEMUA fase (tanam, panen, drop, break). Tidak mengambil drop di
-- sekitar titik drop dan berhenti saat karakter sedang men-drop (P.Dropping).
local function startAutoCollector()
    task.spawn(function()
        while alive() and P.Running do
            local ok, err = pcall(function()
                if P.Reconnecting or P.Config.AutoCollect == false or P.Dropping then return end
                if not findDropList() then return end
                local s = playerState()
                if not s or s.dead then return end
                local list = Drops.list
                local cx, cy, now = s.x, s.y - 0.475, os.clock()
                local R = (P.Config.CollectRadius or 3) + 0.2
                local maxD = tonumber(P.Config.CollectMaxDist) or 0
                local withGems = P.Config.CollectGems ~= false
                local n = 0
                for i = #list, 1, -1 do
                    local d = list[i]
                    if type(d) == "table" and type(d.x) == "number" and type(d.y) == "number" and (d.n or 0) > 0
                        and not d.taking and not d.pending and not d.display then
                        local isGem = d.id == 112
                        local ax, ay = abs(d.x - cx), abs(d.y - cy)
                        if (withGems or not isGem) and ax <= R and ay <= R
                            and (maxD <= 0 or (ax <= maxD + 0.5 and ay <= maxD + 0.5))
                            and (d.armed ~= false or isGem)
                            and not (isGem and (d.failN or 0) >= 3) -- gems ditolak terus: biar disentuh badan
                            and not inDropZone(d)
                            and not (DropFail[d.uid] and now < DropFail[d.uid]) then
                            task.spawn(takeDrop, d)
                            n = n + 1
                            if n >= 24 then break end
                        end
                    end
                end
            end)
            if not ok and os.clock() - (P.CollectErrAt or -10) >= 10 then
                P.CollectErrAt = os.clock()
                warn("[T-0R] auto collect: " .. tostring(err))
            end
            task.wait(0.1)
        end
    end)
end

local function breakPhase()
    local ready, why = breakReady()
    if not ready then P.Status = "Fase break dilewati: " .. why return end
    if not hookInput() then P.Status = "WorldMenu.isDown tidak tersedia; fase break dilewati" return end
    local tiles = gridTiles()
    local t0, idle, homeFail, lastGf = os.clock(), 0, 0, nil
    local stopCollector = startGridCollector(tiles)
    P.Status = "Fase break: mulai"
    while live() and os.clock() - t0 < (P.Config.BreakMaxSec or 3600) do
        local blockId = pickBreakBlock()
        if not blockId then P.Status = "Fase break selesai: blok habis (stok titik drop juga habis)" break end
        local it = ItemDB[blockId]
        if type(it) == "table" and it.background then P.Status = "Fase break: block background tidak didukung" break end
        local gf = gridFilter(blockId, tiles)
        lastGf = gf
        -- seed hasil break sudah penuh: ke titik seed, drop, lalu balik break (breakHome di bawah)
        if seedPointOk() and os.clock() >= (P.SeedOffUntil or 0) then
            local sl = seedDropList(P.Config.SeedDropAt or 200, blockId)
            if #sl > 0 then
                doDrop(nil, P.SeedPoint, sl)
                if not live() then break end
            end
        end
        if invCount(blockId) <= 0 then
            if refillFromDrop(blockId) <= 0 then
                P.Status = "Fase break selesai: stok di titik drop habis"
                break
            end
        end
        if not breakHome(live) then
            homeFail = homeFail + 1
            if homeFail >= 4 then P.Status = "Gagal balik ke posisi break; fase break dihentikan" break end
            task.wait(0.5)
        else
            homeFail = 0
            local acted = breakRound(blockId, tiles, gf)
            if live() and #matchDrops(gf, os.clock(), false) > 0 then
                collectLoop({ filter = gf, maxSec = 10, emptyRounds = 1, label = "Ambil drop grid" })
            end
            if acted then
                idle = 0
            else
                idle = idle + 1
                if idle >= 3 then P.Status = "Fase break berhenti: tile grid tidak bisa dipakai (terlalu jauh / terhalang)" break end
                task.wait(0.3)
            end
        end
    end
    -- sapu drop terakhir (seed hasil break) sebelum lanjut tanam
    if live() and lastGf then
        collectLoop({ filter = lastGf, maxSec = 8, emptyRounds = 2, label = "Ambil drop terakhir" })
    end
    stopCollector()
    releaseInput()
    Input.active = false
    MoveCond = live
end

-- bersihkan cache rute / skip setelah respawn
local function resetCaches()
    table.clear(Skip)
    table.clear(Tries)
    table.clear(BadEdge)
    table.clear(HSkip)
    table.clear(HTries)
    table.clear(CSkip)
    table.clear(CTry)
    table.clear(DropFail)
    table.clear(BreakSkip)
    Row.y, HRow.y, Reach = nil, nil, nil
end

-- beri waktu inventory terisi setelah respawn; true kalau ada seed untuk ditanam
local function waitSeedsAfterRespawn()
    task.wait(1.5)
    local stable = 0
    for _ = 1, 8 do
        if pickSeed() then stable = stable + 1 else stable = 0 end
        if stable >= 2 then break end
        task.wait(0.35)
    end
    return pickSeed() ~= nil
end

-- id blok yang tersedia (stok) di titik drop; nil kalau tidak ada. Dipakai cek saat START.
local function dropStockId()
    if not dropPointOk() or not findDropList() then return nil end
    local focusBlock = P.Config.SeedId and blockOfSeed(P.Config.SeedId) or nil
    for _, d in ipairs(Drops.list or {}) do
        if type(d) == "table" and d.id ~= 112 and (d.n or 0) > 0 and type(d.x) == "number"
            and type(d.y) == "number" and inDropZone(d) then
            local it = ItemDB[d.id]
            local isSeed = type(it) == "table" and it.kind == "seed"
            if not isSeed and (not focusBlock or d.id == focusBlock) then return d.id end
        end
    end
    return nil
end

-- v1.5.44: ada blok hasil panen yang masih tergeletak di titik drop? (mode Auto: seed-nya didaftarkan ke P.Got)
local function breakStockReady()
    local stock = dropStockId()
    if not stock then return false end
    if not P.Config.SeedId then
        local it = ItemDB[stock + 1]
        if type(it) == "table" and it.kind == "seed" and blockOfSeed(stock + 1) == stock then
            P.Got[stock + 1] = true
        end
    end
    return true
end

-- v1.5.44: tempat tanam sudah penuh tapi seed masih tersisa -> jalan ke titik seed lalu drop semua sisa seed.
-- true kalau seed di inventori sudah habis ter-drop.
local function parkSeeds()
    if not seedPointOk() or os.clock() < (P.SeedOffUntil or 0) then return false end
    local ids = P.Config.SeedId and { P.Config.SeedId } or P.seedList()
    local items = {}
    for _, sid in ipairs(ids) do
        local n = invCount(sid)
        if n > 0 then items[#items + 1] = { id = sid, n = n } end
    end
    if #items == 0 then return false end
    P.Status = "Tempat tanam penuh: simpan sisa seed di titik seed"
    doDrop(nil, P.SeedPoint, items)
    if not live() then return false end
    if pickSeed() == nil then
        P.SeedParked = true
        P.Status = "Sisa seed disimpan di titik seed; menunggu panen"
        if P.Config.BreakPhase and os.clock() >= (P.BreakStockOff or 0) and breakReady() and breakStockReady() then
            P.Post = "BREAK"
            P.Status = "Tempat tanam penuh: seed disimpan, lanjut break"
        end
        return true
    end
    return false
end

-- ===================== AUTO FARMABLE (v1.5.49) =====================
-- Auto farm di grid sendiri: place + break di tile pilihan, ambil drop, seed >= batas langsung ke Donation Box,
-- block menipis -> ambil dari tile isi-ulang. Semua dipasang di P.Farm (tanpa local baru: batas 200 local).
P.Farm = { On = false, Grid = {}, Pos = nil, BlockId = nil, SeedBox = false, BoxAt = 200, Refill = false, RefillAt = 20,
    RefillTiles = {}, Donated = 0, Rounds = 0, BoxOffUntil = 0, Busy = false, Msg = "-" }

function P.Farm.LogFile() return "T0R_farm_" .. tostring(LocalPlayer.UserId) .. ".log" end

-- catatan aksi terakhir (60 baris) supaya kelihatan apa yang terjadi tepat sebelum terputus
function P.Farm.Log(msg)
    local F = P.Farm
    F.LogBuf = F.LogBuf or {}
    F.LogBuf[#F.LogBuf + 1] = os.date("%H:%M:%S") .. " " .. tostring(msg)
    if #F.LogBuf > 60 then table.remove(F.LogBuf, 1) end
    if type(writefile) == "function" then pcall(writefile, P.Farm.LogFile(), table.concat(F.LogBuf, "\n")) end
end

function P.Farm.Snapshot()
    local F = P.Farm
    return { ver = 2, since = F.Since, on = F.On, grid = F.Grid, pos = F.Pos, blockId = F.BlockId, seedBox = F.SeedBox, boxAt = F.BoxAt,
        refill = F.Refill, refillAt = F.RefillAt, tiles = F.RefillTiles, donated = F.Donated }
end

function P.Farm.Restore(d)
    local F = P.Farm
    if type(d.grid) == "table" then
        table.clear(F.Grid)
        for k, v in pairs(d.grid) do if type(k) == "string" and v then F.Grid[k] = true end end
    end
    if type(d.pos) == "table" and tonumber(d.pos.x) and tonumber(d.pos.y) then F.Pos = { x = d.pos.x, y = d.pos.y } end
    if type(d.tiles) == "table" then
        table.clear(F.RefillTiles)
        for _, t in ipairs(d.tiles) do
            if type(t) == "table" and tonumber(t.x) and tonumber(t.y) then F.RefillTiles[#F.RefillTiles + 1] = { x = t.x, y = t.y } end
        end
    end
    F.On = d.on == true
    F.Since = tonumber(d.since)
    F.BlockId = tonumber(d.blockId)
    if d.ver == 2 and type(d.seedBox) == "boolean" then F.SeedBox = d.seedBox end -- simpanan lama: tetap OFF
    -- terputus kurang dari 2 menit setelah START: jangan jalan sendiri lagi (bisa kena kick berulang)
    if F.On and F.Since and os.time() - F.Since < 120 then
        F.On, F.Halted = false, true
        local last = ""
        pcall(function()
            local lines = tostring(readfile(P.Farm.LogFile())):split("\n")
            last = table.concat(lines, " | ", max(1, #lines - 2), #lines)
        end)
        F.Msg = "Farmable dihentikan: terputus < 2 menit setelah mulai. Log: " .. last
        P.Status = F.Msg
    end
    if type(d.refill) == "boolean" then F.Refill = d.refill end
    F.BoxAt = max(1, min(200, floor(tonumber(d.boxAt) or 200)))
    F.RefillAt = max(1, min(200, floor(tonumber(d.refillAt) or 20)))
    F.Donated = tonumber(d.donated) or 0
end

function P.Farm.Tiles()
    local bp, out = P.Farm.Pos, {}
    if not bp then return out end
    for key in pairs(P.Farm.Grid) do
        local dx, dy = string.match(key, "^(-?%d+),(-?%d+)$")
        if dx then out[#out + 1] = { x = bp.x + tonumber(dx), y = bp.y + tonumber(dy), dx = tonumber(dx), dy = tonumber(dy) } end
    end
    table.sort(out, function(a, b)
        if a.dy ~= b.dy then return a.dy < b.dy end
        return a.dx < b.dx
    end)
    return out
end

-- block yang dikerjakan: pilihan, atau otomatis = block pertama (dari seed di tas) yang masih ada stoknya
function P.Farm.Candidates()
    local out, seen = {}, {}
    for _, sid in ipairs(P.seedList()) do
        local b = blockOfSeed(sid)
        if b and not seen[b] then seen[b] = true out[#out + 1] = b end
    end
    return out
end

function P.Farm.Block()
    if P.Farm.BlockId then return P.Farm.BlockId end
    for _, b in ipairs(P.Farm.Candidates()) do
        if invCount(b) > 0 then return b end
    end
end

function P.Farm.SeedOf(blockId)
    for _, sid in ipairs(P.seedList()) do
        if blockOfSeed(sid) == blockId then return sid end
    end
end

-- balik persis ke posisi farm
function P.Farm.Home(cond)
    local bp = P.Farm.Pos
    if not bp then return false end
    if dropCentered(bp.x, bp.y) then return true end
    if not hookInput() then return false end
    local s = playerState()
    if not s or s.dead then return false end
    local ok = true
    if not (floor(s.x) == bp.x and floor(s.y - 0.475) == bp.y and s.grounded) then
        local prev = MoveCond
        MoveCond = cond
        Input.active = true
        ok = walkToTile(bp.x, bp.y, 45, cond)
        MoveCond = prev
    end
    if ok then
        for _ = 1, 2 do
            if alignDrop(bp.x, bp.y, nil, cond) then break end
        end
    end
    releaseInput()
    Input.active = false
    return dropCentered(bp.x, bp.y)
end

-- ---------- Donation Box ----------
function P.Farm.FindBoxes()
    local w, list, isBox = Refs.World, {}, {}
    if not w or type(w.fg) ~= "table" then return list end
    for y = 0, w.h - 1 do
        local row = w.fg[y]
        if row then
            for x = 0, w.w - 1 do
                local id = row[x]
                if id and id ~= 0 then
                    local v = isBox[id]
                    if v == nil then
                        v = string.find(string.lower(tostring(itemName(id) or "")), "donation", 1, true) ~= nil
                        isBox[id] = v
                    end
                    if v then list[#list + 1] = { x = x, y = y, id = id } end
                end
            end
        end
        if y % 20 == 0 then task.wait() end
    end
    return list
end

function P.Farm.NetAsk(tbl)
    local Net, F = Refs.Net, P.Farm
    if not (type(Net) == "table" and type(Net.donation) == "table" and type(Net.donation.send) == "function"
        and type(Net.donAnswer) == "table" and type(Net.donAnswer.listen) == "function") then
        return nil, "Net.donation tidak tersedia di game ini"
    end
    F.Inbox = F.Inbox or {}
    if not F.Listening then
        F.Listening = pcall(Net.donAnswer.listen, function(msg)
            if type(msg) == "table" and msg.seq then F.Inbox[msg.seq] = msg end
        end)
    end
    if not F.Listening then return nil, "gagal memasang listener donAnswer" end
    F.Seq = (F.Seq or 50000) + 1
    local seq = F.Seq
    tbl.seq = seq
    F.Inbox[seq] = nil
    local sent = {}
    for k, v in pairs(tbl) do sent[#sent + 1] = k .. "=" .. tostring(v) end
    P.Farm.Log("NET donation.send " .. table.concat(sent, ","))
    local okS, errS = pcall(Net.donation.send, tbl)
    if not okS then return nil, "send gagal: " .. tostring(errS) end
    local t0 = os.clock()
    while os.clock() - t0 < 4 do
        if F.Inbox[seq] then return F.Inbox[seq] end
        task.wait(0.05)
    end
    return nil, "tidak ada balasan dalam 4 detik"
end

function P.Farm.GoNear(box, cond)
    local s = playerState()
    if not s then return false, "karakter tidak terbaca" end
    local d = math.sqrt((box.x + 0.5 - s.x) ^ 2 + (box.y + 0.5 - (s.y - 0.475)) ^ 2)
    if d <= reach() - 0.4 then return true end
    if not hookInput() then return false, "input belum siap" end
    local prev = MoveCond
    MoveCond = cond
    Input.active = true
    for _, dx in ipairs({ -1, 1, -2, 2, -3, 3 }) do
        if cond() and standable(box.x + dx, box.y) and walkToTile(box.x + dx, box.y, 15, cond) then
            task.wait(0.4)
            MoveCond = prev
            releaseInput()
            Input.active = false
            return true
        end
    end
    MoveCond = prev
    releaseInput()
    Input.active = false
    return false, "tidak bisa jalan ke dekat box"
end

-- kirim satu hadiah (BoxAt seed) ke Donation Box terdekat yang mau menerima. true kalau berhasil
function P.Farm.Donate(seedId, cond)
    local F = P.Farm
    if F.Busy then return false, "sedang berjalan" end
    F.Busy = true
    local ok, res, why = pcall(function()
        local c = F.BoxCache
        local boxes
        if c and c.world == Refs.World and os.clock() - c.t < 60 and #c.list > 0 then
            boxes = c.list
        else
            boxes = P.Farm.FindBoxes()
            F.BoxCache = { world = Refs.World, list = boxes, t = os.clock() }
        end
        if #boxes == 0 then return false, "tidak ada Donation Box di world ini" end
        F.BoxBad = F.BoxBad or {}
        local s = playerState()
        local cx, cy = s and s.x or 0, s and (s.y - 0.475) or 0
        for _, b in ipairs(boxes) do b.d = math.sqrt((b.x + 0.5 - cx) ^ 2 + (b.y + 0.5 - cy) ^ 2) end
        table.sort(boxes, function(a, b) return a.d < b.d end)
        local n = max(1, min(200, F.BoxAt))
        for _, box in ipairs(boxes) do
            local key = box.x .. "," .. box.y
            if cond() and (F.BoxBad[key] or 0) <= os.clock() then
                local okN, eN = P.Farm.GoNear(box, cond)
                if not okN then
                    F.BoxBad[key] = os.clock() + 120
                    F.Msg = ("Box (%d,%d): %s"):format(box.x, box.y, tostring(eN))
                else
                    local r1, e1 = P.Farm.NetAsk({ x = box.x, y = box.y })
                    local v = r1 and r1.view
                    if not r1 then
                        F.BoxBad[key] = os.clock() + 120
                        F.Msg = ("Box (%d,%d): gagal dibuka: %s"):format(box.x, box.y, tostring(e1))
                    elseif type(v) == "table" and type(v.count) == "number" and type(v.max) == "number" and v.count >= v.max then
                        F.BoxBad[key] = os.clock() + 120 -- box penuh
                    else
                        local before = invCount(seedId)
                        local r2 = P.Farm.NetAsk({ x = box.x, y = box.y, n = n, note = "", give = seedId })
                        if r2 and type(r2.given) == "table" and r2.given.id == seedId then
                            local gotN = tonumber(r2.given.n) or n
                            F.Donated = F.Donated + gotN
                            task.wait(0.25)
                            if invCount(seedId) >= before then pcall(function() Refs.Inv:remove(seedId, gotN) end) end
                            return true, ("Donasi %s x%d ke box (%d,%d)"):format(itemName(seedId), gotN, box.x, box.y)
                        end
                        F.BoxBad[key] = os.clock() + 120
                    end
                end
            end
        end
        return false, "semua Donation Box ditolak / penuh"
    end)
    F.Busy = false
    if not ok then return false, tostring(res) end
    return res, why
end

-- ---------- isi ulang block dari tile isi-ulang ----------
function P.Farm.RefillRun(blockId, cond)
    local before = invCount(blockId)
    if not hookInput() then return 0 end
    for _, t in ipairs(P.Farm.RefillTiles) do
        if not cond() or invCount(blockId) >= 200 then break end
        P.Status = ("Farmable: isi ulang %s di (%d,%d)"):format(itemName(blockId), t.x, t.y)
        local prev = MoveCond
        MoveCond = cond
        Input.active = true
        walkToTile(t.x, t.y, 30, cond)
        MoveCond = prev
        collectLoop({
            filter = function(d)
                return d.id == blockId and d.x >= t.x - 0.9 and d.x < t.x + 1.9 and d.y >= t.y - 3.9 and d.y < t.y + 2
            end,
            full = function() return invCount(blockId) >= 200 end,
            maxSec = 25, waitPending = true, label = "Isi ulang block",
        })
    end
    releaseInput()
    Input.active = false
    return invCount(blockId) - before
end

-- ---------- loop utama (dipanggil dari step() selama P.Farm.On) ----------
function P.Farm.Step()
    local F = P.Farm
    local s = playerState()
    if not s or s.dead then P.Status = "Farmable: menunggu karakter" task.wait(0.4) return end
    if not F.Pos then P.Status = "Farmable: simpan posisi farm dulu (tab Farmable)" task.wait(0.6) return end
    local tiles = P.Farm.Tiles()
    if #tiles == 0 then P.Status = "Farmable: pilih tile grid dulu (tab Farmable)" task.wait(0.6) return end
    if not hookInput() then P.Status = "Farmable: WorldMenu.isDown tidak tersedia" task.wait(1) return end
    local stopCollector = startGridCollector(tiles)
    local idle, homeFail, lastGf = 0, 0, nil
    task.spawn(function() -- catat setiap perubahan status (place / break / jalan / donasi)
        local last
        while live() and F.On do
            if P.Status ~= last then last = P.Status P.Farm.Log(last) end
            task.wait(0.4)
        end
    end)
    while live() and F.On do
        local blockId = P.Farm.Block()
        if not blockId then
            P.Status = "Farmable: tidak ada block (pilih block / isi tas)"
            task.wait(1)
        else
            local gf = gridFilter(blockId, tiles)
            lastGf = gf
            local seed = P.Farm.SeedOf(blockId)
            -- 1) seed penuh -> Donation Box
            if F.SeedBox and seed and invCount(seed) >= F.BoxAt and os.clock() >= F.BoxOffUntil then
                P.Status = "Farmable: seed " .. itemName(seed) .. " ke Donation Box..."
                local okD, why = P.Farm.Donate(seed, live)
                F.Msg = tostring(why or "-")
                if not okD then F.BoxOffUntil = os.clock() + 60 end
                if not live() then break end
            end
            -- 2) block menipis / habis -> isi ulang dari tile isi-ulang
            local stock = invCount(blockId)
            if (stock <= 0 or (F.Refill and stock <= F.RefillAt)) and #F.RefillTiles > 0 and os.clock() >= (F.RefillOffUntil or 0) then
                local got = P.Farm.RefillRun(blockId, live)
                if got <= 0 then F.RefillOffUntil = os.clock() + 30 end
                if not live() then break end
            end
            if invCount(blockId) <= 0 then
                P.Status = "Farmable: block habis (isi tas atau tambah tile isi-ulang)"
                task.wait(1.5)
            elseif not P.Farm.Home(live) then
                homeFail = homeFail + 1
                P.Status = "Farmable: gagal balik ke posisi farm (" .. homeFail .. ")"
                task.wait(0.5)
                if homeFail >= 6 then F.Msg = "Gagal balik ke posisi farm" end
            else
                homeFail = 0
                local acted = breakRound(blockId, tiles, gf)
                F.Rounds = F.Rounds + 1
                if live() and #matchDrops(gf, os.clock(), false) > 0 then
                    collectLoop({ filter = gf, maxSec = 10, emptyRounds = 1, label = "Ambil drop grid" })
                end
                if acted then
                    idle = 0
                else
                    idle = idle + 1
                    if idle >= 3 then P.Status = "Farmable: tile grid tidak bisa dipakai (jauh / terhalang)" end
                    task.wait(idle >= 3 and 1 or 0.3)
                end
            end
        end
    end
    if live() and lastGf then
        collectLoop({ filter = lastGf, maxSec = 6, emptyRounds = 2, label = "Ambil drop terakhir" })
    end
    stopCollector()
    releaseInput()
    Input.active = false
    MoveCond = live
    task.wait(0.2)
end

function P.Farm.Start()
    P.Farm.Halted, P.Farm.Since = false, os.time()
    P.Farm.Log(("START block=%s pos=%s grid=%d seedBox=%s refill=%s"):format(tostring(P.Farm.BlockId), P.Farm.Pos and (P.Farm.Pos.x .. "," .. P.Farm.Pos.y) or "-",
        #P.Farm.Tiles(), tostring(P.Farm.SeedBox), tostring(P.Farm.Refill)))
    -- serah-terima bersih: kalau mode tanam sedang jalan, hentikan dulu (P.Start menunggu loop lama selesai)
    if P.Running and not P.Farm.On then P.Stop() end
    P.Farm.On = true
    P.Farm.Msg = "-"
    P.Start(false)
end

function P.Farm.StopAll()
    P.Stop() -- mode Farmable sengaja tetap tercatat: setelah rejoin yang dilanjutkan adalah mode terakhir yang aktif
end

local function step()
    local w = Refs.World
    local s = playerState()
    if not w or not s or s.dead then P.Status = "Menunggu karakter / world..." task.wait(0.3) return end
    if P.Farm.On then return P.Farm.Step() end -- mode Auto Farmable

    -- cek sekali saat START: tidak ada pohon siap panen tapi ada blok di titik drop -> langsung fase break
    if P.StartCheck then
        P.StartCheck = false
        if P.Config.BreakPhase and breakReady() and s.grounded then
            if not Refs.Trees then findTreeRefs() end
            if Refs.Trees then
                local sx0, sy0 = startNode(s)
                local rowY = harvestScan(floor(s.x), floor(s.y - 0.475), sy0 * w.w + sx0)
                if not live() then return end
                local stock = (rowY == nil) and dropStockId() or nil
                if stock then
                    if not P.Config.SeedId then
                        -- mode Auto: daftarkan seed dari blok ini supaya harvestBlocks/pickBreakBlock mengenalinya
                        local it = ItemDB[stock + 1]
                        if type(it) == "table" and it.kind == "seed" and blockOfSeed(stock + 1) == stock then
                            P.Got[stock + 1] = true
                        end
                    end
                    P.Post = "BREAK"
                    P.Status = "Tidak ada pohon siap & ada blok di titik drop: langsung fase break"
                    return
                end
            end
        end
    end

    -- blok hasil panen hampir penuh: drop ke titik drop yang ditandai
    if dropDue() then
        if not s.grounded then task.wait(0.05) return end
        if P.Config.RespawnBeforeDrop ~= false and dropPointOk() then
            P.Status = "Blok penuh (200): respawn dulu, lalu ke titik drop"
            if respawnAndWait(live) then
                P.Respawns = P.Respawns + 1
                resetCaches() -- Snap tetap dipertahankan
            end
            if not live() then return end
        end
        doDrop()
        return
    end
    if not dropPointOk() and os.clock() - (P.DropWarnAt or 0) > 30 and #dropList() > 0 then
        P.DropWarnAt = os.clock()
        P.Status = "Blok penuh tapi titik drop belum diatur (tekan Set titik drop)"
    end

    -- v1.5.45: seed penuh saat panen -> drop di titik seed, lalu lanjut panen
    if P.SeedFull() then
        if not s.grounded then task.wait(0.05) return end
        P.DropSeeds()
        return
    end

    -- pasca panen: drop SEMUA blok hasil panen ke titik drop, lalu fase break (stok diambil lagi dari titik drop)
    if P.Post then
        if not s.grounded then task.wait(0.05) return end
        if P.Post == "DROP" then
            if dropPointOk() and os.clock() >= (P.DropOffUntil or 0) and #dropList(1) > 0 then
                doDrop(1)
                return
            end
            P.Post = "BREAK"
        end
        if P.Post == "BREAK" then
            breakPhase()
            if not live() then return end -- dihentikan: Post tetap BREAK, LANJUT meneruskan fase break
            -- stok masih ada tapi break berhenti (grid tidak bisa dipakai dll): jangan balik break terus-menerus
            if dropStockId() then P.BreakStockOff = os.clock() + 120 end
            if seedPointOk() and os.clock() >= (P.SeedFetchOffUntil or 0) and seedStockAt() > 0 then
                fetchSeeds() -- seed hasil break diambil lagi dari titik seed untuk ditanam
                if not live() then return end
            end
            P.SeedParked = false
            P.Post = nil
            if live() then
                if waitSeedsAfterRespawn() then
                    P.Phase, emptyDone = "PLANT", false
                    P.Status = "Fase break selesai; lanjut tanam"
                else
                    P.Phase, emptyDone = "HARVEST", true -- tidak ada seed: tunggu di fase panen
                    P.Status = "Fase break selesai; belum ada seed, menunggu panen"
                end
            end
            return
        end
    end

    -- v1.5.44: masih ada blok di titik drop -> lanjutkan break dulu, jangan tanam
    if P.Phase == "PLANT" and P.Config.BreakPhase and s.grounded and os.clock() >= (P.BreakStockOff or 0)
        and breakReady() and breakStockReady() then
        P.Post = "BREAK"
        P.Status = "Masih ada blok di titik drop: lanjut break dulu, belum tanam"
        return
    end

    local id = pickSeed()
    if P.Phase == "PLANT" then
        if id then
            emptyDone = false
            if not s.grounded then task.wait(0.05) return end
            local r = plantStep(s, id)
            -- v1.5.44: semua tempat tanam penuh & seed masih sisa -> simpan di titik seed
            if r == "full" and live() then parkSeeds() end
            return
        end
        -- v1.5.44: sisa seed baru saja disimpan di titik seed: jangan diambil lagi, tunggu panen
        if P.SeedParked then
            P.Phase = "HARVEST"
            if not Refs.Trees then findTreeRefs() end
            return
        end
        -- Seed habis: kalau ada stok di titik seed, ambil dulu (lanjut tanam)
        if seedPointOk() and os.clock() >= (P.SeedFetchOffUntil or 0) and seedStockAt() > 0 then
            P.Status = "Seed habis: ambil seed dari titik seed"
            fetchSeeds()
            if not live() then return end
            if pickSeed() then emptyDone = false return end
            P.SeedFetchOffUntil = os.clock() + 60 -- gagal: jangan diulang terus
        end
        -- Seed habis: respawn SATU KALI untuk mengambil stok berikutnya.
        if not emptyDone then
            emptyDone, lastRespawn = true, os.clock()
            P.Status = "Seed habis: respawn ke spawn point..."
            if respawnAndWait(live) then
                P.Respawns = P.Respawns + 1
                resetCaches()
                if waitSeedsAfterRespawn() then
                    emptyDone = false
                    P.Status = "Seed ditemukan setelah respawn; lanjut tanam"
                else
                    P.Phase = "HARVEST"
                    P.Status = "Stok seed habis; masuk mode menunggu harvest"
                    if not Refs.Trees then findTreeRefs() end
                end
            else
                P.Status = "Respawn gagal: " .. tostring(RespawnWhy or "tidak diketahui")
                task.wait(1)
            end
        else
            -- Jangan respawn berulang saat stok sudah benar-benar habis.
            P.Phase = "HARVEST"
        end
        return
    end
    if P.Phase == "HARVEST" then
        if not s.grounded then task.wait(0.1) return end
        -- catat drop yang sudah ada SEBELUM panen mulai (supaya drop lama tidak ikut diambil)
        if not Snap or Snap.world ~= w.name then takeSnap() end
        local r, left, nextReady = harvestStep(s)
        -- semua pohon seed fokus sudah terpanen (tidak ada yang siap maupun masih tumbuh):
        -- ambil dulu drop hasil panen sampai blok penuh, baru respawn.
        -- Pohon yang data waktunya tidak terbaca (nextReady nil) tidak ditunggu selamanya.
        local nothingToWait = (left == 0) or (nextReady == nil)
        local haveWork = P.Harvested > (P.HarvestMark or 0)
            or (P.Config.BreakPhase and dropPointOk() and os.clock() >= (P.DropOffUntil or 0) and #dropList(1) > 0)
        if r == "idle" and nothingToWait and haveWork then
            if P.Config.CollectFirst ~= false and not P.CollectDone then
                collectHarvest()
                if not live() then return end -- dihentikan: CollectDone tetap false, LANJUT meneruskan ambil drop
                P.CollectDone = true
            end
            P.Status = "Semua pohon terpanen: respawn..."
            if respawnAndWait(live) then
                P.Respawns = P.Respawns + 1
                P.HarvestMark = P.Harvested
                P.CollectDone = false
                Snap = nil
                resetCaches()
                P.Post = P.Config.BreakPhase and "DROP" or nil
                if not P.Post and P.SeedParked and seedPointOk() and seedStockAt() > 0 then
                    fetchSeeds() -- fase break mati: seed yang disimpan diambil lagi untuk ditanam
                end
                P.SeedParked = false
                if P.Post then
                    -- langsung jalan ke titik drop; ada / tidaknya seed ditentukan setelah fase break
                    P.Status = "Respawn selesai: jalan ke titik drop"
                elseif waitSeedsAfterRespawn() then
                    P.Phase, emptyDone = "PLANT", false
                    P.Status = "Respawn selesai; mulai siklus tanam"
                else
                    emptyDone = true -- stok kosong: jangan respawn lagi, tunggu di fase panen
                    P.Status = "Respawn selesai; belum ada seed, menunggu"
                end
            else
                P.Status = "Respawn gagal: " .. tostring(RespawnWhy or "tidak diketahui")
                task.wait(1)
            end
        end
        return
    end
end

function P.Start(fresh)
    if P.Running then return end
    if P.LoopActive then
        -- proses sebelumnya belum selesai berhenti: tunggu dulu supaya tidak ada dua loop
        P.Status = "Menunggu proses sebelumnya berhenti..."
        task.spawn(function()
            local t0 = os.clock()
            while P.LoopActive and alive() and os.clock() - t0 < 10 do task.wait(0.1) end
            if alive() and not P.LoopActive then P.Start(fresh) end
        end)
        return
    end
    if not Refs.World then P.Status = "Data game belum siap" return end
    if fresh or not P.HasState then
        -- dari awal: semua tahap & catatan direset
        P.Phase, P.Post = "PLANT", nil
        P.SeedParked, P.BreakStockOff = false, 0
        Snap, P.CollectDone, emptyDone = nil, false, false
        P.HarvestMark = P.Harvested
        P.DropOffUntil = 0
        P.StartCheck = true
        resetCaches()
        P.Status = "Mulai dari awal"
    else
        -- lanjut: tahap terakhir (Phase / Post / Snap / CollectDone) dipertahankan
        P.StartCheck = false
        P.Status = "Lanjut: " .. tostring(P.Post or P.Phase)
    end
    P.HasState = true
    P.Running, P.WantRun, P.UserStop = true, false, false
    P.Dropping = false
    startAutoCollector()
    P.LoopActive = true
    task.spawn(function()
        while alive() and P.Running do
            if P.Reconnecting then
                task.wait(0.3) -- reconnect sedang masuk world lagi; tahap terakhir tetap tersimpan
            else
                local ok, err = pcall(step)
                if not ok then
                    P.Status = "Error: " .. tostring(err):sub(1, 120)
                    warn("[T-0R] " .. tostring(err))
                    task.wait(1)
                end
            end
        end
        releaseInput()
        Input.active = false
        P.LoopActive = false
        if alive() then P.Status = "Berhenti" end
    end)
end

function P.Restart() -- Stop (kalau jalan) lalu mulai dari awal
    P.Stop()
    P.Start(true)
end

function P.Stop() P.Running, P.WantRun, P.UserStop = false, false, true end

---------------------------------------------------------------------
-- AUTO RECONNECT (dirombak v1.5.33) + ANTI AFK / ANTI DISCONNECT
--   * Terlempar dari world (event WorldClosed) ATAU berada di luar world (nama world kosong): script TIDAK mati,
--     langsung masuk lagi ke world tujuan lewat menu game (tanpa jeda tetap, tanpa batas percobaan, jeda antar
--     percobaan 0.3s -> maks 6s), lalu referensi game dipulihkan dan kerja dilanjutkan dari tahap terakhir.
--   * Anti AFK: Player.Idled + ping berkala tiap 4 menit (kick idle Roblox = 20 menit).
-- Dibungkus fungsi sendiri: file ini sudah mendekati batas 200 local di level atas.
---------------------------------------------------------------------
do (function()
    local RJ = { last = "", count = 0, busy = false, status = "-", conns = {} }
    P.RJ = RJ
    local AFK = { conns = {}, count = 0, last = os.clock() }
    P.AFK = AFK

    local function inWorldName()
        local w = Refs.World
        local n = w and rawget(w, "name")
        return type(n) == "string" and n or ""
    end

    function RJ.target()
        local t = tostring(P.Config.ReconnectWorld or ""):upper()
        t = t:gsub("[^A-Z0-9]", "")
        if t ~= "" then return t end
        return RJ.last
    end

    -- ---------- layar pilih world (GUI): kolom "World Name" + tombol "Enter World" ----------
    local function guiShown(g)
        local o = g
        while o and o ~= game do
            if o:IsA("GuiObject") and not o.Visible then return false end
            if o:IsA("ScreenGui") and not o.Enabled then return false end
            o = o.Parent
        end
        return true
    end
    local function isOwn(d) -- bagian dari UI script ini sendiri: jangan dianggap layar pilih world
        local o = d
        while o and o ~= game do
            if o.Name == "T0RPlant" then return true end
            o = o.Parent
        end
        return false
    end
    local function labelText(d)
        if d:IsA("TextLabel") or d:IsA("TextButton") then return d.Text end
        if d:IsA("TextBox") then return tostring(d.PlaceholderText or "") .. " " .. tostring(d.Text or "") end
        return nil
    end
    -- ringkasan kolom & tombol yang tampil (untuk diagnosa kalau layar pilih world tidak terbaca)
    local function lobbyDiag()
        local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if not pg then return "PlayerGui kosong" end
        local boxes, btns = {}, {}
        for _, d in ipairs(pg:GetDescendants()) do
            if not isOwn(d) then
                if d:IsA("TextBox") and #boxes < 3 and guiShown(d) then
                    boxes[#boxes + 1] = (d.Name .. "/" .. tostring(d.PlaceholderText or "")):sub(1, 28)
                elseif d:IsA("TextButton") and #btns < 4 and guiShown(d) then
                    local t = tostring(d.Text or "")
                    if t ~= "" then btns[#btns + 1] = t:sub(1, 14) end
                end
            end
        end
        return ("kolom=[%s] tombol=[%s]"):format(table.concat(boxes, ","), table.concat(btns, ","))
    end
    local lobbyCache
    local function findLobby()
        local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if not pg then return nil end
        if lobbyCache and lobbyCache.box.Parent and guiShown(lobbyCache.box)
            and not (lobbyCache.fallback and inWorldName() ~= "") then return lobbyCache end
        lobbyCache = nil
        local lbl
        local all = pg:GetDescendants()
        for _, d in ipairs(all) do
            local t = labelText(d)
            if type(t) == "string" and t:lower():find("world name", 1, true) and guiShown(d) and not isOwn(d) then lbl = d break end
        end
        if not lbl then -- cadangan: cari tombol "Enter World" yang tampil
            for _, d in ipairs(all) do
                local t = labelText(d)
                if type(t) == "string" and t:lower():find("enter world", 1, true) and guiShown(d) and not isOwn(d) then lbl = d break end
            end
        end
        if not lbl and inWorldName() == "" then
            -- v1.5.41: teks layar pilih world bisa berupa huruf gambar (tidak terbaca). Cadangan: satu-satunya kolom ketik
            -- yang tampil di luar world (bukan UI script ini, bukan kolom chat) dianggap kolom "World Name".
            for _, d in ipairs(all) do
                if d:IsA("TextBox") and guiShown(d) and not isOwn(d) then
                    local chat = tostring(d.PlaceholderText or ""):lower():find("message", 1, true) ~= nil
                    local o = d
                    while o and o ~= pg and not chat do
                        local ln = o.Name:lower()
                        if ln:find("chat", 1, true) or ln:find("message", 1, true) then chat = true end
                        o = o.Parent
                    end
                    if not chat then
                        local fb
                        local root = d.Parent
                        for _ = 1, 3 do
                            if not root then break end
                            for _, b in ipairs(root:GetDescendants()) do
                                if (b:IsA("TextButton") or b:IsA("ImageButton")) and guiShown(b) then
                                    local t = b:IsA("TextButton") and b.Text or ""
                                    for _, c in ipairs(b:GetDescendants()) do
                                        if c:IsA("TextLabel") then t = t .. " " .. c.Text end
                                    end
                                    if t:lower():find("enter", 1, true) then fb = b break end
                                end
                            end
                            if fb then break end
                            root = root.Parent
                        end
                        lobbyCache = { box = d, btn = fb, fallback = true }
                        return lobbyCache
                    end
                end
            end
        end
        if not lbl then return nil end
        local box, btn
        local root = lbl.Parent
        for _ = 1, 4 do
            if not root then break end
            for _, d in ipairs(root:GetDescendants()) do
                if not box and d:IsA("TextBox") and guiShown(d) then box = d end
                if not btn and (d:IsA("TextButton") or d:IsA("ImageButton")) and guiShown(d) then
                    local t = d:IsA("TextButton") and d.Text or ""
                    local own = ""
                    for _, c in ipairs(d:GetDescendants()) do if c:IsA("TextLabel") then own = own .. " " .. c.Text end end
                    if (t .. own):lower():find("enter", 1, true) then btn = d end
                end
            end
            if box then break end
            root = root.Parent
        end
        if not box then return nil end
        lobbyCache = { box = box, btn = btn }
        return lobbyCache
    end
    local function fireSig(sig)
        local n = 0
        if type(getconnections) == "function" then
            local ok, cs = pcall(getconnections, sig)
            if ok and type(cs) == "table" then
                for _, c in ipairs(cs) do
                    if pcall(function() c:Fire() end) then n = n + 1 end
                end
            end
        end
        return n
    end
    local function enterViaGui(name)
        local lb = findLobby()
        if not lb then return false, "layar pilih world tidak terbaca" end
        local box, btn = lb.box, lb.btn
        pcall(function() box:CaptureFocus() end)
        box.Text = name
        task.wait(0.15)
        local fired = fireSig(box.FocusLost)
        if type(firesignal) == "function" then
            pcall(firesignal, box.FocusLost, true)
        end
        pcall(function() box:ReleaseFocus(true) end)
        if btn then
            task.wait(0.15)
            if fireSig(btn.MouseButton1Click) + fireSig(btn.Activated) == 0 and type(firesignal) == "function" then
                pcall(firesignal, btn.MouseButton1Click)
                pcall(firesignal, btn.Activated)
            end
        end
        local t0 = os.clock()
        while alive() and os.clock() - t0 < 8 do
            if not findLobby() or inWorldName() == name then return true end
            task.wait(0.15)
        end
        return false, "klik Enter World tidak berhasil"
    end

    -- masuk world lewat menu game (sama seperti ketik nama world lalu Enter), port enterWorld n4th-main
    local function enterViaMenu(name)
        local w = Refs.World
        if name == "" then return false, "nama world tidak diketahui" end
        if not w then return false, "data game belum terbaca (belum di dalam world)" end
        local oldFg = rawget(w, "fg")
        local done = false
        for _, m in ipairs({ Refs.GMenu or false, Refs.Menu or false }) do
            if m and type(rawget(m, "enter")) == "function" then
                local ok, res, msg, hopping = pcall(m.enter, name)
                if not ok then return false, tostring(res) end
                if hopping == true then return false, tostring(msg), true end
                if res == false then return false, tostring(msg) end
                done = true
                break
            end
        end
        if not done then
            if type(rawget(w, "enter")) ~= "function" then return false, "fungsi masuk world tidak ketemu" end
            local ok, res, msg, hopping = pcall(w.enter, name)
            if not ok then return false, tostring(res) end
            if hopping == true then return false, tostring(msg), true end
            if not res then return false, tostring(msg) end
        end
        local t0 = os.clock()
        while alive() and os.clock() - t0 < 8 do
            if rawget(w, "fg") ~= oldFg or inWorldName() == name then return true end
            task.wait(0.1)
        end
        return false, "world penuh / dikunci / gagal"
    end

    local function enterWorld(name)
        local ok1, err1, hop = false, nil, false
        if findLobby() then
            -- sedang di layar pilih world: isi kolom & tekan Enter World dulu, menu game sebagai cadangan
            ok1, err1 = enterViaGui(name)
            if ok1 then return true end
        end
        local ok2, err2, hop2 = enterViaMenu(name)
        if ok2 then return true end
        if not findLobby() then
            return false, tostring(err2 or err1) .. " | lobby tidak terbaca: " .. lobbyDiag(), hop2
        end
        local ok3, err3 = enterViaGui(name)
        if ok3 then return true end
        return false, tostring(err3 or err2 or err1)
    end

    -- referensi game basi (tabel World / State / Inventori berganti): cari ulang semuanya
    local function rescanRefs()
        pcall(unhookInput)
        for _, k in ipairs({ "World", "Inv", "State", "Hud", "Gems", "Net", "Menu", "GMenu", "SetTile", "Punch", "Trees" }) do
            Refs[k] = nil
        end
        Drops.list, Drops.update = nil, nil
        local ok = pcall(scanGame)
        pcall(findTreeRefs)
        pcall(findDropList)
        return ok
    end
    RJ.rescan = rescanRefs

    -- karakter hidup, berpijak, dan world sudah bernama
    local function waitReady(maxSec)
        local t0 = os.clock()
        while alive() and os.clock() - t0 < maxSec do
            local s = playerState()
            if inWorldName() ~= "" and s and not s.dead and s.grounded then return true end
            task.wait(0.2)
        end
        return false
    end

    function RJ.rejoin(reason, waitOut)
        if RJ.busy or P.Config.AutoReconnect == false then return end
        RJ.busy = true
        local wasRunning = P.Running
        if wasRunning then P.Reconnecting = true end -- loop utama & collector jeda; tahap terakhir tetap tersimpan
        releaseInput()
        Input.active = false
        task.spawn(function()
            local function finish()
                P.Reconnecting = false
                RJ.busy = false
            end
            if waitOut then -- beri game waktu keluar dari world (animasi pintu), maks 2.5 dtk
                local t0 = os.clock()
                while alive() and inWorldName() ~= "" and os.clock() - t0 < 2.5 do task.wait(0.1) end
            end
            local target = RJ.target()
            if target == "" then
                RJ.status = "World tujuan belum diketahui (isi 'World tujuan' atau masuk world dulu)"
                finish()
                return
            end
            local try, pause, ok = 0, 0.3, false
            while alive() and P.Config.AutoReconnect ~= false do
                try = try + 1
                RJ.status = ("%s: masuk %s (percobaan %d)"):format(reason, target, try)
                if wasRunning then P.Status = RJ.status end
                if inWorldName() == target and playerState() and not findLobby() then ok = true break end
                local e, err = enterWorld(target)
                if e then ok = true break end
                RJ.status = ("Gagal masuk %s: %s (percobaan %d)"):format(target, tostring(err), try)
                if try == 3 then rescanRefs() end -- mungkin referensi game sudah basi
                task.wait(pause)
                pause = math.min(6, pause * 1.6)
            end
            if ok then
                task.wait(0.5)
                if not waitReady(6) then
                    rescanRefs()
                    waitReady(20)
                end
                -- pulihkan referensi & cache untuk world yang baru dimasuki
                pcall(unhookInput)
                pcall(hookInput) -- bungkus ulang isDown yang sekarang
                resetCaches()
                Drops.list, Drops.update = nil, nil
                pcall(findDropList)
                if Snap then -- catatan drop lama hanya dipakai kalau uid drop yang sama masih ada
                    local keep = false
                    if Snap.world == inWorldName() and Drops.list then
                        for _, d in ipairs(Drops.list) do
                            if type(d) == "table" and d.uid ~= nil and Snap.uids[d.uid] then keep = true break end
                        end
                    end
                    if not keep then Snap = nil end
                end
                pcall(findTreeRefs)
                MoveCond = live
                releaseInput()
                Input.active = false
                RJ.count = RJ.count + 1
                RJ.status = ("Masuk lagi berhasil (%dx): %s"):format(RJ.count, target)
                if wasRunning then P.Status = "Masuk lagi berhasil; lanjut dari tahap terakhir" end
            end
            finish()
        end)
    end

    function RJ.onClosed()
        RJ.rejoin("Terlempar dari world", true)
    end

    -- pasang pendengar WorldClosed (dipanggil setelah data game terbaca)
    function RJ.hook()
        if RJ.hooked then return end
        local hooked = false
        local net = Refs.Net
        if type(net) == "table" and type(net.on) == "function" and type(net.EVENTS) == "table" and net.EVENTS.WorldClosed then
            -- Net.on hanya MENDENGAR; listener tidak bisa dilepas, jadi dicek alive()
            hooked = pcall(net.on, "WorldClosed", function() if alive() then RJ.onClosed() end end, function()
                return inWorldName()
            end)
        end
        if not hooked then
            local wr = ReplicatedStorage:FindFirstChild("WorldRemotes")
            local closed = wr and wr:FindFirstChild("WorldClosed")
            if closed and closed:IsA("RemoteEvent") then
                RJ.conns[#RJ.conns + 1] = closed.OnClientEvent:Connect(function()
                    if alive() then RJ.onClosed() end
                end)
                hooked = true
            end
        end
        RJ.hooked = hooked
    end

    -- pengawas: catat world terakhir; kalau di luar world > 1.5 dtk -> masuk lagi
    task.spawn(function()
        local outSince
        while alive() do
            task.wait(0.5)
            local n = inWorldName()
            local lobby = false
            if not RJ.busy then lobby = findLobby() ~= nil end
            RJ.dbg = ("world=%s lobby=%s tujuan=%s busy=%s"):format(n ~= "" and n or "-", tostring(lobby),
                RJ.target() ~= "" and RJ.target() or "-", tostring(RJ.busy))
            if n ~= "" and not lobby then
                RJ.last = n
                outSince = nil
            elseif (n == "" or lobby) and not RJ.busy and P.Config.AutoReconnect ~= false and RJ.target() ~= "" then
                outSince = outSince or os.clock()
                if os.clock() - outSince >= 1.5 then
                    outSince = nil
                    RJ.rejoin("Di luar world", false)
                end
            else
                outSince = nil
            end
        end
    end)

    -- ---------- JALAN ULANG OTOMATIS (tanpa executor) ----------
    -- Kalau game memindahkan kamu ke place lain (lobby) script lama hancur. queue_on_teleport menjalankan
    -- script lagi di place baru; AutoResume (T0R_state.json) lalu melanjutkan tahap terakhir, dan pengawas di atas
    -- memasukkan kamu ke world tujuan.
    do
        local q = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
            or (getgenv and getgenv().queue_on_teleport)
        RJ.relaunch = "tidak didukung executor"
        RJ.bootlog = ""
        pcall(function()
            if type(readfile) == "function" and type(isfile) == "function" and isfile("T0R_boot.log") then
                local lines = tostring(readfile("T0R_boot.log")):split("\n")
                RJ.bootlog = lines[#lines] or ""
            end
        end)
        if type(q) == "function" and not RJ.queued then
            local code = ([==[
local URL = "%s"
local L = {}
local function log(m)
    L[#L + 1] = os.date("%%H:%%M:%%S") .. " " .. tostring(m)
    pcall(writefile, "T0R_boot.log", table.concat(L, "\n"))
end
repeat task.wait() until game:IsLoaded()
log("antrian jalan, menunggu 2 dtk")
task.wait(2)
local src
for i = 1, 6 do
    local ok, r = pcall(function() return game:HttpGet(URL .. "?t=" .. tostring(os.time())) end)
    if ok and type(r) == "string" and #r > 1000 then src = r break end
    log("unduh gagal #" .. i .. ": " .. tostring(r):sub(1, 60))
    task.wait(2)
end
if not src and type(isfile) == "function" and isfile("T0R_main.lua") then
    local ok, r = pcall(readfile, "T0R_main.lua")
    if ok and type(r) == "string" and #r > 1000 then src = r log("pakai salinan lokal") end
end
if not src then log("tidak ada sumber script") return end
local f, e = (loadstring or load)(src)
if not f then log("compile gagal: " .. tostring(e):sub(1, 80)) return end
log("menjalankan script")
local ok, err = pcall(f)
if not ok then log("error: " .. tostring(err):sub(1, 80)) end
]==]):format(UPDATE_URL)
            -- salinan lokal sebagai cadangan kalau unduhan gagal
            task.spawn(function()
                task.wait(20) -- tunda: jangan bersaing dengan start-up
                if not alive() then return end
                local okH, body = pcall(function() return game:HttpGet(UPDATE_URL) end)
                if okH and type(body) == "string" and #body > 1000 and type(writefile) == "function" then
                    pcall(writefile, "T0R_main.lua", body)
                end
            end)
            if pcall(q, code) then
                RJ.queued = true
                RJ.relaunch = "aktif (jalan ulang otomatis setelah pindah place)"
            end
        end
        -- layar error "disconnected": coba masuk ulang ke place yang sama
        pcall(function()
            local GuiService = game:GetService("GuiService")
            local TeleportService = game:GetService("TeleportService")
            RJ.conns[#RJ.conns + 1] = GuiService.ErrorMessageChanged:Connect(function(msg)
                if not alive() or P.Config.AutoReconnect == false or tostring(msg or "") == "" then return end
                RJ.status = "Disconnect: " .. tostring(msg):sub(1, 60) .. " -> masuk ulang server"
                task.wait(1.5)
                for _ = 1, 5 do
                    if not alive() then return end
                    local ok = pcall(TeleportService.Teleport, TeleportService, game.PlaceId, LocalPlayer)
                    if ok then break end
                    task.wait(3)
                end
            end)
        end)
    end

    -- ---------- ANTI AFK / ANTI DISCONNECT ----------
    local VirtualUser = game:GetService("VirtualUser")
    local function poke()
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
        AFK.count = AFK.count + 1
        AFK.last = os.clock()
    end
    AFK.conns[#AFK.conns + 1] = LocalPlayer.Idled:Connect(function()
        if alive() and P.Config.AntiAfk ~= false then poke() end
    end)
    task.spawn(function() -- cadangan kalau Idled tidak pernah menyala di executor ini
        while alive() do
            task.wait(30)
            if P.Config.AntiAfk ~= false and os.clock() - AFK.last > 240 then poke() end
        end
    end)
end)() end

---------------------------------------------------------------------
-- SIMPAN / PULIHKAN STATE (tahan disconnect): file T0R_state.json
-- Disimpan tiap 1.5 dtk saat ada perubahan. Setelah rejoin + script dijalankan ulang (autoexec),
-- titik, grid, setelan, dan tahap terakhir dipulihkan; kalau saat itu sedang berjalan -> lanjut otomatis.
---------------------------------------------------------------------
local HttpService = game:GetService("HttpService")
-- v1.5.47: satu file per akun (dulu 2 akun di folder yang sama saling menimpa)
local STATE_FILE = "T0R_state_" .. tostring(LocalPlayer.UserId) .. ".json"
-- file akun ini; kalau belum ada, pakai file lama
function P.StatePath()
    if type(isfile) == "function" then
        local ok, has = pcall(isfile, STATE_FILE)
        if ok and not has then return "T0R_state.json" end
    end
    return STATE_FILE
end

local function stateSnapshot()
    local cfg = {}
    for k, v in pairs(P.Config) do
        local tv = type(v)
        if tv == "number" or tv == "boolean" or tv == "string" then cfg[k] = v end
    end
    local got = {}
    for sid in pairs(P.Got) do got[#got + 1] = sid end
    return {
        v = 2, userStop = P.UserStop == true, running = (P.Running or P.WantRun) and true or false, phase = P.Phase, post = P.Post,
        collectDone = P.CollectDone and true or false, harvestMark = P.HarvestMark, hasState = P.HasState and true or false,
        world = (P.RJ and P.RJ.last ~= "" and P.RJ.last) or (Refs.World and Refs.World.name) or nil,
        farm = P.Farm.Snapshot(), cfg = cfg, got = got, grid = P.Grid, blockPts = P.BlockPts, seedPts = P.SeedPts, brk = P.BreakPoint, title = P.Title,
        stats = { P.Planted, P.Harvested, P.Respawns, P.Dropped, P.Collected, P.Broken, P.Placed },
    }
end

local lastSaved
function P.SaveState()
    if P.NoSave or not P.StateLoaded or type(writefile) ~= "function" then return end
    local ok, enc = pcall(function() return HttpService:JSONEncode(stateSnapshot()) end)
    if ok and enc ~= lastSaved and pcall(writefile, STATE_FILE, enc) then lastSaved = enc end
end

function P.LoadState()
    if type(readfile) ~= "function" then return false end
    if type(isfile) == "function" then
        local okI, has = pcall(isfile, P.StatePath())
        if not (okI and has) then return false end
    end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(P.StatePath())) end)
    if not ok or type(data) ~= "table" then return false end
    if P.RJ and P.RJ.last == "" and type(data.world) == "string" and data.world ~= "" then P.RJ.last = data.world end
    for k, v in pairs(type(data.cfg) == "table" and data.cfg or {}) do
        if P.Config[k] ~= nil or k == "SeedId" then P.Config[k] = v end
    end
    local function pt(x) return type(x) == "table" and type(x.x) == "number" and type(x.y) == "number" and x or nil end
    for _, e in ipairs({ { P.BlockPts, data.blockPts, data.drop }, { P.SeedPts, data.seedPts, data.seed } }) do
        if #e[1] == 0 then -- data lama (satu titik) ikut dipindahkan
            for _, p in ipairs(type(e[2]) == "table" and e[2] or { e[3] }) do
                if pt(p) then p.fullUntil = nil e[1][#e[1] + 1] = p end
            end
        end
    end
    P.BreakPoint = P.BreakPoint or pt(data.brk)
    G.N4TH_PlantBreak = P.BreakPoint
    if type(data.grid) == "table" and next(P.Grid) == nil then
        for k, v in pairs(data.grid) do P.Grid[k] = v end
    end
    for _, sid in ipairs(type(data.got) == "table" and data.got or {}) do P.Got[sid] = true end
    if type(data.title) == "string" and not P.Title then P.SetTitle(data.title) end
    local st = type(data.stats) == "table" and data.stats or {}
    P.Planted, P.Harvested, P.Respawns, P.Dropped = st[1] or 0, st[2] or 0, st[3] or 0, st[4] or 0
    P.Collected, P.Broken, P.Placed = st[5] or 0, st[6] or 0, st[7] or 0
    P.HarvestMark = tonumber(data.harvestMark) or P.Harvested
    if data.hasState and (data.phase == "PLANT" or data.phase == "HARVEST") then
        P.Phase = data.phase
        P.Post = (data.post == "DROP" or data.post == "BREAK") and data.post or nil
        P.CollectDone = data.collectDone and true or false
        P.HasState = true
    end
    if type(data.farm) == "table" then pcall(P.Farm.Restore, data.farm) end
    P.UserStop = data.userStop == true
    -- v1.5.48: simpanan versi lama: saklar lanjut otomatis dinyalakan sekali lagi
    if (tonumber(data.v) or 1) < 2 then P.Config.AutoResume = true end
    -- satu-satunya penentu adalah saklar "Lanjut otomatis setelah rejoin"
    return P.HasState == true and not P.Farm.Halted
end

task.spawn(function()
    while alive() do
        task.wait(1.5)
        pcall(P.SaveState)
    end
end)

---------------------------------------------------------------------
-- GITHUB AUTO UPDATE
---------------------------------------------------------------------
-- v1.5.50: riwayat singkat + cek versi GitHub (hanya membaca, tidak memasang)
P.Changelog = {
    "v1.5.51: Farmable: Seed>Box OFF bawaan, catatan aksi terakhir (T0R_farm.log), berhenti otomatis kalau terputus cepat",
    "v1.5.50: info versi & catatan update (ketuk versi di header)",
    "v1.5.49: tab Farmable (auto farm grid, seed 200 ke Donation Box, isi ulang block)",
    "v1.5.48: lanjut otomatis setelah rejoin ditentukan saklar di tab Lain",
    "v1.5.47: simpanan terpisah per akun",
    "v1.5.46: banyak titik drop block & seed (maks 4000 per titik)",
    "v1.5.45: seed 200 saat panen di-drop ke titik seed",
}

function P.UpdateCheck()
    local ok, source = pcall(function() return game:HttpGet(UPDATE_URL .. "?t=" .. tostring(os.time())) end)
    if not ok or type(source) ~= "string" or #source < 100 then return false end
    local v = source:match('N4TH_VERSION%s*=%s*"([%w%.%-_]+)"')
    if not v then return false end
    local notes = {}
    for line in source:gmatch("[^\r\n]+") do
        local ver, txt = line:match("^%-%-%s+%*%s+v([%d%.]+):%s*(.+)$")
        if ver then
            notes[#notes + 1] = "v" .. ver .. ": " .. txt:sub(1, 150)
            if #notes >= 4 then break end
        end
        if not line:match("^%-%-") then break end -- hanya komentar di kepala file
    end
    P.Remote = { version = v, notes = notes }
    return true
end

task.spawn(function()
    task.wait(10)
    while alive() do
        pcall(P.UpdateCheck)
        task.wait(600)
    end
end)

local function fetchLatestScript()
    local ok, source = pcall(function()
        return game:HttpGet(UPDATE_URL)
    end)
    if not ok or type(source) ~= "string" or #source < 100 then
        return false, "Gagal mengambil script dari GitHub"
    end
    local remoteVersion = source:match('N4TH_VERSION%s*=%s*"([%w%.%-_]+)"')
        or source:match("N4TH_VERSION%s*=%s*'([%w%.%-_]+)'")
    if not remoteVersion then
        return false, "Versi tidak ditemukan di file GitHub"
    end
    if remoteVersion == N4TH_VERSION then
        return true, "Sudah versi terbaru (" .. remoteVersion .. ")", false
    end
    local compiler = loadstring or load
    if type(compiler) ~= "function" then return false, "loadstring tidak tersedia" end
    local chunk, compileErr = compiler(source)
    if type(chunk) ~= "function" then
        return false, "Compile gagal: " .. tostring(compileErr)
    end
    P.UpdateStatus = "Memasang versi " .. remoteVersion .. "..."
    P.NoSave = true
    P.Stop()
    task.wait(0.15)
    local ran, runErr = pcall(chunk)
    if not ran then return false, "Eksekusi update gagal: " .. tostring(runErr) end
    return true, "Update dijalankan: " .. remoteVersion, true
end

---------------------------------------------------------------------
-- WATERMARK NAMA @T-0R (hanya di layar sendiri)
---------------------------------------------------------------------
-- Nama asli (huruf gambar "BitmapText") disembunyikan, diganti teks beranimasi:
-- warna gradient mengalir + denyut halus. Pemain lain tetap melihat nama asli.
local TextService = game:GetService("TextService")
local RunService = game:GetService("RunService")
local NAME_BASE = "@T-0R"
local Misc = { CustomName = true, NameText = NAME_BASE }

-- Title tampilan (hanya di layar sendiri): jadi awalan nama, mis. "Legendary @T-0R"
local TITLE_OPTIONS = { "Legendary", "Dr.", "Bluename", "God of Mountain", "Patron", "Ashborn", "Sinful",
    "Supporter", "Grow4Good", "Frostborn", "Content Creator", "Ijoner", "Immortal", "Benefactor",
    "Sponsor", "Super Sponsor" }
function P.SetTitle(t)
    if type(t) ~= "string" then t = "" end
    t = t:gsub("^%s+", ""):gsub("%s+$", "")
    t = t:sub(1, 24)
    P.Title = t ~= "" and t or nil
    G.N4TH_PlantTitle = P.Title -- tahan sampai script dijalankan ulang
    Misc.NameText = P.Title and (P.Title .. " " .. NAME_BASE) or NAME_BASE
end
P.SetTitle(G.N4TH_PlantTitle)
local NameFx = { t0 = os.clock() }

local NAME_COLORS = ColorSequence.new({
    ColorSequenceKeypoint.new(0.00, Color3.fromRGB(170, 90, 255)),
    ColorSequenceKeypoint.new(0.25, Color3.fromRGB(60, 205, 255)),
    ColorSequenceKeypoint.new(0.50, Color3.fromRGB(255, 110, 210)),
    ColorSequenceKeypoint.new(0.75, Color3.fromRGB(60, 205, 255)),
    ColorSequenceKeypoint.new(1.00, Color3.fromRGB(170, 90, 255)),
})
local NAME_FONT = Enum.Font.FredokaOne

-- Cari tag nama di atas karakter sendiri: telusuri GUI (lewati "Tiles" yang isinya ribuan tile),
-- kumpulkan semua "BitmapText", pilih yang paling dekat ke tengah PlayerView (= karakter kita).
local lastTagPath = nil

-- Kumpulkan semua "BitmapText" di GameGui (lewati Tiles & container raksasa).
-- holder = induk BitmapText; letters = jumlah anak GuiObject di dalam BitmapText (huruf nama).
local function collectTags(root)
    local list = {}
    local function walk(o, depth)
        if depth > 10 then return end
        local kids = o:GetChildren()
        if #kids > 300 then return end
        for _, c in ipairs(kids) do
            if c.Name == "BitmapText" then
                if o:IsA("GuiObject") then
                    local letters = 0
                    for _, l in ipairs(c:GetChildren()) do
                        if l:IsA("GuiObject") then letters = letters + 1 end
                    end
                    list[#list + 1] = { holder = o, letters = letters }
                end
            elseif c.Name ~= "Tiles" then
                walk(c, depth + 1)
            end
        end
    end
    walk(root, 0)
    return list
end

-- Urutkan kandidat: nama game kita (atribut GameName) menentukan jumlah huruf yang cocok,
-- lalu yang paling dekat ke tengah layar (kamera mengikuti karakter kita).
local function rankTags(list)
    local cam = workspace.CurrentCamera
    local center = cam and (cam.ViewportSize / 2) or nil
    local gn = LocalPlayer:GetAttribute("GameName")
    local n = type(gn) == "string" and #gn or -1
    for _, e in ipairs(list) do
        local h = e.holder
        e.dist = center and ((h.AbsolutePosition + h.AbsoluteSize / 2) - center).Magnitude or 0
        e.score = e.dist + (e.letters == n and 0 or 100000)
    end
    table.sort(list, function(x, y) return x.score < y.score end)
    return list, n
end

local function nameHolders()
    local gg = PlayerGui:FindFirstChild("GameGui")
    local chat = PlayerGui:FindFirstChild("ChatGui")
    local hud = chat and chat:FindFirstChild("HUD")
    local panel = hud and hud:FindFirstChild("PlayerPanel")
    local tag
    if gg then
        local list = rankTags(collectTags(gg))
        tag = list[1] and list[1].holder
    end
    if tag then
        local path = tag:GetFullName()
        if path ~= lastTagPath then
            lastTagPath = path
            print("[T-0R] tag nama ketemu: " .. path)
        end
    end
    return tag, panel and panel:FindFirstChild("Name")
end

local function textWidth(text, size)
    local ok, v = pcall(TextService.GetTextSize, TextService, text, size, NAME_FONT, Vector2.new(2000, 200))
    return (ok and v.X or #text * size * 0.55) + 6
end

local function makeLabel(holder, size, isTag)
    local lb = Instance.new("TextLabel")
    lb.Name = "n4thName"
    lb.BackgroundTransparency = 1
    lb.Font = NAME_FONT
    lb.TextSize = size
    lb.TextColor3 = Color3.new(1, 1, 1)
    lb.Text = Misc.NameText
    lb.ZIndex = isTag and 1017 or 10
    if isTag then
        lb.AnchorPoint = Vector2.new(0.5, 0.5)
        lb.Position = UDim2.fromScale(0.5, 0.5)
    else
        lb.AnchorPoint = Vector2.new(0, 0.5)
        lb.Position = UDim2.new(0, 3, 0.5, 0)
        lb.TextXAlignment = Enum.TextXAlignment.Left
        lb.TextScaled = true
        local cap = Instance.new("UITextSizeConstraint")
        cap.MaxTextSize = size
        cap.Parent = lb
    end
    local st = Instance.new("UIStroke")
    st.Thickness = 2
    st.Color = Color3.fromRGB(25, 12, 40)
    st.Transparency = 0.1
    st.Parent = lb
    local gr = Instance.new("UIGradient")
    gr.Color = NAME_COLORS
    gr.Rotation = 12
    gr.Parent = lb
    local sc = Instance.new("UIScale")
    sc.Parent = lb
    lb.Parent = holder
    return { holder = holder, bitmap = holder:FindFirstChild("BitmapText"), label = lb, gr = gr, sc = sc,
        size = size, isTag = isTag, text = nil, w = 0 }
end

local function dropEntry(e)
    if not e then return end
    pcall(function() e.label:Destroy() end)
    if e.bitmap then pcall(function() e.bitmap.Visible = true end) end
    if e.isTag and e.bitmap then
        pcall(function()
            local bw = e.bitmap.Size.X.Offset
            e.holder.Size = UDim2.fromOffset(bw, e.holder.Size.Y.Offset)
            local wr = e.holder:FindFirstChild("Wrench")
            if wr then wr.Position = UDim2.fromOffset(bw + 4, wr.Position.Y.Offset) end
        end)
    end
end

local function nameRestore()
    dropEntry(NameFx.tag)
    dropEntry(NameFx.panel)
    NameFx.tag, NameFx.panel = nil, nil
end

local function nameKeep(e, holder, size, isTag)
    if not holder then
        dropEntry(e)
        return nil
    end
    if not e or e.holder ~= holder or not e.label.Parent then
        dropEntry(e)
        e = makeLabel(holder, size, isTag)
    end
    if e.text ~= Misc.NameText then
        e.text = Misc.NameText
        e.label.Text = Misc.NameText
        e.w = textWidth(Misc.NameText, size)
    end
    e.bitmap = holder:FindFirstChild("BitmapText") or e.bitmap
    if e.bitmap and e.bitmap.Visible then e.bitmap.Visible = false end
    if isTag then
        local h = math.max(holder.Size.Y.Offset, size + 6)
        if e.label.Size.X.Offset ~= e.w or e.label.Size.Y.Offset ~= h then
            e.label.Size = UDim2.fromOffset(e.w, h)
        end
        if holder.Size.X.Offset ~= e.w then
            holder.Size = UDim2.fromOffset(e.w, holder.Size.Y.Offset)
        end
        local wr = holder:FindFirstChild("Wrench")
        if wr and wr.Position.X.Offset ~= e.w + 4 then
            wr.Position = UDim2.fromOffset(e.w + 4, wr.Position.Y.Offset)
        end
    else
        e.label.Size = UDim2.new(1, -6, 1, 0)
    end
    return e
end

local holderAt, animAt = 0, 0
local function nameFrame()
    if not alive() or not Misc.CustomName then return end
    local now = os.clock()
    local tg, pn = NameFx.tag, NameFx.panel
    local gone = (tg and not tg.holder.Parent) or (pn and not pn.holder.Parent)
    if gone or now - holderAt > (tg and pn and 1.5 or 0.4) then -- cari holder baru (jarang)
        holderAt = now
        local tag, panelName = nameHolders()
        tg = nameKeep(tg, tag, 22, true)
        pn = nameKeep(pn, panelName, 21, false)
    else
        -- tiap frame: sembunyikan lagi nama asli kalau game menampilkannya, jaga ukuran & teks
        if tg then tg = nameKeep(tg, tg.holder, 22, true) end
        if pn then pn = nameKeep(pn, pn.holder, 21, false) end
    end
    NameFx.tag, NameFx.panel = tg, pn
    if now - animAt < 1 / 12 then return end -- animasi 12 fps (hemat CPU)
    animAt = now
    local t = now - NameFx.t0
    local offset = Vector2.new(((t * 0.45) % 2) - 1, 0)
    local pulse = 1 + 0.045 * math.sin(t * 3.2)
    if tg then tg.gr.Offset = offset; tg.sc.Scale = pulse end
    if pn then pn.gr.Offset = offset; pn.sc.Scale = pulse end
end
-- Prioritas setelah semua script game, supaya nama asli tidak sempat tampil sedetik pun
pcall(function() RunService:UnbindFromRenderStep("n4thNameFx") end)
RunService:BindToRenderStep("n4thNameFx", Enum.RenderPriority.Last.Value + 1, nameFrame)

---------------------------------------------------------------------
-- UI KECIL
---------------------------------------------------------------------
local Gui
function P.Cleanup()
    pcall(P.ClearWings)
    P.Running = false
    P.Reconnecting = false
    for _, set in ipairs({ P.RJ and P.RJ.conns or {}, P.AFK and P.AFK.conns or {} }) do
        for _, c in ipairs(set) do pcall(function() c:Disconnect() end) end
    end
    releaseInput()
    Input.active = false
    unhookInput()
    if G.N4TH_Plant == P then G.N4TH_Plant = nil end
    Misc.CustomName = false
    pcall(function() RunService:UnbindFromRenderStep("n4thNameFx") end)
    pcall(nameRestore)
    if Gui then pcall(function() Gui:Destroy() end) end
end

-- v1.5.43: tutup total. Tidak mengubah P.Config (supaya setelan tidak ikut tersimpan sebagai OFF); G.N4TH_Closed
-- membuat jalan ulang (Auto Execute / queue_on_teleport) berhenti sampai Roblox ditutup.
function P.Close()
    G.N4TH_Closed = true
    P.Stop()
    pcall(P.SaveState) -- simpan "tidak berjalan" supaya tidak lanjut otomatis nanti
    P.NoSave = true
    print("[T-0R] ditutup lewat tombol X")
    P.Cleanup()
end

-- muat ulang data game (cari ulang World / Inventori / dst) tanpa menghapus apa pun
function P.Refresh()
    if P.CacheBusy then return end
    P.CacheBusy = true
    task.spawn(function()
        P.Status = "Refresh: menghentikan proses..."
        P.Stop()
        local t0 = os.clock()
        while P.LoopActive and alive() and os.clock() - t0 < 6 do task.wait(0.1) end
        P.Status = "Refresh: memuat ulang data game..."
        if P.RJ and P.RJ.rescan then pcall(P.RJ.rescan) else pcall(scanGame) end
        pcall(hookInput)
        resetCaches()
        if alive() then
            P.Status = Refs.World and "Refresh selesai. Tekan START" or "Refresh: data game belum lengkap (di layar pilih world?)"
        end
        P.CacheBusy = false
    end)
end

-- hapus cache: file simpanan + semua catatan progres / titik / grid di memori, lalu muat ulang data game.
-- Setelan (toggle, seed pilihan, World tujuan) tidak dihapus.
function P.ClearCache()
    if P.CacheBusy then return end
    P.CacheBusy = true
    task.spawn(function()
        P.Status = "Hapus cache: menghentikan proses..."
        P.Stop()
        local t0 = os.clock()
        while P.LoopActive and alive() and os.clock() - t0 < 6 do task.wait(0.1) end
        local wasNoSave = P.NoSave
        P.NoSave = true -- jangan menulis ulang file selagi dihapus
        local removed = 0
        for _, f in ipairs({ STATE_FILE, "T0R_state.json", "T0R_main.lua", "T0R_boot.log" }) do
            pcall(function()
                if type(isfile) == "function" and not isfile(f) then return end
                if type(delfile) == "function" then delfile(f)
                elseif type(writefile) == "function" then writefile(f, "") end
                removed = removed + 1
            end)
        end
        P.Phase, P.Post, P.HasState = "PLANT", nil, false
        Snap, P.CollectDone, emptyDone = nil, false, false
        P.Planted, P.Harvested, P.Respawns, P.Dropped, P.Collected, P.Broken, P.Placed = 0, 0, 0, 0, 0, 0, 0
        P.HarvestMark, P.DropOffUntil = 0, 0
        table.clear(P.Got)
        table.clear(P.Grid)
        P.DropPoint, P.SeedPoint, P.BreakPoint = nil, nil, nil
        table.clear(P.BlockPts)
        table.clear(P.SeedPts)
        P.Farm.On, P.Farm.Pos = false, nil
        table.clear(P.Farm.Grid)
        table.clear(P.Farm.RefillTiles)
        G.N4TH_PlantBreak = nil
        resetCaches()
        lastSaved = nil
        P.NoSave = wasNoSave
        -- salinan lokal script (cadangan jalan ulang) diunduh lagi di latar belakang
        task.spawn(function()
            local okH, body = pcall(function() return game:HttpGet(UPDATE_URL) end)
            if okH and type(body) == "string" and #body > 1000 and type(writefile) == "function" then
                pcall(writefile, "T0R_main.lua", body)
            end
        end)
        if P.RJ and P.RJ.rescan then pcall(P.RJ.rescan) end
        pcall(hookInput)
        resetCaches()
        if alive() then
            P.Status = ("Cache dihapus (%d file) & data direset. Tekan START untuk mulai dari 0"):format(removed)
        end
        P.CacheBusy = false
    end)
end

---------------------------------------------------------------------
-- WINGS TAMPILAN
---------------------------------------------------------------------
-- ---------- WINGS TAMPILAN (hanya di layar sendiri) ----------
-- Cari tabel "equip" karakter di memori: tabel dengan field back = id item slot back (atau 0) dan
-- field slot lain berisi angka. Wings dipakai dengan mengganti field back di tabel itu (data lokal).
function P.FindEquip()
    if type(getgc_) ~= "function" then return nil, "getgc tidak tersedia di executor" end
    local ok, gc = pcall(getgc_, true)
    if not ok or type(gc) ~= "table" then return nil, "getgc gagal" end
    local slotKeys = { face = true, hand = true, hair = true, head = true, shirt = true, pants = true, feet = true,
        neck = true, body = true, hat = true, shoes = true, front = true, mask = true, eyes = true }
    local cands = {}
    for i, t in ipairs(gc) do
        if i % 3000 == 0 then task.wait() end
        if type(t) == "table" and t ~= ItemDB and t ~= Refs.World then
            pcall(function()
                local b = rawget(t, "back")
                if type(b) == "number" and (b == 0 or (type(ItemDB[b]) == "table" and ItemDB[b].slot == "back")) then
                    local other = 0
                    for k, v in pairs(t) do
                        if k ~= "back" and slotKeys[k] and type(v) == "number" then other = other + 1 end
                    end
                    if other >= 1 then cands[#cands + 1] = t end
                end
            end)
        end
    end
    local lines = { ("== T-0R EQUIP: %d kandidat tabel equip =="):format(#cands) }
    for n, t in ipairs(cands) do
        local parts, c = {}, 0
        for k, v in pairs(t) do
            c = c + 1
            if c > 14 then parts[#parts + 1] = "..." break end
            local tv = type(v)
            if tv == "number" or tv == "string" or tv == "boolean" then
                local nm = (tv == "number" and type(ItemDB[v]) == "table") and (" (" .. tostring(ItemDB[v].name) .. ")") or ""
                parts[#parts + 1] = tostring(k) .. "=" .. tostring(v) .. nm
            else
                parts[#parts + 1] = tostring(k) .. "<" .. tv .. ">"
            end
        end
        lines[#lines + 1] = ("  #%d: %s"):format(n, table.concat(parts, ", "))
        if n >= 15 then lines[#lines + 1] = "  ..." break end
    end
    P.EquipReport = table.concat(lines, "\n")
    if #cands == 0 then
        P.EquipTbl = nil
        return 0, P.EquipReport
    end
    -- pilih milik sendiri: wings yang dipakai harus ada di backpack (atau kosong = 0)
    local pick
    for _, t in ipairs(cands) do
        local b = rawget(t, "back")
        if type(b) == "number" and b > 0 and invCount(b) > 0 then pick = t break end
    end
    pick = pick or cands[1]
    if P.EquipTbl ~= pick then P.EquipOrig = nil end
    P.EquipTbl = pick
    if P.EquipOrig == nil then P.EquipOrig = rawget(pick, "back") end
    return #cands, P.EquipReport
end

-- pakai wings id (hanya di data lokal / tampilan sendiri). Hasil: true, pesan | false, alasan
function P.SetWings(id)
    local t = P.EquipTbl
    if not t or rawget(t, "back") == nil then
        local n = P.FindEquip()
        t = P.EquipTbl
        if not n or n == 0 or not t then return false, "Tabel equip tidak ketemu (tekan DETEKSI untuk detail)" end
    end
    P.WingsId = id
    local ok = pcall(function() t.back = id end)
    if not ok then return false, "Gagal mengubah data equip" end
    return true, ""
end

function P.ClearWings()
    P.WingsId = nil
    local t = P.EquipTbl
    if t and P.EquipOrig ~= nil then pcall(function() t.back = P.EquipOrig end) end
end

-- jaga wings pilihan: game bisa menimpa field back dari server; tulis ulang tiap 0.1 dtk
task.spawn(function()
    while alive() do
        local id, t = P.WingsId, P.EquipTbl
        if id and t then
            pcall(function() if rawget(t, "back") ~= id then t.back = id end end)
        end
        task.wait(0.1)
    end
end)

local function buildUI()
    local parent = (type(gethui) == "function" and gethui()) or PlayerGui
    Gui = Instance.new("ScreenGui")
    Gui.Name = "T0RPlant"
    Gui.ResetOnSpawn = false
    Gui.Parent = parent

    ---------------------------------------------------------------
    -- T-0R UI: ringan (tanpa animasi), 5 tab, satu loop update 4x/detik
    ---------------------------------------------------------------
    local C = {
        bg = Color3.fromRGB(17, 17, 23), card = Color3.fromRGB(27, 27, 37), card2 = Color3.fromRGB(40, 40, 56),
        accent = Color3.fromRGB(124, 92, 255), green = Color3.fromRGB(46, 190, 110), red = Color3.fromRGB(225, 80, 80),
        amber = Color3.fromRGB(205, 145, 40), lime = Color3.fromRGB(100, 165, 70), teal = Color3.fromRGB(45, 160, 160),
        text = Color3.fromRGB(236, 236, 246), sub = Color3.fromRGB(140, 146, 168), off = Color3.fromRGB(52, 52, 68),
        white = Color3.new(1, 1, 1),
    }
    local W, PAD, IW = 280, 10, 260

    local function new(class, props, par)
        local o = Instance.new(class)
        for k, v in pairs(props) do o[k] = v end
        o.Parent = par
        return o
    end
    local function round(o, r)
        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, r or 8)
        c.Parent = o
    end
    local function label(par, text, x, y, w, h, size, color, font)
        return new("TextLabel", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
            Text = text, TextSize = size or 11, TextColor3 = color or C.text, Font = font or Enum.Font.Gotham,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
        }, par)
    end
    local function button(par, text, x, y, w, h, color, cb)
        local b = new("TextButton", {
            BackgroundColor3 = color, BorderSizePixel = 0, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
            Text = text, TextSize = 12, TextColor3 = C.white, Font = Enum.Font.GothamBold, TextTruncate = Enum.TextTruncate.AtEnd,
        }, par)
        round(b, 8)
        if cb then b.MouseButton1Click:Connect(function() cb(b) end) end
        return b
    end
    local function setText(o, t) if o.Text ~= t then o.Text = t end end
    local function setColor(o, c) if o.BackgroundColor3 ~= c then o.BackgroundColor3 = c end end
    local function note(par, text, y, h)
        local l = label(par, text, 0, y, IW, h, 10, C.sub)
        l.TextWrapped, l.TextYAlignment, l.TextTruncate = true, Enum.TextYAlignment.Top, Enum.TextTruncate.None
        return l
    end

    -- bingkai utama + header
    local fullH = 384
    local f = new("Frame", {
        BackgroundColor3 = C.bg, BorderSizePixel = 0, Size = UDim2.fromOffset(W, fullH),
        Position = UDim2.new(0, 12, 0.5, -fullH / 2), Active = true, Draggable = true,
    }, Gui)
    round(f, 12)
    new("UIStroke", { Color = C.accent, Transparency = 0.7, Thickness = 1 }, f)

    local head = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(W, 42) }, f)
    local brand = label(head, "T-0R", 12, 3, 120, 24, 20, C.white, Enum.Font.GothamBlack)
    new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(175, 125, 255), Color3.fromRGB(70, 205, 255)) }, brand)
    local verBtn = new("TextButton", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 26), Size = UDim2.fromOffset(200, 12), Text = "",
        TextSize = 10, TextColor3 = C.sub, Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left,
        AutoButtonColor = false, TextTruncate = Enum.TextTruncate.AtEnd,
    }, head)

    local body = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 42), Size = UDim2.fromOffset(W, fullH - 42) }, f)

    -- panel versi & catatan update (ketuk versi di header)
    local logPanel = new("Frame", {
        BackgroundColor3 = C.bg, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 42), Size = UDim2.fromOffset(W, fullH - 42),
        Visible = false, ZIndex = 5,
    }, f)
    local logScroll = new("ScrollingFrame", {
        BackgroundColor3 = C.card, BorderSizePixel = 0, Position = UDim2.fromOffset(PAD, 4), Size = UDim2.fromOffset(IW, fullH - 42 - 52),
        ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 6,
    }, logPanel)
    round(logScroll, 8)
    local logText = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 6), Size = UDim2.new(1, -16, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        Text = "-", TextSize = 11, TextColor3 = C.text, Font = Enum.Font.Gotham, TextWrapped = true, ZIndex = 7,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    }, logScroll)
    local function renderLog()
        local out = { "Versi terpasang: v" .. N4TH_VERSION }
        local rm = P.Remote
        if not rm then
            out[#out + 1] = "GitHub: belum dicek (otomatis tiap 10 menit)"
        elseif rm.version ~= N4TH_VERSION then
            out[#out + 1] = "UPDATE TERSEDIA: v" .. rm.version
            out[#out + 1] = "Tekan PASANG UPDATE di bawah."
            out[#out + 1] = ""
            out[#out + 1] = "Isi update:"
            for _, n in ipairs(rm.notes) do out[#out + 1] = "- " .. n end
        else
            out[#out + 1] = "Sudah versi terbaru"
        end
        out[#out + 1] = ""
        out[#out + 1] = "Riwayat versi ini:"
        for _, n in ipairs(P.Changelog) do out[#out + 1] = "- " .. n end
        setText(logText, table.concat(out, "\n"))
    end
    local function toggleLog()
        logPanel.Visible = not logPanel.Visible
        if logPanel.Visible then renderLog() end
    end
    verBtn.MouseButton1Click:Connect(toggleLog)
    local logUpd = button(logPanel, "PASANG UPDATE", PAD, fullH - 42 - 44, 150, 34, C.accent, function(b)
        if b:GetAttribute("Busy") then return end
        b:SetAttribute("Busy", true)
        b.Text = "MEMERIKSA..."
        task.spawn(function()
            local okU, msg, restarted = fetchLatestScript()
            if not restarted then
                P.UpdateStatus = tostring(msg)
                pcall(P.UpdateCheck)
                b.Text = "PASANG UPDATE"
                b:SetAttribute("Busy", false)
                renderLog()
            end
        end)
    end)
    logUpd.ZIndex = 6
    local logClose = button(logPanel, "TUTUP", PAD + 156, fullH - 42 - 44, 104, 34, C.card2, toggleLog)
    logClose.ZIndex = 6

    -- status
    local pill = new("Frame", { BackgroundColor3 = C.card, BorderSizePixel = 0, Position = UDim2.fromOffset(PAD, 0), Size = UDim2.fromOffset(IW, 28) }, body)
    round(pill, 8)
    local dot = new("Frame", { BackgroundColor3 = C.sub, BorderSizePixel = 0, Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(8, 8) }, pill)
    round(dot, 4)
    local statusLbl = label(pill, "-", 26, 0, IW - 34, 28, 11, C.text)

    -- tab
    local TABS = { "Utama", "Farmable", "Titik", "Break", "Title", "Wings", "Lain" }
    local pages, tabBtns, curTab = {}, {}, "Utama"
    local refreshUI
    local function showTab(name)
        curTab = name
        for n, pg in pairs(pages) do pg.Visible = (n == name) end
        for n, b in pairs(tabBtns) do
            b.BackgroundColor3 = (n == name) and C.accent or C.card
            b.TextColor3 = (n == name) and C.white or C.sub
        end
        G.N4TH_PlantTab = name
        if refreshUI then refreshUI() end
    end
    for i, name in ipairs(TABS) do
        local b = button(body, name, PAD + (i - 1) * 37, 34, 35, 26, C.card, function() showTab(name) end)
        b.TextSize = 10
        b.TextScaled = true
        new("UITextSizeConstraint", { MaxTextSize = 10, MinTextSize = 6 }, b)
        tabBtns[name] = b
        pages[name] = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(PAD, 68), Size = UDim2.fromOffset(IW, 266), Visible = false }, body)
    end

    ---------------------------------------------------------------
    -- TAB UTAMA
    ---------------------------------------------------------------
    local pU = pages.Utama
    local btn = button(pU, "START", 0, 0, IW, 40, C.green, function()
        if P.Running then P.Stop() else P.Farm.On = false P.Start() end
    end)
    btn.TextSize = 15
    button(pU, "MULAI DARI AWAL", 0, 46, IW, 28, C.card2, function() P.Farm.On = false P.Restart() end)

    local function toggle(par, text, key, x, y, w)
        local b
        local function paint()
            local on = P.Config[key]
            b.Text = text .. (on and ": ON" or ": OFF")
            b.BackgroundColor3 = on and C.accent or C.off
        end
        b = button(par, text, x, y, w, 26, C.off, function()
            P.Config[key] = not P.Config[key]
            paint()
        end)
        b.TextSize = 11
        paint()
        return b
    end
    toggle(pU, "Hanya tanah", "GroundFilter", 0, 80, 108)
    toggle(pU, "Dirt", "PlantDirt", 114, 80, 70)
    toggle(pU, "Wood", "PlantWood", 190, 80, 70)

    -- pilih seed: ketuk untuk ganti (Auto -> seed di inventori satu per satu)
    local seedBtn = button(pU, "Seed: Auto", 0, 112, IW, 28, C.card2, function()
        local ids = P.seedList()
        local cur = P.Config.SeedId
        local nextId, found = nil, (cur == nil)
        if cur == nil then
            nextId = ids[1]               -- Auto -> seed pertama
        else
            for i, id in ipairs(ids) do
                if id == cur then found = true nextId = ids[i + 1] break end
            end
            if not found then nextId = ids[1] end  -- seed pilihan sudah habis dari daftar -> mulai ulang
        end
        P.Config.SeedId = nextId          -- lewat seed terakhir -> kembali ke Auto (nil)
    end)

    local statCard = new("Frame", { BackgroundColor3 = C.card, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 148), Size = UDim2.fromOffset(IW, 114) }, pU)
    round(statCard, 8)
    local info = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 6), Size = UDim2.fromOffset(IW - 20, 102),
        Text = "-", TextSize = 11, TextColor3 = C.text, Font = Enum.Font.Gotham, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    }, statCard)

    ---------------------------------------------------------------
    -- TAB TITIK (drop blok / drop seed / posisi break)
    ---------------------------------------------------------------
    local pT = pages.Titik
    local function markWith(fn, errMsg)
        return function()
            if P.Marking then return end
            P.Marking = true
            task.spawn(function()
                local okm, errm = pcall(fn)
                P.Marking = false
                if not okm then P.Status = errMsg .. tostring(errm):sub(1, 100) end
            end)
        end
    end
    local function pointRow(y, color, setFn, clearFn)
        local b = button(pT, "-", 0, y, IW - 44, 40, color, setFn)
        b.TextSize, b.TextWrapped, b.TextTruncate = 11, true, Enum.TextTruncate.None
        b.MouseButton2Click:Connect(clearFn)
        button(pT, "X", IW - 36, y, 36, 40, C.card2, clearFn)
        return b
    end
    local dropBtn = pointRow(0, C.amber, markWith(markDropPoint, "Error tandai titik drop: "), function()
        table.remove(P.BlockPts)
        P.Status = "Titik block terakhir dihapus"
    end)
    local seedPtBtn = pointRow(48, C.lime, markWith(markSeedPoint, "Error tandai titik seed: "), function()
        table.remove(P.SeedPts)
        P.Status = "Titik seed terakhir dihapus"
    end)
    local breakBtn = pointRow(96, C.teal, markWith(markBreakPoint, "Error tandai posisi break: "), function()
        P.BreakPoint, G.N4TH_PlantBreak = nil, nil
        P.Status = "Posisi break dihapus"
    end)
    local capBtn
    capBtn = button(pT, "", 0, 142, IW, 24, C.card2, function()
        P.Config.TileCap = (P.Config.TileCap or 4000) % 5000 + 1000
        for _, p in ipairs(P.BlockPts) do p.fullUntil = nil end
        for _, p in ipairs(P.SeedPts) do p.fullUntil = nil end
    end)
    capBtn.TextSize = 11
    local ptsLbl = label(pT, "-", 0, 170, IW, 92, 10, C.sub)
    ptsLbl.TextWrapped, ptsLbl.TextTruncate, ptsLbl.TextYAlignment = true, Enum.TextTruncate.None, Enum.TextYAlignment.Top

    ---------------------------------------------------------------
    -- TAB BREAK (fase break + grid tile 5x5)
    ---------------------------------------------------------------
    local pB = pages.Break
    local phaseBtn
    local function paintPhase()
        local on = P.Config.BreakPhase
        phaseBtn.Text = "Fase break: " .. (on and "ON" or "OFF")
        phaseBtn.BackgroundColor3 = on and C.accent or C.off
    end
    phaseBtn = button(pB, "Fase break", 0, 0, IW, 28, C.accent, function()
        P.Config.BreakPhase = not P.Config.BreakPhase
        paintPhase()
    end)
    paintPhase()
    local gridPaint = {}
    for dy = -2, 2 do
        for dx = -2, 2 do
            local cell = new("TextButton", {
                BorderSizePixel = 0, Position = UDim2.fromOffset((dx + 2) * 34, 38 + (dy + 2) * 34), Size = UDim2.fromOffset(30, 30),
                Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = C.white, Text = "",
            }, pB)
            round(cell, 6)
            if dx == 0 and dy == 0 then
                cell.Text, cell.AutoButtonColor, cell.BackgroundColor3 = "P", false, C.amber
            else
                local key = dx .. "," .. dy
                local function paint()
                    cell.BackgroundColor3 = P.Grid[key] and C.accent or C.off
                end
                cell.MouseButton1Click:Connect(function()
                    P.Grid[key] = (not P.Grid[key]) or nil
                    paint()
                end)
                gridPaint[#gridPaint + 1] = paint
                paint()
            end
        end
    end
    button(pB, "Reset grid", 176, 38, 84, 28, Color3.fromRGB(130, 70, 70), function()
        table.clear(P.Grid)
        for _, paint in ipairs(gridPaint) do paint() end
    end).TextSize = 11
    local gridInfo = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(176, 74), Size = UDim2.fromOffset(84, 60), Text = "",
        TextSize = 11, TextColor3 = C.sub, Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
    }, pB)
    note(pB, "Ketuk kotak untuk memilih tile yang di-break. P = posisimu.", 212, 30)

    ---------------------------------------------------------------
    -- TAB FARMABLE (auto farm grid + seed ke Donation Box + isi ulang block)
    ---------------------------------------------------------------
    local pF, FM = pages.Farmable, P.Farm
    local farmBtn = button(pF, "START FARMABLE", 0, 0, IW, 34, C.green, function()
        if P.Running and FM.On then P.Farm.StopAll() else P.Farm.Start() end
    end)
    farmBtn.TextSize = 13
    local blockBtn = button(pF, "Block: Auto", 0, 40, IW, 26, C.card2, function()
        local list, cur = P.Farm.Candidates(), FM.BlockId
        local nextId = nil
        if cur == nil then
            nextId = list[1]
        else
            for i, id in ipairs(list) do if id == cur then nextId = list[i + 1] break end end
            if not nextId and (list[1] ~= cur) and not table.find(list, cur) then nextId = list[1] end
        end
        FM.BlockId = nextId -- lewat yang terakhir -> kembali ke Auto
    end)
    blockBtn.TextSize = 11
    local fgPaint = {}
    for dy = -2, 2 do
        for dx = -2, 2 do
            local cell = new("TextButton", {
                BorderSizePixel = 0, Position = UDim2.fromOffset((dx + 2) * 30, 72 + (dy + 2) * 30), Size = UDim2.fromOffset(28, 28),
                Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = C.white, Text = "",
            }, pF)
            round(cell, 6)
            if dx == 0 and dy == 0 then
                cell.Text, cell.AutoButtonColor, cell.BackgroundColor3 = "P", false, C.amber
            else
                local key = dx .. "," .. dy
                local function paint() cell.BackgroundColor3 = FM.Grid[key] and C.accent or C.off end
                cell.MouseButton1Click:Connect(function()
                    FM.Grid[key] = (not FM.Grid[key]) or nil
                    paint()
                end)
                fgPaint[#fgPaint + 1] = paint
                paint()
            end
        end
    end
    local posBtn = button(pF, "Simpan posisi farm", 156, 72, 104, 28, C.amber, function()
        local s = playerState()
        if not s or s.dead then FM.Msg = "Posisi tidak terbaca" return end
        FM.Pos = { x = floor(s.x), y = floor(s.y - 0.475) }
        FM.Msg = ("Posisi farm disimpan (%d,%d)"):format(FM.Pos.x, FM.Pos.y)
    end)
    posBtn.TextSize, posBtn.TextWrapped, posBtn.TextTruncate = 10, true, Enum.TextTruncate.None
    local boxBtn = button(pF, "", 156, 104, 68, 28, C.off, function() FM.SeedBox = not FM.SeedBox end)
    local boxAtBtn = button(pF, "", 228, 104, 32, 28, C.card2, function()
        FM.BoxAt = (FM.BoxAt >= 200) and 50 or (FM.BoxAt + 50)
    end)
    local refBtn = button(pF, "", 156, 136, 68, 28, C.off, function() FM.Refill = not FM.Refill end)
    local refAtBtn = button(pF, "", 228, 136, 32, 28, C.card2, function()
        FM.RefillAt = (FM.RefillAt >= 100) and 10 or ((FM.RefillAt < 20) and 20 or (FM.RefillAt < 50 and 50 or 100))
    end)
    local tileBtn = button(pF, "", 156, 168, 68, 28, C.teal, function()
        local s = playerState()
        if not s or s.dead then FM.Msg = "Posisi tidak terbaca" return end
        local x, y = floor(s.x), floor(s.y - 0.475)
        for _, t in ipairs(FM.RefillTiles) do
            if t.x == x and t.y == y then FM.Msg = ("Tile (%d,%d) sudah tersimpan"):format(x, y) return end
        end
        FM.RefillTiles[#FM.RefillTiles + 1] = { x = x, y = y }
        FM.Msg = ("Tile isi-ulang (%d,%d) disimpan"):format(x, y)
    end)
    local tileClr = button(pF, "X", 228, 168, 32, 28, C.card2, function()
        table.clear(FM.RefillTiles)
        FM.Msg = "Semua tile isi-ulang dihapus"
    end)
    button(pF, "Reset grid", 156, 200, 104, 22, Color3.fromRGB(130, 70, 70), function()
        table.clear(FM.Grid)
        for _, paint in ipairs(fgPaint) do paint() end
    end).TextSize = 11
    for _, b in ipairs({ boxBtn, boxAtBtn, refBtn, refAtBtn, tileBtn, tileClr }) do b.TextSize = 10 end
    local farmInfo = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 226), Size = UDim2.fromOffset(IW, 40), Text = "-",
        TextSize = 10, TextColor3 = C.sub, Font = Enum.Font.Gotham, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    }, pF)
    local function farmRefresh()
        local on = P.Running and FM.On
        setText(farmBtn, on and "STOP FARMABLE" or "START FARMABLE")
        setColor(farmBtn, on and C.red or C.green)
        setText(blockBtn, FM.BlockId and ("Block: %s x%d"):format(itemName(FM.BlockId), invCount(FM.BlockId)) or "Block: Auto (ketuk untuk pilih)")
        setText(posBtn, FM.Pos and ("Posisi farm\n(%d,%d) - ketuk ulang"):format(FM.Pos.x, FM.Pos.y) or "Simpan posisi farm")
        setText(boxBtn, "Seed>Box: " .. (FM.SeedBox and "ON" or "OFF"))
        setColor(boxBtn, FM.SeedBox and C.accent or C.off)
        setText(boxAtBtn, tostring(FM.BoxAt))
        setText(refBtn, "Isi ulang: " .. (FM.Refill and "ON" or "OFF"))
        setColor(refBtn, FM.Refill and C.accent or C.off)
        setText(refAtBtn, tostring(FM.RefillAt))
        setText(tileBtn, ("+ Tile isi (%d)"):format(#FM.RefillTiles))
        local bid = FM.BlockId or P.Farm.Block()
        local seed = bid and P.Farm.SeedOf(bid)
        setText(farmInfo, ("Putaran %d | Donasi %d seed%s\n%s"):format(FM.Rounds, FM.Donated,
            seed and (" | seed x" .. invCount(seed)) or "", tostring(FM.Msg or "-")))
    end

    ---------------------------------------------------------------
    -- TAB TITLE (tampilan di layar sendiri)
    ---------------------------------------------------------------
    local pL = pages.Title
    local box = new("TextBox", {
        BackgroundColor3 = C.card, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(IW, 28),
        Text = P.Title or "", PlaceholderText = "Ketik title sendiri...", PlaceholderColor3 = C.sub, ClearTextOnFocus = false,
        Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left,
    }, pL)
    round(box, 8)
    new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, box)
    local setBtn = button(pL, "PASANG", 0, 34, 168, 28, C.green)
    local clearBtn = button(pL, "HAPUS", 174, 34, 86, 28, Color3.fromRGB(150, 60, 60))
    local list = new("ScrollingFrame", {
        BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 70), Size = UDim2.fromOffset(IW, 192),
        ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, pL)
    new("UIGridLayout", { CellSize = UDim2.fromOffset(122, 26), CellPadding = UDim2.fromOffset(6, 4), SortOrder = Enum.SortOrder.LayoutOrder }, list)
    local optionBtns = {}
    local function refreshTitle()
        for name, b in pairs(optionBtns) do
            b.BackgroundColor3 = (P.Title == name) and C.accent or C.card2
        end
    end
    local function applyTitle(t)
        P.SetTitle(t)
        box.Text = P.Title or ""
        refreshTitle()
    end
    for i, name in ipairs(TITLE_OPTIONS) do
        local b = new("TextButton", {
            BackgroundColor3 = C.card2, BorderSizePixel = 0, Text = name, TextSize = 11, TextColor3 = C.white,
            Font = Enum.Font.GothamBold, TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = i,
        }, list)
        round(b, 6)
        optionBtns[name] = b
        b.MouseButton1Click:Connect(function() applyTitle(name) end)
    end
    setBtn.MouseButton1Click:Connect(function() applyTitle(box.Text) end)
    clearBtn.MouseButton1Click:Connect(function() applyTitle("") end)
    refreshTitle()

    ---------------------------------------------------------------
    -- TAB WINGS (pilih wings, tampil di layar sendiri)
    ---------------------------------------------------------------
    local pW = pages.Wings
    local wInfo = new("TextLabel", {
        BackgroundColor3 = C.card, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(IW, 42),
        Text = "Pilih wings di bawah. Hanya tampil di layarmu; efek ke pemain lain / server tidak dijamin.",
        TextSize = 10, TextColor3 = C.text, Font = Enum.Font.Gotham, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    }, pW)
    round(wInfo, 8)
    new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 4) }, wInfo)
    local wSearch = new("TextBox", {
        BackgroundColor3 = C.card, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 80), Size = UDim2.fromOffset(IW, 26),
        Text = "", PlaceholderText = "Cari wings (mis. legend, crystal)...", PlaceholderColor3 = C.sub, ClearTextOnFocus = false,
        Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left,
    }, pW)
    round(wSearch, 8)
    new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, wSearch)
    local wList = new("ScrollingFrame", {
        BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 112), Size = UDim2.fromOffset(IW, 150),
        ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, pW)
    new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, wList)
    local wingsFilled = false
    local function fillWings()
        for _, c in ipairs(wList:GetChildren()) do
            if c:IsA("TextButton") then c:Destroy() end
        end
        local q = wSearch.Text:lower()
        local items = {}
        for id, it in pairs(ItemDB) do
            if type(id) == "number" and type(it) == "table" and it.slot == "back" and it.kind == "cloth"
                and type(it.name) == "string" and it.name:lower():find("wing", 1, true)
                and (q == "" or it.name:lower():find(q, 1, true)) then
                items[#items + 1] = { id = id, name = it.name }
            end
        end
        table.sort(items, function(a, b) return a.name < b.name end)
        wingsFilled = next(ItemDB) ~= nil
        for i, e in ipairs(items) do
            local own = invCount(e.id) > 0
            local b = new("TextButton", {
                BackgroundColor3 = (P.WingsId == e.id) and C.accent or C.card2, BorderSizePixel = 0, Size = UDim2.fromOffset(IW - 6, 26),
                Text = e.name .. (own and "  (punya)" or ""), TextSize = 11, TextColor3 = C.white, Font = Enum.Font.GothamBold,
                TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, LayoutOrder = i,
            }, wList)
            round(b, 6)
            new("UIPadding", { PaddingLeft = UDim.new(0, 8) }, b)
            b.MouseButton1Click:Connect(function()
                task.spawn(function()
                    local ok, msg = P.SetWings(e.id)
                    wInfo.Text = ok and ("Wings dipakai: " .. e.name .. "\nTampil di layarmu; ketuk LEPAS untuk kembali.") or tostring(msg)
                    fillWings()
                end)
            end)
        end
        if #items == 0 then
            wInfo.Text = next(ItemDB) == nil and "ItemDB belum terbaca" or "Tidak ada wings yang cocok"
        end
    end
    wSearch:GetPropertyChangedSignal("Text"):Connect(fillWings)
    button(pW, "DETEKSI", 0, 48, 126, 26, C.accent, function(b)
        if b:GetAttribute("Busy") then return end
        b:SetAttribute("Busy", true)
        b.Text = "MENCARI..."
        task.spawn(function()
            local n, rep = P.FindEquip()
            if n and n > 0 then
                wInfo.Text = ("Tabel equip ketemu (%d kandidat). Pilih wings di bawah."):format(n)
            else
                wInfo.Text = tostring(rep)
            end
            b.Text = "DETEKSI"
            b:SetAttribute("Busy", false)
        end)
    end)
    button(pW, "LEPAS", 134, 48, 126, 26, Color3.fromRGB(150, 60, 60), function()
        P.ClearWings()
        wInfo.Text = "Wings dikembalikan ke aslinya"
        fillWings()
    end)

    ---------------------------------------------------------------
    -- TAB LAIN (update & dump)
    ---------------------------------------------------------------
    local pO = pages.Lain
    button(pO, "CEK UPDATE", 0, 0, 96, 30, C.accent, function(b)
        if b:GetAttribute("Busy") then return end
        b:SetAttribute("Busy", true)
        b.Text = "CEK..."
        P.UpdateStatus = "Memeriksa GitHub..."
        task.spawn(function()
            local okUpdate, message, restarted = fetchLatestScript()
            if not restarted then
                P.UpdateStatus = message
                b.Text = "CEK UPDATE"
                b:SetAttribute("Busy", false)
            end
            if not okUpdate then warn("[T-0R] " .. tostring(message)) end
        end)
    end)
    do -- v1.5.43: REFRESH + HAPUS CACHE (hapus: ketuk dua kali dalam 3 dtk)
        local rf = button(pO, "REFRESH", 100, 0, 76, 30, C.card2, function() P.Refresh() end)
        rf.TextSize = 10
        local armed, hb = false, nil
        local idle = Color3.fromRGB(150, 60, 60)
        hb = button(pO, "HAPUS CACHE", 180, 0, 80, 30, idle, function()
            if armed then
                armed = false
                hb.Text = "HAPUS CACHE"
                hb.BackgroundColor3 = idle
                P.ClearCache()
                return
            end
            armed = true
            hb.Text = "YAKIN?"
            hb.BackgroundColor3 = Color3.fromRGB(200, 55, 55)
            task.delay(3, function()
                if armed and hb.Parent then
                    armed = false
                    hb.Text = "HAPUS CACHE"
                    hb.BackgroundColor3 = idle
                end
            end)
        end)
        hb.TextSize = 10
    end
    do
        local rb
        local function paintResume()
            local on = P.Config.AutoResume ~= false
            rb.Text = "Lanjut otomatis setelah rejoin: " .. (on and "ON" or "OFF")
            rb.BackgroundColor3 = on and C.accent or C.off
        end
        rb = button(pO, "", 0, 88, IW, 28, C.accent, function()
            P.Config.AutoResume = not (P.Config.AutoResume ~= false)
            paintResume()
        end)
        rb.TextSize = 11
        paintResume()
    end
    local rjLbl
    do
        local function toggleBtn(y, getOn, setOn, onText, offText)
            local tb
            local function paint()
                local on = getOn()
                tb.Text = on and onText or offText
                tb.BackgroundColor3 = on and C.accent or C.off
            end
            tb = button(pO, "", 0, y, IW, 28, C.accent, function()
                setOn(not getOn())
                paint()
            end)
            tb.TextSize = 11
            paint()
        end
        toggleBtn(122, function() return P.Config.AutoReconnect ~= false end, function(v) P.Config.AutoReconnect = v end,
            "Auto Reconnect (terlempar / di luar world): ON", "Auto Reconnect (terlempar / di luar world): OFF")
        toggleBtn(156, function() return P.Config.AntiAfk ~= false end, function(v) P.Config.AntiAfk = v end,
            "Anti AFK / Anti Disconnect: ON", "Anti AFK / Anti Disconnect: OFF")
        local wbox = new("TextBox", {
            BackgroundColor3 = C.card, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 190), Size = UDim2.fromOffset(IW, 28),
            Text = tostring(P.Config.ReconnectWorld or ""), PlaceholderText = "World tujuan (kosong = world terakhir)",
            PlaceholderColor3 = C.sub, ClearTextOnFocus = false, Font = Enum.Font.Gotham, TextSize = 12,
            TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left,
        }, pO)
        round(wbox, 8)
        new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, wbox)
        wbox.FocusLost:Connect(function()
            local t = tostring(wbox.Text or ""):upper()
            t = t:gsub("[^A-Z0-9]", "")
            P.Config.ReconnectWorld = t
            wbox.Text = t
        end)
        rjLbl = note(pO, "-", 218, 54)
    end
    local updCard = new("Frame", { BackgroundColor3 = C.card, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 40), Size = UDim2.fromOffset(IW, 42) }, pO)
    round(updCard, 8)
    local updLbl = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 4), Size = UDim2.fromOffset(IW - 20, 34), Text = "-",
        TextSize = 11, TextColor3 = C.text, Font = Enum.Font.Gotham, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    }, updCard)

    ---------------------------------------------------------------
    -- minimize + loop pembaruan (hanya tab yang terbuka yang diperbarui)
    ---------------------------------------------------------------
    local isMin = false
    local minBtn
    local function setMinimized(on)
        if on == isMin then return end
        isMin = on
        body.Visible = not on
        f.Size = UDim2.fromOffset(W, on and 42 or fullH)
        minBtn.Text = on and "+" or "-"
        G.N4TH_PlantMin = on -- tahan sampai script dijalankan ulang
    end
    minBtn = button(head, "-", W - 38, 9, 28, 24, C.card2, function() setMinimized(not isMin) end)
    minBtn.TextSize = 16
    do -- v1.5.43: tombol X (ketuk dua kali dalam 3 dtk) menutup seluruh script
        local armed, closeBtn = false, nil
        local idle = Color3.fromRGB(120, 45, 45)
        closeBtn = button(head, "X", W - 70, 9, 28, 24, idle, function()
            if armed then
                armed = false
                P.Close()
                return
            end
            armed = true
            closeBtn.Text = "OK?"
            closeBtn.BackgroundColor3 = Color3.fromRGB(200, 55, 55)
            task.delay(3, function()
                if armed and closeBtn.Parent then
                    armed = false
                    closeBtn.Text = "X"
                    closeBtn.BackgroundColor3 = idle
                end
            end)
        end)
        closeBtn.TextSize = 11
    end

    local function faceText(pt)
        return (pt.face or 1) < 0 and "kiri" or "kanan"
    end
    function refreshUI()
        local running = P.Running
        setText(statusLbl, tostring(P.Status or "-"))
        setColor(dot, running and C.green or C.sub)
        do -- versi di header: tampil jelas kalau ada versi baru di GitHub
            local rv = P.Remote and P.Remote.version
            if rv and rv ~= N4TH_VERSION then
                setText(verBtn, ("v%s > v%s TERSEDIA (ketuk)"):format(N4TH_VERSION, rv))
                verBtn.TextColor3 = C.amber
            else
                setText(verBtn, "Auto Plant  |  v" .. N4TH_VERSION .. "  (ketuk: catatan update)")
                verBtn.TextColor3 = C.sub
            end
            if logPanel.Visible then renderLog() end
        end
        if isMin then return end
        if curTab == "Utama" then
            setText(btn, running and (P.Farm.On and "STOP (Farmable)" or "STOP") or (P.HasState and "LANJUT" or "START"))
            setColor(btn, running and C.red or C.green)
            local sid = P.Config.SeedId
            setText(seedBtn, sid and ("Seed: %s x%d"):format(itemName(sid), invCount(sid)) or "Seed: Auto (ketuk untuk pilih)")
            local bid = blockOfSeed(sid)
            local blk = bid and (("%s x%d/%d"):format(itemName(bid), invCount(bid), P.Config.DropAt)) or "-"
            setText(info, ("Mode: %s\nTanam: %d | Panen: %d | Respawn: %d\nBlok: %s\nDi-drop: %d | Diambil: %d\nCollect gagal: %d %s\n%s"):format(
                tostring(P.Farm.On and "FARMABLE" or (P.Post or P.Phase)), P.Planted, P.Harvested, P.Respawns, blk, P.Dropped, P.Collected,
                P.CollectFail or 0, P.CollectInfo or "", P.AreaInfo or ""))
        elseif curTab == "Farmable" then
            farmRefresh()
        elseif curTab == "Titik" then
            setText(dropBtn, ("+ Tambah titik BLOCK (%d terpasang)\nX: hapus yang terakhir"):format(#P.Pts(P.BlockPts)))
            setText(seedPtBtn, ("+ Tambah titik SEED (%d terpasang)\nX: hapus yang terakhir"):format(#P.Pts(P.SeedPts)))
            setText(capBtn, ("Maks per titik: %d (ketuk: ubah)"):format(P.Config.TileCap or 4000))
            findDropList()
            local rows = {}
            for _, e in ipairs({ { "Block", P.BlockPts }, { "Seed", P.SeedPts } }) do
                for n, p in ipairs(P.Pts(e[2])) do
                    rows[#rows + 1] = ("%s %d (%d,%d): %d"):format(e[1], n, p.x, p.y, P.Stack(p))
                end
            end
            setText(ptsLbl, #rows > 0 and table.concat(rows, "  |  ") or "Berdiri di tempat drop, hadap ke arahnya, lalu ketuk Tambah.")
            setText(breakBtn, (type(P.BreakPoint) == "table") and ("Posisi break (%d,%d)\nketuk: ganti"):format(P.BreakPoint.x, P.BreakPoint.y) or "Set posisi break\n(posisi ini)")
        elseif curTab == "Break" then
            local gridN = 0
            for _ in pairs(P.Grid) do gridN = gridN + 1 end
            setText(gridInfo, ("Tile grid: %d\nBreak: %d\nPlace: %d"):format(gridN, P.Broken, P.Placed))
        elseif curTab == "Wings" then
            if not wingsFilled then fillWings() end
        elseif curTab == "Lain" then
            local tm = P.Tm or {}
            local function sec(v) return v and ("%.0fs"):format(v) or "-" end
            setText(updLbl, "Update: " .. tostring(P.UpdateStatus)
                .. ("\nStart (sejak script jalan): tunggu game %s | UI %s | data siap %s"):format(sec(tm.wait), sec(tm.ui), sec(tm.boot)))
            if rjLbl and P.RJ then
                setText(rjLbl, ("Reconnect: %s\nMasuk lagi: %dx | World: %s | AFK ping: %d\nJalan ulang: %s\n%s"):format(
                    tostring(P.RJ.status), P.RJ.count, P.RJ.last ~= "" and P.RJ.last or "-", P.AFK and P.AFK.count or 0, tostring(P.RJ.relaunch) .. " | log: " .. tostring(P.RJ.bootlog or ""), tostring(P.RJ.dbg or "")))
            end
        end
    end

    showTab(pages[G.N4TH_PlantTab or ""] and G.N4TH_PlantTab or "Utama")
    if G.N4TH_PlantMin then setMinimized(true) end
    task.spawn(function()
        while alive() and Gui and Gui.Parent do
            pcall(refreshUI)
            task.wait(0.25)
        end
    end)
end

---------------------------------------------------------------------
-- INIT
---------------------------------------------------------------------
if not alive() then return end
P.Status = "Mencari data game..."
buildUI()
if P.Tm then P.Tm.ui = os.clock() - P.StartedAt end

-- setelah data game terbaca (langsung, atau setelah masuk world dari layar pilih world)
function P.Boot()
    if P.Booted then return end
    P.Booted = true
    if P.Tm then P.Tm.boot = os.clock() - P.StartedAt end
    pcall(findTreeRefs)
    if P.RJ then pcall(P.RJ.hook) end
    P.Status = Refs.Punch and "Siap. Tekan START" or "Siap tanam; fungsi panen belum terbaca"
    print(("[T-0R] siap | World=%s Inv=%s State=%s Menu=%s Hud=%s SetTile=%s Net=%s ItemDB=%s"):format(
        tostring(Refs.World ~= nil), tostring(Refs.Inv ~= nil), tostring(Refs.State ~= nil), tostring(Refs.Menu ~= nil),
        tostring(Refs.Hud ~= nil), tostring(Refs.SetTile ~= nil), tostring(Refs.Net ~= nil), tostring(next(ItemDB) ~= nil)))
    local wasRunning = false
    local okL, r = pcall(P.LoadState)
    if okL then wasRunning = r else P.Status = "Gagal baca simpanan: " .. tostring(r):sub(1, 100) end
    P.StateLoaded = true
    if P.HasState and P.Config.AutoResume == false then
        P.Status = "Lanjut otomatis OFF (nyalakan di tab Lain)"
    end
    if P.Config.AutoStart then
        P.Start()
    elseif wasRunning and P.Config.AutoResume ~= false and P.HasState then
        P.Status = "Lanjut otomatis dari tahap terakhir sebelum disconnect..."
        -- v1.5.45: niat "sedang berjalan" tetap tersimpan, dan Start dicoba terus sampai world & karakter siap
        P.WantRun = true
        task.spawn(function()
            task.wait(2)
            while alive() and P.WantRun and not P.Running do
                local st = playerState()
                if Refs.World and st and not st.dead and not (P.RJ and P.RJ.busy) then P.Start() end
                task.wait(1)
            end
        end)
    end
end

local ok, res = pcall(scanGame)
if not ok or not res then
    local missing = {}
    for _, k in ipairs({ "World", "Inv", "State", "Menu", "Hud", "SetTile", "Net" }) do
        if not Refs[k] then missing[#missing + 1] = k end
    end
    if next(ItemDB) == nil then missing[#missing + 1] = "ItemDB" end
    P.Status = "Data belum lengkap: " .. table.concat(missing, ", ") .. " (mungkin di layar pilih world; mencoba masuk lagi)"
    warn("[T-0R] scan: " .. tostring(ok and res or ("error " .. tostring(res))) .. " | kurang: " .. table.concat(missing, ", "))
    -- ambil world terakhir dari state supaya reconnect tahu tujuannya, lalu cari data game terus sampai ketemu
    pcall(function()
        if P.RJ and P.RJ.last == "" and type(readfile) == "function" then
            local d = HttpService:JSONDecode(readfile(P.StatePath()))
            if type(d) == "table" and type(d.world) == "string" then P.RJ.last = d.world end
        end
    end)
    task.spawn(function()
        while alive() and not P.Booted do
            task.wait(2)
            if P.RJ and P.RJ.busy then continue end
            local o2, r2 = pcall(scanGame)
            if o2 and r2 then
                task.wait(1)
                P.Boot()
            elseif P.RJ and P.RJ.last ~= "" then
                P.Status = "Menunggu masuk world " .. P.RJ.last .. "..."
            end
        end
    end)
else
    P.Boot()
end
