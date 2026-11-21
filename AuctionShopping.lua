-- Freewood-Auction: Einkaufslisten (seit 0.13.0)
--
-- Inhalt
--   1. Daten: Listen fuer den ganzen Account (Auction.db.shop). Eintrag: Suchbegriff, genauer Name, Hoechstpreis,
--      Stufe von/bis, Mindestqualitaet.
--   2. Treffer aus den Scan-Daten (ohne offenes Auktionshaus; nach jedem Scan fuer die Meldung)
--   3. Live-Suche im offenen Auktionshaus: Eintraege nacheinander (C_AuctionHouse.SendBrowseQuery), mit Pause zwischen
--      den Anfragen und Zeitlimit je Anfrage.
--   4. Meldung nach dem Scan: Eintraege mit Hoechstpreis, die darunter angeboten werden.

local ADDON, NS = ...

local FW = _G.Freewood
local Auction = NS.Auction
if not FW or not Auction then
    return
end

local G = _G
local Shop = {}
Auction.Shop = Shop

Shop.QUERY_GAP = 0.6      -- Sekunden zwischen zwei Anfragen (das Auktionshaus bremst zu schnelle Anfragen)
Shop.QUERY_TIMEOUT = 6    -- Sekunden je Anfrage
Shop.MAX_RESULTS = 20     -- Treffer je Eintrag

local function L() return FW.L end
local function Now() return G.GetTime and G.GetTime() or 0 end
local function Lower(s)
    s = string.lower(tostring(s or ""))
    return (s:gsub("Ä", "ä"):gsub("Ö", "ö"):gsub("Ü", "ü"))
end
Shop.Lower = Lower

------------------------------------------------------------------------
-- 1. Daten
------------------------------------------------------------------------

function Shop.DB()
    local db = Auction.db
    db.shop = db.shop or {}
    local s = db.shop
    s.lists = s.lists or {}
    return s
end

function Shop.Lists() return Shop.DB().lists end

function Shop.Find(name)
    for i, l in ipairs(Shop.Lists()) do if l.name == name then return l, i end end
    return nil
end

function Shop.Selected()
    local s = Shop.DB()
    local l = s.selected and Shop.Find(s.selected)
    if not l and s.lists[1] then l = s.lists[1] s.selected = l.name end
    return l
end

function Shop.Select(name)
    if Shop.Find(name) then Shop.DB().selected = name FW:Fire("AUCTION_SHOP_CHANGED") return true end
    return false
end

local function Changed() FW:Fire("AUCTION_SHOP_CHANGED") end

-- Rueckgabe: Liste oder nil, Grund ("empty" | "exists")
function Shop.NewList(name)
    name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return nil, "empty" end
    if Shop.Find(name) then return nil, "exists" end
    local l = { name = name, items = {} }
    table.insert(Shop.Lists(), l)
    Shop.DB().selected = name
    Changed()
    return l
end

function Shop.RenameList(old, new)
    local l = Shop.Find(old)
    new = tostring(new or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if not l or new == "" then return false, "empty" end
    if new ~= old and Shop.Find(new) then return false, "exists" end
    l.name = new
    if Shop.DB().selected == old then Shop.DB().selected = new end
    Changed()
    return true
end

function Shop.DeleteList(name)
    local _, i = Shop.Find(name)
    if not i then return false end
    table.remove(Shop.Lists(), i)
    if Shop.DB().selected == name then Shop.DB().selected = nil end
    Changed()
    return true
end

-- Suchbegriff aus Text oder Item-Link ("|Hitem:123|h[Name]|h" -> Name, genau)
function Shop.TermFromText(text)
    text = tostring(text or "")
    local linkName = text:match("|h%[(.-)%]|h")
    if linkName then return linkName, true, tonumber(text:match("item:(%d+)")) end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    return text, false, nil
end

-- e = { term, exact, maxPrice (Kupfer), minLevel, maxLevel, minQuality, itemID }
function Shop.AddItem(listName, e)
    local l = listName and Shop.Find(listName) or Shop.Selected()
    if not l then l = Shop.NewList(L().SHOP_DEFAULT_LIST or "Einkaufsliste") end
    if not (e and type(e.term) == "string" and e.term ~= "") then return false, "empty" end
    for _, x in ipairs(l.items) do
        if Lower(x.term) == Lower(e.term) and (x.exact and true or false) == (e.exact and true or false) then return false, "exists" end
    end
    l.items[#l.items + 1] = e
    Changed()
    return true, l
end

-- Item (ID) auf die gewaehlte Liste, genauer Name (Knopf in Maerkte, Fuer mich, Schnaeppchen)
function Shop.AddItemID(id)
    local name = Auction.SearchName and Auction.SearchName(id) or (Auction.ItemName and Auction.ItemName(id))
    if not name then FW:Print(L().SHOW_NO_NAME) return false end
    local ok, res = Shop.AddItem(nil, { term = name, exact = true, itemID = id })
    if ok then
        FW:Print(string.format(L().SHOP_ADDED, name, res.name))
    elseif res == "exists" then
        FW:Print(string.format(L().SHOP_EXISTS, name))
    end
    return ok
end

function Shop.RemoveItem(listName, index)
    local l = Shop.Find(listName)
    if not (l and l.items[index]) then return false end
    table.remove(l.items, index)
    Changed()
    return true
end

function Shop.UpdateItem(listName, index, fields)
    local l = Shop.Find(listName)
    local e = l and l.items[index]
    if not e then return false end
    for k, v in pairs(fields) do
        if v == false and k ~= "exact" then e[k] = nil else e[k] = v end
    end
    Changed()
    return true
end

-- Preis aus Text: "1g 50s 20c", "1g50s", "75s", "3c"; eine Zahl ohne Einheit gilt als Gold, "1,5" = 1g 50s.
-- Rueckgabe Kupfer oder nil (leer/ungueltig)
function Shop.ParseMoney(text)
    text = Lower(text):gsub("%s+", "")
    if text == "" then return nil end
    local plain = text:gsub(",", ".")
    if plain:match("^%d+%.?%d*$") then return math.floor(tonumber(plain) * 10000 + 0.5) end
    local total, any = 0, false
    for num, unit in text:gmatch("(%d+)([gsck])") do
        any = true
        if unit == "g" then total = total + tonumber(num) * 10000
        elseif unit == "s" then total = total + tonumber(num) * 100
        else total = total + tonumber(num) end
    end
    if not any then return nil end
    return total
end

-- Kupfer als kurzer Text fuer Eingabefelder ("1g 50s")
function Shop.MoneyText(c)
    if not c then return "" end
    local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = g .. "g" end
    if s > 0 then parts[#parts + 1] = s .. "s" end
    if k > 0 or #parts == 0 then parts[#parts + 1] = k .. "c" end
    return table.concat(parts, " ")
end

------------------------------------------------------------------------
-- Pruefung eines Treffers gegen einen Eintrag
------------------------------------------------------------------------

local function ItemInfo(id)
    local fn = (G.C_Item and G.C_Item.GetItemInfo) or G.GetItemInfo
    if not fn then return nil end
    local ok, name, _, q, _, minLevel = pcall(fn, id)
    if ok and type(name) == "string" then return name, q, minLevel end
    return nil
end

-- Name passt? (genau: ganzer Name ohne Gross-/Kleinschreibung; sonst Teiltext)
function Shop.NameMatches(e, name)
    if type(name) ~= "string" then return false end
    local a, b = Lower(name), Lower(e.term)
    if e.exact then return a == b end
    return a:find(b, 1, true) ~= nil
end

-- Qualitaet und benoetigte Stufe; unbekannte Werte lassen den Treffer durch
function Shop.FiltersPass(e, id)
    local _, q, minLevel = ItemInfo(id)
    q = q or (Auction.ItemQuality and Auction.ItemQuality(id))
    if e.minQuality and q and q < e.minQuality then return false end
    if minLevel then
        if e.minLevel and minLevel < e.minLevel then return false end
        if e.maxLevel and minLevel > e.maxLevel then return false end
    end
    return true
end

-- Scan-Durchschnitt ueber alle gespeicherten Tage
function Shop.ScanAverage(id)
    local hist = Auction.History and Auction.History(id) or {}
    local sum, n = 0, 0
    for _, h in ipairs(hist) do
        if h.avg and h.avg > 0 then sum, n = sum + h.avg, n + 1 end
    end
    if n == 0 then return nil end
    return math.floor(sum / n + 0.5)
end

------------------------------------------------------------------------
-- 2. Treffer aus den Scan-Daten
------------------------------------------------------------------------

-- Rueckgabe: { { id, name, price, qty, avg, under, entry, live = false } } sortiert nach Preis
function Shop.ScanMatches(e)
    local out = {}
    local r = Auction.Realm()
    for id in pairs(r.items or {}) do
        local name = r.names and r.names[id] or (Auction.ItemName and Auction.ItemName(id))
        local base = Auction.SearchName and Auction.SearchName(id) or name
        if (Shop.NameMatches(e, name) or Shop.NameMatches(e, base)) and Shop.FiltersPass(e, id) then
            if not (Auction.InLastScan and Auction.InLastScan(id) == false) then
                local l = Auction.Latest(id)
                if l and l.min and l.min > 0 then
                    out[#out + 1] = { id = id, name = name or base, price = l.min, qty = l.qty or 0, avg = Shop.ScanAverage(id),
                        under = e.maxPrice ~= nil and l.min <= e.maxPrice, entry = e, live = false }
                end
            end
        end
    end
    table.sort(out, function(a, b) if a.price ~= b.price then return a.price < b.price end return a.id < b.id end)
    for i = #out, Shop.MAX_RESULTS + 1, -1 do out[i] = nil end
    return out
end

function Shop.ScanListMatches(list)
    local all = {}
    for _, e in ipairs(list and list.items or {}) do
        for _, m in ipairs(Shop.ScanMatches(e)) do all[#all + 1] = m end
    end
    return all
end

------------------------------------------------------------------------
-- 3. Live-Suche im offenen Auktionshaus
------------------------------------------------------------------------

Shop.queue = nil      -- { list, index, results, onDone, onStep, waiting, sentAt, nextAt }

local function AH() return G.C_AuctionHouse end

function Shop.CanSearchLive()
    local ah = AH()
    return Auction.IsOpen and Auction.IsOpen() and ah and ah.SendBrowseQuery and ah.GetBrowseResults and true or false
end

local function Ready()
    local ah = AH()
    if ah and ah.IsThrottledMessageSystemReady then
        local ok, r = pcall(ah.IsThrottledMessageSystemReady)
        if ok and r == false then return false end
    end
    return true
end

local function SendQuery(e)
    local ah = AH()
    local sorts = {}
    local enum = G.Enum and G.Enum.AuctionHouseSortOrder
    if enum and enum.Price then sorts = { { sortOrder = enum.Price, reverseSort = false } } end
    local q = { searchString = e.term, sorts = sorts, filters = {} }
    if e.minLevel then q.minLevel = e.minLevel end
    if e.maxLevel then q.maxLevel = e.maxLevel end
    return pcall(ah.SendBrowseQuery, q)
end

-- Browse-Ergebnisse eines Eintrags lesen
function Shop.ReadBrowse(e)
    local ah = AH()
    local ok, list = pcall(ah.GetBrowseResults)
    local out = {}
    if not ok or type(list) ~= "table" then return out end
    for _, b in ipairs(list) do
        local id = b.itemKey and b.itemKey.itemID
        if id then
            local name = Auction.SearchName and Auction.SearchName(id)
            if (not name or Shop.NameMatches(e, name)) and Shop.FiltersPass(e, id) then
                local price = tonumber(b.minPrice)
                if price and price > 0 then
                    out[#out + 1] = { id = id, name = name or (Auction.ItemName and Auction.ItemName(id)) or ("#" .. id),
                        price = price, qty = tonumber(b.totalQuantity) or 0, avg = Shop.ScanAverage(id),
                        under = e.maxPrice ~= nil and price <= e.maxPrice, entry = e, live = true }
                end
            end
        end
    end
    table.sort(out, function(a, b) if a.price ~= b.price then return a.price < b.price end return a.id < b.id end)
    for i = #out, Shop.MAX_RESULTS + 1, -1 do out[i] = nil end
    return out
end

local function Finish(q, aborted)
    Shop.queue = nil
    if q.onDone then pcall(q.onDone, q.results, aborted) end
    FW:Fire("AUCTION_SHOP_RESULTS", q.results, aborted)
end

local function SendNext(q)
    local e = q.list.items[q.index]
    if not e then Finish(q, false) return end
    if not Ready() then q.nextAt = Now() + 0.3 return end
    local ok = SendQuery(e)
    if not ok then
        q.index = q.index + 1
        q.nextAt = Now() + Shop.QUERY_GAP
        return
    end
    q.waiting, q.sentAt = true, Now()
    if q.onStep then pcall(q.onStep, q.index, #q.list.items) end
end

-- Ganze Liste live durchsuchen. Rueckgabe true oder false, Grund
function Shop.SearchLive(list, onDone, onStep)
    if Shop.queue then return false, "busy" end
    if not list or #list.items == 0 then return false, "empty" end
    if not Shop.CanSearchLive() then return false, "closed" end
    local q = { list = list, index = 1, results = {}, onDone = onDone, onStep = onStep, nextAt = 0 }
    Shop.queue = q
    SendNext(q)
    return true
end

function Shop.Cancel()
    if Shop.queue then Finish(Shop.queue, true) end
end

-- Ergebnis kam an
function Shop.OnBrowseResults()
    local q = Shop.queue
    if not (q and q.waiting) then return end
    q.waiting = false
    local e = q.list.items[q.index]
    for _, m in ipairs(Shop.ReadBrowse(e)) do q.results[#q.results + 1] = m end
    q.index = q.index + 1
    q.nextAt = Now() + Shop.QUERY_GAP
    FW:Fire("AUCTION_SHOP_RESULTS", q.results, nil)
end

-- Takt: naechste Anfrage, Zeitlimit
function Shop.Tick()
    local q = Shop.queue
    if not q then return end
    if not Shop.CanSearchLive() then Finish(q, true) return end
    local t = Now()
    if q.waiting then
        if t - (q.sentAt or t) > Shop.QUERY_TIMEOUT then
            q.waiting = false
            q.index = q.index + 1
            q.nextAt = t + Shop.QUERY_GAP
        end
        return
    end
    if t >= (q.nextAt or 0) then SendNext(q) end
end

local ticker = G.CreateFrame and G.CreateFrame("Frame")
if ticker then
    local acc = 0
    ticker:SetScript("OnUpdate", function(_, el)
        if not Shop.queue then return end
        acc = acc + (el or 0)
        if acc >= 0.1 then acc = 0 pcall(Shop.Tick) end
    end)
end
FW:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function() pcall(Shop.OnBrowseResults) end)
FW:RegisterEvent("AUCTION_HOUSE_CLOSED", function() if Shop.queue then Finish(Shop.queue, true) end end)

------------------------------------------------------------------------
-- 4. Meldung nach dem Scan
------------------------------------------------------------------------

Shop.hits = {}   -- { { id, name, price, max, list } } aus dem letzten Scan

-- Rueckgabe: Liste der Treffer unter dem Hoechstpreis (je Item nur einmal, guenstigster)
function Shop.CheckScan()
    local hits, seen = {}, {}
    for _, l in ipairs(Shop.Lists()) do
        for _, e in ipairs(l.items) do
            if e.maxPrice then
                for _, m in ipairs(Shop.ScanMatches(e)) do
                    if m.under and not seen[m.id] then
                        seen[m.id] = true
                        hits[#hits + 1] = { id = m.id, name = m.name, price = m.price, max = e.maxPrice, list = l.name }
                    end
                end
            end
        end
    end
    table.sort(hits, function(a, b) return a.price < b.price end)
    Shop.hits = hits
    return hits
end

function Shop.ReportScan()
    local hits = Shop.CheckScan()
    if #hits > 0 then
        local parts = {}
        for i = 1, math.min(5, #hits) do
            local h = hits[i]
            parts[#parts + 1] = string.format("%s %s", tostring(h.name), Auction.Money(h.price))
        end
        local more = #hits > 5 and string.format(L().SHOP_HITS_MORE, #hits - 5) or ""
        FW:Print(string.format(L().SHOP_HITS, #hits, table.concat(parts, ", ")) .. more)
    end
    FW:Fire("AUCTION_SHOP_HITS", hits)
    return hits
end

-- nach einem fertigen Scan (Auction.Announce feuert AUCTION_DATA_CHANGED, auch bei anderen Aenderungen: nur wenn
-- sich der Zeitpunkt des letzten Scans geaendert hat)
local lastReported
FW:On("AUCTION_DATA_CHANGED", function()
    local ok, r = pcall(Auction.Realm)
    local last = ok and r and r.last
    if last and last ~= lastReported then
        local first = lastReported == nil
        lastReported = last
        if first then pcall(Shop.CheckScan) else pcall(Shop.ReportScan) end
    end
end)
