-- Freewood-Auction: Handwerksgewinn. Rechnet fuer ein Rezept, ob sich das Herstellen lohnt.
--
-- Zwei Wege, immer in Kupfer:
--   Selbst gefarmt: Material, das es nicht beim Haendler gibt, kostet nichts (Farmzeit ist kostenlos);
--                   Haendlermaterial (Faden, Farbstoff ...) kostet den Haendlerpreis.
--   Alles im AH:    Farmmaterial kostet den niedrigsten AH-Preis, Haendlermaterial den niedrigeren von Haendler und AH.
-- Erloes: das fertige Item im AH (niedrigster Preis nach Abzug der AH-Gebuehr) oder beim Haendler, je nachdem was mehr bringt.
-- Zusaetzlich: Was brachte das Rohmaterial im AH (nach Gebuehr)? Daraus "mehr als Rohverkauf".
--
-- Quellen: Auction.Latest (AH-Scan), Haendler-Einkaufspreise aus dem Codex (Codex.V().units), Haendler-Verkaufspreis aus dem
-- Item, Rezepte aus C_TradeSkillUI.GetRecipeSchematic. Eigene Haendlerpreise: /fwcraft preis <Item-Link> <Kupfer>.
-- UNGEPRUEFT im Spiel.

local ADDON, NS = ...

local FW = _G.Freewood
local Auction = NS and NS.Auction
if not FW or not Auction then
    return
end

local G = _G

local function Secret(v)
    return FW.Util and FW.Util.IsSecret and FW.Util.IsSecret(v) or false
end

local function DB()
    G.FreewoodAuctionDB = G.FreewoodAuctionDB or {}
    local db = G.FreewoodAuctionDB
    db.vendorPrices = db.vendorPrices or {}
    return db
end

------------------------------------------------------------------------
-- Einstellungen
------------------------------------------------------------------------

-- AH-Gebuehr in Prozent (Fraktions-AH 5, neutrales AH 15)
function Auction.CutPercent()
    local s = Auction.db and Auction.db.settings
    local c = s and tonumber(s.cut)
    if c == nil then c = 5 end
    return math.max(0, math.min(50, c))
end

function Auction.SetCutPercent(v)
    v = tonumber(v)
    if not v or v < 0 or v > 50 then return false end
    if Auction.db and Auction.db.settings then Auction.db.settings.cut = v end
    FW:Fire("AUCTION_DATA_CHANGED")
    return true
end

------------------------------------------------------------------------
-- Preise
------------------------------------------------------------------------

local buyCache, buyStamp
local function BuildBuyPrices()
    local lowest = {}
    local c = FW.Codex
    local ok, v = pcall(function() return c and c.V and c.V() end)
    if ok and type(v) == "table" and type(v.units) == "table" then
        for _, u in pairs(v.units) do
            for id, w in pairs(u.wa or {}) do
                for price in pairs(type(w) == "table" and w.pr or {}) do
                    if type(price) == "number" and price > 0 and (not lowest[id] or price < lowest[id]) then lowest[id] = price end
                end
            end
        end
    end
    return lowest
end

-- niedrigster beobachteter Haendler-Einkaufspreis (Kupfer) oder nil; eigene Eintraege gehen vor
function Auction.VendorBuy(id)
    id = tonumber(id)
    if not id then return nil end
    local own = DB().vendorPrices[id]
    if own then return own end
    local now = G.GetTime and G.GetTime() or 0
    if not buyCache or not buyStamp or now - buyStamp > 120 then
        buyCache, buyStamp = BuildBuyPrices(), now
    end
    return buyCache[id]
end

function Auction.VendorSell(id)
    id = tonumber(id)
    if not id then return nil end
    local fn = (G.C_Item and G.C_Item.GetItemInfo) or G.GetItemInfo
    if not fn then return nil end
    local ok, _, _, _, _, _, _, _, _, _, _, sell = pcall(fn, id)
    if ok and type(sell) == "number" and not Secret(sell) then return sell end
    return nil
end

-- niedrigster AH-Preis (Kupfer je Stueck), Alter in Tagen, Menge
function Auction.AHMin(id)
    local l = Auction.Latest(id)
    if not l or not l.min or l.min <= 0 then return nil end
    return l.min, math.max(0, Auction.Today() - l.day), l.qty or 0
end

------------------------------------------------------------------------
-- Rechnung
------------------------------------------------------------------------

-- mats: { { i = Item, n = Anzahl } }. Rueckgabe siehe unten (alle Betraege Kupfer, nil = unbekannt)
function Auction.CraftCalc(outputId, outCount, mats)
    local cut = Auction.CutPercent() / 100
    outCount = (tonumber(outCount) and outCount > 0) and outCount or 1
    local r = { lines = {}, outCount = outCount, cut = cut, costFarm = 0, costAH = 0, rawNet = 0 }
    local oldest, thin = 0, false
    for _, m in ipairs(mats or {}) do
        local id, n = tonumber(m.i), tonumber(m.n) or 1
        if id then
            local vb = Auction.VendorBuy(id)
            local ah, age, qty = Auction.AHMin(id)
            local line = { i = id, n = n, vendorBuy = vb, ah = ah }
            if ah then
                oldest = math.max(oldest, age or 0)
                if (qty or 0) < 3 then thin = true end
            end
            if vb then
                line.src = "vendor"
                line.farmUnit = vb
                line.ahUnit = ah and math.min(vb, ah) or vb
            else
                line.src = ah and "farm" or "none"
                line.farmUnit = 0                 -- Farmzeit ist kostenlos
                line.ahUnit = ah                  -- nil = unbekannt
                if ah then r.rawNet = r.rawNet + math.floor(ah * (1 - cut) + 0.5) * n end
            end
            if line.src == "vendor" then
                r.vendorCost = (r.vendorCost or 0) + vb * n
                r.vendorKinds = (r.vendorKinds or 0) + 1
            end
            r.costFarm = r.costFarm + line.farmUnit * n
            if line.ahUnit then r.costAH = r.costAH + line.ahUnit * n else r.unknownAH = true end
            if line.src == "none" then r.unknownMats = true end
            r.lines[#r.lines + 1] = line
        end
    end
    -- Erloes
    if outputId then
        local ah, age, qty = Auction.AHMin(outputId)
        if ah then
            r.outAH = math.floor(ah * (1 - cut) + 0.5) * outCount
            r.outAHGross = ah * outCount
            oldest = math.max(oldest, age or 0)
            if (qty or 0) < 3 then thin = true end
        end
        local vs = Auction.VendorSell(outputId)
        if vs and vs > 0 then r.outVendor = vs * outCount end
        if r.outAH or r.outVendor then
            if (r.outAH or 0) >= (r.outVendor or 0) then r.bestSell, r.bestWay = r.outAH, "ah"
            else r.bestSell, r.bestWay = r.outVendor, "vendor" end
        end
    end
    r.age, r.thin = oldest, thin
    if r.bestSell then
        r.profitFarm = r.bestSell - r.costFarm
        if not r.unknownAH then r.profitAH = r.bestSell - r.costAH end
        if r.rawNet > 0 then r.moreThanRaw = r.bestSell - r.rawNet - (r.costFarm) end
    end
    return r
end

-- Schwierigkeit eines Rezepts: 4 orange, 3 gelb, 2 gruen, 1 grau, nil unbekannt.
-- Die Feldnamen (relativeDifficulty / difficulty) und die Zahlenreihenfolge sind im Forever-Client UNGEPRUEFT: /fwcraft probe.
local NAMED = { optimal = 4, orange = 4, medium = 3, yellow = 3, easy = 2, green = 2, trivial = 1, gray = 1, grey = 1 }
function Auction.NormalizeDifficulty(v)
    if type(v) == "string" then return NAMED[string.lower(v)] end
    if type(v) ~= "number" or Secret(v) then return nil end
    local e = G.Enum and G.Enum.TradeskillRelativeDifficulty
    if type(e) == "table" and e.Optimal ~= nil then
        if v == e.Optimal then return 4 elseif v == e.Medium then return 3 elseif v == e.Easy then return 2 elseif v == e.Trivial then return 1 end
        return nil
    end
    -- Retail-Reihenfolge: 0 optimal, 1 medium, 2 easy, 3 trivial
    if v >= 0 and v <= 3 then return 4 - v end
    return nil
end

-- Aus Gilden-Rezeptinfo: info = { it, m = { { i, n } } }
function Auction.CraftFromInfo(info)
    if not info then return nil end
    return Auction.CraftCalc(info.it, 1, info.m)
end

------------------------------------------------------------------------
-- Rezepte des offenen Berufs
------------------------------------------------------------------------

local function SchematicOf(rid)
    local ts = G.C_TradeSkillUI
    if not (ts and ts.GetRecipeSchematic) then return nil end
    local ok, s = pcall(ts.GetRecipeSchematic, rid, false)
    if not ok or type(s) ~= "table" then return nil end
    local mats = {}
    for _, slot in ipairs(s.reagentSlotSchematics or {}) do
        local rg = type(slot) == "table" and type(slot.reagents) == "table" and slot.reagents[1] or nil
        local q = type(slot) == "table" and tonumber(slot.quantityRequired) or nil
        if rg and tonumber(rg.itemID) and q and q > 0 and slot.required ~= false then
            mats[#mats + 1] = { i = tonumber(rg.itemID), n = q }
        end
    end
    local out = (type(s.outputItemID) == "number" and not Secret(s.outputItemID)) and s.outputItemID or nil
    local qmin, qmax = tonumber(s.quantityMin), tonumber(s.quantityMax)
    local count = (qmin and qmax) and (qmin + qmax) / 2 or qmin or 1
    return out, count, mats
end

-- Liste { rid, name, out, mats, calc } fuer alle bekannten Rezepte des offenen Berufs
function Auction.CraftRecipes()
    local ts = G.C_TradeSkillUI
    local list = {}
    if not (ts and ts.GetAllRecipeIDs and ts.GetRecipeInfo) then return list, "api" end
    local ok, ids = pcall(ts.GetAllRecipeIDs)
    if not ok or type(ids) ~= "table" then return list, "api" end
    for _, rid in ipairs(ids) do
        local okI, info = pcall(ts.GetRecipeInfo, rid)
        if okI and type(info) == "table" and info.learned ~= false and not Secret(info.name) then
            local out, count, mats = SchematicOf(rid)
            if mats and (#mats > 0 or out) then
                list[#list + 1] = {
                    rid = rid, name = info.name or ("#" .. rid), out = out, mats = mats,
                    diff = Auction.NormalizeDifficulty(info.relativeDifficulty ~= nil and info.relativeDifficulty or info.difficulty),
                    calc = Auction.CraftCalc(out, count, mats),
                }
            end
        end
    end
    return list
end

function Auction.SignedMoney(c)
    if c == nil then return "|cff9a978c?|r" end
    if c > 0 then return "|cff66dd66+" .. Auction.Money(c) .. "|r" end
    if c < 0 then return "|cffee6655-" .. Auction.Money(-c) .. "|r" end
    return "|cffbbbbbb" .. Auction.Money(0) .. "|r"
end

------------------------------------------------------------------------
-- Eigene Haendlerpreise und Pruefung des AH-Zugriffs
------------------------------------------------------------------------

function Auction.SetVendorPrice(id, copper)
    id = tonumber(id)
    if not id then return false end
    copper = tonumber(copper)
    DB().vendorPrices[id] = (copper and copper > 0) and copper or nil
    buyCache = nil
    FW:Fire("AUCTION_DATA_CHANGED")
    return true
end

-- Welche Funktionen des Auktionshauses gibt es? (Es wird nichts gekauft oder eingestellt.)
function Auction.ProbeText()
    local ah = G.C_AuctionHouse
    local lines = { "Auktionshaus-Funktionen (nur Vorhandensein):" }
    if type(ah) ~= "table" then
        lines[#lines + 1] = "C_AuctionHouse fehlt."
        return lines
    end
    local names = { "ReplicateItems", "GetReplicateItemInfo", "SendBrowseQuery", "SendSearchQuery", "SearchForItem",
        "GetNumItemSearchResults", "GetItemSearchResultInfo", "GetNumCommoditySearchResults", "GetCommoditySearchResultInfo",
        "PlaceBid", "BuyoutAuction", "StartCommoditiesPurchase", "ConfirmCommoditiesPurchase", "PostItem", "PostCommodity",
        "GetItemCommodityStatus", "GetOwnedAuctions", "QueryOwnedAuctions", "CancelAuction", "GetCancelCost", "GetDepositAmount", "CalculateItemDeposit" }
    local have, miss = {}, {}
    for _, n in ipairs(names) do
        if type(ah[n]) == "function" then have[#have + 1] = n else miss[#miss + 1] = n end
    end
    lines[#lines + 1] = "Vorhanden: " .. (#have > 0 and table.concat(have, ", ") or "-")
    lines[#lines + 1] = "Fehlt: " .. (#miss > 0 and table.concat(miss, ", ") or "-")
    lines[#lines + 1] = "AH-Fenster offen: " .. tostring(Auction.IsOpen())
    return lines
end

-- Felder eines Rezepts (fuer die Schwierigkeits-Zuordnung)
function Auction.ProbeRecipe()
    local ts = G.C_TradeSkillUI
    local lines = {}
    if not (ts and ts.GetAllRecipeIDs and ts.GetRecipeInfo) then return { "Berufe-API fehlt." } end
    local ok, ids = pcall(ts.GetAllRecipeIDs)
    if not ok or type(ids) ~= "table" or #ids == 0 then return { "Keine Rezepte (Beruf oeffnen)." } end
    local e = G.Enum and G.Enum.TradeskillRelativeDifficulty
    if e then
        lines[#lines + 1] = string.format("Enum: Optimal=%s Medium=%s Easy=%s Trivial=%s", tostring(e.Optimal), tostring(e.Medium), tostring(e.Easy), tostring(e.Trivial))
    else
        lines[#lines + 1] = "Enum.TradeskillRelativeDifficulty fehlt (Retail-Reihenfolge angenommen)."
    end
    for n = 1, math.min(6, #ids) do
        local okI, info = pcall(ts.GetRecipeInfo, ids[n])
        if okI and type(info) == "table" then
            local bits = {}
            for k, v in pairs(info) do
                if type(v) ~= "table" and type(v) ~= "function" and not Secret(v) then bits[#bits + 1] = k .. "=" .. tostring(v) end
            end
            table.sort(bits)
            lines[#lines + 1] = string.format("#%s: %s -> Stufe %s", tostring(ids[n]), table.concat(bits, " "),
                tostring(Auction.NormalizeDifficulty(info.relativeDifficulty ~= nil and info.relativeDifficulty or info.difficulty)))
        end
    end
    return lines
end

-- /fwauction probe | cut <Prozent> ; sonst wie bisher
local oldSlash = G.SlashCmdList and G.SlashCmdList["FREEWOODAUCTION"]
G.SlashCmdList = G.SlashCmdList or {}
G.SlashCmdList["FREEWOODAUCTION"] = function(msg)
    msg = string.lower(tostring(msg or ""))
    local arg = string.match(msg, "^cut%s+(%d+%.?%d*)")
    if msg == "log" or msg == "log clear" then
        local db = G.FreewoodAuctionDB
        if msg == "log clear" then
            if db then db.log = {} end
            FW:Print("AH-Protokoll geleert.")
        else
            local n = db and db.log and #db.log or 0
            FW:Print(string.format("AH-Protokoll: %d Zeilen (steht nach /reload in SavedVariables, letzte 12):", n))
            for i = math.max(1, n - 11), n do FW:Print(db.log[i]) end
        end
    elseif string.match(msg, "^round%s+%d+$") then
        local n = tonumber(string.match(msg, "%d+"))
        if Auction.db and Auction.db.settings then Auction.db.settings.postRound = n end
        FW:Print(n > 1 and string.format("Einstell-Preis wird auf %d Kupfer abgerundet (Test).", n) or "Einstell-Preis wird nicht gerundet.")
    elseif msg == "frames" then
        if Auction.DumpFrames and Auction.DumpFrames() then FW:Print("Fenster-Aufbau steht im Protokoll (nach /reload in SavedVariables).") else FW:Print("Auktionshaus-Fenster nicht gefunden.") end
    elseif msg == "probe" then
        for _, l in ipairs(Auction.ProbeText()) do FW:Print(l) end
    elseif arg then
        if Auction.SetCutPercent(arg) then FW:Print(string.format("AH-Gebuehr: %s %%", arg)) else FW:Print("AH-Gebuehr: Wert von 0 bis 50 angeben.") end
    elseif oldSlash then
        oldSlash(msg)
    end
end

-- /fwcraft preis <Item-Link oder ID> <Kupfer>
FW.craftSlashHandler = function(msg)
    msg = tostring(msg or "")
    local id, copper = string.match(msg, "[Pp]reis.-item:(%d+).-%s+(%d+)%s*$")
    if not id then id, copper = string.match(msg, "[Pp]reis%s+(%d+)%s+(%d+)%s*$") end
    if id then
        Auction.SetVendorPrice(id, copper)
        FW:Print(string.format("Haendlerpreis fuer Item %s: %s", id, Auction.Money(tonumber(copper))))
        return true
    end
    return false
end
