-- Test 0.12.2: leerer Realmname, Zusammenfuehren von Bereichen ohne Realm   texlua tests/realm_test.lua
local printed = {}
local FW = { L = setmetatable({}, { __index = function(_, k) return k end }), Util = {} }
function FW:NewModule() return { db = { settings = {} } } end
function FW:RequireAPI() return true end
function FW:Print(t) printed[#printed + 1] = t end
function FW:RegisterEvent() end
function FW:Fire() end
_G.Freewood = FW
local norm, plain = "", ""
_G.GetNormalizedRealmName = function() return norm end
_G.GetRealmName = function() return plain end
_G.UnitFactionGroup = function() return "Horde" end
_G.FreewoodAuctionDB = { realms = {
    ["Realm8PvP-Horde"] = { items = { [1] = { 10, 5, 5, 1, 11, 6, 6, 1 }, [2] = { 10, 9, 9, 1, wk = { 3, 1, 1, 1, 4 } } },
        names = { [1] = "A", [2] = "B" }, qual = {}, last = 100, count = 2 },
    ["-Horde"] = { items = { [1] = { 11, 7, 7, 2, 12, 8, 8, 2 }, [3] = { 12, 1, 1, 1 }, [2] = { 12, 4, 4, 1, wk = { 3, 2, 2, 2, 5 } } },
        names = { [3] = "C" }, qual = { [3] = 2 }, last = 200, count = 9, scanID = 4, seen = { [1] = 4 } },
    ["Andere-Allianz"] = { items = { [9] = { 1, 1, 1, 1 } }, names = {}, qual = {}, last = 1, count = 1 },
} }
local NS = {}
assert(loadfile("Auction.lua"))("Freewood-Auction", NS)
local A = NS.Auction
local db = FreewoodAuctionDB
-- 1. kein Name vom Spiel: der Realm dieser Fraktion mit Daten
assert(A.RealmKey() == "Realm8PvP-Horde", "Rueckfall auf bekannten Realm: " .. A.RealmKey())
-- 2. zusammenfuehren
local moved = A.FixRealmKeys()
assert(moved == 3 and db.realms["-Horde"] == nil, "uebernommen und entfernt")
local r = db.realms["Realm8PvP-Horde"]
assert(table.concat(r.items[1], ",") == "10,5,5,1,11,7,7,2,12,8,8,2", "Tage vereinigt, gleicher Tag: neuer gewinnt: " .. table.concat(r.items[1], ","))
assert(r.items[3] and r.names[3] == "C" and r.qual[3] == 2, "neues Item")
assert(r.items[2].wk[5] == 5 and r.items[2].wk[2] == 2, "Woche mit mehr Tagen")
assert(r.last == 200 and r.scanID == 4 and r.seen[1] == 4, "letzter Scan uebernommen")
assert(db.realms["Andere-Allianz"].items[9], "andere Fraktion unberuehrt")
assert(printed[1] == "REALM_MERGED")
-- 3. Name kommt wieder: Leerzeichen wie GetNormalizedRealmName entfernt, gemerkt
norm, plain = "", "Realm8 PvP"
assert(A.RealmKey() == "Realm8PvP-Horde" and db.lastRealm == "Realm8PvP", "aus GetRealmName")
norm, plain = "", ""
assert(A.RealmKey() == "Realm8PvP-Horde", "gemerkter Realm")
-- 4. eigener Realm leer, anderer Realm derselben Fraktion hat Daten: nichts verschieben
norm = "Neu"
db.realms["-Horde"] = { items = { [5] = { 1, 1, 1, 1 } }, names = {}, qual = {}, last = 300, count = 1 }
assert(A.FixRealmKeys() == 0 and db.realms["-Horde"], "nicht in den falschen Realm")
print("realm_test: ok")
