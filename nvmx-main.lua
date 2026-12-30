-- Scan area base (hanya membaca, tidak memindahkan apa pun).
-- Berdiri di TENGAH area yang mau didekor, menghadap ke depan area, lalu jalankan.
local Players = game:GetService("Players")
local lp = Players.LocalPlayer

local RADIUS = 60  -- stud ke tiap arah
local CELL = 4     -- ukuran 1 kotak peta (stud)

local out = {}
local function add(fmt, ...) out[#out + 1] = select("#", ...) > 0 and string.format(fmt, ...) or fmt end

local char = lp.Character or lp.CharacterAdded:Wait()
local root = char:WaitForChild("HumanoidRootPart")
local center = root.Position

local ignore = {}
for _, p in ipairs(Players:GetPlayers()) do
    if p.Character then ignore[#ignore + 1] = p.Character end
end
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.FilterDescendantsInstances = ignore
ray.RespectCanCollide = true

local floor = workspace:Raycast(center, Vector3.new(0, -30, 0), ray)
if not floor then warn("[ScanArea] lantai tidak ketemu, berdiri di lantai dulu") return end
local floorY = floor.Position.Y
local roof = workspace:Raycast(center, Vector3.new(0, 200, 0), ray)
local look = root.CFrame.LookVector

add("=== SCAN AREA ===")
add("PlaceId: %d", game.PlaceId)
add("Posisi: (%.1f, %.1f, %.1f) | hadap: (%.2f, %.2f)", center.X, floorY, center.Z, look.X, look.Z)
add("Lantai: %s [%s]", floor.Instance:GetFullName(), floor.Material.Name)
add("Tinggi atap: %s", roof and string.format("%.1f stud", roof.Position.Y - floorY) or "tidak ada atap")

-- ===== peta lantai =====
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.FilterDescendantsInstances = ignore
overlap.RespectCanCollide = true

add("")
add("PETA (. kosong, # terisi, spasi tanpa lantai, @ kamu; atas = -Z, kanan = +X; 1 kotak = %d stud)", CELL)
local n = math.floor(RADIUS / CELL)
local free = 0
for iz = -n, n do
    local row = {}
    for ix = -n, n do
        local x, z = center.X + ix * CELL, center.Z + iz * CELL
        local hit = workspace:Raycast(Vector3.new(x, floorY + 6, z), Vector3.new(0, -10, 0), ray)
        local c = " "
        if hit then
            local parts = workspace:GetPartBoundsInBox(
                CFrame.new(x, floorY + 3, z), Vector3.new(CELL * 0.9, 5, CELL * 0.9), overlap)
            if #parts == 0 and math.abs(hit.Position.Y - floorY) < 0.6 then
                c = "."
                free = free + 1
            else
                c = "#"
            end
        end
        if ix == 0 and iz == 0 then c = "@" end
        row[#row + 1] = c
    end
    add(table.concat(row))
end
add("Kotak kosong: %d (sekitar %d stud persegi)", free, free * CELL * CELL)

local function attrs(o)
    local t = {}
    for k, v in pairs(o:GetAttributes()) do t[#t + 1] = k .. "=" .. tostring(v) end
    table.sort(t)
    return #t > 0 and table.concat(t, ", ") or "-"
end

-- ===== barang di sekitar =====
local groups, order = {}, {}
for _, d in ipairs(workspace:GetDescendants()) do
    if (d:IsA("Model") or d:IsA("Tool")) and not d:FindFirstChildOfClass("Humanoid") and not d:IsDescendantOf(char) then
        local ok, cf, size = pcall(d.GetBoundingBox, d)
        local offset = ok and cf.Position - center
        if ok and math.abs(offset.X) <= RADIUS and math.abs(offset.Z) <= RADIUS
            and math.max(size.X, size.Y, size.Z) <= 16 and math.max(size.X, size.Y, size.Z) > 0.5 then
            local key = string.format("%s | %.1f x %.1f x %.1f", d.Name, size.X, size.Y, size.Z)
            local g = groups[key]
            if not g then
                g = {count = 0, sample = d}
                groups[key] = g
                order[#order + 1] = key
            end
            g.count = g.count + 1
        end
    end
end
table.sort(order, function(a, b) return groups[a].count > groups[b].count end)
add("")
add("BARANG (nama | ukuran X x Y x Z) - %d jenis", #order)
for i, key in ipairs(order) do
    if i > 40 then break end
    local g = groups[key]
    add("%s | x%d", key, g.count)
    add("   path: %s", g.sample:GetFullName())
    add("   atribut: %s", attrs(g.sample))
end

-- ===== isi tas =====
add("")
add("ISI TAS:")
local function tools(container)
    for _, t in ipairs(container and container:GetChildren() or {}) do
        if t:IsA("Tool") then add("- %s | %s", t.Name, attrs(t)) end
    end
end
tools(lp:FindFirstChildOfClass("Backpack"))
tools(char)

-- ===== nama remote yang terkait penempatan (hanya didaftar, tidak dipanggil) =====
add("")
add("REMOTE terkait penempatan:")
local words = {"place", "build", "furni", "move", "pickup", "rotate", "base", "rig"}
for _, d in ipairs(game:GetService("ReplicatedStorage"):GetDescendants()) do
    if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then
        local name = d:GetFullName():lower()
        for _, w in ipairs(words) do
            if name:find(w, 1, true) then
                add("- %s %s", d.ClassName, d:GetFullName())
                break
            end
        end
    end
end

local text = table.concat(out, "\n")
print(text)
local copied = pcall(function() (setclipboard or toclipboard)(text) end)
local saved = pcall(function() writefile("scan_area.txt", text) end)
pcall(function()
    game:GetService("StarterGui"):SetCore("SendNotification", {
        Title = "Scan Area",
        Text = copied and "Selesai, hasil sudah tersalin" or (saved and "Tersimpan di scan_area.txt" or "Selesai, lihat console F9"),
        Duration = 6,
    })
end)
