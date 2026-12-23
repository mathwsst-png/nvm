local URL = "https://raw.githubusercontent.com/mathwsst-png/nvm/refs/heads/main/nvmx-main.lua"

local ok, err = pcall(function()
    -- ?t=... supaya tidak memakai salinan cache lama
    local source = game:HttpGet(URL .. "?t=" .. os.time())
    local fn = assert(loadstring(source))
    print("[Loader] versi: " .. (source:match('VERSION%s*=%s*"([^"]+)"') or "?"))
    fn()
end)
if not ok then warn("[Loader] gagal: " .. tostring(err)) end
