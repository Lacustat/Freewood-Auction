-- Freewood-Auction: Seiten "Einstellen" und "Meine Auktionen" im Reiter Auktion. UNGEPRUEFT im Spiel.

local ADDON, NS = ...

local FW = _G.Freewood
local Auction = NS and NS.Auction
local UI = FW and FW.UI
if not FW or not Auction or not UI or not Auction.PostItem then
    return
end

local G = _G
local ROW_H = 22
local QUAL_HEX = { [0] = "ff9d9d9d", [1] = "ffffffff", [2] = "ff1eff00", [3] = "ff0070dd", [4] = "ffa335ee", [5] = "ffff8000" }

local function Setting(k, d)
    local s = Auction.db and Auction.db.settings
    if s and s[k] ~= nil then return s[k] end
    return d
end
local function Set(k, v)
    if Auction.db and Auction.db.settings then Auction.db.settings[k] = v end
end
local function Now() return G.GetTime and G.GetTime() or 0 end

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
    box.edit = e
    function box:GetText() return e:GetText() or "" end
    return box
end

local function ItemInfo(id)
    local fn = (G.C_Item and G.C_Item.GetItemInfo) or G.GetItemInfo
    if not fn then return nil end
    local ok, name, _, quality = pcall(fn, id)
    if ok and type(name) == "string" then return name, type(quality) == "number" and quality or 1 end
    if G.C_Item and G.C_Item.RequestLoadItemDataByID then pcall(G.C_Item.RequestLoadItemDataByID, id) end
    return nil
end

local function ColoredName(id)
    local name, q = ItemInfo(id)
    return "|c" .. (QUAL_HEX[q or 1] or "ffffffff") .. (name or ("#" .. tostring(id))) .. "|r"
end

local function Tip(self)
    if not self.id or not G.GameTooltip then return end
    G.GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local ok = G.GameTooltip.SetHyperlink and pcall(G.GameTooltip.SetHyperlink, G.GameTooltip, "item:" .. self.id)
    if not ok then G.GameTooltip:AddLine("#" .. tostring(self.id)) end
    G.GameTooltip:Show()
end

-- gemeinsames Geruest: Seite, Kopfzeile, Liste. cols = { { key, w } } von rechts nach links nach dem Namen
local function Skeleton(parent)
    local page = CreateFrame("Frame", nil, parent)
    page.scroll = UI.CreateScrollFrame(page)
    page.scroll:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -78)
    page.scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    page.info = UI.CreateLabel(page, "", { size = 11, color = "textDim" })
    page.info:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -30)
    page.info:SetPoint("RIGHT", page, "RIGHT", 0, 0)
    page.info:SetWordWrap(false)
    page.rows = {}
    return page
end

local function MakeRow(page, i, colDefs, buttonText, onClick)
    local r = CreateFrame("Frame", nil, page.scroll.child)
    r:SetHeight(ROW_H)
    r:EnableMouse(true)
    r.btn = UI.CreateButton(r, buttonText, 84, 18, function() if r.data then onClick(r.data, page) end end)
    r.btn:SetPoint("RIGHT", r, "RIGHT", -2, 0)
    local prev = r.btn
    r.cols = {}
    for _, c in ipairs(colDefs) do
        local fs = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" })
        fs:SetPoint("RIGHT", prev, "LEFT", -4, 0)
        fs:SetWidth(c.w)
        r.cols[c.key] = fs
        prev = fs
    end
    r.name = UI.CreateLabel(r, "", { size = 12 })
    r.name:SetPoint("LEFT", r, "LEFT", 2, 0)
    r.name:SetPoint("RIGHT", prev, "LEFT", -4, 0)
    r.name:SetWordWrap(false)
    r:SetScript("OnEnter", Tip)
    r:SetScript("OnLeave", function() if G.GameTooltip then G.GameTooltip:Hide() end end)
    page.rows[i] = r
    return r
end

local function Headers(page, names, colDefs)
    -- von rechts: Platz fuer den Knopf (88), dann die Spalten
    local prevAnchor, prevPoint = page, "TOPRIGHT"
    local x = -88
    local hs = {}
    for _, c in ipairs(colDefs) do
        local b = UI.CreateButton(page, names[c.key], c.w, 20, c.onSort or function() end)
        b:SetPoint("TOPRIGHT", page, "TOPRIGHT", x - 18, -52)
        x = x - c.w - 4
        hs[c.key] = b
    end
    local nameB = UI.CreateButton(page, names.name, 120, 20, function() end)
    nameB:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -52)
    return hs
end

------------------------------------------------------------------------
-- Einstellen
------------------------------------------------------------------------

function Auction.BuildPostPage(parent)
    local L = FW.L
    local page = Skeleton(parent)
    local colDefs = { { key = "verdict", w = 100 }, { key = "vendor", w = 90 }, { key = "net", w = 96 }, { key = "price", w = 90 }, { key = "count", w = 46 } }
    local names = { name = L.DEAL_COL_NAME, count = L.DEAL_COL_QTY, price = L.POST_COL_PRICE, net = L.POST_COL_NET, vendor = L.POST_COL_VENDOR, verdict = L.POST_COL_VERDICT }
    Headers(page, names, colDefs)

    local qtyLabel = UI.CreateLabel(page, L.POST_QTY, { size = 12 })
    qtyLabel:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -4)
    local qty = Edit(page, 56, 22)
    qty:SetPoint("LEFT", qtyLabel, "RIGHT", 6, 0)
    local dur = UI.CreateDropdown(page, 130, 22, {
        getOptions = function()
            return { { value = 1, text = Auction.DurationLabel(1) }, { value = 2, text = Auction.DurationLabel(2) }, { value = 3, text = Auction.DurationLabel(3) } }
        end,
        textOf = function(v) return Auction.DurationLabel(tonumber(v) or 1) end,
        onChange = function(v) Set("postDuration", v) end,
    })
    dur:SetPoint("LEFT", qty, "RIGHT", 12, 0)
    local hint = UI.CreateLabel(page, L.POST_QTY_HINT, { size = 11, color = "textDim" })
    hint:SetPoint("LEFT", dur, "RIGHT", 12, 0)

    local dirty, dirtyAt = true, 0
    local function Refresh()
        dirty = false
        local items = Auction.BagItems()
        local list = {}
        for id, e in pairs(items) do
            local ah = Auction.AHMin(id)
            local vs = Auction.VendorSell(id) or 0
            local cnt = e.count
            local want = tonumber(qty:GetText())
            if want and want > 0 then cnt = math.min(cnt, math.floor(want)) end
            if ah or vs > 0 then
                local m = ah and Auction.PostMath(id, cnt, ah, 0) or nil
                list[#list + 1] = { id = id, count = e.count, use = cnt, price = ah, net = m and m.net, vendor = vs * cnt, diff = m and (m.net - vs * cnt) or nil }
            end
        end
        table.sort(list, function(a, b)
            local x, y = a.diff, b.diff
            if x == nil and y == nil then return a.id < b.id end
            if x == nil then return false end
            if y == nil then return true end
            if x == y then return a.id < b.id end
            return x > y
        end)
        for i, d in ipairs(list) do
            local r = page.rows[i] or MakeRow(page, i, colDefs, L.POST_BTN, function(data) Auction.PostItem(data.id, data.use, tonumber(Setting("postDuration", 1)) or 1) end)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", page.scroll.child, "TOPLEFT", 0, -(i - 1) * ROW_H)
            r:SetPoint("TOPRIGHT", page.scroll.child, "TOPRIGHT", 0, -(i - 1) * ROW_H)
            r.data, r.id = d, d.id
            r.name:SetText(ColoredName(d.id))
            r.cols.count:SetText(tostring(d.use))
            r.cols.price:SetText(d.price and Auction.Money(d.price) or "?")
            r.cols.net:SetText(d.net and Auction.Money(d.net) or "?")
            r.cols.vendor:SetText(d.vendor > 0 and Auction.Money(d.vendor) or "-")
            r.cols.verdict:SetText(d.diff and Auction.SignedMoney(d.diff) or "|cff9a978c?|r")
            r:Show()
        end
        for i = #list + 1, #page.rows do page.rows[i]:Hide() end
        page.scroll:SetContentHeight(math.max(#list * ROW_H, 10))
        page.info:SetText(string.format(L.POST_INFO, #list, Auction.CutPercent()))
    end
    page.Refresh = function() dur:SetValue(tonumber(Setting("postDuration", 1)) or 1); Refresh() end

    qty.edit:SetScript("OnTextChanged", function() dirty, dirtyAt = true, Now() end)
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function() dirty, dirtyAt = true, Now() end)
    FW:On("AUCTION_DATA_CHANGED", function() dirty, dirtyAt = true, 0 end, page)
    FW:On("AUCTION_TRADE_DONE", function() dirty, dirtyAt = true, Now() + 1.5 end, page)
    page:SetScript("OnUpdate", function()
        if dirty and page:IsVisible() and Now() - dirtyAt > 0.7 then Refresh() end
    end)
    page:SetScript("OnShow", function() page.Refresh() end)
    return page
end

------------------------------------------------------------------------
-- Meine Auktionen
------------------------------------------------------------------------

local function TimeText(e)
    local L = FW.L
    if e.seconds then
        if e.seconds < 3600 then return string.format("%d min", math.floor(e.seconds / 60)) end
        return string.format("%d h", math.floor(e.seconds / 3600))
    end
    return ({ [1] = "<30 min", [2] = "~2 h", [3] = "~12 h", [4] = "~48 h" })[e.timeLeft or 0] or "-"
end

function Auction.BuildMinePage(parent)
    local L = FW.L
    local page = Skeleton(parent)
    local colDefs = { { key = "status", w = 100 }, { key = "time", w = 70 }, { key = "price", w = 96 }, { key = "count", w = 46 } }
    local names = { name = L.DEAL_COL_NAME, count = L.DEAL_COL_QTY, price = L.POST_COL_PRICE, time = L.MINE_COL_TIME, status = L.MINE_COL_STATUS }
    Headers(page, names, colDefs)
    local refresh = UI.CreateButton(page, L.MINE_REFRESH, 140, 22, function() Auction.QueryOwned() end)
    refresh:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)

    local dirty, dirtyAt = true, 0
    local function Refresh()
        dirty = false
        local list = Auction.OwnedList()
        local under = 0
        for i, e in ipairs(list) do
            local r = page.rows[i] or MakeRow(page, i, colDefs, L.MINE_CANCEL, function(data) Auction.CancelOwned(data) end)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", page.scroll.child, "TOPLEFT", 0, -(i - 1) * ROW_H)
            r:SetPoint("TOPRIGHT", page.scroll.child, "TOPRIGHT", 0, -(i - 1) * ROW_H)
            r.data, r.id = e, e.id
            r.name:SetText(e.id and ColoredName(e.id) or "?")
            r.cols.count:SetText(tostring(e.qty))
            r.cols.price:SetText(Auction.Money(e.price))
            r.cols.time:SetText(e.sold and "-" or TimeText(e))
            if e.sold then r.cols.status:SetText("|cff66dd66" .. L.MINE_SOLD .. "|r")
            elseif e.undercut then r.cols.status:SetText("|cffee6655" .. L.MINE_UNDERCUT .. "|r"); under = under + 1
            else r.cols.status:SetText("|cffbbbbbb" .. L.MINE_ACTIVE .. "|r") end
            if e.sold then r.btn:Hide() else r.btn:Show() end
            r:Show()
        end
        for i = #list + 1, #page.rows do page.rows[i]:Hide() end
        page.scroll:SetContentHeight(math.max(#list * ROW_H, 10))
        page.info:SetText(Auction.IsOpen() and string.format(L.MINE_INFO, #list, under) or L.TRADE_CLOSED)
    end
    page.Refresh = function() Auction.QueryOwned(); Refresh() end

    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "OWNED_AUCTIONS_UPDATED", "AUCTION_CANCELED", "GET_ITEM_INFO_RECEIVED" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function() dirty, dirtyAt = true, Now() end)
    FW:On("AUCTION_DATA_CHANGED", function() dirty, dirtyAt = true, 0 end, page)
    FW:On("AUCTION_TRADE_DONE", function() Auction.QueryOwned(); dirty, dirtyAt = true, Now() + 1.5 end, page)
    page:SetScript("OnUpdate", function()
        if dirty and page:IsVisible() and Now() - dirtyAt > 0.5 then Refresh() end
    end)
    page:SetScript("OnShow", function() page.Refresh() end)
    return page
end
