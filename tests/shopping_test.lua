-- Test 0.13.0: Einkaufslisten (Daten, Scan-Treffer, Live-Suche, Reiter im Auktionshaus)   texlua tests/shopping_test.lua
local clock = 100
_G.GetTime = function() return clock end
local printed, fired, onHandlers, events = {}, {}, {}, {}
local FW = { L = setmetatable({}, { __index = function(_, k) return k end }), UI = {} }
function FW:Print(t) printed[#printed + 1] = t end
function FW:Fire(ev, ...) fired[#fired + 1] = ev for _, h in ipairs(onHandlers[ev] or {}) do h(...) end end
function FW:On(ev, fn) onHandlers[ev] = onHandlers[ev] or {} table.insert(onHandlers[ev], fn) end
function FW:RegisterEvent(ev, fn) events[ev] = fn return true end
_G.Freewood = FW
local M = {}
M.__index = function(t, k) if M[k] then return M[k] end if type(k) == "string" and k:match("^%u") then return function() end end end
function M.SetScript(f, k, fn) f.scripts = f.scripts or {} f.scripts[k] = fn end
function M.Show(f) f.shown = true if f.scripts and f.scripts.OnShow then f.scripts.OnShow(f) end end
function M.Hide(f) f.shown = false end
_G.CreateFrame = function() return setmetatable({}, M) end

local realm = { items = {}, names = {}, qual = {}, last = 1 }
local Auction = { db = { settings = {} } }
function Auction.Realm() return realm end
function Auction.Latest(id) local r = realm.items[id] if r then return { day = r[1], min = r[2], avg = r[3], qty = r[4] } end end
function Auction.History(id) local r = realm.items[id] if r then return { { avg = r[3] }, { avg = r[3] + 20 } } end return {} end
function Auction.Money(c) return tostring(c) .. "c" end
function Auction.ItemName(id) return realm.names[id] end
function Auction.SearchName(id) return realm.names[id] end
local open = false
function Auction.IsOpen() return open end
function Auction.InLastScan(id) if realm.seen then return realm.seen[id] == 1 end return nil end
local items = {
    [1] = { "Leinenstoff", 1, 5 }, [2] = { "Grober Leinenstoff", 1, 5 }, [3] = { "Leinenstoff-Muster", 2, 10 }, [4] = { "Eisenerz", 1, 10 },
}
_G.C_Item = { GetItemInfo = function(id) local i = items[id] if i then return i[1], "", i[2], 1, i[3] end end }
local NS = { Auction = Auction }
assert(loadfile("AuctionShopping.lua"))("Freewood-Auction", NS)
local S = Auction.Shop

-- Geld und Suchbegriffe
assert(S.ParseMoney("1g 50s 20c") == 15020 and S.ParseMoney("75s") == 7500 and S.ParseMoney("3") == 30000)
assert(S.ParseMoney("1,5") == 15000 and S.ParseMoney("") == nil and S.ParseMoney("abc") == nil and S.ParseMoney("2k") == 2)
assert(S.MoneyText(15020) == "1g 50s 20c" and S.MoneyText(0) == "0c" and S.MoneyText(nil) == "")
local t, ex, id = S.TermFromText("|cffffffff|Hitem:2589::|h[Leinenstoff]|h|r")
assert(t == "Leinenstoff" and ex and id == 2589, "Item-Link")
t, ex = S.TermFromText("  leinen  ")
assert(t == "leinen" and not ex)

-- Listen
assert(S.Selected() == nil)
local l = S.NewList("Stoffe")
assert(l and S.Selected() == l)
assert(select(2, S.NewList("Stoffe")) == "exists" and select(2, S.NewList("  ")) == "empty")
assert(S.AddItem(nil, { term = "Leinenstoff", exact = true }))
assert(select(2, S.AddItem(nil, { term = "leinenstoff", exact = true })) == "exists", "doppelt")
assert(S.AddItem(nil, { term = "leinen", exact = false, maxPrice = 120 }))
assert(S.RenameList("Stoffe", "Stoff") and S.Selected().name == "Stoff")
S.NewList("Erz")
assert(S.Selected().name == "Erz")
assert(S.Select("Stoff") and S.Selected().name == "Stoff")
-- Item-Knopf: ohne Liste wird eine angelegt
realm.names[4] = "Eisenerz"
assert(S.AddItemID(4) and S.Selected().items[3].term == "Eisenerz" and S.Selected().items[3].exact)
assert(S.RemoveItem("Stoff", 3) and #S.Selected().items == 2)
assert(S.UpdateItem("Stoff", 2, { minQuality = 2, maxPrice = false }) and S.Selected().items[2].minQuality == 2 and S.Selected().items[2].maxPrice == nil)
S.UpdateItem("Stoff", 2, { minQuality = false, maxPrice = 120 })

-- Namen
assert(S.NameMatches({ term = "leinenstoff", exact = true }, "Leinenstoff"))
assert(not S.NameMatches({ term = "leinenstoff", exact = true }, "Grober Leinenstoff"))
assert(S.NameMatches({ term = "LEINEN" }, "Grober Leinenstoff"))
assert(S.NameMatches({ term = "über" }, "Überragend") , "Umlaut gross/klein")

-- Scan-Treffer
for i, it in pairs(items) do realm.names[i] = it[1] end
realm.items = { [1] = { 10, 100, 110, 20 }, [2] = { 10, 150, 160, 5 }, [3] = { 10, 90, 95, 1 }, [4] = { 10, 50, 50, 99 } }
local m = S.ScanMatches({ term = "leinen", maxPrice = 120 })
assert(#m == 3 and m[1].id == 3 and m[1].under and m[2].id == 1 and m[2].under and not m[3].under, "sortiert, unter Hoechstpreis")
assert(m[2].avg == 120, "Scan-Schnitt ueber die Tage")
assert(#S.ScanMatches({ term = "leinen", minQuality = 2 }) == 1, "Mindestqualitaet")
assert(#S.ScanMatches({ term = "leinen", minLevel = 6 }) == 1, "Stufe")
realm.seen = { [1] = 1, [2] = 1 }
assert(#S.ScanMatches({ term = "leinen" }) == 2, "nur aus dem letzten Scan")
realm.seen = nil

-- Meldung nach dem Scan: erstes Mal still, danach mit Chat-Zeile
local p0 = #printed
onHandlers.AUCTION_DATA_CHANGED[1]()
assert(#printed == p0 and #S.hits == 2, "erster Stand still")
realm.last = 2
onHandlers.AUCTION_DATA_CHANGED[1]()
assert(printed[#printed]:find("SHOP_HITS", 1, true), "Meldung")
assert(fired[#fired] == "AUCTION_SHOP_HITS")
onHandlers.AUCTION_DATA_CHANGED[1]()
local before = #printed
onHandlers.AUCTION_DATA_CHANGED[1]()
assert(#printed == before, "gleicher Scan: keine neue Meldung")

-- Live-Suche
assert(select(2, S.SearchLive(S.Selected())) == "closed", "Auktionshaus zu")
open = true
local sent, ready, browse = {}, true, {}
_G.Enum = { AuctionHouseSortOrder = { Price = 0 } }
_G.C_AuctionHouse = {
    SendBrowseQuery = function(q) sent[#sent + 1] = q end,
    GetBrowseResults = function() return browse end,
    IsThrottledMessageSystemReady = function() return ready end,
}
local done, steps
assert(S.SearchLive(S.Selected(), function(res, aborted) done = { res = res, aborted = aborted } end, function(i, n) steps = i .. "/" .. n end))
assert(#sent == 1 and sent[1].searchString == "Leinenstoff" and sent[1].sorts[1].sortOrder == 0 and steps == "1/2", "erste Anfrage")
assert(select(2, S.SearchLive(S.Selected())) == "busy")
browse = { { itemKey = { itemID = 1 }, minPrice = 95, totalQuantity = 7 }, { itemKey = { itemID = 2 }, minPrice = 80, totalQuantity = 1 } }
events.AUCTION_HOUSE_BROWSE_RESULTS_UPDATED()
assert(#S.queue.results == 1 and S.queue.results[1].id == 1 and S.queue.results[1].live, "genau: nur Leinenstoff")
-- Pause vor der naechsten Anfrage, dann gebremst
S.Tick()
assert(#sent == 1, "Pause")
clock = clock + 1
ready = false
S.Tick()
assert(#sent == 1, "gebremst")
ready = true
clock = clock + 1
S.Tick()
assert(#sent == 2 and sent[2].searchString == "leinen", "zweite Anfrage")
-- Zeitlimit: keine Antwort
clock = clock + 10
S.Tick()
clock = clock + 1
S.Tick()
assert(done and not done.aborted and #done.res == 1, "fertig nach Zeitlimit")
assert(S.queue == nil)
-- Schliessen bricht ab
S.SearchLive(S.Selected(), function(res, aborted) done = { res = res, aborted = aborted } end)
events.AUCTION_HOUSE_CLOSED()
assert(done.aborted and S.queue == nil, "Abbruch beim Schliessen")

-- Reiter im Auktionshaus
local created, buttons = {}, {}
local lib = {}
function lib:CreateTab(id, frame, text) created[#created + 1] = { id = id, frame = frame, text = text } buttons[id] = { SetText = function(b, x) b.text = x end } end
function lib:DoesIDExist(id) return buttons[id] ~= nil end
function lib:GetButton(id) return buttons[id] end
_G.LibStub = { GetLibrary = function(_, name) if name == "LibAHTab-1-0" then return lib end end }
_G.AuctionHouseFrame = setmetatable({ Tabs = { {}, {}, {} } }, M)
FW.UI.CreatePanel = function() return setmetatable({}, M) end
local builtShop
Auction.BuildShoppingPage = function(parent) builtShop = parent local p = setmetatable({}, M) p.Refresh = function() p.refreshed = true end return p end
assert(loadfile("AuctionAH.lua"))("Freewood-Auction", NS)
events.AUCTION_HOUSE_SHOW()
assert(#created == 4 and created[1].id == "FreewoodShopping" and created[1].text == "SHOP_TAB", "vier Reiter")
assert(created[2].text == "AUC_PAGE_MARKET" and created[3].text == "AUC_PAGE_ME" and created[4].text == "AUC_PAGE_DEALS")
events.AUCTION_HOUSE_SHOW()
assert(#created == 4, "nur einmal")
created[1].frame:Show()
assert(builtShop == created[1].frame and created[1].frame.page.refreshed, "Seite beim ersten Zeigen gebaut")
assert(buttons.FreewoodShopping.text:find("(2)", 1, true), "Treffer am Reiter")
-- 0.13.1: Portraet verbergen, Maerkte mit Seitenleiste aussen
local portrait = setmetatable({ shown = true }, M)
rawset(AuctionHouseFrame, "PortraitContainer", portrait)
local mopts
Auction.BuildMarketPage = function(parent, o) mopts = o return setmetatable({}, M) end
created[1].frame:Hide()
created[2].frame:Show()
assert(mopts and mopts.compact and mopts.sideOutside == AuctionHouseFrame, "Maerkte: schmal, Seitenleiste aussen")
assert(portrait.shown ~= false, "0.14.0: Portraet bleibt sichtbar")
assert(Auction.AHTabs.TOP == -60, "Inhalt unter dem Portraet")
created[2].frame:Hide()
print("shopping_test: ok")

buttons_made, boxes_made = {}, {}
-- Seite bauen (Attrappen): Liste anlegen, Eintrag hinzufuegen, in Scan-Daten suchen
local function W()
    local o = setmetatable({ shown = true }, M)
    o.edit = setmetatable({ text = "" }, M)
    o.edit.GetText = function(e) return e.text end
    o.edit.SetText = function(e, x) e.text = x end
    o.edit.HasFocus = function() return false end
    o.GetText = function(self) return self.edit.text end
    o.SetText = function(self, x) self.edit.text = x or "" self.text = x end
    o.IsVisible = function() return true end
    o.child = setmetatable({}, M)
    o.label = setmetatable({}, M)
    o.CreateTexture = function() return setmetatable({}, M) end
    return o
end
FW.UI = setmetatable({
    CreatePanel = function() local b = W() boxes_made[#boxes_made + 1] = b return b end,
    CreateLabel = function() local l = W() l.SetText = function(s, x) s.text = x end return l end,
    CreateButton = function(_, t, _, _, fn) local b = W() b.onClick = fn b.label0 = t buttons_made[#buttons_made + 1] = b b.SetLabel = function(s, x) s.labelText = x end
        b.SetStyle = function(s, x) s.style = x end
        b.GetScript = function(s, k) return k == "OnClick" and (s.scripts and s.scripts.OnClick or s.onClick) end
        return b end,
    CreateCheckbox = function(_, _, g, set) local c = W() c.Refresh = function() end c.set = set return c end,
    CreateScrollFrame = function() local s = W() s.SetContentHeight = function() end return s end,
    CreateDropdown = function() local d = W() d.SetValue = function(s, v) s.value = v end return d end,
    SetFont = function() end, Color = function() return 1, 1, 1 end, RarityHex = function() return "ffffff" end,
}, {})
_G.CreateFrame = function() return W() end
Auction.ColorName = function(id, n) return n end
open = false
assert(loadfile("AuctionShoppingUI.lua"))("Freewood-Auction", NS)
local page = Auction.BuildShoppingPage(W())
page.Refresh()
S.Select("Stoff")
page.Refresh()
-- 0.14.0: Aufbau mit Listenmenue oben, Eintraegen links, Bearbeitungsfeld nur bei Bedarf
local nLists = #S.Lists()
local function Btn(label) for _, b in ipairs(buttons_made) do if b.label0 == label then return b end end end
local bNew = Btn("SHOP_NEW")
bNew.scripts.OnClick(bNew)                       -- Namensmodus
local nb = boxes_made[1]
nb:SetText("Kraeuter")
nb.onEnter()
assert(#S.Lists() == nLists + 1 and S.Selected().name == "Kraeuter", "Neu ueber Namensfeld")
local bRen = Btn("SHOP_RENAME")
bRen.scripts.OnClick(bRen)
nb:SetText("Kraeuter 2")
nb.onEnter()
assert(S.Selected().name == "Kraeuter 2", "Umbenennen")
local add = Btn("SHOP_ADD_ENTRY")
add.scripts.OnClick(add)
local termBox = boxes_made[4]
termBox:SetText("Friedensblume")
local save = Btn("SHOP_ADD")
save.scripts.OnClick(save)
assert(#S.Selected().items == 1 and S.Selected().items[1].term == "Friedensblume", "Eintrag ueber Bearbeitungsfeld")
local del = Btn("SHOP_DELETE")
del.scripts.OnClick(del) del.scripts.OnClick(del)
assert(#S.Lists() == nLists and not S.Find("Kraeuter 2"), "Loeschen mit Rueckfrage")
print("shopping page: ok")
