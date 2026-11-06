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
local CHART_H = 120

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

function Auction.BuildMarketPage(parent)
    local L = FW.L
    local page = CreateFrame("Frame", nil, parent)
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
        r:SetHeight(26)
        r.hl = Solid(r, "BACKGROUND"); r.hl:SetAllPoints(r); Colour(r.hl, 1, 1, 1, 0.10); r.hl:Hide()
        r.sel = Solid(r, "BACKGROUND"); r.sel:SetAllPoints(r); Colour(r.sel, 0.78, 0.6, 0.24, 0.28); r.sel:Hide()
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(22, 22)
        r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
        r.text = UI.CreateLabel(r, "", { size = 12 })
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
            r.icon:ClearAllPoints(); r.icon:SetSize(22, 22); r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
            r.icon:Show(); r.icon:SetTexture(c.icon)
            r.text:ClearAllPoints()
            r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0); r.text:SetPoint("RIGHT", r, "RIGHT", -4, 0)
            r.text:SetText(string.format("%s |cff9a978c(%d)|r", c.name, c.count))
            if selCls == c.cls and selSub == nil then r.sel:Show() else r.sel:Hide() end
            r:Show()
            y = y + 26
            if selCls == c.cls then
                for _, s in ipairs(c.subs) do
                    n = n + 1
                    local sr = CatRow(n)
                    sr:ClearAllPoints()
                    sr:SetPoint("TOPLEFT", catScroll.child, "TOPLEFT", 0, -y)
                    sr:SetPoint("TOPRIGHT", catScroll.child, "TOPRIGHT", 0, -y)
                    sr.cls, sr.sub = c.cls, s.sub
                    sr.icon:ClearAllPoints()
                    sr.icon:SetSize(18, 18)
                    sr.icon:SetPoint("LEFT", sr, "LEFT", 16, 0)
                    sr.icon:SetTexture(s.icon)
                    sr.icon:Show()
                    sr.text:ClearAllPoints()
                    sr.text:SetPoint("LEFT", sr.icon, "RIGHT", 6, 0); sr.text:SetPoint("RIGHT", sr, "RIGHT", -4, 0)
                    sr.text:SetText(string.format("%s |cff9a978c(%d)|r", s.name, s.count))
                    if selSub == s.sub then sr.sel:Show() else sr.sel:Hide() end
                    sr:Show()
                    y = y + 26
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
    hSpark:SetPoint("TOPRIGHT", page, "TOPRIGHT", -68, -52)
    local hQty = Head(L.DEAL_COL_QTY, "qty", 50); hQty:SetPoint("RIGHT", hSpark, "LEFT", -2, 0)
    local hWeek = Head(L.MKT_COL_WEEK, "week", 74); hWeek:SetPoint("RIGHT", hQty, "LEFT", -2, 0)
    local hDay = Head(L.MKT_COL_DAY, "day", 74); hDay:SetPoint("RIGHT", hWeek, "LEFT", -2, 0)
    local hPrice = Head(L.MKT_COL_PRICE, "price", 96); hPrice:SetPoint("RIGHT", hDay, "LEFT", -2, 0)
    local hName = Head(L.DEAL_COL_NAME, "name", 120); hName:SetPoint("TOPLEFT", page, "TOPLEFT", X0, -52)

    local scroll = UI.CreateScrollFrame(page)
    scroll:SetPoint("TOPLEFT", page, "TOPLEFT", X0, -76)
    scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, CHART_H + 8)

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

    local function DrawChart(d)
        for _, b in ipairs(bars) do b:Hide() end
        if not d then
            chartTitle:SetText(L.MKT_PICK)
            chartNote:SetText("")
            return
        end
        local hist = Auction.History(d.id)
        local mode = Auction.db and Auction.db.settings and Auction.db.settings.mode or "avg"
        local n = math.min(#hist, 40)
        local lo, hi
        for i = 1, n do
            local v = mode == "min" and hist[i].min or hist[i].avg
            lo = lo and math.min(lo, v) or v
            hi = hi and math.max(hi, v) or v
        end
        chartTitle:SetText(Auction.ColorName(d.id, d.name) .. "  |cff9a978c" .. (hist[1] and Auction.Money(mode == "min" and hist[1].min or hist[1].avg) or "") .. "|r")
        if not lo then chartNote:SetText("") return end
        local cw = chart:GetWidth() or 0
        if cw < 100 then cw = 600 end
        local areaH, areaW = CHART_H - 46, cw - 20
        local bw = math.max(3, math.min(18, math.floor(areaW / math.max(n, 1)) - 2))
        local span = math.max(hi - lo, 1)
        for i = 1, n do
            local e = hist[n - i + 1]              -- links alt, rechts neu
            local v = mode == "min" and e.min or e.avg
            local b = bars[i]
            if not b then b = Solid(chart, "ARTWORK"); bars[i] = b end
            local h = 4 + math.floor((v - lo) / span * (areaH - 4))
            b:ClearAllPoints()
            b:SetSize(bw, h)
            b:SetPoint("BOTTOMLEFT", chart, "BOTTOMLEFT", 8 + (i - 1) * (bw + 2), 20)
            if e.merged then Colour(b, 0.55, 0.45, 0.2, 0.9) else Colour(b, 0.9, 0.75, 0.3, 0.95) end
            b:Show()
        end
        chartNote:SetText(string.format(L.MKT_CHART_NOTE, Auction.Money(lo), Auction.Money(hi), n))
    end

    local function Tip(self)
        if not self.id or not G.GameTooltip then return end
        G.GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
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
        r.buy = UI.CreateButton(r, L.DEAL_BUY, 60, 18, function()
            local d = r.data
            if d and Auction.BuyDeal then Auction.BuyDeal({ id = d.id, ah = d.min, ref = math.floor(d.min * 1.1), noProfit = true }, 0) end
        end)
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
        r.name = UI.CreateLabel(r, "", { size = 12 })
        r.name:SetPoint("LEFT", r, "LEFT", 2, 0)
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

    local function Refresh()
        dirty = false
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
        for i = 1, n do
            local d = list[i]
            local r = GetRow(i)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", scroll.child, "TOPLEFT", 0, -(i - 1) * ROW_H)
            r:SetPoint("TOPRIGHT", scroll.child, "TOPRIGHT", 0, -(i - 1) * ROW_H)
            r.data, r.id = d, d.id
            r.name:SetText(Auction.ColorName(d.id, d.name))
            r.price:SetText(Auction.Money(d.price))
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
        if not selected then DrawChart(nil) end
    end
    page.Refresh = Refresh

    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function() dirty, dirtyAt = true, Now() end)
    page:SetScript("OnUpdate", function()
        if dirty and page:IsVisible() and Now() - dirtyAt > 0.7 then Refresh() end
    end)
    FW:On("AUCTION_DATA_CHANGED", function() dirty, dirtyAt = true, 0 end, page)
    page:SetScript("OnShow", function() Refresh() end)
    return page
end
