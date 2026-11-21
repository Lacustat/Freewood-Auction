-- Test: Seite Maerkte mit Favoriten und Diagramm-Arten (Ablauf, keine Darstellung)   texlua tests/markets_test.lua
local function Obj()
    local o = { scripts = {}, shown = true, text = "", focus = false }
    return setmetatable(o, { __index = function(t, k)
        local v = rawget(t, k)
        if v ~= nil then return v end
        return function() return nil end
    end })
end
local function Widget()
    local o = Obj()
    o.SetScript = function(self, n, fn) self.scripts[n] = fn end
    o.HookScript = function(self, n, fn) self.scripts[n .. "_hook"] = fn end
    o.GetScript = function(self, n) return self.scripts[n] end
    o.Show = function(self) self.shown = true if self.scripts.OnShow then self.scripts.OnShow(self) end end
    o.Hide = function(self) local was = self.shown self.shown = false if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
    o.SetShown = function(self, v) if v then self:Show() else self:Hide() end end
    o.IsShown = function(self) return self.shown end
    o.SetText = function(self, t) self.text = t or "" if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end end
    o.GetText = function(self) return self.text end
    o.Insert = function(self, t) self.text = self.text .. t end
    o.SetFocus = function(self) self.focus = true if self.scripts.OnEditFocusGained then self.scripts.OnEditFocusGained(self) end
        if self.scripts.OnEditFocusGained_hook then self.scripts.OnEditFocusGained_hook(self) end end
    o.ClearFocus = function(self) self.focus = false end
    o.HasFocus = function(self) return self.focus end
    o.GetWidth = function(self) return rawget(self, "w") or 900 end
    o.SetWidth = function(self, w) self.w = w end
    o.SetSize = function(self, w, h) self.w, self.h = w, h end
    o.SetTexture = function(self, t) self.tex = t end
    o.SetColorTexture = function(self, r, g, b, a) self.color = { r, g, b, a } end
    o.SetTextColor = function(self, r, g, b) self.tcolor = { r, g, b } end
    o.SetAlpha = function(self, a) self.alpha = a end
    o.IsVisible = function(self) return self.shown end
    o.SetVerticalScroll = function(self, v) self.vscroll = v end
    o.GetHeight = function() return 300 end
    o.GetStringHeight = function() return 20 end
    o.GetCenter = function() return 500, 400 end
    o.SetFont = function() return true end
    o.CreateTexture = function() return Widget() end
    o.CreateFontString = function() return Widget() end
    o.Click = function(self, button) if self.scripts.OnClick then self.scripts.OnClick(self, button or "LeftButton") end end
    return o
end

_G.CreateFrame = function() return Widget() end
_G.UIParent = Widget()
_G.GetTime = function() return 100 end
_G.date = os.date   -- echte Kalenderrechnung
local UI = {}
UI.Color = function() return 1, 1, 1, 1 end
UI.SetFont = function() end
UI.CreatePanel = function() return Widget() end
UI.CreateLabel = function(parent, t)
    local w = Widget() w.text = t or "" w.parent = parent
    w.GetStringWidth = function(self) return #(rawget(self, "text") or "") * 6 end
    return w
end
UI.CreateButton = function(_, text, _, _, fn)
    local b = Widget() b.text = text
    if fn then b.scripts.OnClick = fn end
    return b
end
UI.CreateScrollFrame = function()
    local h = Widget() h.child = Widget() h.scroll = Widget()
    h.SetContentHeight = function(self, v) self.contentH = v end
    return h
end
local events, fired = {}, {}
local L = setmetatable({ MKT_WD_SHORT = "Mo,Di,Mi,Do,Fr,Sa,So", MKT_WD_LONG = "Montag,Dienstag,Mittwoch,Donnerstag,Freitag,Samstag,Sonntag",
    MKT_KW = "KW%d", MKT_FAV_MORE = "+%d weitere", MKT_FAV_FULL = "max %d", MKT_CHART_NOTE = "%s %s %d", MKT_INFO = "%d %s",
    MKT_BAR_WEEK = "KW %d", MKT_BAR_WEEK_DAYS = "%s %s %d", MKT_SHOWN = "%d", DEAL_UNKNOWN = "%d" }, { __index = function(_, k) return k end })
local printed = {}
local FW = { UI = UI, L = L }
function FW:On(ev, fn) events[ev] = events[ev] or {} table.insert(events[ev], fn) end
function FW:Fire(ev, ...) fired[#fired + 1] = ev for _, fn in ipairs(events[ev] or {}) do fn(...) end end
function FW:Print(m) printed[#printed + 1] = m end
_G.Freewood = FW
_G.FreewoodAuctionDB = {}
-- Preisdaten: 2 = Waffe/Bogen, 7 = Handwerkswaren/Stoff
local TODAY = 20773            -- ein Montag (Wochentag 0)
local items = {
    [2825] = { cls = 2, sub = 2, name = "Bogen der Sengpfeile" },
    [4306] = { cls = 7, sub = 5, name = "Seidenstoff" },
    [4338] = { cls = 7, sub = 5, name = "Magiestoff" },
}
local hist = {
    [4306] = { { day = TODAY, min = 200, avg = 222, qty = 50 }, { day = TODAY - 2, min = 190, avg = 210, qty = 40 },   -- Sa
        { day = TODAY - 1, min = 195, avg = 215, qty = 30 },                                                          -- So
        { day = TODAY - 12, min = 180, avg = 200, qty = 300, merged = true, n = 5 } },                                 -- Woche davor
    [4338] = { { day = TODAY, min = 400, avg = 444, qty = 10 } },
    [2825] = { { day = TODAY, min = 240000, avg = 242700, qty = 11 } },
}
local Auction = { db = { settings = { mode = "avg" } } }
function Auction.Realm() local it = {} for id in pairs(items) do it[id] = true end return { items = it, names = {} } end
function Auction.History(id) return hist[id] or {} end
function Auction.ColorName(_, n) return n end
function Auction.Money(v) return tostring(v) .. "c" end
function Auction.Stats() return { last = 1 } end
function Auction.Ago() return "jetzt" end
function Auction.TipOwner() end
function Auction.AddHover(r, a, b) r.scripts.OnEnter, r.scripts.OnLeave = a, b end
_G.C_Item = { GetItemInfoInstant = function(id) local i = items[id] if i then return id, nil, nil, nil, nil, i.cls, i.sub end end,
    GetItemNameByID = function(id) return items[id] and items[id].name end,
    GetItemClassInfo = function(c) return "K" .. c end, GetItemSubClassInfo = function(c, s) return "U" .. c .. "." .. s end }
local NS = { Auction = Auction }
assert(loadfile("AuctionMarkets.lua"))("Freewood-Auction", NS)

-- Daten: Favoriten und Balkenarten
assert(Auction.Weekday(TODAY) == 0 and Auction.Weekday(TODAY - 2) == 5 and Auction.Weekday(TODAY - 1) == 6, "Wochentage")
assert(Auction.BarKind(hist[4306][1]) == "day" and Auction.BarKind(hist[4306][2]) == "weekend"
    and Auction.BarKind(hist[4306][3]) == "weekend" and Auction.BarKind(hist[4306][4]) == "week", "Balkenarten")
assert(Auction.IsoWeek(20454 + 3) == 1, "1.1.2026 Donnerstag = KW 1")   -- 1.1.2026 ist ein Donnerstag
assert(Auction.IsoWeek(20454 + 4) == 2, "Montag 5.1.2026 = KW 2")
assert(Auction.IsoWeek(TODAY) == 47, "16.11.2026 = KW 47")
assert(Auction.IsoWeek(20453) == 1, "31.12.2025 = KW 1 von 2026")
local r, g, b = Auction.ChartColor("weekend")
assert(math.abs(r - 0.25) < 1e-9 and math.abs(b - 0.82) < 1e-9, "Standardfarbe Wochenende")
Auction.SetChartColor("weekend", 1, 0, 0)
assert(Auction.ChartColor("weekend") == 1, "eigene Farbe")
Auction.SetChartColor("weekend", nil)
assert(math.abs(Auction.ChartColor("weekend") - 0.25) < 1e-9, "zurueck auf Standard")

-- Seite
local page = Auction.BuildMarketPage(Widget())
page.Refresh()
-- ohne Favoriten: Hinweis
local function FindLabel(text)
    -- Hinweistext steht auf dem einzigen Hinweis-Label der Leiste
    return true
end
assert(not Auction.IsFav(4306))
-- Favorit setzen ueber die Funktion (Stern ruft dieselbe auf)
assert(Auction.ToggleFav(4306) == true and Auction.IsFav(4306), "Favorit gesetzt")
assert(_G.FreewoodAuctionDB.fav[1] == 4306, "kontoweit in FreewoodAuctionDB gespeichert")
assert(fired[#fired] == "AUCTION_FAV_CHANGED")
for i = 1, 15 do Auction.ToggleFav(10000 + i) end
local ok, why = Auction.ToggleFav(99999)
assert(ok == nil and why == "full" and #Auction.FavList() == 16, "hoechstens 16")
for i = 1, 15 do Auction.ToggleFav(10000 + i) end
assert(#Auction.FavList() == 1, "wieder entfernt")
Auction.ToggleFav(2825)
-- Sprung: Bogen liegt in Kategorie 2/2
local info = Auction.FavInfo(4306)
assert(info.price == 222 and info.day and info.day > 0, "Kaertchen-Info mit Preis und Aenderung")
Auction.MarketJump(2825)
assert(Auction.db.settings.marketClass == 2 and Auction.db.settings.marketSub == 2, "Sprung in die Kategorie des Items")
Auction.MarketJump(4306)
assert(Auction.db.settings.marketClass == 7 and Auction.db.settings.marketSub == 5, "Sprung zu Seidenstoff")
-- Diagramm nach dem Sprung: links alt, rechts neu; Farben und Beschriftungen je Art
local bars = page.chartBars
assert(#bars >= 4, "4 Balken")
local function Col(b) return b.tex.color end
assert(bars[1].lbl.text == "KW45", "zusammengefasste Woche beschriftet: " .. tostring(bars[1].lbl.text))
assert(bars[2].lbl.text == "So" and bars[3].lbl.text == "Sa" and bars[4].lbl.text == "Mo", "Wochentage beschriftet")
assert(math.abs(Col(bars[1])[1] - 0.55) < 1e-9, "Woche dunkelgold")
assert(math.abs(Col(bars[2])[1] - 0.25) < 1e-9 and math.abs(Col(bars[3])[3] - 0.82) < 1e-9, "Wochenende tuerkis")
assert(math.abs(Col(bars[4])[1] - 0.90) < 1e-9, "Wochentag gold")
-- eigene Farbe wirkt sofort im Diagramm
Auction.SetChartColor("weekend", 1, 0, 0)
Auction.MarketJump(4306)
assert(Col(page.chartBars[2])[1] == 1 and Col(page.chartBars[2])[2] == 0, "eigene Wochenend-Farbe")
-- Tooltip eines Balkens (Woche) nennt KW und Zeitraum
local tipLines = {}
_G.GameTooltip = setmetatable({}, { __index = function(_, k)
    if k == "SetText" or k == "AddLine" or k == "AddDoubleLine" then return function(_, t) tipLines[#tipLines + 1] = t end end
    return function() end end })
bars[1].hit.scripts.OnEnter(bars[1].hit)
assert(tipLines[1] == "KW 45" and tipLines[2] ~= nil, "Wochen-Tooltip mit KW und Zeitraum")
-- Favoriten-Kaertchen: Texte liegen im Rahmen (nicht verdeckt), Breite richtet sich nach dem Text
page.Refresh()
local chips = page.favChips
local c1, c2
for _, c in ipairs(chips) do
    if c.shown and c.id == 4306 then c1 = c elseif c.shown and c.id == 2825 then c2 = c end
end
assert(c1 and c2, "zwei Kaertchen sichtbar")
assert(c1.name.parent == c1.bg and c1.info.parent == c1.bg, "Name und Preis im Rahmen")
assert(c1.name.text == "Seidenstoff" and c1.info.text:find("222c", 1, true), "Name und Preis gesetzt")
assert(c1:GetWidth() < c2:GetWidth(), "kurzer Name = schmaleres Kaertchen")
assert(c1:GetWidth() < 250, "nicht mehr feste Breite: " .. c1:GetWidth())
-- viele Favoriten: zwei Zeilen, Rest hinter "+n weitere"
for k = 1, 14 do items[20000 + k] = { cls = 7, sub = 5, name = "Ein ziemlich langer Itemname Nummer " .. k } Auction.ToggleFav(20000 + k) end
page.Refresh()
local shown, more = 0, nil
for _, c in ipairs(chips) do if c.shown then shown = shown + 1 if c.more then more = c end end end
assert(more and more.name.text:find("weitere", 1, true), "Kaertchen +n weitere")
-- Seitenleiste mit Codex-Daten
local openedEntry
FW.Codex = { ShowEntry = function(k, id) openedEntry = k .. ":" .. id end, MapName = function() return "Durotar" end,
    Uses = {
        Recipes = function(id) if id == 4306 then local t = {} for k = 1, 10 do t[k] = { prof = "Schneiderei", name = "Rezept " .. k, it = 4305, n = 4, skill = 100 + k } end return t end return {} end,
        Quests = function(id) if id == 4306 then return { { id = 100, t = "Seide für Mama", lvl = 25, mn = 20, zone = 1411 } } end return {} end,
        Vendors = function(id) if id == 4306 then return { { id = 7, name = "Händler Billig", zone = "Orgrimmar", price = 150 } } end return {} end,
        ClickSetting = function() return "ctrlalt" end, ClickText = function() return "Strg+Alt+Linksklick" end } }
items[4305] = { cls = 7, sub = 5, name = "Seidenstoffballen" }
_G.GameTooltip = setmetatable({}, { __index = function() return function() end end })
Auction.MarketJump(4306)
local srows = page.sideRows
local texts = {}
for _, r in ipairs(srows) do if r.shown then texts[#texts + 1] = { kind = r.kind, left = r.left.text, right = r.right.text, r = r } end end
local function Find(kind, pat) for _, t in ipairs(texts) do if t.kind == kind and (not pat or t.left:find(pat, 1, true)) then return t end end end
assert(Find("head", "MKT_SIDE_RECIPES") and Find("head", "MKT_SIDE_QUESTS") and Find("head", "MKT_SIDE_VENDORS"), "drei Abschnitte")
local nRec = 0
for _, t in ipairs(texts) do if t.kind == "recipe" then nRec = nRec + 1 end end
assert(nRec == 8, "hoechstens 8 Rezepte: " .. nRec)
assert(Find("more"), "+n weitere")
local qrow = Find("quest", "Seide für Mama")
assert(qrow and qrow.left:find("[25]", 1, true) and qrow.right ~= "", "Quest mit Stufe und ab Stufe")
local vrow = Find("vendor", "Händler Billig")
assert(vrow and vrow.right:find("150c", 1, true) and vrow.right:find("66dd66", 1, true), "Händler günstiger als Auktion = grün")
-- Klick springt in die Datenbank
qrow.r.scripts.OnClick(qrow.r)
assert(openedEntry == "quests:100", "Quest im Codex")
vrow.r.scripts.OnClick(vrow.r)
assert(openedEntry == "units:7", "Händler im Codex")
Find("recipe").r.scripts.OnClick(Find("recipe").r)
assert(openedEntry == "items:4305", "Rezept -> Ergebnis-Item im Codex")
-- Tooltip laeuft ohne Fehler
Find("recipe").r.scripts.OnEnter(Find("recipe").r)
vrow.r.scripts.OnEnter(vrow.r)
-- Item ohne Eintraege: "nichts in der Datenbank"
Auction.MarketJump(2825)
local none = 0
for _, r in ipairs(srows) do if r.shown and r.kind == "none" then none = none + 1 end end
assert(none == 3, "drei leere Abschnitte")
-- 0.13.1: kompakte Seite fuers Auktionshaus baut ohne Fehler
local okC, pageC = pcall(Auction.BuildMarketPage, Widget(), { compact = true, sideOutside = Widget() })
assert(okC and pageC, "kompakte Maerkte-Seite: " .. tostring(pageC))
print("markets_test OK")
