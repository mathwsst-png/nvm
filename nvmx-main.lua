
-- CRYPTO MARKET INSPECTOR
-- Read-only client inspection

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local keywords = {
    "crypto",
    "market",
    "price",
    "bitcoin",
    "mining",
    "coin"
}

local function matches(name)
    name = string.lower(name)

    for _, keyword in ipairs(keywords) do
        if string.find(name, keyword) then
            return true
        end
    end

    return false
end

local function inspect(root)
    print("\n--- INSPECTING:", root:GetFullName(), "---")

    for _, obj in ipairs(root:GetDescendants()) do
        if matches(obj.Name) then
            print(
                obj.ClassName,
                obj:GetFullName()
            )
        end
    end
end

inspect(ReplicatedStorage)
inspect(Workspace)

print("\n--- INSPECTION COMPLETE ---")
