-- Reads the spell scripts of the server with stubbed engine functions and writes the preview data of
-- the Magical Archive. usage (Windows):
-- luajit tools/gen_spell_preview.lua <canary dir> modules/game_cyclopedia/tab/magicalArchives/previewdata.lua
local canary, output = arg[1], arg[2]

local function readFile(path)
    local f = assert(io.open(path, "rb"), path)
    local s = f:read("*a")
    f:close()
    return s
end

local env = {}

-- numeric constants of the effects and missiles, from the C++ enums
local header = readFile(canary .. "/src/utils/utils_definitions.hpp")
for _, enum in ipairs({ "MagicEffectClasses", "ShootType_t" }) do
    local body = assert(header:match("enum%s+" .. enum .. "%s*:%s*[%w_]+%s*(%b{})"), enum)
    local value = -1
    for line in body:sub(2, -2):gsub("//[^\n]*", ""):gmatch("[^,]+") do
        local name, explicit = line:match("([%w_]+)%s*=%s*(%w+)")
        if name then
            value = tonumber(explicit) or env[explicit] or value + 1
        else
            name = line:match("([%w_]+)")
            value = value + 1
        end
        if name then
            env[name] = value
        end
    end
end

for name, value in header:gmatch("(ITEM_[%u%d_]+)%s*=%s*(%d+)") do
    env[name] = tonumber(value)
end

-- anything else: an object that accepts every call and returns itself
local function anything(name)
    local object = { __name = name }
    return setmetatable(object, {
        __index = function(_, key)
            return function()
                return nil
            end
        end,
        __call = function() return anything(name) end,
        __add = function() return 0 end, __sub = function() return 0 end,
        __mul = function() return 0 end, __div = function() return 0 end,
        __concat = function() return "" end
    })
end

local combats, spells, executed, sent, conjured

function env.Combat()
    local combat = { params = {} }
    function combat:setParameter(key, value) self.params[key] = value end
    function combat:setArea(area) self.area = area end
    function combat:setCallback() end
    function combat:setFormula() end
    function combat:addCondition() end
    function combat:setOrigin() end
    function combat:execute()
        executed = executed or self
        return true
    end
    combats[#combats + 1] = combat
    return combat
end

function env.createCombatArea(area, diagonal)
    return area
end

local function position()
    local p = { x = 100, y = 100, z = 7 }
    function p:sendMagicEffect(effect) sent = sent or effect end
    function p:sendDistanceEffect() end
    function p:getTile() return nil end
    function p:getNextPosition() end
    return setmetatable(p, { __index = function() return function() return nil end end })
end

local function creature()
    local c = {}
    function c:getPlayer() return self end
    -- conjure spells: the effect is the one the conjuring shows on the caster
    function c:conjureItem(_, _, _, effect)
        sent = sent or effect or env.CONST_ME_MAGIC_RED
        conjured = true
        return true
    end
    function c:getPosition() return position() end
    function c:getWheelSpellAdditionalArea() return false end
    function c:getWheelSpellAdditionalDuration() return 0 end
    function c:upgradeSpellsWOD() return 0 end
    function c:getLevel() return 100 end
    function c:getMagicLevel() return 50 end
    function c:getId() return 1 end
    function c:getDirection() return 0 end
    function c:getSummons() return {} end
    function c:getTarget() return nil end
    return setmetatable(c, { __index = function() return function() return nil end end })
end

function env.Spell(kind)
    local data = { kind = kind }
    local spell = {}
    local meta = {
        __index = function(_, key)
            if key == "register" then
                return function()
                    spells[#spells + 1] = { spell = spell, data = data }
                end
            end
            return function(_, value)
                if value == nil then
                    return data[key]
                end
                data[key] = value
            end
        end
    }
    return setmetatable(spell, meta)
end

setmetatable(env, {
    __index = function(_, key)
        if _G[key] ~= nil then
            return _G[key]
        end
        if key:match("^CONST_") or key:match("^AREA") then
            return nil
        end
        if key:match("^[A-Z][A-Z0-9_]+$") then
            return key
        end
        return anything(key)
    end
})
env.Condition = function() return anything("Condition") end
-- classes: tables that can receive methods and also be called
local function class(make)
    return setmetatable({}, { __call = function() return make() end })
end
env.Position = class(function() return position() end)
env.Tile = class(function() return nil end)
env.Creature = class(creature)
env.Player = class(creature)
env.Monster = class(creature)
env.Game = anything("Game")
env.Variant = class(function() return anything("Variant") end)
env.addEvent = function() end
env._G = env

local function run(path)
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    return pcall(chunk)
end

combats, spells = {}, {}
assert(run(canary .. "/data/scripts/lib/register_spells.lua"))

local files = {}
local listing = io.popen('dir /s /b "' .. canary:gsub("/", "\\") .. '\\data\\scripts\\spells\\*.lua" "' ..
    canary:gsub("/", "\\") .. '\\data\\scripts\\runes\\*.lua"')
for line in listing:lines() do
    files[#files + 1] = line
end
listing:close()
table.sort(files)

local result, failed = {}, {}
for _, path in ipairs(files) do
    combats, spells = {}, {}
    local ok, err = run(path)
    if not ok then
        failed[#failed + 1] = path .. ": " .. tostring(err)
    end
    for _, entry in ipairs(spells) do
        local data = entry.data
        executed, sent, conjured = nil, nil, false
        local cast = rawget(entry.spell, "onCastSpell")
        if cast then
            setfenv(cast, env)
            pcall(cast, entry.spell, creature(), creature(), false)
            if not executed and not sent then
                pcall(cast, creature(), anything("Variant"), false)
            end
        end
        local combat = executed
        if not combat then
            for _, c in ipairs(combats) do
                if c.params.COMBAT_PARAM_EFFECT or c.params.COMBAT_PARAM_DISTANCEEFFECT or c.params.COMBAT_PARAM_CHAIN_EFFECT then
                    combat = c
                    break
                end
            end
        end
        local chain = combat and combat.params.COMBAT_PARAM_CHAIN_EFFECT
        local missile = combat and combat.params.COMBAT_PARAM_DISTANCEEFFECT
        -- the missile of the equipped weapon is shown as a sword
        if missile == env.CONST_ANI_WEAPONTYPE then
            missile = env.CONST_ANI_WHIRLWINDSWORD
        end
        -- field and wall runes leave an item on the ground instead of showing an effect, and throw the
        -- same magic missile, whatever the server sends. The items are the yellow looking variants.
        local fields = {
            [env.ITEM_FIREFIELD_PVP_FULL] = 2131,
            [env.ITEM_POISONFIELD_PVP] = 2134,
            [env.ITEM_ENERGYFIELD_PVP] = 2135
        }
        local walls = { ["magic wall rune"] = env.ITEM_MAGICWALL, ["wild growth rune"] = env.ITEM_WILDGROWTH }
        local created = combat and fields[combat.params.COMBAT_PARAM_CREATEITEM] or
            data.kind == "rune" and walls[tostring(data.name):lower()]
        if created and missile then
            missile = env.CONST_ANI_ENERGY
        end
        local item = {
            chain = type(chain) == "number",
            item = created,
            effect = not created and (combat and combat.params.COMBAT_PARAM_EFFECT or chain or sent) or nil,
            missile = missile,
            area = combat and combat.area,
            direction = data.needDirection == true,
            target = data.needTarget == true or data.needCasterTargetOrDirection == true,
            self = conjured or data.isSelfTarget == true or data.selfTarget == true,
            rune = data.kind == "rune",
            words = type(data.words) == "string" and data.words or nil,
            name = type(data.name) == "string" and data.name or nil
        }
        -- finding creatures has nothing to show
        if item.words and item.words:find("^exiva") then
            item.effect, item.missile = nil, nil
        end
        if item.name and (type(item.effect) == "number" or type(item.missile) == "number") then
            result[#result + 1] = item
        elseif item.name then
            failed[#failed + 1] = "sem efeito: " .. item.name
        end
    end
end

table.sort(result, function(a, b) return a.name:lower() < b.name:lower() end)

local out = {
    "-- Generated from the spell scripts of the server (effects, missiles and areas): the preview of the",
    "-- Magical Archive. Keys are the spell words and, for runes, the rune name without spaces, lower case.",
    "-- In an area, 1 is hit, 3 is the origin that is also hit and 2 the origin that is not.",
    "SpellPreviewData = {"
}
local used = {}
for _, item in ipairs(result) do
    local key = item.rune and item.name:lower():gsub("%s+", "") or (item.words or item.name):lower()
    if not used[key] then
        used[key] = true
        local fields = {}
        if type(item.effect) == "number" then fields[#fields + 1] = "effect = " .. item.effect end
        if type(item.missile) == "number" then fields[#fields + 1] = "missile = " .. item.missile end
        if item.direction then fields[#fields + 1] = "direction = true" end
        if item.target then fields[#fields + 1] = "target = true" end
        if item.self then fields[#fields + 1] = "self = true" end
        if item.chain then fields[#fields + 1] = "chain = true" end
        if item.item then fields[#fields + 1] = "item = " .. item.item end
        if type(item.area) == "table" then
            local rows = {}
            for _, row in ipairs(item.area) do
                rows[#rows + 1] = '"' .. table.concat(row) .. '"'
            end
            fields[#fields + 1] = "area = { " .. table.concat(rows, ", ") .. " }"
        end
        out[#out + 1] = string.format("    [%q] = { %s },", key, table.concat(fields, ", "))
    end
end
out[#out + 1] = "}"
out[#out + 1] = ""

local f = assert(io.open(output, "wb"))
f:write(table.concat(out, "\r\n"))
f:close()

local count = 0
for _ in pairs(used) do count = count + 1 end
print("geradas " .. count .. " magias de " .. #files .. " arquivos; falhas/sem efeito: " .. #failed)
for i = 1, math.min(#failed, 25) do print("  " .. failed[i]) end
