-- Test 0.12.0: Qualitaet (Link, Reihenfolge), letzter Scan, Anzeigen im Auktionshaus, Rezept-Tooltips   texlua tests/show_test.lua
local printed = {}
local FW = { L = setmetatable({}, { __index = function(_, k) return k end }), UI = {} }
function FW:Print(t) printed[#printed + 1] = t end
_G.Freewood = FW
local realm = { items = {}, names = {}, qual = {} }
local Auction = { db = { settings = {} } }
function Auction.Realm() return realm end
local open = true
function Auction.IsOpen() return open end
function Auction.ItemName(id) return realm.names[id] end
local NS = { Auction = Auction }

-- Spiel: geladene Items
local loaded = {}
_G.C_Item = {
    GetItemInfo = function(id) local l = loaded[id] if l then return l.name, "item:" .. id, l.q end end,
    GetItemNameByID = function(id) return loaded[id] and loaded[id].name end,
    RequestLoadItemDataByID = function() end,
}
assert(loadfile("AuctionCommon.lua"))("Freewood-Auction", NS)

-- Qualitaet aus der Linkfarbe
assert(Auction.QualityFromLink("|cffa335ee|Hitem:2825::|h[Hurrikan]|h|r") == 4, "lila")
assert(Auction.QualityFromLink("|cFF1EFF00|Hitem:1|h[x]|h|r") == 2, "gruen, Grossbuchstaben")
assert(Auction.QualityFromLink("item:5") == nil and Auction.QualityFromLink(nil) == nil)

-- Reihenfolge: Hinweis, Spiel (geladen), Codex, Scan
realm.qual[10] = 1
assert(Auction.ItemQuality(10) == 1, "nur Scan")
FW.Codex = { db = { iq = { [10] = 4 } } }
assert(Auction.ItemQuality(10) == 4, "Codex vor Scan")
loaded[10] = { name = "Hurrikan", q = 4 }
FW.Codex = nil
assert(Auction.ItemQuality(10) == 4, "Spiel vor Scan (Scan sagte weiss)")
assert(Auction.ItemQuality(10, 2) == 2, "Hinweis zuerst")
assert(Auction.ColorName(10, "Hurrikan"):find("a335ee", 1, true), "lila eingefaerbt")

-- letzter Scan
assert(Auction.InLastScan(10) == nil, "alte Daten: unbekannt")
realm.scanID, realm.seen = 3, { [10] = 3, [11] = 2 }
assert(Auction.InLastScan(10) == true and Auction.InLastScan(11) == false and Auction.InLastScan(12) == false, "letzter Scan")

-- Anzeigen: Auktionshaus zu
open = false
local ok, why = Auction.ShowInAH(10)
assert(not ok and why == "closed" and printed[#printed] == "TRADE_CLOSED", "zu")
open = true
-- ueber die Suchleiste des Blizzard-Fensters, mit dem Grundnamen
local search, mode, started
_G.AuctionHouseFrameDisplayMode = { Buy = 1 }
_G.AuctionHouseFrame = { SetDisplayMode = function(_, m) mode = m end,
    SearchBar = { SetSearchText = function(_, t) search = t end, StartSearch = function() started = true end } }
realm.names[10] = "Hurrikan des Adlers"
ok, why = Auction.ShowInAH(10)
assert(ok and why == "searchbar" and mode == 1 and search == "Hurrikan" and started, "Suchleiste mit Grundname")
-- unbekannter Grundname: gespeicherter Name
realm.names[20] = "Ritterschulterstuecke"
ok = Auction.ShowInAH(20)
assert(ok and search == "Ritterschulterstuecke", "gespeicherter Name")
-- ohne Suchleiste: SendBrowseQuery
_G.AuctionHouseFrame = nil
local q
_G.C_AuctionHouse = { SendBrowseQuery = function(t) q = t end }
ok, why = Auction.ShowInAH(10)
assert(ok and why == "browse" and q.searchString == "Hurrikan", "Ersatzweg")
-- gar nichts
_G.C_AuctionHouse = nil
ok, why = Auction.ShowInAH(10)
assert(not ok and why == "api")
-- kein Name
ok, why = Auction.ShowInAH(99)
assert(not ok and why == "noname")

-- Rezepte: halb geladener Tooltip wird nicht gemerkt
local tipLines = { "Muster: Dunkle Lederstiefel" }
_G.C_TooltipInfo = { GetItemByID = function() local t = {} for _, l in ipairs(tipLines) do t[#t + 1] = { leftText = l } end return { lines = t } end }
_G.ITEM_MIN_SKILL = "Benötigt %s (%d)"
_G.UnitName = function() return "T" end
_G.GetRealmName = function() return "R" end
_G.UnitClass = function() return "Jäger", "HUNTER" end
_G.UnitLevel = function() return 35 end
_G.GetTime = function() return 1 end
_G.GetProfessions = function() return 1 end
_G.GetProfessionInfo = function() return "Lederverarbeitung", nil, 151, 225 end
realm.items = { [7360] = { 1, 500, 500, 1 } }
Auction.ItemClassOf = function() return 9, 0 end
Auction.Latest = function() return { min = 500 } end
Auction.Log = function() end
assert(loadfile("AuctionMe.lua"))("Freewood-Auction", NS)
local list, extra = Auction.MeSearchRecipes()
assert(#list == 0 and extra.noTip == 1, "noch ohne Skill-Zeile")
tipLines = { "Muster: Dunkle Lederstiefel", "Benötigt Lederverarbeitung (165)" }
list = Auction.MeSearchRecipes()
assert(#list == 1 and list[1].skill == 165, "spaeter geladen: jetzt da (vorher bis /reload verloren)")
-- Diagnose
local d = Auction.RecipeDiag()
assert(#d == 1 and d[1].reason == "ok")
Auction.MeSettings().ahead = 10
d = Auction.RecipeDiag()
assert(d[1].reason == "high", "Skill zu hoch")
local sum = Auction.RecipeProbe()
assert(sum:find("high 1", 1, true), sum)

-- Schnaeppchen: nur Items aus dem letzten Scan
Auction.CutPercent = function() return 5 end
Auction.Today = function() return 100 end
Auction.Setting = nil
loaded[30] = { name = "A", q = 2 } loaded[31] = { name = "B", q = 2 }
_G.C_Item.GetItemInfo = function(id) local l = loaded[id] if l then return l.name, "item:" .. id, l.q, 1, 1, "", "", 1, "", "", 500 end end
realm.items = { [30] = { 100, 100, 100, 5 }, [31] = { 99, 100, 100, 5 } }
realm.scanID, realm.seen = 7, { [30] = 7, [31] = 6 }
assert(loadfile("AuctionDeals.lua"))("Freewood-Auction", NS)
local deals = Auction.DealList("vendor", 1)
assert(#deals == 1 and deals[1].id == 30, "nur im letzten Scan: " .. #deals)
realm.scanID, realm.seen = nil, nil
assert(#Auction.DealList("vendor", 1) == 2, "alte Daten ohne Scan-Marke: wie bisher")
-- 0.12.1: nummerierte Platzhalter in ITEM_MIN_SKILL brachen die Suche ab
_G.ITEM_MIN_SKILL = "Benötigt %1$s (%2$d)"
tipLines = { "Muster: Wildlederweste", "Benötigt Lederverarbeitung (120)" }
realm.items = { [7361] = { 1, 500, 500, 1 } }
assert(loadfile("AuctionMe.lua"))("Freewood-Auction", NS)
Auction.MeSettings().ahead = 25
local ok2, l2 = pcall(Auction.MeSearchRecipes)
assert(ok2, "kein Lua-Fehler: " .. tostring(l2))
assert(#l2 == 1 and l2[1].skill == 120, "Skill trotz nummerierter Vorlage gelesen")
print("show_test: ok")
