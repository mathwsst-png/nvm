local G = (getgenv and getgenv()) or _G
for _, key in ipairs({ "__n4thOpus", "__GTFarm" }) do -- __GTFarm = nama versi lama
    if G[key] and G[key].Cleanup then pcall(G[key].Cleanup) end
    G[key] = nil
end
local Session = {}
Session.Build = "2026-12-15-siklus1"
G.__n4thOpus = Session
local function alive()
    return G.__n4thOpus == Session
end
-- Alias executor tetap lokal agar lingkungan game tidak ikut berubah.
local getgc = getgc or get_gc_objects
local getmodules = getmodules or get_modules
local gethui = gethui or get_hidden_gui
function Session.connectionFunction(connection)
    if type(connection) == "function" then return connection end
    local ok, fn = pcall(function() return connection.Function end)
    if ok and type(fn) == "function" then return fn end
    if type(getconnectionfunction) == "function" then
        ok, fn = pcall(getconnectionfunction, connection)
        if ok and type(fn) == "function" then return fn end
    end
end
function Session.scanStep(budget, visited)
    if visited % 64 ~= 0 or os.clock() < budget.next then return end
    task.wait()
    budget.next = os.clock() + 0.001
end
Session.InitStep = "layanan game"
function Session.download(url)
    local lastError = "respons kosong"
    local function checked(source)
        if type(source) ~= "string" or source:match("^%s*$") then return nil, "respons kosong" end
        if source:match("^%s*<") then return nil, "server mengirim HTML, bukan script/metadata" end
        if source:match("^%s*[45]%d%d[:%s]") then return nil, source:sub(1, 120) end
        return source
    end
    local ok, source = pcall(function() return game:HttpGet(url) end)
    if ok then
        local valid, reason = checked(source)
        if valid then return valid end
        lastError = reason
    else lastError = tostring(source) end
    local seen = {}
    for _, api in ipairs({ request or false, http_request or false, (syn and syn.request) or false, (http and http.request) or false }) do
        if type(api) == "function" and not seen[api] then
            seen[api] = true
            local sent, response = pcall(api, { Url = url, Method = "GET" })
            if sent and type(response) == "table" then
                local status = tonumber(response.StatusCode or response.Status)
                if status and (status < 200 or status >= 300) then
                    lastError = "HTTP " .. tostring(status)
                else
                    local valid, reason = checked(response.Body or response.body)
                    if valid then return valid end
                    lastError = reason
                end
            else lastError = tostring(response) end
        end
    end
    error("[n4th] Unduh gagal: " .. tostring(lastError), 0)
end
print("[n4th] Memuat build " .. Session.Build)
task.delay(45, function()
    if alive() and not Session.Ready then
        warn("[n4th] Masih memuat: " .. tostring(Session.InitStep)
            .. ". Kirim baris ini jika menu belum muncul.")
    end
end)

do
    local getId = getthreadidentity or get_thread_identity or getidentity or (syn and syn.get_thread_identity)
    if type(getId) == "function" then pcall(function() Session.Ident = getId() end) end
    Session.Exec = coroutine.create(function(job)
        while true do
            local ok, err = pcall(job)
            job = coroutine.yield(ok, err)
        end
    end)
end

---------------------------------------------------------------------
-- SERVICES & MODULE GAME
---------------------------------------------------------------------
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local VirtualUser = game:GetService("VirtualUser")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer
local PlayerGui
local Shared, WorldRemotes, SetTileRemote
local ItemDB, InventoryModule, NetOk, Net
local GameGui, ParticlesOk, ParticlesModule, MenuModOk, MenuModule
local RolesOk, RolesModule, SfxOk, SfxModule
