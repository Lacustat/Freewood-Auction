-- Freewood-Auction: Schnaeppchen-Finder (nur lesen, es wird nichts gekauft).
-- Zeigt aus dem letzten Scan Items, die im Auktionshaus weniger kosten als sie wert sind:
--   Modus "Haendler":     AH-Mindestpreis liegt unter dem Haendler-Verkaufspreis (kaufen, beim Haendler verkaufen).
--   Modus "Durchschnitt": AH-Mindestpreis liegt unter dem Durchschnitt, den man nach Gebuehr bekaeme (kaufen, im AH neu einstellen).
-- Die Daten sind so alt wie der letzte Scan; ein Angebot kann inzwischen weg sein. UNGEPRUEFT im Spiel.

local ADDON, NS = ...

local FW = _G.Freewood
local Auction = NS and NS.Auction
local UI = FW and FW.UI
if not FW or not Auction or not UI then
    return
end

local G = _G
local ROW_H = 20
local MAX_ROWS = 300
local MIN_CHOICES = { 1, 50, 100, 500, 1000, 5000, 10000, 50000 }
local QUAL_HEX = { [0] = "ff9d9d9d", [1] = "ffffffff", [2] = "ff1eff00", [3] = "ff0070dd", [4] = "ffa335ee", [5] = "ffff8000" }

local sellCache = {}          -- [id] = Kupfer | false (kein Verkaufspreis) ; fehlt = noch nicht geladen
local nameCache = {}
local asked = {}

local function Secret(v)
    return FW.Util and FW.Util.IsSecret and FW.Util.IsSecret(v) or false
end

local function Setting(k, d)
    local s = Auction.db and Auction.db.settings
    if s and s[k] ~= nil then return s[k] end
    return d
end
local function Set(k, v)
    if Auction.db and Auction.db.settings then Auction.db.settings[k] = v end
end

-- Haendler-Verkaufspreis und Name; nil, solange das Spiel das Item noch nicht kennt
local function ItemData(id)
    local fn = (G.C_Item and G.C_Item.GetItemInfo) or G.GetItemInfo
    if not fn then return nil end
    local ok, name, _, quality, _, _, _, _, _, _, _, sell = pcall(fn, id)
    if ok and type(name) == "string" and not Secret(name) then
        nameCache[id] = { name = name, quality = (type(quality) == "number" and not Secret(quality)) and quality or 1 }
        if type(sell) == "number" and not Secret(sell) then sellCache[id] = sell > 0 and sell or false else sellCache[id] = false end
        return true
    end
    if not asked[id] and G.C_Item and G.C_Item.RequestLoadItemDataByID then
        asked[id] = true
        pcall(G.C_Item.RequestLoadItemDataByID, id)
    end
    return nil
end

-- Liste berechnen: { id, ah, ref, profit, pct, qty, age } ; ref = Vergleichswert (Haendler oder Durchschnitt nach Gebuehr)
function Auction.DealList(mode, minProfit, nameFilter)
    local out, unknown = {}, 0
    local cut = Auction.CutPercent() / 100
    local today = Auction.Today()
    local q = nameFilter and nameFilter ~= "" and string.lower(nameFilter) or nil
    for id, rec in pairs(Auction.Realm().items or {}) do
        local n = #rec
        if n >= 4 then
            local day, min, avg, qty = rec[n - 3], rec[n - 2], rec[n - 1], rec[n]
            -- nur Items, die im letzten Scan angeboten wurden (alte Preise verkaufter Items sind keine Schnaeppchen; 0.12.0)
            if min and min > 0 and not (Auction.InLastScan and Auction.InLastScan(id) == false) then
                if sellCache[id] == nil and not nameCache[id] then ItemData(id) end
                local nm = nameCache[id]
                if mode == "vendor" and sellCache[id] == nil then unknown = unknown + 1 end
                local ref
                if mode == "vendor" then ref = sellCache[id] or nil
                else ref = (avg and avg > 0) and math.floor(avg * (1 - cut) + 0.5) or nil end
                if ref and ref > min and (ref - min) >= minProfit and (not q or (nm and string.find(string.lower(nm.name), q, 1, true))) then
                    out[#out + 1] = { id = id, ah = min, ref = ref, profit = ref - min, pct = (ref - min) / min, qty = qty or 0, age = math.max(0, today - (day or today)) }
                end
            end
        end
    end
    return out, unknown
end

------------------------------------------------------------------------
-- Seite im Auktion-Reiter
------------------------------------------------------------------------

local function Edit(parent, width, height)
    local box = UI.CreatePanel(parent, "card", "bronze")
    box:SetSize(width or 150, height or 22)
    local e = CreateFrame("EditBox", nil, box)
    e:SetPoint("TOPLEFT", box, "TOPLEFT", 6, -2)
    e:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -6, 2)
    e:SetAutoFocus(false)
    UI.SetFont(e, "body", 12)
    e:SetTextColor(UI.Color("text"))
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    e:SetScript("OnTextChanged", function(self) if box.onChange then box.onChange(self:GetText()) end end)
    box.edit = e
    function box:GetText() return e:GetText() or "" end
    return box
end

function Auction.BuildDealsPage(parent)
    local L = FW.L
    local page = CreateFrame("Frame", nil, parent)
    local rows, shown = {}, {}
    local sortKey, sortDesc = "profit", true
    local dirty, dirtyAt = true, 0

    local modeDD = UI.CreateDropdown(page, 230, 22, {
        getOptions = function()
            return { { value = "vendor", text = L.DEAL_MODE_vendor }, { value = "avg", text = L.DEAL_MODE_avg } }
        end,
        textOf = function(v) return L["DEAL_MODE_" .. tostring(v)] or tostring(v) end,
        onChange = function(v) Set("dealMode", v); dirty, dirtyAt = true, 0 end,
    })
    modeDD:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    local minDD = UI.CreateDropdown(page, 150, 22, {
        getOptions = function()
            local list = {}
            for _, c in ipairs(MIN_CHOICES) do list[#list + 1] = { value = c, text = string.format(L.DEAL_MIN, Auction.Money(c)) } end
            return list
        end,
        textOf = function(v) return string.format(L.DEAL_MIN, Auction.Money(tonumber(v) or 0)) end,
        onChange = function(v) Set("dealMin", v); dirty, dirtyAt = true, 0 end,
    })
    minDD:SetPoint("LEFT", modeDD, "RIGHT", 8, 0)
    local filter = Edit(page, 140, 22)
    filter:SetPoint("LEFT", minDD, "RIGHT", 8, 0)
    filter.onChange = function() dirty, dirtyAt = true, (G.GetTime and G.GetTime() or 0) end

    local info = UI.CreateLabel(page, "", { size = 11, color = "textDim" })
    info:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -30)
    info:SetPoint("RIGHT", page, "RIGHT", 0, 0)
    info:SetWordWrap(false)

    local function Head(text, key, w, anchor, point, rel, x)
        local b = UI.CreateButton(page, text, w, 20, function()
            if sortKey == key then sortDesc = not sortDesc else sortKey, sortDesc = key, (key ~= "name") end
            dirty, dirtyAt = true, 0
        end)
        b:SetPoint(point, anchor, rel, x, 0)
        return b
    end
    local hQty = Head(L.DEAL_COL_QTY, "qty", 50, page, "TOPRIGHT", "TOPRIGHT", -18)
    hQty:SetPoint("TOPRIGHT", page, "TOPRIGHT", -84, -52)
    local hProfit = Head(L.DEAL_COL_PROFIT, "profit", 96, hQty, "RIGHT", "LEFT", -2)
    local hRef = Head(L.DEAL_COL_REF, "ref", 96, hProfit, "RIGHT", "LEFT", -2)
    local hAH = Head(L.DEAL_COL_AH, "ah", 96, hRef, "RIGHT", "LEFT", -2)
    local hName = Head(L.DEAL_COL_NAME, "name", 120, page, "TOPLEFT", "TOPLEFT", 0)
    hName:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -52)

    local scroll = UI.CreateScrollFrame(page)
    scroll:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -76)
    scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)

    local function Tip(self)
        if not self.id or not G.GameTooltip then return end
        Auction.TipOwner(self)
        local ok = G.GameTooltip.SetHyperlink and pcall(G.GameTooltip.SetHyperlink, G.GameTooltip, "item:" .. self.id)
        if not ok then G.GameTooltip:AddLine("#" .. self.id) end
        local d = self.deal
        if d then
            G.GameTooltip:AddLine(" ")
            G.GameTooltip:AddDoubleLine(L.DEAL_COL_AH, Auction.Money(d.ah), 0.8, 0.8, 0.8, 1, 1, 1)
            G.GameTooltip:AddDoubleLine(L.DEAL_COL_REF, Auction.Money(d.ref), 0.8, 0.8, 0.8, 1, 1, 1)
            G.GameTooltip:AddDoubleLine(L.DEAL_COL_PROFIT, string.format("%s (%d %%)", Auction.Money(d.profit), math.floor(d.pct * 100 + 0.5)), 0.8, 0.8, 0.8, 0.4, 0.87, 0.4)
            G.GameTooltip:AddLine(string.format(L.DEAL_AGE, d.age), 0.9, 0.7, 0.3)
        end
        G.GameTooltip:Show()
    end

    local function GetRow(i)
        local r = rows[i]
        if r then return r end
        r = CreateFrame("Frame", nil, scroll.child)
        r:SetHeight(ROW_H)
        r:EnableMouse(true)
        r.buy = UI.CreateButton(r, L.DEAL_SHOW, 60, 18, function(_, btn)
            if btn == "RightButton" then return end   -- Rechtsklick: Einkaufsliste (unten)
            if r.deal and Auction.ShowInAH then Auction.ShowInAH(r.deal.id) end
        end)
        -- Rechtsklick: auf die Einkaufsliste (0.13.0)
        if r.buy.RegisterForClicks then r.buy:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
        r.buy:HookScript("OnClick", function(_, btn)
            local id = r.deal and r.deal.id
            if btn == "RightButton" and id and Auction.Shop then Auction.Shop.AddItemID(id) end
        end)
        if UI.AttachTooltip then UI.AttachTooltip(r.buy, function() return FW.L.DEAL_SHOW end, function() return FW.L.SHOW_TIP end) end
        r.buy:SetPoint("RIGHT", r, "RIGHT", -2, 0)
        r.qty = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" })
        r.qty:SetPoint("RIGHT", r.buy, "LEFT", -4, 0)
        r.qty:SetWidth(50)
        r.profit = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" })
        r.profit:SetPoint("RIGHT", r.qty, "LEFT", -2, 0)
        r.profit:SetWidth(96)
        r.ref = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" })
        r.ref:SetPoint("RIGHT", r.profit, "LEFT", -2, 0)
        r.ref:SetWidth(96)
        r.ah = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" })
        r.ah:SetPoint("RIGHT", r.ref, "LEFT", -2, 0)
        r.ah:SetWidth(96)
        r.name = UI.CreateLabel(r, "", { size = 12 })
        r.name:SetPoint("LEFT", r, "LEFT", 2, 0)
        r.name:SetPoint("RIGHT", r.ah, "LEFT", -4, 0)
        r.name:SetWordWrap(false)
        Auction.AddHover(r, Tip, function() if G.GameTooltip then G.GameTooltip:Hide() end end)
        rows[i] = r
        return r
    end

    local function Refresh()
        dirty = false
        local mode = Setting("dealMode", "vendor")
        local list, unknown = Auction.DealList(mode, tonumber(Setting("dealMin", 100)) or 100, filter:GetText())
        table.sort(list, function(a, b)
            local x, y
            if sortKey == "name" then
                x = nameCache[a.id] and string.lower(nameCache[a.id].name) or ""
                y = nameCache[b.id] and string.lower(nameCache[b.id].name) or ""
            else x, y = a[sortKey], b[sortKey] end
            if x == y then return a.id < b.id end
            if sortKey == "name" then return (not sortDesc) == (x < y) end
            if sortDesc then return x > y end
            return x < y
        end)
        local total = #list
        local n = math.min(total, MAX_ROWS)
        for i = 1, n do
            local d = list[i]
            local r = GetRow(i)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", scroll.child, "TOPLEFT", 0, -(i - 1) * ROW_H)
            r:SetPoint("TOPRIGHT", scroll.child, "TOPRIGHT", 0, -(i - 1) * ROW_H)
            r.id, r.deal = d.id, d
            local nm = nameCache[d.id]
            r.name:SetText(Auction.ColorName(d.id, nm and nm.name, nm and nm.quality ~= 1 and nm.quality or nil))
            r.ah:SetText(Auction.Money(d.ah))
            r.ref:SetText(Auction.Money(d.ref))
            r.profit:SetText("|cff66dd66+" .. Auction.Money(d.profit) .. "|r")
            r.qty:SetText(tostring(d.qty))
            r:Show()
        end
        for i = n + 1, #rows do rows[i]:Hide() end
        scroll:SetContentHeight(math.max(n * ROW_H, 10))
        local s = Auction.Stats()
        if s.last <= 0 then
            info:SetText(L.AUC_NO_DATA)
        else
            local t = string.format(L.DEAL_INFO, total, Auction.Ago(s.last))
            if unknown > 0 then t = t .. "  |  " .. string.format(L.DEAL_UNKNOWN, unknown) end
            info:SetText(t)
        end
    end
    page.Refresh = function() modeDD:SetValue(Setting("dealMode", "vendor")); minDD:SetValue(tonumber(Setting("dealMin", 100)) or 100); Refresh() end

    -- unbekannte Items laden nach und nach; kurz warten, dann neu rechnen
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function() dirty, dirtyAt = true, (G.GetTime and G.GetTime() or 0) end)
    page:SetScript("OnUpdate", function()
        if dirty and page:IsVisible() and (G.GetTime and G.GetTime() or 0) - dirtyAt > 0.7 then Refresh() end
    end)
    FW:On("AUCTION_DATA_CHANGED", function() dirty, dirtyAt = true, 0 end, page)
    page:SetScript("OnShow", function() page.Refresh() end)
    return page
end
