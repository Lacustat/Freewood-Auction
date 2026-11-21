-- Freewood-Auction: Seite "Maerkte" - Kategorien mit Symbolen und eine Kursliste wie an der Boerse. UNGEPRUEFT im Spiel.

local ADDON, NS = ...

local FW = _G.Freewood
local Auction = NS and NS.Auction
local UI = FW and FW.UI
if not FW or not Auction or not UI or not Auction.ColorName then
    return
end

local G = _G
local ROW_H = 22
local MAX_ROWS = 150
local SPARK_N = 8
local CAT_W = 176
local CHART_H = 146
local FAV_ROW_H = 24
local PANEL_W, PANEL_GAP = 330, 10   -- Seitenleiste "Wofuer / Wo kaufen" (0.11.0)
local STAR_FULL = "Interface\\AddOns\\Freewood-Auction\\Media\\Star_Full"
local STAR_EMPTY = "Interface\\AddOns\\Freewood-Auction\\Media\\Star_Empty"

-- Symbole der Hauptkategorien (Item-Klassen des Spiels); unbekannte Klassen bekommen das Fragezeichen
local ICONS = {
    [0] = "INV_Potion_51", [1] = "INV_Misc_Bag_08", [2] = "INV_Sword_04", [3] = "INV_Misc_Gem_01", [4] = "INV_Chest_Plate07",
    [5] = "INV_Misc_Dust_02", [6] = "INV_Ammo_Arrow_02", [7] = "INV_Fabric_Linen_01", [8] = "INV_Misc_Gem_Variety_01",
    [9] = "INV_Scroll_03", [10] = "INV_Misc_Coin_01", [11] = "INV_Misc_Quiver_03", [12] = "INV_Misc_Note_01",
    [13] = "INV_Misc_Key_03", [15] = "INV_Misc_Rune_01", [16] = "INV_Inscription_Tradeskill01", [17] = "INV_Pet_BattlePetTraining",
    [18] = "INV_Misc_Token_ArgentDawn3",
}
-- Symbole der Unterkategorien: SUBICONS[Klasse][Unterklasse]; fehlt ein Eintrag, gilt das Symbol der Hauptkategorie
local SUBICONS = {
    [0] = { [1] = "INV_Potion_54", [2] = "INV_Potion_28", [3] = "INV_Potion_71", [5] = "INV_Misc_Food_15", [7] = "INV_Misc_Bandage_12", [8] = "INV_Misc_Note_01" },
    [1] = { [0] = "INV_Misc_Bag_08", [1] = "INV_Misc_Bag_09", [2] = "INV_Misc_Bag_10", [3] = "INV_Misc_Bag_11", [4] = "INV_Misc_Bag_12" },
    [2] = { [0] = "INV_Axe_04", [1] = "INV_Axe_09", [2] = "INV_Weapon_Bow_05", [3] = "INV_Weapon_Rifle_01", [4] = "INV_Mace_01", [5] = "INV_Mace_04",
        [6] = "INV_Spear_06", [7] = "INV_Sword_04", [8] = "INV_Sword_27", [10] = "INV_Staff_08", [13] = "INV_Weapon_Hand_01", [14] = "INV_Misc_Bone_01",
        [15] = "INV_Weapon_ShortBlade_05", [16] = "INV_ThrowingKnife_01", [18] = "INV_Weapon_Crossbow_01", [19] = "INV_Wand_01", [20] = "INV_Fishingpole_01" },
    [4] = { [0] = "INV_Misc_Cape_01", [1] = "INV_Chest_Cloth_17", [2] = "INV_Chest_Leather_03", [3] = "INV_Chest_Chain_05", [4] = "INV_Chest_Plate07",
        [6] = "INV_Shield_04", [7] = "INV_Misc_Book_07", [8] = "INV_Misc_Idol_01", [9] = "INV_Misc_Idol_02", [10] = "INV_Misc_Idol_03" },
    [6] = { [2] = "INV_Ammo_Arrow_02", [3] = "INV_Ammo_Bullet_02" },
    [7] = { [1] = "INV_Gizmo_01", [4] = "INV_Misc_Gem_01", [5] = "INV_Fabric_Linen_01", [6] = "INV_Misc_LeatherScrap_02", [7] = "INV_Ingot_03",
        [8] = "INV_Misc_Food_15", [9] = "INV_Misc_Herb_01", [10] = "INV_Elemental_Mote_Air01", [11] = "INV_Misc_Gear_01", [12] = "INV_Enchant_DustArcane",
        [13] = "INV_Misc_Gem_Variety_01" },
    [9] = { [0] = "INV_Misc_Book_09", [1] = "INV_Misc_ArmorKit_17", [2] = "INV_Fabric_Linen_01", [3] = "INV_Misc_Gear_01", [4] = "INV_Hammer_20",
        [5] = "INV_Misc_Food_15", [6] = "INV_Potion_24", [7] = "INV_Misc_Bandage_12", [8] = "INV_Enchant_DustArcane", [9] = "INV_Fishingpole_01",
        [10] = "INV_Misc_Gem_01" },
    [11] = { [2] = "INV_Misc_Quiver_03", [3] = "INV_Misc_Ammo_Bullet_01" },
}
local ORDER = { 2, 4, 1, 0, 7, 6, 11, 9, 5, 12, 13, 15, 3, 8, 10, 14, 16, 17, 18 }
local GREEN, RED = "ff66dd66", "ffee6655"

local function Secret(v) return FW.Util and FW.Util.IsSecret and FW.Util.IsSecret(v) or false end
local function Setting(k, d)
    local s = Auction.db and Auction.db.settings
    if s and s[k] ~= nil then return s[k] end
    return d
end
local function Set(k, v)
    if Auction.db and Auction.db.settings then Auction.db.settings[k] = v end
end
local function Now() return G.GetTime and G.GetTime() or 0 end

------------------------------------------------------------------------
-- Daten
------------------------------------------------------------------------

local classCache = {}

-- Klasse und Unterklasse eines Items (sofort, ohne Nachladen); nil, wenn das Spiel sie nicht nennt
function Auction.ItemClassOf(id)
    local c = classCache[id]
    if c ~= nil then return c and c[1], c and c[2] end
    local cls, sub
    if G.C_Item and G.C_Item.GetItemInfoInstant then
        local ok, _, _, _, _, _, a, b = pcall(G.C_Item.GetItemInfoInstant, id)
        if ok and type(a) == "number" and not Secret(a) then cls, sub = a, (type(b) == "number" and not Secret(b)) and b or 0 end
    end
    if cls == nil and G.GetItemInfoInstant then
        local ok, _, _, _, _, _, a, b = pcall(G.GetItemInfoInstant, id)
        if ok and type(a) == "number" and not Secret(a) then cls, sub = a, (type(b) == "number" and not Secret(b)) and b or 0 end
    end
    if cls == nil then
        local fn = (G.C_Item and G.C_Item.GetItemInfo) or G.GetItemInfo
        if fn then
            local ok, _, _, _, _, _, _, _, _, _, _, _, a, b = pcall(fn, id)
            if ok and type(a) == "number" and not Secret(a) then cls, sub = a, (type(b) == "number" and not Secret(b)) and b or 0 end
        end
    end
    if cls == nil then return nil end        -- nicht merken: spaeter nochmal versuchen
    classCache[id] = { cls, sub }
    return cls, sub
end

-- Name eines Items: erst aus dem Scan, sonst vom Spiel (laedt bei Bedarf nach); nil, solange unbekannt
local asked = {}
function Auction.ItemName(id)
    local ok, realm = pcall(Auction.Realm)
    local n = ok and realm and realm.names and realm.names[id]
    if type(n) == "string" and n ~= "" and not Secret(n) then return n end
    local v
    if G.C_Item and G.C_Item.GetItemNameByID then
        local ok2, r = pcall(G.C_Item.GetItemNameByID, id)
        if ok2 and type(r) == "string" and r ~= "" and not Secret(r) then v = r end
    end
    if not v then
        local fn = (G.C_Item and G.C_Item.GetItemInfo) or G.GetItemInfo
        if fn then
            local ok3, r = pcall(fn, id)
            if ok3 and type(r) == "string" and r ~= "" and not Secret(r) then v = r end
        end
    end
    if not v and not asked[id] and G.C_Item and G.C_Item.RequestLoadItemDataByID then
        asked[id] = true
        pcall(G.C_Item.RequestLoadItemDataByID, id)
    end
    return v
end

local function ClassName(cls)
    local fn = (G.C_Item and G.C_Item.GetItemClassInfo) or G.GetItemClassInfo
    if fn then
        local ok, n = pcall(fn, cls)
        if ok and type(n) == "string" and n ~= "" and not Secret(n) then return n end
    end
    return "#" .. tostring(cls)
end

local function SubName(cls, sub)
    local fn = (G.C_Item and G.C_Item.GetItemSubClassInfo) or G.GetItemSubClassInfo
    if fn then
        local ok, n = pcall(fn, cls, sub)
        if ok and type(n) == "string" and n ~= "" and not Secret(n) then return n end
    end
    return "#" .. tostring(sub)
end

-- Kategorien aus den gescannten Items: { { cls, name, icon, count, subs = { { sub, name, count } } } }
function Auction.MarketCategories()
    local byCls, unknown = {}, 0
    for id in pairs(Auction.Realm().items) do
        local cls, sub = Auction.ItemClassOf(id)
        if cls then
            local c = byCls[cls]
            if not c then c = { cls = cls, count = 0, subs = {} }; byCls[cls] = c end
            c.count = c.count + 1
            c.subs[sub] = (c.subs[sub] or 0) + 1
        else
            unknown = unknown + 1
        end
    end
    local out, seen = {}, {}
    local function Add(cls)
        local c = byCls[cls]
        if not c or seen[cls] then return end
        seen[cls] = true
        c.name = ClassName(cls)
        c.icon = "Interface\\Icons\\" .. (ICONS[cls] or "INV_Misc_QuestionMark")
        local subs = {}
        for sub, n in pairs(c.subs) do subs[#subs + 1] = { sub = sub, name = SubName(cls, sub), count = n, icon = "Interface\\Icons\\" .. ((SUBICONS[cls] and SUBICONS[cls][sub]) or ICONS[cls] or "INV_Misc_QuestionMark") } end
        table.sort(subs, function(a, b) return a.sub < b.sub end)
        c.subs = subs
        out[#out + 1] = c
    end
    for _, cls in ipairs(ORDER) do Add(cls) end
    local rest = {}
    for cls in pairs(byCls) do if not seen[cls] then rest[#rest + 1] = cls end end
    table.sort(rest)
    for _, cls in ipairs(rest) do Add(cls) end
    return out, unknown
end

-- Aenderung in Prozent gegenueber dem vorigen Eintrag und gegenueber etwa einer Woche davor
local function Changes(hist, price, mode)
    local function V(e) return mode == "min" and e.min or e.avg end
    local day, week
    local cur = hist[1]
    if cur and hist[2] and V(hist[2]) > 0 then day = V(cur) / V(hist[2]) - 1 end
    if cur then
        local best
        for i = 2, #hist do
            if hist[i].day <= cur.day - 6 then best = hist[i] break end
        end
        if best and V(best) > 0 then week = V(cur) / V(best) - 1 end
    end
    return day, week
end

-- Kursliste einer Kategorie. sub == nil: ganze Hauptkategorie.
-- Rueckgabe: Liste { id, price, min, avg, qty, day, week, spark }, Index { day, week, n }
function Auction.MarketList(cls, sub, nameFilter)
    local mode = Setting("mode", "avg")
    if Auction.db and Auction.db.settings and Auction.db.settings.mode then mode = Auction.db.settings.mode end
    local out = {}
    local chD, chW = {}, {}
    local filter = nameFilter and nameFilter ~= "" and string.lower(nameFilter) or nil
    local names = Auction.Realm().names or {}
    for id in pairs(Auction.Realm().items) do
        local c, s = Auction.ItemClassOf(id)
        if c == cls and (sub == nil or s == sub) then
            local show = true
            local itemName = Auction.ItemName(id)
            if filter then
                show = itemName ~= nil and string.find(string.lower(itemName), filter, 1, true) ~= nil
            end
            local hist = Auction.History(id)
            local l = hist[1]
            if l then
                local price = mode == "min" and l.min or l.avg
                local d, w = Changes(hist, price, mode)
                if (l.qty or 0) >= 3 then
                    if d then chD[#chD + 1] = d end
                    if w then chW[#chW + 1] = w end
                end
                if show then
                    local spark = {}
                    for i = math.min(#hist, SPARK_N), 1, -1 do spark[#spark + 1] = mode == "min" and hist[i].min or hist[i].avg end
                    out[#out + 1] = { id = id, price = price, min = l.min, avg = l.avg, qty = l.qty or 0, day = d, week = w, spark = spark, name = itemName }
                end
            end
        end
    end
    local function Median(t)
        if #t == 0 then return nil end
        table.sort(t)
        local m = math.floor((#t + 1) / 2)
        return (#t % 2 == 1) and t[m] or (t[m] + t[m + 1]) / 2
    end
    return out, { day = Median(chD), week = Median(chW), n = #out }
end

------------------------------------------------------------------------
-- Favoriten (0.10.0): fuer alle Charaktere in FreewoodAuctionDB.fav (Liste von Item-IDs, Reihenfolge = Einfuegen)
------------------------------------------------------------------------

Auction.FAV_MAX = 16
local function FavList()
    local db = G.FreewoodAuctionDB
    if type(db) ~= "table" then return {} end
    if type(db.fav) ~= "table" then db.fav = {} end
    return db.fav
end
Auction.FavList = FavList

function Auction.IsFav(id)
    for _, v in ipairs(FavList()) do if v == id then return true end end
    return false
end

-- Rueckgabe: true = jetzt Favorit, false = entfernt, nil, "full" = Liste voll
function Auction.ToggleFav(id)
    id = tonumber(id)
    if not id then return nil end
    local list = FavList()
    for i, v in ipairs(list) do
        if v == id then
            table.remove(list, i)
            FW:Fire("AUCTION_FAV_CHANGED", id)
            return false
        end
    end
    if #list >= Auction.FAV_MAX then return nil, "full" end
    list[#list + 1] = id
    FW:Fire("AUCTION_FAV_CHANGED", id)
    return true
end

-- Kurzinfo fuer ein Favoriten-Kaertchen: Name, Preis, Aenderung zum vorigen Eintrag (nil ohne Daten)
function Auction.FavInfo(id)
    local mode = Setting("mode", "avg")
    local hist = Auction.History(id)
    local l = hist[1]
    local name = Auction.ItemName(id)
    if not l then return { id = id, name = name } end
    local day = Changes(hist, nil, mode)
    return { id = id, name = name, price = mode == "min" and l.min or l.avg, day = day, min = l.min, avg = l.avg, qty = l.qty or 0 }
end

------------------------------------------------------------------------
-- Diagramm (0.10.0): Art eines Eintrags, Kalenderwoche, Farben (einstellbar)
------------------------------------------------------------------------

-- Tag (Tage seit 1.1.1970, UTC) -> Wochentag 0 = Montag ... 6 = Sonntag
function Auction.Weekday(day) return (day + 3) % 7 end

-- "day" = einzelner Wochentag Mo-Fr, "weekend" = Samstag/Sonntag, "week" = Werktage einer Woche zusammengefasst
function Auction.BarKind(e)
    if e.merged then return "week" end
    return Auction.Weekday(e.day) >= 5 and "weekend" or "day"
end

-- ISO-Kalenderwoche des Tages (Woche mit dem Donnerstag)
function Auction.IsoWeek(day)
    local monday = day - Auction.Weekday(day)
    local thursday = monday + 3
    local t = G.date and G.date("!*t", thursday * 86400)
    if type(t) ~= "table" or not t.yday then return nil end
    local jan1 = thursday - (t.yday - 1)
    return math.floor((thursday - jan1) / 7) + 1
end

Auction.CHART_COLORS = {
    day = { 0.90, 0.75, 0.30 },       -- gold
    weekend = { 0.25, 0.78, 0.82 },   -- tuerkis
    week = { 0.55, 0.45, 0.20 },      -- dunkelgold
}
function Auction.ChartColor(kind)
    local s = Auction.db and Auction.db.settings
    local c = s and type(s.chartColors) == "table" and s.chartColors[kind]
    if type(c) == "table" and tonumber(c[1]) then return c[1], c[2], c[3] end
    local d = Auction.CHART_COLORS[kind] or Auction.CHART_COLORS.day
    return d[1], d[2], d[3]
end
function Auction.SetChartColor(kind, r, g, b)
    local s = Auction.db and Auction.db.settings
    if not s or not Auction.CHART_COLORS[kind] then return end
    if type(s.chartColors) ~= "table" then s.chartColors = {} end
    if r == nil then s.chartColors[kind] = nil else s.chartColors[kind] = { r, g, b } end
end

local function Pct(v)
    if not v then return "|cff9a978c-|r" end
    local col = v > 0.0005 and GREEN or (v < -0.0005 and RED or "ffcccccc")
    return string.format("|c%s%+.1f %%|r", col, v * 100)
end

------------------------------------------------------------------------
-- Seite
------------------------------------------------------------------------

local function Edit(parent, width, height)
    local box = UI.CreatePanel(parent, "card", "bronze")
    box:SetSize(width or 60, height or 22)
    local e = CreateFrame("EditBox", nil, box)
    e:SetPoint("TOPLEFT", box, "TOPLEFT", 6, -2)
    e:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -6, 2)
    e:SetAutoFocus(false)
    UI.SetFont(e, "body", 12)
    e:SetTextColor(UI.Color("text"))
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    e:SetScript("OnTextChanged", function() if box.onChange then box.onChange() end end)
    box.edit = e
    function box:GetText() return e:GetText() or "" end
    return box
end

local function Solid(parent, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    return t
end
local function Colour(t, r, g, b, a)
    if t.SetColorTexture then t:SetColorTexture(r, g, b, a or 1) else t:SetTexture(r, g, b, a or 1) end
end

-- opts (seit 0.13.1, Reiter im Auktionshaus): compact = schmalere Kategorien mit 2 px kleinerer Schrift,
-- sideOutside = Rahmen, an dessen rechter Seite die Seitenleiste ("Material fuer ...") AUSSERHALB haengt
function Auction.BuildMarketPage(parent, opts)
    opts = opts or {}
    local L = FW.L
    local page = CreateFrame("Frame", nil, parent)
    local CAT_W = opts.compact and 150 or CAT_W
    local CAT_ROW = opts.compact and 22 or 26
    local CAT_ICON = opts.compact and 18 or 22
    local CAT_FONT = opts.compact and 10 or 12
    local PANEL_W = opts.sideOutside and 0 or PANEL_W
    local PANEL_GAP = opts.sideOutside and 0 or PANEL_GAP
    local dirty, dirtyAt = true, 0
    local sortKey, sortDesc = "price", true
    local selCls, selSub = Setting("marketClass", nil), Setting("marketSub", nil)
    local selected
    local catRows, rows = {}, {}

    ---------------- links: Kategorien
    local catScroll = UI.CreateScrollFrame(page)
    catScroll:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    catScroll:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 0)
    catScroll:SetWidth(CAT_W)

    local function CatRow(i)
        local r = catRows[i]
        if r then return r end
        r = CreateFrame("Button", nil, catScroll.child)
        r:SetHeight(CAT_ROW)
        r.hl = Solid(r, "BACKGROUND"); r.hl:SetAllPoints(r); Colour(r.hl, 1, 1, 1, 0.10); r.hl:Hide()
        r.sel = Solid(r, "BACKGROUND"); r.sel:SetAllPoints(r); Colour(r.sel, 0.78, 0.6, 0.24, 0.28); r.sel:Hide()
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(CAT_ICON, CAT_ICON)
        r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
        r.text = UI.CreateLabel(r, "", { size = CAT_FONT })
        r.text:SetWordWrap(false)
        r:SetScript("OnEnter", function(self) self.hl:Show() end)
        r:SetScript("OnLeave", function(self) self.hl:Hide() end)
        r:SetScript("OnClick", function(self)
            selCls, selSub = self.cls, self.sub
            Set("marketClass", selCls); Set("marketSub", selSub)
            selected = nil
            dirty, dirtyAt = true, 0
        end)
        catRows[i] = r
        return r
    end

    local function LayoutCats()
        local cats, unknown = Auction.MarketCategories()
        local y, n = 0, 0
        for _, c in ipairs(cats) do
            n = n + 1
            local r = CatRow(n)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", catScroll.child, "TOPLEFT", 0, -y)
            r:SetPoint("TOPRIGHT", catScroll.child, "TOPRIGHT", 0, -y)
            r.cls, r.sub = c.cls, nil
            r.icon:ClearAllPoints(); r.icon:SetSize(CAT_ICON, CAT_ICON); r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
            r.icon:Show(); r.icon:SetTexture(c.icon)
            r.text:ClearAllPoints()
            r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0); r.text:SetPoint("RIGHT", r, "RIGHT", -4, 0)
            r.text:SetText(string.format("%s |cff9a978c(%d)|r", c.name, c.count))
            if selCls == c.cls and selSub == nil then r.sel:Show() else r.sel:Hide() end
            r:Show()
            y = y + CAT_ROW
            if selCls == c.cls then
                for _, s in ipairs(c.subs) do
                    n = n + 1
                    local sr = CatRow(n)
                    sr:ClearAllPoints()
                    sr:SetPoint("TOPLEFT", catScroll.child, "TOPLEFT", 0, -y)
                    sr:SetPoint("TOPRIGHT", catScroll.child, "TOPRIGHT", 0, -y)
                    sr.cls, sr.sub = c.cls, s.sub
                    sr.icon:ClearAllPoints()
                    sr.icon:SetSize(CAT_ICON - 4, CAT_ICON - 4)
                    sr.icon:SetPoint("LEFT", sr, "LEFT", 16, 0)
                    sr.icon:SetTexture(s.icon)
                    sr.icon:Show()
                    sr.text:ClearAllPoints()
                    sr.text:SetPoint("LEFT", sr.icon, "RIGHT", 6, 0); sr.text:SetPoint("RIGHT", sr, "RIGHT", -4, 0)
                    sr.text:SetText(string.format("%s |cff9a978c(%d)|r", s.name, s.count))
                    if selSub == s.sub then sr.sel:Show() else sr.sel:Hide() end
                    sr:Show()
                    y = y + CAT_ROW
                end
            end
        end
        for i = n + 1, #catRows do catRows[i]:Hide() end
        catScroll:SetContentHeight(math.max(y, 10))
        return cats, unknown
    end

    ---------------- rechts: Kopf, Liste, Diagramm
    local X0 = CAT_W + 14
    local filter = Edit(page, 150, 22)
    filter:SetPoint("TOPLEFT", page, "TOPLEFT", X0, 0)
    filter.onChange = function() dirty, dirtyAt = true, Now() end
    local index = UI.CreateLabel(page, "", { size = 12 })
    index:SetPoint("LEFT", filter, "RIGHT", 12, 0)
    index:SetPoint("RIGHT", page, "RIGHT", 0, 0)
    index:SetWordWrap(false)
    index:SetJustifyH("LEFT")
    local info = UI.CreateLabel(page, "", { size = 11, color = "textDim" })
    info:SetPoint("TOPLEFT", page, "TOPLEFT", X0, -28)
    info:SetPoint("RIGHT", page, "RIGHT", 0, 0)
    info:SetWordWrap(false)

    local function Head(text, key, w)
        local b = UI.CreateButton(page, text, w, 20, function()
            if key == "spark" then return end
            if sortKey == key then sortDesc = not sortDesc else sortKey, sortDesc = key, (key ~= "name") end
            dirty, dirtyAt = true, 0
        end)
        return b
    end
    local hBuy = Head("", "spark", 62); hBuy:Hide()
    local hSpark = Head(L.MKT_COL_TREND, "spark", SPARK_N * 7 + 8)
    local hQty = Head(L.DEAL_COL_QTY, "qty", 50); hQty:SetPoint("RIGHT", hSpark, "LEFT", -2, 0)
    local hWeek = Head(L.MKT_COL_WEEK, "week", 74); hWeek:SetPoint("RIGHT", hQty, "LEFT", -2, 0)
    local hDay = Head(L.MKT_COL_DAY, "day", 74); hDay:SetPoint("RIGHT", hWeek, "LEFT", -2, 0)
    local hPrice = Head(L.MKT_COL_PRICE, "price", 96); hPrice:SetPoint("RIGHT", hDay, "LEFT", -2, 0)
    local hName = Head(L.DEAL_COL_NAME, "name", 120)

    local scroll = UI.CreateScrollFrame(page)
    -- Kopfzeile und Liste rutschen um die Hoehe der Favoritenleiste nach unten
    local side   -- Seitenleiste, unten gebaut
    local function PlaceList(favH)
        local R = PANEL_W + PANEL_GAP
        hSpark:ClearAllPoints(); hSpark:SetPoint("TOPRIGHT", page, "TOPRIGHT", -(68 + R), -(52 + favH))
        hName:ClearAllPoints(); hName:SetPoint("TOPLEFT", page, "TOPLEFT", X0, -(52 + favH))
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", page, "TOPLEFT", X0, -(76 + favH))
        scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -R, CHART_H + 8)
        if side and opts.sideOutside then
            -- ausserhalb, rechts neben dem Fenster (Auktionshaus): oben buendig, feste Groesse
            side:ClearAllPoints()
            side:SetPoint("TOPLEFT", opts.sideOutside, "TOPRIGHT", 4, -28)
            side:SetSize(opts.sideWidth or 300, opts.sideHeight or 280)
        elseif side then
            side:ClearAllPoints()
            side:SetPoint("TOPLEFT", page, "TOPRIGHT", -PANEL_W, -(52 + favH))
            side:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, CHART_H + 8)
        end
    end
    PlaceList(0)

    ---------------- Seitenleiste: Material fuer, Quest-Item fuer, Beim Haendler (Daten aus dem Codex)
    side = UI.CreatePanel(page, "card", "bronze")
    PlaceList(0)
    local sideScroll = UI.CreateScrollFrame(side)
    sideScroll:SetPoint("TOPLEFT", side, "TOPLEFT", 6, -6)
    sideScroll:SetPoint("BOTTOMRIGHT", side, "BOTTOMRIGHT", -2, 24)
    local sideHint = UI.CreateLabel(side, "", { size = 10, color = "textDim" })
    sideHint:SetPoint("BOTTOMLEFT", side, "BOTTOMLEFT", 8, 6)
    sideHint:SetPoint("RIGHT", side, "RIGHT", -8, 0)
    sideHint:SetWordWrap(false)
    local sideRows = {}
    page.sideRows = sideRows   -- fuer Tests
    local SIDE_MAX, SIDE_ROW = 8, 20
    local function Codex() return FW.Codex end
    local function Open(kind, id)
        local C = Codex()
        if C and C.ShowEntry then C.ShowEntry(kind, id) end
    end
    local function SideRow(i)
        local r = sideRows[i]
        if r then return r end
        r = CreateFrame("Button", nil, sideScroll.child)
        r:SetHeight(SIDE_ROW)
        r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetAllPoints(r); Colour(r.hl, 1, 1, 1, 0.08)
        r.right = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" })
        r.right:SetPoint("RIGHT", r, "RIGHT", -4, 0)
        r.left = UI.CreateLabel(r, "", { size = 11 })
        r.left:SetPoint("LEFT", r, "LEFT", 4, 0)
        r.left:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
        r.left:SetWordWrap(false)
        r:SetScript("OnClick", function(self) if self.onClick then self.onClick() end end)
        r:SetScript("OnEnter", function(self) if self.tip and G.GameTooltip then self.tip(self) end end)
        r:SetScript("OnLeave", function() if G.GameTooltip then G.GameTooltip:Hide() end end)
        sideRows[i] = r
        return r
    end
    local function ShowSide(itemID)
        local L2 = FW.L
        local n, y = 0, 0
        local function Line(kind, left, right, onClick, tip)
            n = n + 1
            local r = SideRow(n)
            r.kind, r.onClick, r.tip = kind, onClick, tip
            r:SetHeight(kind == "head" and 22 or SIDE_ROW)
            r.left:SetText(left or "")
            r.right:SetText(right or "")
            if kind == "head" then UI.SetFont(r.left, "heading", 13) r.left:SetTextColor(UI.Color("goldLight")) r:EnableMouse(false)
            else UI.SetFont(r.left, "body", 11) r.left:SetTextColor(UI.Color(kind == "none" and "textDim" or "text")) r:EnableMouse(onClick ~= nil or tip ~= nil) end
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", sideScroll.child, "TOPLEFT", 0, -y)
            r:SetPoint("TOPRIGHT", sideScroll.child, "TOPRIGHT", 0, -y)
            r:Show()
            y = y + (kind == "head" and 24 or SIDE_ROW)
        end
        local C = Codex()
        if not itemID then
            Line("none", L2.MKT_SIDE_PICK)
        elseif not (C and C.Uses) then
            Line("none", L2.MKT_SIDE_NOCODEX)
        else
            local U = C.Uses
            local function More(total)
                if total > SIDE_MAX then
                    Line("more", "|cff9a978c" .. string.format(L2.MKT_SIDE_MORE, total - SIDE_MAX) .. "|r", nil, function() Open("items", itemID) end)
                end
            end
            -- Material fuer
            local recs = U.Recipes(itemID, true)
            Line("head", L2.MKT_SIDE_RECIPES)
            if #recs == 0 then Line("none", L2.MKT_SIDE_NONE) end
            for i, rc in ipairs(recs) do
                if i > SIDE_MAX then break end
                local resName = rc.it and (Auction.ItemName(rc.it) or rc.name) or rc.name
                Line("recipe", rc.it and Auction.ColorName(rc.it, resName) or resName,
                    string.format(L2.MKT_SIDE_RECIPE_RIGHT, rc.n or 1, rc.prof or "?") .. (rc.skill and (" " .. rc.skill) or ""),
                    rc.it and function() Open("items", rc.it) end or nil,
                    function(self)
                        Auction.TipOwner(self)
                        if rc.it then pcall(G.GameTooltip.SetHyperlink, G.GameTooltip, "item:" .. rc.it) else G.GameTooltip:SetText(rc.name, 1, 1, 1) end
                        G.GameTooltip:AddLine(" ")
                        G.GameTooltip:AddDoubleLine(L2.MKT_SIDE_TIP_RECIPE, rc.name, 0.8, 0.8, 0.8, 1, 1, 1)
                        G.GameTooltip:AddDoubleLine(L2.MKT_SIDE_TIP_PROF, rc.prof .. (rc.skill and (" (" .. rc.skill .. ")") or ""), 0.8, 0.8, 0.8, 1, 1, 1)
                        G.GameTooltip:AddDoubleLine(L2.MKT_SIDE_TIP_NEED, (rc.n or 1) .. "x", 0.8, 0.8, 0.8, 1, 1, 1)
                        G.GameTooltip:AddLine(L2.MKT_SIDE_TIP_OPEN, 0.6, 0.8, 1)
                        G.GameTooltip:Show()
                    end)
            end
            More(#recs)
            -- Quest-Item fuer
            local qs = U.Quests(itemID)
            Line("head", L2.MKT_SIDE_QUESTS)
            if #qs == 0 then Line("none", L2.MKT_SIDE_NONE) end
            for i, qq in ipairs(qs) do
                if i > SIDE_MAX then break end
                local zone = qq.zone and C.MapName and C.MapName(qq.zone) or nil
                Line("quest", (qq.lvl and ("[" .. qq.lvl .. "] ") or "") .. qq.t,
                    qq.mn and string.format(L2.MKT_SIDE_FROM, qq.mn) or "",
                    function() Open("quests", qq.id) end,
                    function(self)
                        Auction.TipOwner(self)
                        G.GameTooltip:SetText(qq.t, 1, 0.82, 0)
                        if qq.lvl then G.GameTooltip:AddDoubleLine(L2.MKT_SIDE_TIP_LEVEL, tostring(qq.lvl), 0.8, 0.8, 0.8, 1, 1, 1) end
                        if qq.mn then G.GameTooltip:AddDoubleLine(L2.MKT_SIDE_TIP_MINLEVEL, tostring(qq.mn), 0.8, 0.8, 0.8, 1, 1, 1) end
                        if zone then G.GameTooltip:AddDoubleLine(L2.MKT_SIDE_TIP_ZONE, zone, 0.8, 0.8, 0.8, 1, 1, 1) end
                        G.GameTooltip:AddLine(L2.MKT_SIDE_TIP_OPEN, 0.6, 0.8, 1)
                        G.GameTooltip:Show()
                    end)
            end
            More(#qs)
            -- Beim Haendler
            local vs = U.Vendors(itemID)
            local ah = Auction.History(itemID)[1]
            local ahPrice = ah and ah.min
            Line("head", L2.MKT_SIDE_VENDORS)
            if #vs == 0 then Line("none", L2.MKT_SIDE_NONE) end
            for i, vv in ipairs(vs) do
                if i > SIDE_MAX then break end
                local cheaper = vv.price and ahPrice and vv.price < ahPrice
                Line("vendor", vv.name .. (vv.zone and ("  |cff9a978c" .. vv.zone .. "|r") or ""),
                    vv.price and ((cheaper and "|cff66dd66" or "") .. Auction.Money(vv.price) .. (cheaper and "|r" or "")) or "?",
                    function() Open("units", vv.id) end,
                    function(self)
                        Auction.TipOwner(self)
                        G.GameTooltip:SetText(vv.name, 1, 1, 1)
                        if vv.zone then G.GameTooltip:AddDoubleLine(L2.MKT_SIDE_TIP_ZONE, vv.zone, 0.8, 0.8, 0.8, 1, 1, 1) end
                        if vv.price then G.GameTooltip:AddDoubleLine(L2.MKT_SIDE_TIP_PRICE, Auction.Money(vv.price), 0.8, 0.8, 0.8, 1, 1, 1) end
                        if ahPrice then G.GameTooltip:AddDoubleLine(L2.MKT_SIDE_TIP_AH, Auction.Money(ahPrice), 0.8, 0.8, 0.8, 1, 1, 1) end
                        if cheaper then G.GameTooltip:AddLine(L2.MKT_SIDE_CHEAPER, 0.4, 0.87, 0.4) end
                        G.GameTooltip:AddLine(L2.MKT_SIDE_TIP_OPEN, 0.6, 0.8, 1)
                        G.GameTooltip:Show()
                    end)
            end
            More(#vs)
        end
        for i = n + 1, #sideRows do sideRows[i]:Hide() end
        sideScroll:SetContentHeight(math.max(y, 10))
        local C2 = Codex()
        sideHint:SetText(C2 and C2.Uses and C2.Uses.ClickSetting() ~= "off" and string.format(L2.MKT_SIDE_CLICKHINT, C2.Uses.ClickText()) or "")
    end
    page.ShowSide = ShowSide

    ---------------- Favoritenleiste (zwischen Suchzeile und Liste)
    local favBar = CreateFrame("Frame", nil, page)
    favBar:SetPoint("TOPLEFT", page, "TOPLEFT", X0, -46)
    favBar:SetPoint("RIGHT", page, "RIGHT", 0, 0)
    favBar:SetHeight(FAV_ROW_H)
    local favHint = UI.CreateLabel(favBar, "", { size = 11, color = "textDim" })
    favHint:SetPoint("LEFT", favBar, "LEFT", 2, 0)
    local chips = {}
    page.favChips = chips   -- fuer Tests
    local Jump   -- wird unten gesetzt
    local favMore   -- Liste der weiteren Favoriten

    local function ChipTip(self)
        if not G.GameTooltip or not self.id then return end
        Auction.TipOwner(self)
        local ok = G.GameTooltip.SetHyperlink and pcall(G.GameTooltip.SetHyperlink, G.GameTooltip, "item:" .. self.id)
        if not ok then G.GameTooltip:AddLine("#" .. tostring(self.id)) end
        G.GameTooltip:AddLine(" ")
        G.GameTooltip:AddLine(L.MKT_FAV_CHIP_TIP, 0.6, 0.8, 1, true)
        G.GameTooltip:Show()
    end
    local function Chip(i)
        local c = chips[i]
        if c then return c end
        c = CreateFrame("Button", nil, favBar)
        c:SetHeight(FAV_ROW_H - 2)
        c.bg = UI.CreatePanel(c, "card", "bronze")
        c.bg:SetAllPoints(c)
        c.bg:EnableMouse(false)
        -- Stern, Name und Preis liegen im Rahmen (Kind-Fenster), sonst verdeckt er sie (0.10.1)
        c.hl = c.bg:CreateTexture(nil, "HIGHLIGHT"); c.hl:SetAllPoints(c.bg); Colour(c.hl, 1, 1, 1, 0.08)
        c:SetScript("OnEnter", nil)
        c.star = c.bg:CreateTexture(nil, "OVERLAY"); c.star:SetSize(12, 12); c.star:SetPoint("LEFT", c.bg, "LEFT", 6, 0)
        c.star:SetTexture(STAR_FULL)
        c.name = UI.CreateLabel(c.bg, "", { size = 11 })
        c.name:SetPoint("LEFT", c.star, "RIGHT", 4, 0)
        c.name:SetWordWrap(false)
        c.info = UI.CreateLabel(c.bg, "", { size = 11 })
        c.info:SetPoint("LEFT", c.name, "RIGHT", 8, 0)
        c.info:SetWordWrap(false)
        c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        c:SetScript("OnClick", function(self, button)
            if self.more then
                if favMore then if favMore:IsShown() then favMore:Hide() else favMore.Open(self) end end
                return
            end
            if button == "RightButton" then
                Auction.ToggleFav(self.id)
                if G.GameTooltip then G.GameTooltip:Hide() end
            elseif Jump then
                Jump(self.id)
            end
        end)
        c:SetScript("OnEnter", function(self) if not self.more then ChipTip(self) end self.hl:Show() end)
        c:SetScript("OnLeave", function(self) self.hl:Hide() if G.GameTooltip then G.GameTooltip:Hide() end end)
        c.hl:Hide()
        chips[i] = c
        return c
    end
    -- Kaertchen fuellen; Breite nach dem Text (Name hoechstens 170 Pixel, dann gekuerzt)
    local NAME_MAX = 170
    local function Fit(c, withStar)
        local nw = math.min(NAME_MAX, math.ceil(c.name:GetStringWidth() or 60))
        c.name:SetWidth(math.max(nw, 1))
        local iw = math.ceil(c.info:GetStringWidth() or 0)
        c.info:SetWidth(math.max(iw, 1))
        local w = (withStar and 22 or 6) + nw + (iw > 0 and (8 + iw) or 0) + 8
        c:SetWidth(w)
        return w
    end
    local function FillChip(c, id)
        local f = Auction.FavInfo(id)
        c.id, c.more = id, nil
        c.star:Show()
        c.name:ClearAllPoints(); c.name:SetPoint("LEFT", c.star, "RIGHT", 4, 0)
        c.name:SetText(Auction.ColorName(id, f.name or ("#" .. id)))
        if f.price then c.info:SetText(Auction.Money(f.price) .. "  " .. Pct(f.day))
        else c.info:SetText("|cff9a978c" .. L.MKT_FAV_NODATA .. "|r") end
        return Fit(c, true)
    end
    local function FillMore(c, more)
        c.id, c.more = nil, true
        c.star:Hide()
        c.name:ClearAllPoints(); c.name:SetPoint("LEFT", c.bg, "LEFT", 6, 0)
        c.name:SetText(string.format(L.MKT_FAV_MORE, more))
        c.info:SetText("")
        return Fit(c, false)
    end

    -- Aufklappliste fuer Favoriten, die nicht mehr in zwei Zeilen passen
    favMore = UI.CreatePanel(page, "panel", "gold")
    favMore:SetFrameStrata("DIALOG")
    favMore:SetClampedToScreen(true)
    favMore:EnableMouse(true)
    favMore:Hide()
    favMore.rows = {}
    function favMore.Open(anchor)
        local list = favMore.ids or {}
        local w = 300
        for i, id in ipairs(list) do
            local r = favMore.rows[i]
            if not r then
                r = CreateFrame("Button", nil, favMore)
                r:SetSize(w - 12, 22)
                r:SetPoint("TOPLEFT", favMore, "TOPLEFT", 6, -6 - (i - 1) * 22)
                r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetAllPoints(r); Colour(r.hl, 1, 1, 1, 0.08)
                r.info = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" }); r.info:SetPoint("RIGHT", r, "RIGHT", -4, 0)
                r.name = UI.CreateLabel(r, "", { size = 11 }); r.name:SetPoint("LEFT", r, "LEFT", 4, 0)
                r.name:SetPoint("RIGHT", r.info, "LEFT", -4, 0); r.name:SetWordWrap(false)
                r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
                r:SetScript("OnClick", function(self, button)
                    if button == "RightButton" then Auction.ToggleFav(self.id) else favMore:Hide() if Jump then Jump(self.id) end end
                end)
                r:SetScript("OnEnter", function(self) ChipTip(self) end)
                r:SetScript("OnLeave", function() if G.GameTooltip then G.GameTooltip:Hide() end end)
                favMore.rows[i] = r
            end
            local f = Auction.FavInfo(id)
            r.id = id
            r.name:SetText(Auction.ColorName(id, f.name or ("#" .. id)))
            r.info:SetText(f.price and (Auction.Money(f.price) .. "  " .. Pct(f.day)) or ("|cff9a978c" .. L.MKT_FAV_NODATA .. "|r"))
            r:Show()
        end
        for i = #list + 1, #favMore.rows do favMore.rows[i]:Hide() end
        favMore:SetSize(w, 12 + #list * 22)
        favMore:ClearAllPoints()
        favMore:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
        favMore:Show()
    end
    page:HookScript("OnHide", function() favMore:Hide() end)

    -- Leiste aufbauen; Rueckgabe: Hoehe, um die die Liste nach unten rutscht
    local function LayoutFav()
        local list = FavList()
        if #list == 0 then
            for _, c in ipairs(chips) do c:Hide() end
            favHint:SetText(L.MKT_FAV_HINT)
            favHint:Show()
            favBar:SetHeight(18)
            favMore:Hide()
            return 18
        end
        favHint:Hide()
        local availW = math.max(200, (favBar:GetWidth() or 0) > 50 and favBar:GetWidth() or (page:GetWidth() - X0))
        local GAP, ROWS = 4, 2
        local x, row, n = 0, 0, 0
        local placedAll = true
        local i = 1
        local function Place(c, w)
            if x > 0 and x + w > availW then x, row = 0, row + 1 end
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", favBar, "TOPLEFT", x, -row * FAV_ROW_H)
            c:Show()
            x = x + w + GAP
        end
        while i <= #list do
            local c = Chip(n + 1)
            local w = FillChip(c, list[i])
            local fitsHere = (x == 0 or x + w <= availW)
            local nextRow = fitsHere and row or row + 1
            if nextRow >= ROWS then placedAll = false break end
            -- in der letzten Zeile Platz fuer "+n weitere" lassen, falls danach noch etwas kommt
            if nextRow == ROWS - 1 and i < #list then
                local startX = fitsHere and x or 0
                local probe = Chip(n + 2)
                local mw = FillMore(probe, #list - i)
                probe:Hide()
                if startX + w + GAP + mw > availW then
                    -- passt nur, wenn es das letzte ist; sonst hier abbrechen
                    local restFits = true
                    local tx = startX + w + GAP
                    for k = i + 1, #list do
                        local t = Chip(n + 2)
                        local tw = FillChip(t, list[k])
                        t:Hide()
                        if tx + tw > availW then restFits = false break end
                        tx = tx + tw + GAP
                    end
                    if not restFits then placedAll = false break end
                end
            end
            n = n + 1
            Place(c, w)
            i = i + 1
        end
        if not placedAll then
            n = n + 1
            local c = Chip(n)
            local mw = FillMore(c, #list - i + 1)
            Place(c, mw)
            local rest = {}
            for k = i, #list do rest[#rest + 1] = list[k] end
            favMore.ids = rest
            if favMore:IsShown() then favMore.Open(c) end
        else
            favMore:Hide()
        end
        for k = n + 1, #chips do chips[k]:Hide() end
        local rowsN = row + 1
        favBar:SetHeight(rowsN * FAV_ROW_H)
        return rowsN * FAV_ROW_H
    end

    -- Diagramm
    local chart = CreateFrame("Frame", nil, page)
    chart:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", X0, 0)
    chart:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    chart:SetHeight(CHART_H)
    local chartBg = Solid(chart, "BACKGROUND"); chartBg:SetAllPoints(chart); Colour(chartBg, 0, 0, 0, 0.25)
    local chartTitle = UI.CreateLabel(chart, "", { size = 12 })
    chartTitle:SetPoint("TOPLEFT", chart, "TOPLEFT", 6, -4)
    chartTitle:SetPoint("RIGHT", chart, "RIGHT", -6, 0)
    chartTitle:SetWordWrap(false)
    local chartNote = UI.CreateLabel(chart, "", { size = 11, color = "textDim" })
    chartNote:SetPoint("BOTTOMLEFT", chart, "BOTTOMLEFT", 6, 4)
    chartNote:SetPoint("RIGHT", chart, "RIGHT", -6, 0)
    chartNote:SetWordWrap(false)
    local bars = {}
    local chartData
    page.chartBars = bars   -- fuer Tests

    -- Favoriten-Stern im Diagramm-Titel
    local chartStar = CreateFrame("Button", nil, chart)
    chartStar:SetSize(18, 18)
    chartStar:SetPoint("TOPRIGHT", chart, "TOPRIGHT", -6, -3)
    chartStar.tex = chartStar:CreateTexture(nil, "ARTWORK"); chartStar.tex:SetAllPoints(chartStar)
    chartStar:SetScript("OnClick", function()
        if not chartData then return end
        local on, why = Auction.ToggleFav(chartData.id)
        if why == "full" then FW:Print(string.format(L.MKT_FAV_FULL, Auction.FAV_MAX)) end
    end)
    chartStar:SetScript("OnEnter", function(self)
        if not G.GameTooltip or not chartData then return end
        G.GameTooltip:SetOwner(self, "ANCHOR_TOP")
        G.GameTooltip:SetText(Auction.IsFav(chartData.id) and L.MKT_FAV_TIP_DEL or L.MKT_FAV_TIP_ADD, 1, 1, 1)
        G.GameTooltip:Show()
    end)
    chartStar:SetScript("OnLeave", function() if G.GameTooltip then G.GameTooltip:Hide() end end)
    chartTitle:SetPoint("RIGHT", chartStar, "LEFT", -6, 0)
    chartStar:Hide()

    -- Legende unten rechts: Farbe anklicken = aendern, Rechtsklick = Standard
    local DrawChart
    local legend = CreateFrame("Frame", nil, chart)
    legend:SetPoint("BOTTOMRIGHT", chart, "BOTTOMRIGHT", -6, 3)
    legend:SetSize(10, 14)
    local legendItems = {}
    local function PickColor(kind)
        local picker = G.ColorPickerFrame
        if not picker then return end
        local r, g, b = Auction.ChartColor(kind)
        local function Changed()
            local nr, ng, nb = picker:GetColorRGB()
            Auction.SetChartColor(kind, nr, ng, nb)
            if DrawChart then DrawChart(chartData) end
        end
        local function Cancel()
            Auction.SetChartColor(kind, r, g, b)
            if DrawChart then DrawChart(chartData) end
        end
        if picker.SetupColorPickerAndShow then
            picker:SetupColorPickerAndShow({ r = r, g = g, b = b, hasOpacity = false, swatchFunc = Changed, cancelFunc = Cancel })
        else
            picker.hasOpacity = false
            picker.func, picker.cancelFunc = Changed, Cancel
            picker:SetColorRGB(r, g, b)
            picker:Show()
        end
    end
    local prevItem
    for _, kind in ipairs({ "day", "weekend", "week" }) do
        local it = CreateFrame("Button", nil, legend)
        it:SetHeight(14)
        it.sw = it:CreateTexture(nil, "ARTWORK"); it.sw:SetSize(12, 12); it.sw:SetPoint("LEFT", it, "LEFT", 0, 0)
        it.text = UI.CreateLabel(it, L["MKT_LEG_" .. string.upper(kind)], { size = 11, color = "textDim" })
        it.text:SetPoint("LEFT", it.sw, "RIGHT", 4, 0)
        it:SetWidth(16 + (it.text:GetStringWidth() or 60) + 4)
        if prevItem then it:SetPoint("LEFT", prevItem, "RIGHT", 10, 0) else it:SetPoint("LEFT", legend, "LEFT", 0, 0) end
        it.kind = kind
        it:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        it:SetScript("OnClick", function(self, button)
            if button == "RightButton" then
                Auction.SetChartColor(self.kind, nil)
                if DrawChart then DrawChart(chartData) end
            else
                PickColor(self.kind)
            end
        end)
        it:SetScript("OnEnter", function(self)
            if not G.GameTooltip then return end
            G.GameTooltip:SetOwner(self, "ANCHOR_TOP")
            G.GameTooltip:SetText(L["MKT_LEG_" .. string.upper(self.kind)], 1, 1, 1)
            G.GameTooltip:AddLine(L.MKT_LEG_TIP, 0.8, 0.8, 0.8, true)
            G.GameTooltip:Show()
        end)
        it:SetScript("OnLeave", function() if G.GameTooltip then G.GameTooltip:Hide() end end)
        legendItems[#legendItems + 1] = it
        prevItem = it
    end
    local function PaintLegend()
        local w = 0
        for i, it in ipairs(legendItems) do
            local r, g, b = Auction.ChartColor(it.kind)
            Colour(it.sw, r, g, b, 1)
            w = w + it:GetWidth() + (i > 1 and 10 or 0)
        end
        legend:SetWidth(w)
    end
    PaintLegend()
    chartNote:SetPoint("RIGHT", legend, "LEFT", -10, 0)

    local WD = {}
    for w in string.gmatch(L.MKT_WD_SHORT, "[^,]+") do WD[#WD + 1] = w end
    local WDL = {}
    for w in string.gmatch(L.MKT_WD_LONG, "[^,]+") do WDL[#WDL + 1] = w end
    local function DateText(day) return G.date and G.date("!%d.%m.%Y", day * 86400) or tostring(day) end

    local function BarTip(self)
        local e = self.entry
        if not e or not G.GameTooltip then return end
        G.GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if e.merged then
            local monday = e.day - Auction.Weekday(e.day)
            G.GameTooltip:SetText(string.format(L.MKT_BAR_WEEK, Auction.IsoWeek(e.day) or 0), 1, 1, 1)
            G.GameTooltip:AddLine(string.format(L.MKT_BAR_WEEK_DAYS, DateText(monday), DateText(monday + 4), e.n or 0), 0.8, 0.8, 0.8)
        else
            G.GameTooltip:SetText((WDL[Auction.Weekday(e.day) + 1] or "?") .. ", " .. DateText(e.day), 1, 1, 1)
        end
        local r, g, b = Auction.ChartColor(Auction.BarKind(e))
        G.GameTooltip:AddLine(L["MKT_LEG_" .. string.upper(Auction.BarKind(e))], r, g, b)
        G.GameTooltip:AddDoubleLine(L.MKT_BAR_AVG, Auction.Money(e.avg), 0.8, 0.8, 0.8, 1, 1, 1)
        G.GameTooltip:AddDoubleLine(L.MKT_BAR_MIN, Auction.Money(e.min), 0.8, 0.8, 0.8, 1, 1, 1)
        G.GameTooltip:AddDoubleLine(L.MKT_BAR_QTY, tostring(e.qty or 0), 0.8, 0.8, 0.8, 1, 1, 1)
        G.GameTooltip:Show()
    end
    local function Bar(i)
        local b = bars[i]
        if b then return b end
        b = CreateFrame("Frame", nil, chart)
        b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetAllPoints(b)
        b.hit = CreateFrame("Frame", nil, chart)   -- Mausflaeche ueber die volle Hoehe, auch bei kurzen Balken
        b.hit:EnableMouse(true)
        b.hit:SetScript("OnEnter", function(self) self.bar.tex:SetAlpha(0.7) BarTip(self) end)
        b.hit:SetScript("OnLeave", function(self) self.bar.tex:SetAlpha(1) if G.GameTooltip then G.GameTooltip:Hide() end end)
        b.hit.bar = b
        b.lbl = UI.CreateLabel(chart, "", { size = 9, color = "textDim", justify = "CENTER" })
        bars[i] = b
        return b
    end

    DrawChart = function(d)
        chartData = d
        PaintLegend()
        if ShowSide then ShowSide(d and d.id) end
        for _, b in ipairs(bars) do b:Hide() b.hit:Hide() b.lbl:Hide() end
        if not d then
            chartTitle:SetText(L.MKT_PICK)
            chartNote:SetText("")
            chartStar:Hide()
            return
        end
        chartStar:Show()
        chartStar.tex:SetTexture(Auction.IsFav(d.id) and STAR_FULL or STAR_EMPTY)
        local hist = Auction.History(d.id)
        local mode = Auction.db and Auction.db.settings and Auction.db.settings.mode or "avg"
        local n = math.min(#hist, 40)
        local lo, hi
        for i = 1, n do
            local v = mode == "min" and hist[i].min or hist[i].avg
            lo = lo and math.min(lo, v) or v
            hi = hi and math.max(hi, v) or v
        end
        chartTitle:SetText(Auction.ColorName(d.id, d.name or Auction.ItemName(d.id)) .. "  |cff9a978c" .. (hist[1] and Auction.Money(mode == "min" and hist[1].min or hist[1].avg) or "") .. "|r")
        if not lo then chartNote:SetText(L.MKT_FAV_NODATA) return end
        local cw = chart:GetWidth() or 0
        if cw < 100 then cw = 600 end
        local BASE = 34                              -- Balken stehen ueber der Beschriftungszeile
        local areaH, areaW = CHART_H - BASE - 26, cw - 20
        local bw = math.max(3, math.min(18, math.floor(areaW / math.max(n, 1)) - 2))
        local labelEvery = (bw >= 16) and 1 or ((bw >= 8) and 2 or 4)
        local span = math.max(hi - lo, 1)
        for i = 1, n do
            local e = hist[n - i + 1]              -- links alt, rechts neu
            local v = mode == "min" and e.min or e.avg
            local b = Bar(i)
            local h = 4 + math.floor((v - lo) / span * (areaH - 4))
            local x = 8 + (i - 1) * (bw + 2)
            b:ClearAllPoints()
            b:SetSize(bw, h)
            b:SetPoint("BOTTOMLEFT", chart, "BOTTOMLEFT", x, BASE)
            local r, g, bl = Auction.ChartColor(Auction.BarKind(e))
            Colour(b.tex, r, g, bl, 0.95)
            b.tex:SetAlpha(1)
            b:Show()
            b.hit.entry = e
            b.hit:ClearAllPoints()
            b.hit:SetSize(bw + 2, areaH + 14)
            b.hit:SetPoint("BOTTOMLEFT", chart, "BOTTOMLEFT", x - 1, BASE - 14)
            b.hit:Show()
            if (n - i) % labelEvery == 0 then
                b.lbl:SetText(e.merged and string.format(L.MKT_KW, Auction.IsoWeek(e.day) or 0) or (WD[Auction.Weekday(e.day) + 1] or "?"))
                b.lbl:ClearAllPoints()
                b.lbl:SetPoint("TOP", b, "BOTTOM", 0, -2)
                local lr, lg, lb = Auction.ChartColor(Auction.BarKind(e))
                b.lbl:SetTextColor(0.55 + lr * 0.45, 0.55 + lg * 0.45, 0.55 + lb * 0.45)
                b.lbl:Show()
            end
        end
        chartNote:SetText(string.format(L.MKT_CHART_NOTE, Auction.Money(lo), Auction.Money(hi), n))
    end

    local function Tip(self)
        if not self.id or not G.GameTooltip then return end
        Auction.TipOwner(self)
        local ok = G.GameTooltip.SetHyperlink and pcall(G.GameTooltip.SetHyperlink, G.GameTooltip, "item:" .. self.id)
        if not ok then G.GameTooltip:AddLine("#" .. tostring(self.id)) end
        G.GameTooltip:Show()
    end

    local function GetRow(i)
        local r = rows[i]
        if r then return r end
        r = CreateFrame("Frame", nil, scroll.child)
        r:SetHeight(ROW_H)
        r.selTex = Solid(r, "BACKGROUND"); r.selTex:SetAllPoints(r); Colour(r.selTex, 0.78, 0.6, 0.24, 0.22); r.selTex:Hide()
        r.buy = UI.CreateButton(r, L.DEAL_SHOW, 60, 18, function(_, btn)
            if btn == "RightButton" then return end   -- Rechtsklick: Einkaufsliste (unten)
            local d = r.data
            if d and Auction.ShowInAH then Auction.ShowInAH(d.id) end
        end)
        -- Rechtsklick: auf die Einkaufsliste (0.13.0)
        if r.buy.RegisterForClicks then r.buy:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
        r.buy:HookScript("OnClick", function(_, btn)
            local id = r.data and r.data.id
            if btn == "RightButton" and id and Auction.Shop then Auction.Shop.AddItemID(id) end
        end)
        if UI.AttachTooltip then UI.AttachTooltip(r.buy, function() return FW.L.DEAL_SHOW end, function() return FW.L.SHOW_TIP end) end
        r.buy:SetPoint("RIGHT", r, "RIGHT", -2, 0)
        r.sparkFrame = CreateFrame("Frame", nil, r)
        r.sparkFrame:SetSize(SPARK_N * 7 + 4, 18)
        r.sparkFrame:SetPoint("RIGHT", r.buy, "LEFT", -6, 0)
        r.sparkBars = {}
        for k = 1, SPARK_N do
            local b = Solid(r.sparkFrame, "ARTWORK")
            b:SetWidth(5)
            r.sparkBars[k] = b
        end
        r.qty = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" })
        r.qty:SetPoint("RIGHT", r.sparkFrame, "LEFT", -2, 0); r.qty:SetWidth(50)
        r.week = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" })
        r.week:SetPoint("RIGHT", r.qty, "LEFT", -2, 0); r.week:SetWidth(74)
        r.day = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" })
        r.day:SetPoint("RIGHT", r.week, "LEFT", -2, 0); r.day:SetWidth(74)
        r.price = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" })
        r.price:SetPoint("RIGHT", r.day, "LEFT", -2, 0); r.price:SetWidth(96)
        r.star = CreateFrame("Button", nil, r)
        r.star:SetSize(16, 16)
        r.star:SetPoint("LEFT", r, "LEFT", 2, 0)
        r.star.tex = r.star:CreateTexture(nil, "ARTWORK"); r.star.tex:SetAllPoints(r.star)
        r.star:SetScript("OnClick", function()
            if not r.id then return end
            local on, why = Auction.ToggleFav(r.id)
            if why == "full" then FW:Print(string.format(L.MKT_FAV_FULL, Auction.FAV_MAX)) end
        end)
        r.star:SetScript("OnEnter", function(self)
            self.tex:SetAlpha(1)
            if not G.GameTooltip or not r.id then return end
            G.GameTooltip:SetOwner(self, "ANCHOR_TOP")
            G.GameTooltip:SetText(Auction.IsFav(r.id) and L.MKT_FAV_TIP_DEL or L.MKT_FAV_TIP_ADD, 1, 1, 1)
            G.GameTooltip:Show()
        end)
        r.star:SetScript("OnLeave", function(self)
            if r.id and not Auction.IsFav(r.id) then self.tex:SetAlpha(0.45) end
            if G.GameTooltip then G.GameTooltip:Hide() end
        end)
        r.name = UI.CreateLabel(r, "", { size = 12 })
        r.name:SetPoint("LEFT", r.star, "RIGHT", 4, 0)
        r.name:SetPoint("RIGHT", r.price, "LEFT", -4, 0)
        r.name:SetWordWrap(false)
        Auction.AddHover(r, Tip, function() if G.GameTooltip then G.GameTooltip:Hide() end end)
        r:SetScript("OnMouseUp", function(self)
            selected = self.data and self.data.id
            DrawChart(self.data)
            for _, x in ipairs(rows) do if x.data and x.selTex then if x.data.id == selected then x.selTex:Show() else x.selTex:Hide() end end end
        end)
        rows[i] = r
        return r
    end

    local pendingJump

    local function Refresh()
        dirty = false
        PlaceList(LayoutFav())
        local cats, unknown = LayoutCats()
        if selCls == nil and cats[1] then selCls = cats[1].cls; Set("marketClass", selCls) end
        local list, idx = {}, { n = 0 }
        if selCls ~= nil then list, idx = Auction.MarketList(selCls, selSub, filter:GetText()) end
        local mode = Auction.db and Auction.db.settings and Auction.db.settings.mode or "avg"
        table.sort(list, function(a, b)
            local x, y
            if sortKey == "name" then x, y = string.lower(a.name or ""), string.lower(b.name or "")
            elseif sortKey == "price" then x, y = a.price, b.price
            else x, y = a[sortKey] or -999, b[sortKey] or -999 end
            if x == y then return a.id < b.id end
            if sortKey == "name" then return (not sortDesc) == (x < y) end
            if sortDesc then return x > y end
            return x < y
        end)
        local n = math.min(#list, MAX_ROWS)
        -- gewaehltes Item (z. B. per Favorit angesprungen) immer sichtbar halten
        if selected and #list > MAX_ROWS then
            for i = MAX_ROWS + 1, #list do
                if list[i].id == selected then list[MAX_ROWS], list[i] = list[i], list[MAX_ROWS] break end
            end
        end
        local selIndex, selData
        for i = 1, n do
            local d = list[i]
            local r = GetRow(i)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", scroll.child, "TOPLEFT", 0, -(i - 1) * ROW_H)
            r:SetPoint("TOPRIGHT", scroll.child, "TOPRIGHT", 0, -(i - 1) * ROW_H)
            r.data, r.id = d, d.id
            -- nicht im letzten Scan: grau mit Hinweis (Preis ist der zuletzt gesehene; 0.12.0)
            if Auction.InLastScan and Auction.InLastScan(d.id) == false then
                r.name:SetText("|cff7f7f7f" .. tostring(d.name or ("#" .. d.id)) .. "  (" .. L.MKT_NOT_IN_SCAN .. ")|r")
                r.price:SetText("|cff7f7f7f" .. Auction.Money(d.price) .. "|r")
            else
                r.name:SetText(Auction.ColorName(d.id, d.name))
                r.price:SetText(Auction.Money(d.price))
            end
            r.day:SetText(Pct(d.day))
            r.week:SetText(Pct(d.week))
            r.qty:SetText(tostring(d.qty))
            local sp, lo, hi = d.spark, nil, nil
            for _, v in ipairs(sp) do lo = lo and math.min(lo, v) or v; hi = hi and math.max(hi, v) or v end
            local span = math.max((hi or 1) - (lo or 0), 1)
            local up = #sp >= 2 and sp[#sp] >= sp[1]
            for k = 1, SPARK_N do
                local b = r.sparkBars[k]
                local v = sp[k]
                if v then
                    b:ClearAllPoints()
                    b:SetSize(5, 3 + math.floor((v - lo) / span * 13))
                    b:SetPoint("BOTTOMLEFT", r.sparkFrame, "BOTTOMLEFT", (k - 1) * 7, 0)
                    if up then Colour(b, 0.4, 0.87, 0.4, 0.9) else Colour(b, 0.93, 0.4, 0.33, 0.9) end
                    b:Show()
                else b:Hide() end
            end
            if r.selTex then if d.id == selected then r.selTex:Show() else r.selTex:Hide() end end
            local fav = Auction.IsFav(d.id)
            r.star.tex:SetTexture(fav and STAR_FULL or STAR_EMPTY)
            r.star.tex:SetAlpha(fav and 1 or 0.45)
            if d.id == selected then selIndex, selData = i, d end
            r:Show()
        end
        for i = n + 1, #rows do rows[i]:Hide() end
        scroll:SetContentHeight(math.max(n * ROW_H, 10))
        local s = Auction.Stats()
        if s.last <= 0 then info:SetText(L.AUC_NO_DATA)
        else
            local t = string.format(L.MKT_INFO, #list, Auction.Ago(s.last))
            if #list > MAX_ROWS then t = t .. "  |  " .. string.format(L.MKT_SHOWN, MAX_ROWS) end
            if unknown > 0 then t = t .. "  |  " .. string.format(L.DEAL_UNKNOWN, unknown) end
            info:SetText(t)
        end
        if idx.n and idx.n > 0 and (idx.day or idx.week) then
            index:SetText(string.format("%s  %s: %s   %s: %s", L.MKT_INDEX, L.MKT_COL_DAY, Pct(idx.day), L.MKT_COL_WEEK, Pct(idx.week)))
        else
            index:SetText("")
        end
        if pendingJump then
            local id = pendingJump
            pendingJump = nil
            if selIndex then
                local sf = scroll.scroll
                local viewH = sf and sf:GetHeight() or 0
                local target = (selIndex - 1) * ROW_H - math.max(0, viewH / 2 - ROW_H)
                local maxS = math.max(0, n * ROW_H - viewH)
                if sf then sf:SetVerticalScroll(math.min(math.max(target, 0), maxS)) end
                if scroll.UpdateScroll then scroll.UpdateScroll() end
                DrawChart(selData)
            else
                DrawChart({ id = id, name = Auction.ItemName(id) })
            end
        elseif selected and chartData and chartData.id == selected then
            DrawChart(selData or chartData)   -- Stern und Farben im Diagramm aktuell halten
        end
        if not selected then DrawChart(nil) end
    end
    page.Refresh = Refresh

    -- Favorit anspringen: Kategorie waehlen, Item markieren, hinscrollen, Preisverlauf zeigen
    Jump = function(id)
        local cls, sub = Auction.ItemClassOf(id)
        if cls ~= nil then
            selCls, selSub = cls, sub
            Set("marketClass", selCls); Set("marketSub", selSub)
        end
        local ft = filter:GetText()
        if ft ~= "" then
            local nm = Auction.ItemName(id)
            if not nm or not string.find(string.lower(nm), string.lower(ft), 1, true) then filter.edit:SetText("") end
        end
        selected, pendingJump = id, id
        Refresh()
    end
    Auction.MarketJump = function(id) Jump(id) end

    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function() dirty, dirtyAt = true, Now() end)
    page:SetScript("OnUpdate", function()
        if dirty and page:IsVisible() and Now() - dirtyAt > 0.7 then Refresh() end
    end)
    FW:On("AUCTION_DATA_CHANGED", function() dirty, dirtyAt = true, 0 end, page)
    FW:On("AUCTION_FAV_CHANGED", function() dirty, dirtyAt = true, 0 end, page)
    page:SetScript("OnShow", function() Refresh() end)
    return page
end
