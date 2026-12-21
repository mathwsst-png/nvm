-- Loot Scanner (UI bertab)
-- Riwayat versi:
--   v2.6.0 (21 Des 2026): pilihan Part/Model + preview clone lokal di depan karakter
--   v2.4.0: Pantau (notifikasi + tanda otomatis), pencarian abaikan spasi, cari atribut/StringValue
--   v2.3.0: penanda di tepi layar diperbaiki, fallback posisi pivot, info area
--   v2.2.0: penanda kuning di layar + garis, outline Highlight
--   v2.0.0: UI bertab (Loot, Cari, Folder)
local VERSION = "v2.6.0"
local BUILD_DATE = "21 Des 2026"
-- Tab Loot  : daftar loot per nama + jumlah, search, detail posisi & jarak
-- Tab Cari  : cari nama apa saja di seluruh game (Workspace/ReplicatedStorage/Player)
-- Tab Folder: pilih folder sumber loot dari daftar folder, atau ketik namanya

local function notify(title, text)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = title, Text = text, Duration = 5
        })
    end)
    print("[" .. title .. "] " .. text)
end
notify("Loot Scanner " .. VERSION, "Script JALAN (build " .. BUILD_DATE .. ")")

local function main()
    -- matikan instance lama kalau skrip dijalankan ulang tanpa menutup
    local genv = (getgenv and getgenv()) or _G
    if genv.LootScannerKill then pcall(genv.LootScannerKill) end

    local Players = game:GetService("Players")
    local UIS = game:GetService("UserInputService")
    local RS = game:GetService("ReplicatedStorage")
    local lp = Players.LocalPlayer

    -- ===== parent GUI =====
    local parentGui
    pcall(function() if gethui then parentGui = gethui() end end)
    if not parentGui then
        local ok, cg = pcall(function() return game:GetService("CoreGui") end)
        if ok and cg then parentGui = cg end
    end
    if not parentGui then parentGui = lp:WaitForChild("PlayerGui") end

    local old = parentGui:FindFirstChild("LootScannerTabs")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui")
