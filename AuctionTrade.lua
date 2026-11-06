-- Freewood-Auction: Handel (Live-Preis, Kaufen, Einstellen, eigene Auktionen).
-- Jede Aktion, die Gold bewegt, fragt vorher nach (eigenes Bestaetigungsfenster). Aufgerufen wird nur auf Klick.
-- Technik: Retail-Auktionshaus (C_AuctionHouse). Alles mit pcall, weil der Client einzelne Funktionen sperren koennte.
-- UNGEPRUEFT im Spiel: /fwauction probe zeigt, was der Client anbietet.

local ADDON, NS = ...

local FW = _G.Freewood
local Auction = NS and NS.Auction
local UI = FW and FW.UI
if not FW or not Auction or not UI then
    return
end

local G = _G
local QUERY_TIMEOUT = 8
local MAX_BUY = 20            -- hoechstens so viele Stueck pro Schnaeppchen-Kauf

local function Secret(v)
    return FW.Util and FW.Util.IsSecret and FW.Util.IsSecret(v) or false
end
local function Num(v)
    if type(v) == "number" and not Secret(v) then return v end
    return nil
end
local function AH() return G.C_AuctionHouse end
local function Say(t) FW:Print(t) end
local function ItemName(id)
    local n = FW.Watch and FW.Watch.ItemName and FW.Watch.ItemName(id)
    return n or ("#" .. tostring(id))
end

------------------------------------------------------------------------
-- Bestaetigungsfenster
------------------------------------------------------------------------

local dlg
function Auction.Confirm(text, onYes, onNo)
    local L = FW.L
    if not dlg then
        dlg = UI.CreatePanel(G.UIParent, "panel", "bronze")
        dlg:SetSize(480, 190)
        dlg:SetFrameStrata("FULLSCREEN_DIALOG")
        dlg:SetPoint("CENTER", G.UIParent, "CENTER", 0, 120)
        dlg:EnableMouse(true)
        dlg.text = UI.CreateLabel(dlg, "", { size = 13, justifyV = "TOP" })
        dlg.text:SetPoint("TOPLEFT", dlg, "TOPLEFT", 16, -16)
        dlg.text:SetPoint("TOPRIGHT", dlg, "TOPRIGHT", -16, -16)
        dlg.text:SetHeight(120)
        dlg.text:SetWordWrap(true)
        dlg.yes = UI.CreateButton(dlg, L.TRADE_YES, 120, 28, function() local f = dlg.onYes; dlg:Hide(); if f then f() end end, "primary")
        dlg.yes:SetPoint("BOTTOMRIGHT", dlg, "BOTTOM", -8, 14)
        dlg.no = UI.CreateButton(dlg, L.TRADE_NO, 120, 28, function() local f = dlg.onNo; dlg:Hide(); if f then f() end end, "default")
        dlg.no:SetPoint("BOTTOMLEFT", dlg, "BOTTOM", 8, 14)
        dlg:Hide()
    end
    Auction.confirmFrame = dlg
    dlg.onYes, dlg.onNo = onYes, onNo
    dlg.text:SetText(text or "")
    dlg:Show()
end

------------------------------------------------------------------------
-- Voraussetzungen
------------------------------------------------------------------------

function Auction.TradeReady()
    local L = FW.L
    if not Auction.IsOpen() then Say(L.TRADE_CLOSED) return false end
    local ah = AH()
    if type(ah) ~= "table" then Say(string.format(L.TRADE_API_MISSING, "C_AuctionHouse")) return false end
    if ah.IsThrottledMessageSystemReady then
        local ok, ready = pcall(ah.IsThrottledMessageSystemReady)
        if ok and ready == false then Say(L.TRADE_BUSY) return false end
    end
    return true
end

------------------------------------------------------------------------
-- Live-Preis: { commodity, listings = { { unit, qty, auctionID, buyout } sortiert nach Stueckpreis } }
------------------------------------------------------------------------

local Q                                   -- laufende Abfrage
local evq = CreateFrame("Frame")
for _, e in ipairs({ "ITEM_SEARCH_RESULTS_UPDATED", "COMMODITY_SEARCH_RESULTS_UPDATED" }) do pcall(evq.RegisterEvent, evq, e) end

local function ReadResults(q)
    local ah = AH()
    local listings = {}
    if q.commodity then
        local okN, n = pcall(ah.GetNumCommoditySearchResults, q.id)
        n = okN and Num(n) or 0
        for i = 1, math.min(n, 200) do
            local ok, info = pcall(ah.GetCommoditySearchResultInfo, q.id, i)
            if ok and type(info) == "table" and Num(info.unitPrice) and Num(info.quantity) then
                listings[#listings + 1] = { unit = info.unitPrice, qty = info.quantity, auctionID = info.auctionID }
            end
        end
    else
        local okN, n = pcall(ah.GetNumItemSearchResults, q.key)
        n = okN and Num(n) or 0
        for i = 1, math.min(n, 200) do
            local ok, info = pcall(ah.GetItemSearchResultInfo, q.key, i)
            if ok and type(info) == "table" and Num(info.buyoutAmount) and info.buyoutAmount > 0 then
                local qty = Num(info.quantity) or 1
                listings[#listings + 1] = { unit = math.floor(info.buyoutAmount / math.max(1, qty)), qty = qty, auctionID = info.auctionID, buyout = info.buyoutAmount }
            end
        end
    end
    table.sort(listings, function(a, b) return a.unit < b.unit end)
    return { id = q.id, commodity = q.commodity, listings = listings }
end

local function Finish(q, res, err)
    if Q ~= q then return end
    Q = nil
    if q.cb then q.cb(res, err) end
end

evq:SetScript("OnEvent", function(_, event, arg1)
    local q = Q
    if not q then return end
    if event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
        if arg1 ~= q.id then return end
        q.commodity = true
    else
        local id = type(arg1) == "table" and Num(arg1.itemID) or nil
        if id ~= q.id then return end
        q.commodity = false
    end
    Finish(q, ReadResults(q))
end)

function Auction.LiveQuery(itemID, cb)
    local L = FW.L
    if not Auction.TradeReady() then return false end
    local ah = AH()
    if not (ah.MakeItemKey and ah.SendSearchQuery) then Say(string.format(L.TRADE_API_MISSING, "SendSearchQuery")) return false end
    local okK, key = pcall(ah.MakeItemKey, itemID)
    if not okK or not key then Say(string.format(L.TRADE_API_MISSING, "MakeItemKey")) return false end
    local q = { id = itemID, key = key, cb = cb }
    Q = q
    Say(L.TRADE_QUERYING)
    local ok, err = pcall(ah.SendSearchQuery, key, {}, true)
    if not ok then
        Q = nil
        Say(string.format(L.AUC_SCAN_FAILED, tostring(err)))
        return false
    end
    if G.C_Timer and G.C_Timer.After then
        G.C_Timer.After(QUERY_TIMEOUT, function() Finish(q, nil, "timeout") end)
    end
    return true
end

------------------------------------------------------------------------
-- Nur lesen: Aufbau des Blizzard-Auktionshaus-Fensters ins Protokoll schreiben (/fwauction frames)
------------------------------------------------------------------------

function Auction.DumpFrames()
    local root = G.AuctionHouseFrame
    if type(root) ~= "table" then Auction.Log("AuctionHouseFrame fehlt (Auktionshaus nicht geoeffnet?)") return false end
    local function Dump(t, label)
        if type(t) ~= "table" then Auction.Log(label .. ": kein Objekt") return end
        local fns, subs, vals = {}, {}, {}
        for k, v in pairs(t) do
            local tv = type(v)
            local name = tostring(k)
            if tv == "function" then fns[#fns + 1] = name
            elseif tv == "table" then
                local typ = ""
                if v.GetObjectType then local ok, o = pcall(v.GetObjectType, v); if ok then typ = ":" .. tostring(o) end end
                subs[#subs + 1] = name .. typ
            elseif not Secret(v) and (tv == "number" or tv == "string" or tv == "boolean") then vals[#vals + 1] = name .. "=" .. tostring(v) end
        end
        table.sort(fns); table.sort(subs); table.sort(vals)
        local function Out(kind, list)
            local line = ""
            for _, n in ipairs(list) do
                if #line + #n > 230 then Auction.Log(label .. " " .. kind .. ": " .. line) line = "" end
                line = line .. n .. ", "
            end
            if line ~= "" then Auction.Log(label .. " " .. kind .. ": " .. line) end
        end
        Out("Funktionen", fns); Out("Unterobjekte", subs); Out("Werte", vals)
    end
    Auction.Log("--- Blizzard-Auktionshaus-Fenster ---")
    Dump(root, "AuctionHouseFrame")
    local seen = {}
    for k, v in pairs(root) do
        if type(k) == "string" and type(v) == "table" and (string.find(k, "Sell") or string.find(k, "Frame") or string.find(k, "Posting")) and not seen[k] then
            seen[k] = true
            Dump(v, "AuctionHouseFrame." .. k)
            for k2, v2 in pairs(v) do
                if type(k2) == "string" and type(v2) == "table" and (string.find(k2, "Price") or string.find(k2, "Quantity") or string.find(k2, "Duration") or string.find(k2, "Create") or string.find(k2, "Post") or string.find(k2, "Item")) then
                    Dump(v2, "AuctionHouseFrame." .. k .. "." .. k2)
                end
            end
        end
    end
    return true
end

------------------------------------------------------------------------
-- Rueckmeldung des Auktionshauses: nach einer Aktion hoeren wir kurz auf alle AH-/Fehler-Ereignisse,
-- melden Erfolg nur bei einem echten Bestaetigungs-Ereignis und zeigen sonst, was das Spiel gesagt hat.
------------------------------------------------------------------------

-- Protokoll im Speicher (FreewoodAuctionDB.log, bleibt nach /reload erhalten, hoechstens 400 Zeilen)
function Auction.Log(text)
    local db = G.FreewoodAuctionDB
    if not db then return end
    db.log = db.log or {}
    local stamp = (G.date and G.date("%H:%M:%S")) or "?"
    db.log[#db.log + 1] = stamp .. "  " .. tostring(text)
    while #db.log > 400 do table.remove(db.log, 1) end
end

local act
local diag = CreateFrame("Frame")
local function One(v)
    if Secret(v) then return "<geheim>" end
    if type(v) ~= "table" then return tostring(v) end
    if v.GetBagAndSlot then
        local ok, b, s = pcall(v.GetBagAndSlot, v)
        if ok then return string.format("Ort(%s/%s)", tostring(b), tostring(s)) end
    end
    local keys = {}
    for k, val in pairs(v) do
        if type(val) ~= "table" and type(val) ~= "function" then keys[#keys + 1] = tostring(k) .. "=" .. (Secret(val) and "<geheim>" or tostring(val)) end
    end
    table.sort(keys)
    return "{" .. table.concat(keys, ",", 1, math.min(#keys, 14)) .. "}"
end
local function Describe(...)
    local t = {}
    for i = 1, select("#", ...) do t[#t + 1] = One((select(i, ...))) end
    return table.concat(t, ", ")
end
Auction.Describe = Describe

-- Aufrufe der AH-Funktionen von JEDER Quelle mitschreiben (auch vom Blizzard-Fenster): so sehen wir, wie das Spiel selbst einstellt
do
    local ah = G.C_AuctionHouse
    if type(ah) == "table" and G.hooksecurefunc then
        for _, name in ipairs({ "PostCommodity", "PostItem", "PlaceBid", "StartCommoditiesPurchase", "ConfirmCommoditiesPurchase", "CancelAuction", "QueryOwnedAuctions" }) do
            if type(ah[name]) == "function" then
                pcall(G.hooksecurefunc, ah, name, function(...)
                    if Auction.Log then Auction.Log("AUFRUF " .. name .. "(" .. Describe(...) .. ")") end
                end)
            end
        end
    end
end

local LOG_EVENTS = { "AUCTION", "ERROR", "COMMODITY", "ITEM_LOCK", "BAG_UPDATE", "ADDON_ACTION", "CURSOR", "CHAT_MSG_SYSTEM", "ITEM_SEARCH", "OWNED" }
local function Interesting(event)
    for _, k in ipairs(LOG_EVENTS) do
        if string.find(event, k, 1, true) then return true end
    end
    return false
end

local function EndAction(a)
    if act ~= a then return end
    act = nil
    if diag.UnregisterAllEvents then pcall(diag.UnregisterAllEvents, diag) end
end

diag:SetScript("OnEvent", function(_, event, ...)
    local a = act
    if not a then return end
    if Interesting(event) then Auction.Log(string.format("Ereignis %s  %s", event, Describe(...))) end
    if (event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN") and select(1, ...) == "Freewood-Auction" then
        Say(FW.L.TRADE_BLOCKED)
        Auction.Log("BLOCKIERT: der Client sperrt diese Funktion fuer Addons")
        EndAction(a)
        return
    end
    if a.ok[event] then
        Say(a.okText)
        EndAction(a)
        FW:Fire("AUCTION_TRADE_DONE")
        return
    end
    if string.find(event, "AUCTION") or string.find(event, "ERROR") or string.find(event, "COMMODITY") then
        Say("[AH] " .. event .. " " .. Describe(...))
        if a.fail[event] then EndAction(a) end
    end
end)

-- name: Beschreibung, ok: { EVENT = true }, okText: Meldung bei Erfolg
function Auction.Track(okEvents, okText, failText, info)
    Auction.Log("Aktion gestartet: " .. tostring(okText) .. "  " .. tostring(info))
    local a = { ok = okEvents, okText = okText, fail = { AUCTION_HOUSE_POST_ERROR = true, UI_ERROR_MESSAGE = false } }
    act = a
    if diag.RegisterAllEvents then pcall(diag.RegisterAllEvents, diag) end
    if G.C_Timer and G.C_Timer.After then
        G.C_Timer.After(6, function()
            if act == a then
                Auction.Log("KEINE BESTAETIGUNG nach 6 s")
                Say(failText .. (info and (" (" .. info .. ")") or ""))
                EndAction(a)
            end
        end)
    end
end

------------------------------------------------------------------------
-- Kaufen
------------------------------------------------------------------------

local purchase                           -- { id, qty } bei laufendem Massenkauf
local evp = CreateFrame("Frame")
for _, e in ipairs({ "COMMODITY_PRICE_UPDATED", "COMMODITY_PRICE_UNAVAILABLE", "COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASE_FAILED" }) do
    pcall(evp.RegisterEvent, evp, e)
end

local function CancelPurchase()
    local ah = AH()
    if purchase and ah and ah.CancelCommoditiesPurchase then pcall(ah.CancelCommoditiesPurchase) end
    purchase = nil
end

evp:SetScript("OnEvent", function(_, event, unitPrice, totalPrice)
    local L = FW.L
    local p = purchase
    if event == "COMMODITY_PURCHASE_SUCCEEDED" then
        if p then Say(string.format(L.TRADE_BOUGHT, p.qty, ItemName(p.id))) FW:Fire("AUCTION_TRADE_DONE") end
        purchase = nil
    elseif event == "COMMODITY_PURCHASE_FAILED" then
        if p then Say(L.TRADE_BUY_FAILED) end
        purchase = nil
    elseif event == "COMMODITY_PRICE_UNAVAILABLE" then
        if p then Say(L.TRADE_PRICE_GONE) end
        purchase = nil
    elseif event == "COMMODITY_PRICE_UPDATED" and p and not p.asked then
        p.asked = true
        local total, unit = Num(totalPrice), Num(unitPrice)
        if not total then CancelPurchase() return end
        local profit = (p.ref - (unit or math.floor(total / p.qty))) * p.qty
        if (unit or 0) > p.maxUnit then
            Say(string.format(L.TRADE_TOO_EXPENSIVE, Auction.Money(unit or 0), Auction.Money(p.maxUnit)))
            CancelPurchase()
            return
        end
        Auction.Confirm(string.format(L.TRADE_BUY_Q, p.qty, ItemName(p.id), Auction.Money(total), Auction.Money(unit or 0), Auction.Money(p.scan), (profit >= 0 and "+" or "-") .. Auction.Money(math.abs(profit))),
            function()
                local ah = AH()
                local ok, err = pcall(ah.ConfirmCommoditiesPurchase, p.id, p.qty)
                if not ok then Say(string.format(L.AUC_SCAN_FAILED, tostring(err))) purchase = nil end
            end,
            function() CancelPurchase() end)
    end
end)

-- d = { id, ah (Scan-Preis), ref (Wert) }; minProfit in Kupfer
function Auction.BuyDeal(d, minProfit)
    local L = FW.L
    if purchase then Say(L.TRADE_BUSY) return end
    local maxUnit = d.ref - (minProfit or 0)
    Auction.LiveQuery(d.id, function(res, err)
        if not res then Say(L.TRADE_TIMEOUT) return end
        local ah = AH()
        if res.commodity then
            local qty = 0
            for _, l in ipairs(res.listings) do
                if l.unit <= maxUnit and qty < MAX_BUY then qty = qty + math.min(l.qty, MAX_BUY - qty) end
            end
            if qty == 0 then
                local cheapest = res.listings[1] and Auction.Money(res.listings[1].unit) or "-"
                Say(string.format(L.TRADE_NONE_LEFT, cheapest))
                return
            end
            purchase = { id = d.id, qty = qty, ref = d.ref, maxUnit = maxUnit, scan = d.ah }
            local ok, e2 = pcall(ah.StartCommoditiesPurchase, d.id, qty)
            if not ok then purchase = nil Say(string.format(L.AUC_SCAN_FAILED, tostring(e2))) end
        else
            local l = res.listings[1]
            if not l or l.unit > maxUnit then
                Say(string.format(L.TRADE_NONE_LEFT, l and Auction.Money(l.unit) or "-"))
                return
            end
            Auction.Confirm(string.format(L.TRADE_BUY_Q, 1, ItemName(d.id), Auction.Money(l.buyout or l.unit), Auction.Money(l.unit), Auction.Money(d.ah),
                (Auction.Money(d.ref - l.unit))),
                function()
                    Auction.Track({ AUCTION_HOUSE_AUCTION_BOUGHT = true, AUCTION_HOUSE_PURCHASE_COMPLETED = true, AUCTION_BOUGHT = true },
                        string.format(L.TRADE_BOUGHT, 1, ItemName(d.id)), L.TRADE_NO_ANSWER, "Gebot " .. tostring(l.auctionID))
                    local ok, e2 = pcall(ah.PlaceBid, l.auctionID, l.buyout or l.unit)
                    if not ok then Say(string.format(L.AUC_SCAN_FAILED, tostring(e2))) end
                end)
        end
    end)
end

------------------------------------------------------------------------
-- Einstellen
------------------------------------------------------------------------

-- Ungebundene Items in den Taschen: { [id] = { id, count, bag, slot } }
function Auction.BagItems()
    local out = {}
    local ci = G.C_Container
    if not (ci and ci.GetContainerNumSlots and ci.GetContainerItemInfo) then return out end
    for bag = 0, 5 do
        local okN, n = pcall(ci.GetContainerNumSlots, bag)
        n = okN and Num(n) or 0
        for slot = 1, n do
            local ok, info = pcall(ci.GetContainerItemInfo, bag, slot)
            if ok and type(info) == "table" and Num(info.itemID) and not info.isBound then
                local e = out[info.itemID]
                if not e then e = { id = info.itemID, count = 0, bag = bag, slot = slot }; out[info.itemID] = e end
                e.count = e.count + (Num(info.stackCount) or 1)
            end
        end
    end
    return out
end

-- Rechnung fuers Einstellen: Erloes nach Gebuehr, Pfand, Vergleich mit dem Haendler
function Auction.PostMath(id, qty, unit, deposit)
    local cut = Auction.CutPercent() / 100
    local net = math.floor(unit * qty * (1 - cut) + 0.5)
    local vendor = (Auction.VendorSell(id) or 0) * qty
    local clear = net - (deposit or 0)           -- Pfand vorsichtig als verloren gerechnet
    return { net = net, vendor = vendor, deposit = deposit or 0, clear = clear, worth = clear > vendor }
end

function Auction.PostItem(id, qty, duration)
    local L = FW.L
    local bag = Auction.BagItems()[id]
    if not bag then Say(L.POST_NOT_IN_BAGS) return end
    qty = math.max(1, math.min(tonumber(qty) or bag.count, bag.count))
    duration = duration or 2
    Auction.LiveQuery(id, function(res, err)
        local unit = res and res.listings[1] and res.listings[1].unit
        if not res then Say(L.TRADE_TIMEOUT) return end
        if not unit then
            local l = Auction.Latest(id)
            unit = l and l.min
        end
        if not unit then Say(L.POST_NO_PRICE) return end
        -- Probe: manche Clients lehnen Preise ab, die nicht auf eine Stufe (z.B. ganze Silberstuecke) fallen
        local step = tonumber(Auction.db and Auction.db.settings and Auction.db.settings.postRound) or 1
        if step > 1 then unit = math.max(step, math.floor(unit / step) * step) end
        local ah = AH()
        local loc
        if G.ItemLocation and G.ItemLocation.CreateFromBagAndSlot then loc = G.ItemLocation:CreateFromBagAndSlot(bag.bag, bag.slot) end
        local deposit
        if res.commodity and ah.CalculateCommodityDeposit then
            local ok, d = pcall(ah.CalculateCommodityDeposit, id, duration, qty)
            deposit = ok and Num(d) or nil
        elseif loc and ah.CalculateItemDeposit then
            local ok, d = pcall(ah.CalculateItemDeposit, loc, duration, qty)
            deposit = ok and Num(d) or nil
        end
        local m = Auction.PostMath(id, qty, unit, deposit)
        local hours = ({ 12, 24, 48 })[duration] or 24
        Auction.Confirm(string.format(L.POST_Q, qty, ItemName(id), Auction.Money(unit), Auction.Money(m.net), Auction.CutPercent(),
            Auction.Money(m.deposit), hours, Auction.Money(m.vendor), m.worth and L.POST_GOOD or L.POST_BAD),
            function()
                if not loc then Say(string.format(L.TRADE_API_MISSING, "ItemLocation")) return end
                local valid = "?"
                if loc and loc.IsValid then local okv, v = pcall(loc.IsValid, loc); valid = tostring(okv and v) end
                Auction.Log("--- Einstellen ---")
                Auction.Log(string.format("Item %s, Menge %d, Dauer %d, Stueckpreis %d, Massenware %s", tostring(id), qty, duration, unit, tostring(res.commodity)))
                do
                    local fn = (G.C_Item and G.C_Item.GetItemInfo) or G.GetItemInfo
                    local oki, iname, _, iq, _, _, _, _, istack, _, _, isell, _, _, ibind = pcall(fn, id)
                    Auction.Log(string.format("Itemdaten: %s, Qualitaet %s, max. Stapel %s, Verkaufspreis %s, Bindungsart %s", tostring(iname), tostring(iq), tostring(istack), tostring(isell), tostring(ibind)))
                    local okb, binfo = pcall(G.C_Container.GetContainerItemInfo, bag.bag, bag.slot)
                    Auction.Log("Taschenplatz: " .. (okb and One(binfo) or "?"))
                    Auction.Log(string.format("Geld %s, eigene Auktionen %s, Dauer-Auswahl %s", tostring(G.GetMoney and G.GetMoney()), tostring(ah.GetNumOwnedAuctions and select(2, pcall(ah.GetNumOwnedAuctions))), tostring(Auction.db and Auction.db.settings and Auction.db.settings.postDuration)))
                    Auction.Log("Beste Angebote: " .. (res.listings[1] and (One(res.listings[1])) or "keine") .. " | " .. (res.listings[2] and (One(res.listings[2])) or "-"))
                    Auction.Log("Einzelauktion: Menge im Angebot ist Teil von " .. tostring(bag.count) .. " in den Taschen")
                end
                for _, line in ipairs(Auction.ProbeText and Auction.ProbeText() or {}) do Auction.Log(line) end
                if loc then
                    local c = G.C_Item
                    local okg, gid = pcall(function() return c.GetItemID(loc) end)
                    local okc, cnt = pcall(function() return c.GetStackCount(loc) end)
                    local okl, locked = pcall(function() return c.IsLocked(loc) end)
                    Auction.Log(string.format("Ort: Item-ID %s, Stapel %s, gesperrt %s", tostring(okg and gid), tostring(okc and cnt), tostring(okl and locked)))
                    if ah.GetItemCommodityStatus then
                        local oks, st = pcall(ah.GetItemCommodityStatus, loc)
                        Auction.Log("GetItemCommodityStatus: " .. tostring(oks and st))
                    end
                else
                    Auction.Log("Ort fehlt (ItemLocation nicht verfuegbar)")
                end
                local info = string.format("%s, Tasche %d/%d, gueltig %s, Dauer %d, Menge %d, Stueckpreis %d", res.commodity and "Massenware" or "Einzelitem",
                    bag.bag, bag.slot, valid, duration, qty, unit)
                Auction.Track({ AUCTION_HOUSE_AUCTION_CREATED = true }, string.format(L.POST_DONE, qty, ItemName(id)), L.POST_NO_ANSWER, info)
                local ok, e2
                local r1, r2
                if res.commodity then ok, e2, r1, r2 = pcall(ah.PostCommodity, loc, duration, qty, unit)
                else ok, e2, r1, r2 = pcall(ah.PostItem, loc, duration, qty, nil, unit * qty) end
                Auction.Log(string.format("Aufruf zurueck: ok=%s, Rueckgabe=%s, %s, %s", tostring(ok), tostring(e2), tostring(r1), tostring(r2)))
                if not ok then Say(string.format(L.AUC_SCAN_FAILED, tostring(e2))) end
            end)
    end)
end

------------------------------------------------------------------------
-- Eigene Auktionen
------------------------------------------------------------------------

function Auction.QueryOwned()
    local ah = AH()
    if ah and ah.QueryOwnedAuctions and Auction.IsOpen() then pcall(ah.QueryOwnedAuctions, {}) end
end

-- { auctionID, id, qty, price, sold, seconds, outbid }
function Auction.OwnedList()
    local ah = AH()
    local out = {}
    if not (ah and ah.GetNumOwnedAuctions and ah.GetOwnedAuctionInfo) then return out end
    local okN, n = pcall(ah.GetNumOwnedAuctions)
    n = okN and Num(n) or 0
    for i = 1, math.min(n, 200) do
        local ok, info = pcall(ah.GetOwnedAuctionInfo, i)
        if ok and type(info) == "table" then
            local id = type(info.itemKey) == "table" and Num(info.itemKey.itemID) or nil
            local price = Num(info.buyoutAmount) or 0
            local l = id and Auction.AHMin(id)
            local e = { auctionID = info.auctionID, id = id, qty = Num(info.quantity) or 1, price = price,
                sold = (Num(info.status) == 1), seconds = Num(info.timeLeftSeconds), timeLeft = Num(info.timeLeft) }
            e.undercut = (not e.sold) and l and price > 0 and price > l or false
            out[#out + 1] = e
        end
    end
    return out
end

function Auction.CancelOwned(e)
    local L = FW.L
    if not Auction.TradeReady() then return end
    Auction.Confirm(string.format(L.MINE_CANCEL_Q, e.qty, ItemName(e.id)), function()
        local ah = AH()
        Auction.Track({ AUCTION_CANCELED = true }, L.MINE_CANCELED, L.TRADE_NO_ANSWER, "Auktion " .. tostring(e.auctionID))
        local ok, err = pcall(ah.CancelAuction, e.auctionID)
        if not ok then Say(string.format(L.AUC_SCAN_FAILED, tostring(err))) end
    end)
end
