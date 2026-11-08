-- Test "Fuer mich": Ruestungsart-Auswahl und stabile Trefferzahl (texlua tests/me_test.lua)
local fails, n = 0, 0
local function eq(a, b, m) n = n + 1; if a ~= b then fails = fails + 1; print("FEHLER " .. m, a, b) end end

local STR = "ITEM_MOD_STRENGTH_SHORT"
local items = {
    [1] = { name = "Stoffhaube", cls = 4, sub = 1, loc = "INVTYPE_HEAD", lvl = 43, stats = { [STR] = 5 } },
    [2] = { name = "Lederhaube", cls = 4, sub = 2, loc = "INVTYPE_HEAD", lvl = 43, stats = { [STR] = 6 } },
    [3] = { name = "Kettenhaube", cls = 4, sub = 3, loc = "INVTYPE_HEAD", lvl = 43, stats = { [STR] = 7 } },
    [4] = { name = "Plattenhaube", cls = 4, sub = 4, loc = "INVTYPE_HEAD", lvl = 43, stats = { [STR] = 8 } },
    [5] = { name = "Umhang", cls = 4, sub = 1, loc = "INVTYPE_CLOAK", lvl = 43, stats = { [STR] = 3 } },
}
local loaded = true       -- false: Spiel liefert noch nichts
local emptyStats = false  -- true: GetItemStats liefert leere Tabellen
_G.GetItemInfo = function(id)
    local it = items[id]; if not it or not loaded then return nil end
    return it.name, "item:" .. id, 1, 20, it.lvl, "", "", 1, it.loc
end
_G.GetItemStats = function(link)
    if emptyStats then return {} end
    local id = tonumber(string.match(link, "item:(%d+)")); return items[id].stats
end
_G.GetInventoryItemLink = function(_, sl) if sl == 1 then return "item:99" end end
items[99] = { name = "alt", cls = 4, sub = 1, loc = "INVTYPE_HEAD", lvl = 1, stats = { [STR] = 1 } }
_G.UnitName = function() return "Test" end
_G.GetRealmName = function() return "R" end
_G.UnitClass = function() return "Krieger", "WARRIOR" end
_G.UnitLevel = function() return 45 end
_G.GetTime = function() return 1 end

local FW = { UI = {}, L = setmetatable({}, { __index = function(_, k) return k end }) }
_G.Freewood = FW
local Auction = { db = {}, ColorName = function() end, Log = function() end,
    ItemClassOf = function(id) return items[id].cls, items[id].sub end,
    Realm = function() local t = {} for id in pairs(items) do if id ~= 99 then t[id] = true end end return { items = t } end,
    Latest = function() return { min = 100 } end }
assert(loadfile("AuctionMe.lua"))("Freewood-Auction", { Auction = Auction })
assert(Auction.MeSearchGear, "MeSearchGear fehlt")
local function ids(list) local t = {} for _, r in ipairs(list) do t[#t + 1] = r.id end table.sort(t) return table.concat(t, ",") end

-- ohne Auswahl: Automatik (Krieger Stufe 45 darf alles bis Platte)
local list = Auction.MeSearchGear()
eq(ids(list), "1,2,3,4,5", "ohne Auswahl alles")

-- Ruestungsart Kette: nur Kette (Umhang bleibt unberuehrt)
local m = Auction.MeSettings()
m.armor = { [3] = true }
eq(ids((Auction.MeSearchGear())), "3,5", "nur Kette plus Umhang")
m.armor = { [3] = true, [4] = true }
eq(ids((Auction.MeSearchGear())), "3,4,5", "Kette und Platte")
m.armor = {}

-- stabil: leere Werte des getragenen Items duerfen nicht 'alles verbessert' ergeben
local a = ids((Auction.MeSearchGear()))
emptyStats = true
local b = ids((Auction.MeSearchGear()))
eq(a, b, "Trefferzahl bleibt, auch wenn das Spiel kurz leere Werte liefert (Cache)")
emptyStats = false
loaded = false
eq(ids((Auction.MeSearchGear())), a, "Items bleiben, auch wenn das Spiel sie kurz nicht liefert")
print(string.format("%d Pruefungen, %d Fehler", n, fails))
os.exit(fails == 0 and 0 or 1)
