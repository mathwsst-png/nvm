-- Folder & Item Scanner
-- Fungsi:
--   1) Mencatat semua Folder (struktur pohon) di service utama + jumlah isinya
--   2) Mencari Instance yang namanya mengandung TARGET ("Golden Sleigh Bell")
--   3) (Opsional, butuh executor) mencari di tabel data game lewat getgc
--      dan di Instance yang tidak punya parent (getnilinstances)
--   4) Hasil dicetak ke console dan disimpan ke file log

local CONFIG = {
    Target       = "Golden Sleigh Bell", -- nama item yang dicari (tidak peka huruf besar/kecil)
    ExactMatch   = false,                -- true = nama harus persis sama
    MaxDepth     = 6,                    -- kedalaman pohon folder yang dicetak
    ListFolders  = true,                 -- cetak daftar folder
    ScanGC       = true,                 -- cari di tabel data game (getgc)
    ScanNil      = true,                 -- cari di getnilinstances
    LogFile      = "ScanLog.txt",
}

local Players = game:GetService("Players")
local lp = Players.LocalPlayer

local roots = {
    game:GetService("Workspace"),
    game:GetService("ReplicatedStorage"),
    game:GetService("ReplicatedFirst"),
    game:GetService("Lighting"),
    game:GetService("StarterPack"),
    game:GetService("StarterGui"),
    game:GetService("StarterPlayer"),
    game:GetService("SoundService"),
    game:GetService("Teams"),
}
if lp then
    table.insert(roots, lp)                      -- Backpack, PlayerGui, PlayerScripts, dll.
    if lp.Character then table.insert(roots, lp.Character) end
end

local lines = {}
local function log(s)
    s = tostring(s)
    lines[#lines + 1] = s
    print(s)
end

local target = CONFIG.Target:lower()
local function nameMatch(name)
    name = tostring(name):lower()
    if CONFIG.ExactMatch then return name == target end
    return name:find(target, 1, true) ~= nil
end

local function path(inst)
    local ok, p = pcall(function() return inst:GetFullName() end)
    return ok and p or tostring(inst)
end

---------------------------------------------------------------------
-- 1) Pohon folder
---------------------------------------------------------------------
local folderCount = 0
local function walkFolders(inst, depth)
    if depth > CONFIG.MaxDepth then return end
    for _, child in ipairs(inst:GetChildren()) do
        if child:IsA("Folder") then
            folderCount += 1
            local n = #child:GetChildren()
            log(string.rep("  ", depth) .. "[Folder] " .. child.Name .. "  (" .. n .. " isi)")
            walkFolders(child, depth + 1)
        elseif #child:GetChildren() > 0 and depth < CONFIG.MaxDepth then
            -- masuk ke Model/Configuration/dll. supaya folder di dalamnya ikut terdeteksi
            walkFolders(child, depth + 1)
        end
    end
end

if CONFIG.ListFolders then
    log("===== DAFTAR FOLDER =====")
    for _, root in ipairs(roots) do
        log("> " .. root.Name)
        pcall(walkFolders, root, 1)
    end
    log("Total folder ditemukan: " .. folderCount)
end

---------------------------------------------------------------------
-- 2) Cari Instance bernama target
---------------------------------------------------------------------
log("")
log("===== PENCARIAN: " .. CONFIG.Target .. " =====")
local found = 0
for _, root in ipairs(roots) do
    local ok, descendants = pcall(function() return root:GetDescendants() end)
    if ok then
        for _, d in ipairs(descendants) do
            if nameMatch(d.Name) then
                found += 1
                log(("[Instance] %s  <%s>"):format(path(d), d.ClassName))
            end
            -- cek juga atribut / StringValue yang berisi nama item
            if d:IsA("StringValue") and nameMatch(d.Value) then
                found += 1
                log(("[StringValue] %s = \"%s\""):format(path(d), d.Value))
            end
            local okA, attrs = pcall(function() return d:GetAttributes() end)
            if okA then
                for k, v in pairs(attrs) do
                    if type(v) == "string" and nameMatch(v) then
                        found += 1
                        log(("[Attribute] %s  %s = \"%s\""):format(path(d), k, v))
                    end
                end
            end
        end
    end
end

---------------------------------------------------------------------
-- 3) Instance tanpa parent (nil)
---------------------------------------------------------------------
if CONFIG.ScanNil and type(getnilinstances) == "function" then
    log("")
    log("===== INSTANCE TANPA PARENT (nil) =====")
    local ok, list = pcall(getnilinstances)
    if ok and type(list) == "table" then
        for _, inst in ipairs(list) do
            if nameMatch(inst.Name) then
                found += 1
                log(("[nil] %s <%s>"):format(inst.Name, inst.ClassName))
            end
        end
    end
end

---------------------------------------------------------------------
-- 4) Tabel data game (getgc)
---------------------------------------------------------------------
if CONFIG.ScanGC and type(getgc) == "function" then
    log("")
    log("===== TABEL DATA GAME (getgc) =====")
    local ok, objs = pcall(getgc, true)
    local hits, limit = 0, 50
    if ok and type(objs) == "table" then
        for _, t in ipairs(objs) do
            if type(t) == "table" and hits < limit then
                local okIter = pcall(function()
                    for k, v in pairs(t) do
                        if type(k) == "string" and nameMatch(k) then
                            hits += 1
                            log(("[gc key] %s -> %s"):format(k, typeof(v)))
                        elseif type(v) == "string" and nameMatch(v) then
                            hits += 1
                            log(("[gc value] %s = \"%s\""):format(tostring(k), v))
                        end
                        if hits >= limit then break end
                    end
                end)
            end
        end
    end
    found += hits
    if hits >= limit then log("(dibatasi " .. limit .. " hasil pertama)") end
end

---------------------------------------------------------------------
-- Ringkasan & simpan log
---------------------------------------------------------------------
log("")
if found == 0 then
    log("TIDAK DITEMUKAN: \"" .. CONFIG.Target .. "\"")
else
    log("SELESAI: " .. found .. " hasil untuk \"" .. CONFIG.Target .. "\"")
end

if type(writefile) == "function" then
    pcall(writefile, CONFIG.LogFile, table.concat(lines, "\n"))
    print("Log disimpan ke file: " .. CONFIG.LogFile)
end
