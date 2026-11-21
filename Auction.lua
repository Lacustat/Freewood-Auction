-- Freewood-Auction: Auktionshaus scannen und Preise mit kurzem Verlauf merken.
--
-- Daten (eigene Datei FreewoodAuctionDB, nur lokal, wird nie geteilt):
--   FreewoodAuctionDB.lastRequest = Zeitpunkt des letzten Scan-Aufrufs (Sperre ist einstellbar, Standard keine)
--   FreewoodAuctionDB.realms[<Realm-Fraktion>] = {
--       items = { [itemID] = { tag, min, avg, menge,  tag, min, avg, menge, ... } },   -- ein Block je Tag, aeltester zuerst
--       names = { [itemID] = Name },
--       last = Zeitpunkt, count = Angebote beim letzten Scan,
--   }
-- Preise sind Sofortkaufpreise je Stueck in Kupfer. Der Durchschnitt (nach Menge gewichtet) laesst extreme Angebote weg.
--
-- Anbindung an den Codex: Codex.AuctionProvider, Codex.AuctionInfo, Codex.ExtraItems, Codex.ExtraItemName.

local ADDON, NS = ...

local FW = _G.Freewood
if not FW or not FW:RequireAPI(1, ADDON) then
    return
end

local L = FW.L

local THROTTLE = 900        -- frueher feste Sperre; gilt auf OctoWoW/Forever nicht. Jetzt Einstellung scanWait (Standard 0 = keine Sperre)
local CHUNK = 300           -- Angebote je Bild beim Auslesen
local WAIT_TIMEOUT = 25     -- Sekunden bis zum Abbruch, wenn keine Daten kommen
local OUTLIER_LOW, OUTLIER_HIGH = 0.25, 3   -- Angebote ausserhalb [Median/4, Median*3] zaehlen nicht zum Durchschnitt
local FEE = 0.95
local STALE_DAYS = 3     -- ab so vielen Tagen gilt ein Preis als alt
local THIN_QTY = 3        -- weniger Stueck im Angebot: Preis ist ungenau

local function GetMeta(field)
    local fn = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if fn then
        local ok, value = pcall(fn, ADDON, field)
        if ok then
            return value
        end
    end
    return nil
end

local Auction = FW:NewModule("Auction", {
    version = GetMeta("Version") or "dev",
    title = L.AUC_TITLE,
    description = L.AUC_DESC,
    defaults = {
        settings = { enabled = true, mode = "avg", fee = false, autoScan = false, keepDays = 14, weekendWeeks = 6, weekdayWeeks = 6, tooltip = true,
            qual = { [0] = false, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true } },
    },
})
NS.Auction = Auction
FW.Auction = Auction

Auction.scan = nil      -- laufender Scan
Auction.open = false    -- Auktionshaus-Fenster offen
Auction.message = nil   -- letzte Meldung fuer die Oberflaeche

------------------------------------------------------------------------
-- Speicher
------------------------------------------------------------------------

_G.FreewoodAuctionDB = _G.FreewoodAuctionDB or {}
local function DB()
    local db = _G.FreewoodAuctionDB
    db.realms = db.realms or {}
    return db
end

-- Leerer Text zaehlt nicht als Name (0.12.2): Forever lieferte zeitweise "" statt des Realmnamens, die Scans landeten
-- dann unter "-Horde" und die alten Daten schienen weg.
local function NonEmpty(v)
    if type(v) == "string" and v ~= "" and not (FW.Util and FW.Util.IsSecret and FW.Util.IsSecret(v)) then return v end
    return nil
end

function Auction.RealmName()
    -- zuerst der gemeinsame Realmname des Core (merkt sich den letzten echten Namen; Core 0.57.0)
    local name = FW.Util and FW.Util.NormalizedRealm and NonEmpty(FW.Util.NormalizedRealm()) or nil
    local okN, n = pcall(function() return GetNormalizedRealmName and GetNormalizedRealmName() end)
    name = name or (okN and NonEmpty(n)) or nil
    if not name then
        local okR, r = pcall(function() return GetRealmName and GetRealmName() end)
        r = okR and NonEmpty(r) or nil
        if r then name = NonEmpty((string.gsub(r, "[%s%-]", ""))) end   -- wie GetNormalizedRealmName: ohne Leerzeichen/Bindestrich
    end
    local db = DB()
    if name then
        db.lastRealm = name
    else
        name = NonEmpty(db.lastRealm)          -- zuletzt bekannter Realm
    end
    return name
end

function Auction.RealmKey()
    local faction = UnitFactionGroup and select(1, UnitFactionGroup("player")) or "?"
    faction = tostring(faction or "?")
    local realm = Auction.RealmName()
    if not realm then
        -- kein Name vom Spiel und keiner gemerkt: der zuletzt gescannte Realm dieser Fraktion mit Daten
        local best, bestLast
        for k, r in pairs(DB().realms) do
            local name = k:match("^(.+)%-" .. faction .. "$")
            if name and name ~= "?" and r.items and next(r.items) and (r.last or 0) > (bestLast or -1) then
                best, bestLast = name, r.last or 0
            end
        end
        realm = best
        if realm then DB().lastRealm = realm end
    end
    return tostring(realm or "?") .. "-" .. faction
end

-- Daten eines Bereichs in einen anderen uebernehmen (Tage vereinigen; gleicher Tag: der Quellbereich gewinnt, er ist neuer)
function Auction.MergeRealm(from, to)
    if not (from and to) then return 0 end
    to.items, to.names, to.qual = to.items or {}, to.names or {}, to.qual or {}
    local n = 0
    for id, src in pairs(from.items or {}) do
        local dst = to.items[id]
        if not dst then
            to.items[id] = src
        else
            local days, order = {}, {}
            for i = 1, #dst, 4 do
                if not days[dst[i]] then order[#order + 1] = dst[i] end
                days[dst[i]] = { dst[i + 1], dst[i + 2], dst[i + 3] }
            end
            for i = 1, #src, 4 do
                if not days[src[i]] then order[#order + 1] = src[i] end
                days[src[i]] = { src[i + 1], src[i + 2], src[i + 3] }
            end
            table.sort(order)
            local rec = {}
            for _, d in ipairs(order) do
                local v = days[d]
                rec[#rec + 1], rec[#rec + 2], rec[#rec + 3], rec[#rec + 4] = d, v[1], v[2], v[3]
            end
            -- zusammengefasste Wochen (5er-Gruppen): je Woche den Eintrag mit mehr Tagen
            if dst.wk or src.wk then
                local wk, worder = {}, {}
                for _, list in ipairs({ dst.wk or {}, src.wk or {} }) do
                    for i = 1, #list, 5 do
                        local w = list[i]
                        if not wk[w] then worder[#worder + 1] = w end
                        if not wk[w] or (list[i + 4] or 0) >= (wk[w][4] or 0) then
                            wk[w] = { list[i + 1], list[i + 2], list[i + 3], list[i + 4] }
                        end
                    end
                end
                table.sort(worder)
                rec.wk = {}
                for _, w in ipairs(worder) do
                    local v = wk[w]
                    local t = rec.wk
                    t[#t + 1], t[#t + 2], t[#t + 3], t[#t + 4], t[#t + 5] = w, v[1], v[2], v[3], v[4]
                end
            end
            to.items[id] = rec
        end
        n = n + 1
    end
    for id, v in pairs(from.names or {}) do to.names[id] = v end
    for id, v in pairs(from.qual or {}) do to.qual[id] = v end
    if (from.last or 0) >= (to.last or 0) then
        to.last, to.count = from.last, from.count
        to.scanID, to.seen = from.scanID, from.seen
    end
    return n
end

-- Beim Anmelden: Bereiche ohne Realmnamen ("-Horde", "?-Horde") in den eigenen Realm uebernehmen (0.12.2).
-- Nur wenn der eigene Realm bekannt ist; hat ein anderer Realm derselben Fraktion Daten und der eigene nicht, wird nichts
-- verschoben (dann gehoeren die Daten vermutlich dorthin; ein Charakter dieses Realms holt sie beim Anmelden).
function Auction.FixRealmKeys()
    local db = DB()
    local key = Auction.RealmKey()
    if key:match("^%??%-") then return 0 end   -- eigener Realm unbekannt
    local faction = key:match("%-([^%-]*)$") or "?"
    local cur = db.realms[key]
    local curHas = cur and cur.items and next(cur.items) ~= nil
    if not curHas then
        for k, r in pairs(db.realms) do
            if k ~= key and not k:match("^%??%-") and k:match("%-" .. faction .. "$") and r.items and next(r.items) then
                return 0
            end
        end
    end
    local moved = 0
    for k, r in pairs(db.realms) do
        if k ~= key and (k == "-" .. faction or k == "?-" .. faction) then
            db.realms[key] = db.realms[key] or { items = {}, names = {}, qual = {}, last = 0, count = 0 }
            moved = moved + Auction.MergeRealm(r, db.realms[key])
            db.realms[k] = nil
        end
    end
    if moved > 0 then
        if Auction.Log then Auction.Log(string.format("Realm-Daten zusammengefuehrt: %d Items nach %s", moved, key)) end
        FW:Print(string.format(L.REALM_MERGED, moved, key))
    end
    return moved
end

function Auction.Realm()
    local db = DB()
    local key = Auction.RealmKey()
    local r = db.realms[key]
    if not r then
        r = { items = {}, names = {}, qual = {}, last = 0, count = 0 }
        db.realms[key] = r
    end
    return r
end

-- Qualitaet (0 grau ... 5 legendaer): soll sie gescannt und gespeichert werden?
function Auction.QualityOn(q)
    if type(q) ~= "number" then return true end
    local set = Auction.db and Auction.db.settings.qual
    if set and set[q] ~= nil then return set[q] and true or false end
    return q ~= 0
end

local function KnownQuality(id)
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not fn then return nil end
    local ok, _, _, q = pcall(fn, id)
    return ok and type(q) == "number" and q or nil
end

-- entfernt gespeicherte Items, deren Qualitaet nicht (mehr) gewuenscht ist; Rueckgabe: Anzahl
function Auction.Purge()
    local r = Auction.Realm()
    r.qual = r.qual or {}
    local removed = 0
    for id in pairs(r.items) do
        local q = r.qual[id]
        if q == nil then
            q = KnownQuality(id)
            if q ~= nil then r.qual[id] = q end
        end
        if q ~= nil and not Auction.QualityOn(q) then
            r.items[id], r.names[id], r.qual[id] = nil, nil, nil
            removed = removed + 1
        end
    end
    if removed > 0 then Auction.Announce() end
    return removed
end

function Auction.Today()
    return math.floor((time and time() or 0) / 86400)
end

function Auction.KeepDays()
    local d = tonumber(Auction.db and Auction.db.settings.keepDays) or 14
    return math.max(1, math.min(60, math.floor(d)))
end

function Auction.WeekendWeeks()
    local d = tonumber(Auction.db and Auction.db.settings.weekendWeeks) or 6
    return math.max(1, math.min(26, math.floor(d)))
end

function Auction.WeekdayWeeks()
    local d = tonumber(Auction.db and Auction.db.settings.weekdayWeeks) or 6
    return math.max(1, math.min(26, math.floor(d)))
end

-- Wochentag eines Tages (0 = Montag ... 6 = Sonntag); der 1.1.1970 war ein Donnerstag
local function WeekdayOf(day) return (day + 3) % 7 end
Auction.WeekdayOf = WeekdayOf

-- Werktage einer Woche zusammenfassen: rec.wk = { Wochenanfang, min, avg, qty, n, ... }
local function MergeWeek(rec, day, min, avg, qty)
    local wk = rec.wk
    if not wk then wk = {}; rec.wk = wk end
    local start = day - WeekdayOf(day)
    for i = 1, #wk, 5 do
        if wk[i] == start then
            local n = wk[i + 4]
            wk[i + 1] = math.min(wk[i + 1], min)
            wk[i + 2] = math.floor((wk[i + 2] * n + avg) / (n + 1) + 0.5)
            wk[i + 3] = math.floor((wk[i + 3] * n + qty) / (n + 1) + 0.5)
            wk[i + 4] = n + 1
            return
        end
    end
    wk[#wk + 1], wk[#wk + 2], wk[#wk + 3], wk[#wk + 4], wk[#wk + 5] = start, min, avg, qty, 1
    -- nach Wochenanfang sortiert halten
    local list = {}
    for i = 1, #wk, 5 do list[#list + 1] = { wk[i], wk[i + 1], wk[i + 2], wk[i + 3], wk[i + 4] } end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    for k, e in ipairs(list) do
        local b = (k - 1) * 5
        wk[b + 1], wk[b + 2], wk[b + 3], wk[b + 4], wk[b + 5] = e[1], e[2], e[3], e[4], e[5]
    end
end

-- Alte Eintraege aufraeumen:
--  * die letzten `keep` Tage bleiben einzeln
--  * danach: Wochenend-Scans (Sa/So) bleiben einzeln bis `weekendWeeks` Wochen
--  * Werktage werden pro Woche zusammengefasst und `weekdayWeeks` Wochen gehalten
local function Prune(rec, today, keep)
    local cutoff = today - keep + 1
    local wEnd = Auction.WeekendWeeks() * 7
    local wDay = Auction.WeekdayWeeks() * 7
    local i = 1
    while rec[i] and rec[i] < cutoff do
        local day, min, avg, qty = rec[i], rec[i + 1], rec[i + 2], rec[i + 3]
        if WeekdayOf(day) >= 5 then
            if today - day > wEnd then
                for _ = 1, 4 do table.remove(rec, i) end
            else
                i = i + 4
            end
        else
            if today - day <= wDay then MergeWeek(rec, day, min, avg, qty) end
            for _ = 1, 4 do table.remove(rec, i) end
        end
    end
    if rec.wk then
        while rec.wk[1] and rec.wk[1] + 6 < today - wDay do
            for _ = 1, 5 do table.remove(rec.wk, 1) end
        end
        if #rec.wk == 0 then rec.wk = nil end
    end
end

Auction._Prune = Prune

local function Put(rec, day, min, avg, qty)
    local n = #rec
    if n >= 4 and rec[n - 3] == day then
        rec[n - 2], rec[n - 1], rec[n] = min, avg, qty
    else
        rec[n + 1], rec[n + 2], rec[n + 3], rec[n + 4] = day, min, avg, qty
    end
end

-- Verlauf eines Items: Liste { day, min, avg, qty [, merged] }, neuester zuerst.
-- Zusammengefasste Werktage einer Woche erscheinen als ein Eintrag mit merged = true (day = Mittwoch der Woche).
function Auction.History(itemID)
    local rec = Auction.Realm().items[itemID]
    local list = {}
    if rec then
        for i = #rec - 3, 1, -4 do
            list[#list + 1] = { day = rec[i], min = rec[i + 1], avg = rec[i + 2], qty = rec[i + 3] }
        end
        if rec.wk then
            for i = 1, #rec.wk, 5 do
                list[#list + 1] = { day = rec.wk[i] + 2, min = rec.wk[i + 1], avg = rec.wk[i + 2], qty = rec.wk[i + 3], merged = true, n = rec.wk[i + 4] }
            end
            table.sort(list, function(a, b) return a.day > b.day end)
        end
    end
    return list
end

function Auction.Latest(itemID)
    local rec = Auction.Realm().items[itemID]
    local n = rec and #rec or 0
    if n < 4 then return nil end
    return { day = rec[n - 3], min = rec[n - 2], avg = rec[n - 1], qty = rec[n] }
end

-- Preis fuer die Datenbank in Kupfer (Durchschnitt oder Mindestpreis, optional nach Gebuehr)
function Auction.Price(itemID)
    local l = Auction.Latest(itemID)
    if not l then return nil end
    local mode = Auction.db and Auction.db.settings.mode or "avg"
    local v = mode == "min" and l.min or l.avg
    if Auction.db and Auction.db.settings.fee then v = v * FEE end
    return math.floor(v + 0.5)
end

-- Infos fuer das Item-Detail im Codex
function Auction.Info(itemID)
    local l = Auction.Latest(itemID)
    if not l then return nil end
    local r = Auction.Realm()
    local hist = Auction.History(itemID)
    local gross = (Auction.db and Auction.db.settings.mode == "min") and l.min or l.avg
    local age = math.max(0, Auction.Today() - l.day)
    local trend, trendAll
    local prev, oldest = hist[2], hist[#hist]
    if prev and prev.avg > 0 then trend = l.avg / prev.avg - 1 end
    if oldest and #hist > 2 and oldest.avg > 0 then trendAll = l.avg / oldest.avg - 1 end
    return { min = l.min, avg = l.avg, qty = l.qty, day = l.day, scanned = r.last, history = hist,
        price = Auction.Price(itemID), gross = gross, net = math.floor(gross * FEE + 0.5),
        age = age, stale = age >= STALE_DAYS, thin = (l.qty or 0) < THIN_QTY, trend = trend, trendAll = trendAll,
        quality = r.qual and r.qual[itemID] }
end

local function VendorPrice(itemID)
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not fn then return nil end
    local ok, _, _, _, _, _, _, _, _, _, _, sell = pcall(fn, itemID)
    return ok and type(sell) == "number" and sell or nil
end

-- Verkaufsempfehlung: Auktion (nach 5 % Gebuehr) gegen Haendlerpreis
function Auction.SellAdvice(itemID)
    local info = Auction.Info(itemID)
    if not info then return nil end
    local vendor = VendorPrice(itemID)
    if not vendor or vendor <= 0 then
        return { net = info.net, vendor = vendor or 0, better = "ah", diff = info.net, info = info }
    end
    local diff = info.net - vendor
    return { net = info.net, vendor = vendor, better = diff > 0 and "ah" or "vendor", diff = diff, info = info }
end

function Auction.Stats()
    local r = Auction.Realm()
    local items, days, seen = 0, 0, {}
    for _, rec in pairs(r.items) do
        items = items + 1
        for i = 1, #rec, 4 do seen[rec[i]] = true end
    end
    for _ in pairs(seen) do days = days + 1 end
    return { items = items, listings = r.count or 0, last = r.last or 0, days = days, key = Auction.RealmKey() }
end

function Auction.Clear()
    local db = DB()
    db.realms = {}
    db.lastRequest = db.lastRequest   -- die Sperre des Spiels bleibt bestehen
    Auction.scan = nil
    Auction.Announce()
end

function Auction.Announce()
    FW:Fire("AUCTION_DATA_CHANGED")
    if FW.Codex then FW:Fire("CODEX_CHANGED", "auction") end
end

------------------------------------------------------------------------
-- Scan
------------------------------------------------------------------------

local function AH() return _G.C_AuctionHouse end

function Auction.IsOpen()
    if Auction.open then return true end
    local f = _G.AuctionHouseFrame or _G.AuctionFrame
    return (f and f.IsShown and f:IsShown()) and true or false
end

function Auction.Available()
    local ah = AH()
    return ah ~= nil and type(ah.ReplicateItems) == "function" and type(ah.GetReplicateItemInfo) == "function"
        and type(ah.GetNumReplicateItems) == "function"
end

-- Sekunden bis zum naechsten erlaubten Scan (0 = jetzt)
function Auction.Cooldown()
    return 0      -- keine Scan-Sperre: es darf jederzeit gescannt werden
end

function Auction.CanScan()
    if Auction.scan then return false, "busy" end
    if not Auction.Available() then return false, "unavailable" end
    if not Auction.IsOpen() then return false, "closed" end
    if Auction.Cooldown() > 0 then return false, "throttle" end
    return true
end

local function Say(text)
    Auction.message = text
    FW:Fire("AUCTION_STATUS")
end

local function Median(sorted)
    local n = #sorted
    if n == 0 then return 0 end
    if n % 2 == 1 then return sorted[(n + 1) / 2] end
    return (sorted[n / 2] + sorted[n / 2 + 1]) / 2
end

-- Je Item: Mindestpreis, Durchschnitt (ohne Ausreisser, nach Menge gewichtet), Gesamtmenge
local function Summarize(list)
    local n = #list / 2
    local min, qty = nil, 0
    for i = 1, #list, 2 do
        local unit, count = list[i], list[i + 1]
        if not min or unit < min then min = unit end
        qty = qty + count
    end
    local units = {}
    for i = 1, #list, 2 do units[#units + 1] = list[i] end
    local lo, hi = 0, math.huge
    if n >= 4 then
        table.sort(units)
        local m = Median(units)
        lo, hi = m * OUTLIER_LOW, m * OUTLIER_HIGH
    end
    local sum, weight = 0, 0
    for i = 1, #list, 2 do
        local unit, count = list[i], list[i + 1]
        if unit >= lo and unit <= hi then
            sum = sum + unit * count
            weight = weight + count
        end
    end
    local avg = weight > 0 and (sum / weight) or min
    return min or 0, math.floor(avg + 0.5), qty
end
Auction.Summarize = Summarize

local function ItemIDFromLink(link)
    if type(link) ~= "string" then return nil end
    return tonumber(link:match("item:(%d+)"))
end

-- liest ein Angebot; Rueckgabe: itemID, Name, Stueckpreis, Anzahl
local function ReadOne(ah, i)
    local name, _, count, quality, _, _, _, _, _, buyout, _, _, _, _, _, saleStatus, itemID = ah.GetReplicateItemInfo(i)
    if saleStatus == 1 then return nil end
    if type(buyout) ~= "number" or buyout <= 0 or type(count) ~= "number" or count <= 0 then return nil end
    -- Link: Item-ID (falls sie fehlt) und die Qualitaet aus der Linkfarbe (seit 0.12.0). Die Qualitaet aus
    -- GetReplicateItemInfo ist bei ungeladenen Items oft "weiss" (Hurrikan stand weiss in der Liste).
    local link
    if ah.GetReplicateItemLink then
        local okL, l = pcall(ah.GetReplicateItemLink, i)
        if okL then link = l end
    end
    if not itemID and link then itemID = ItemIDFromLink(link) end
    if not itemID then return nil end
    local lq = Auction.QualityFromLink and Auction.QualityFromLink(link)
    if lq ~= nil then quality = lq end
    return itemID, name, math.floor(buyout / count), count, quality
end

local function Finish(scan)
    local r = Auction.Realm()
    local today = Auction.Today()
    local keep = Auction.KeepDays()
    local items = 0
    for id, list in pairs(scan.agg) do
        local min, avg, qty = Summarize(list)
        local rec = r.items[id]
        if not rec then rec = {}; r.items[id] = rec end
        Put(rec, today, min, avg, qty)
        Prune(rec, today, keep)
        items = items + 1
    end
    for id, name in pairs(scan.names) do r.names[id] = name end
    -- im letzten Scan angeboten (Schnaeppchen nur daraus, Maerkte zeigen den Rest grau; seit 0.12.0)
    r.scanID = (r.scanID or 0) + 1
    r.seen = r.seen or {}
    for id in pairs(scan.agg) do r.seen[id] = r.scanID end
    for id in pairs(r.seen) do if not r.items[id] then r.seen[id] = nil end end
    r.qual = r.qual or {}
    for id, q in pairs(scan.qual) do r.qual[id] = q end
    Auction.Purge()
    -- Items, die diesmal nicht mehr angeboten werden, behalten ihren letzten Eintrag, verlieren aber alte Tage
    for _, rec in pairs(r.items) do Prune(rec, today, keep) end
    r.last = time and time() or 0
    r.count = scan.listings
    Auction.scan = nil
    Say(string.format(L.AUC_SCAN_DONE, items, scan.listings))
    Auction.Announce()
end

local worker

-- ein Stueck der Angebote auslesen (verteilt ueber mehrere Bilder, damit nichts ruckelt)
local function Step()
    local scan = Auction.scan
    local ah = AH()
    if not scan or scan.state ~= "read" or not ah then
        if worker then worker:SetScript("OnUpdate", nil) end
        return
    end
    local ok, err = pcall(function()
        local last = math.min(scan.total - 1, scan.index + CHUNK - 1)
        for i = scan.index, last do
            local id, name, unit, count, quality = ReadOne(ah, i)
            if id and not Auction.QualityOn(quality) then
                scan.skipped = scan.skipped + 1
            elseif id then
                if quality ~= nil then scan.qual[id] = quality end
                local list = scan.agg[id]
                if not list then list = {}; scan.agg[id] = list end
                list[#list + 1] = unit
                list[#list + 1] = count
                scan.listings = scan.listings + 1
                if name and not scan.names[id] then scan.names[id] = name end
            end
        end
        scan.index = last + 1
    end)
    if not ok then
        worker:SetScript("OnUpdate", nil)
        Auction.scan = nil
        Say(string.format(L.AUC_SCAN_FAILED, tostring(err)))
        return
    end
    if scan.index >= scan.total then
        worker:SetScript("OnUpdate", nil)
        Finish(scan)
    else
        Say(string.format(L.AUC_SCAN_PROGRESS, math.floor(scan.index / scan.total * 100)))
    end
end

Auction.Step = Step   -- fuer Tests: ein Stueck auslesen

local function BeginRead()
    local scan = Auction.scan
    local ah = AH()
    if not scan or scan.state ~= "wait" then return end
    local total = ah and tonumber(ah.GetNumReplicateItems()) or 0
    if total <= 0 then return end
    scan.state, scan.total, scan.index = "read", total, 0
    worker = worker or CreateFrame("Frame")
    worker:SetScript("OnUpdate", Step)
end

function Auction.StartScan()
    local ok, why = Auction.CanScan()
    if not ok then
        local text
        if why == "busy" then text = L.AUC_SCAN_BUSY
        elseif why == "unavailable" then text = L.AUC_SCAN_UNAVAILABLE
        elseif why == "closed" then text = L.AUC_SCAN_CLOSED
        else
            local s = Auction.Cooldown()
            text = string.format(L.AUC_SCAN_THROTTLE, string.format("%d:%02d", math.floor(s / 60), s % 60))
        end
        Say(text)
        return false, why
    end
    local ah = AH()
    DB().lastRequest = time and time() or 0
    Auction.scan = { state = "wait", started = (GetTime and GetTime() or 0), agg = {}, names = {}, qual = {}, listings = 0, skipped = 0 }
    local called, err = pcall(ah.ReplicateItems)
    if not called then
        Auction.scan = nil
        Say(string.format(L.AUC_SCAN_FAILED, tostring(err)))
        return false, "error"
    end
    Say(L.AUC_SCAN_WAIT)
    -- Zeitueberwachung: kommen keine Daten, abbrechen
    if C_Timer and C_Timer.After then
        local scan = Auction.scan
        C_Timer.After(WAIT_TIMEOUT, function()
            if Auction.scan == scan and scan.state == "wait" then
                BeginRead()   -- vielleicht sind sie schon da
                if scan.state == "wait" then
                    Auction.scan = nil
                    Say(L.AUC_SCAN_TIMEOUT)
                end
            end
        end)
    end
    return true
end

-- Ereignis: darf nur wenig tun (es kommt bei grossen Scans tausendfach)
function Auction:OnReplicate()
    local scan = Auction.scan
    if scan and scan.state == "wait" then
        BeginRead()
    end
end

function Auction:OnShow()
    Auction.open = true
    FW:Fire("AUCTION_STATUS")
    if Auction.db.settings.autoScan and Auction.CanScan() and C_Timer and C_Timer.After then
        C_Timer.After(1.5, function()
            if Auction.db.settings.autoScan and Auction.CanScan() then Auction.StartScan() end
        end)
    end
end

function Auction:OnClosed()
    Auction.open = false
    FW:Fire("AUCTION_STATUS")
end

------------------------------------------------------------------------
-- Anbindung an den Codex
------------------------------------------------------------------------

------------------------------------------------------------------------
-- Tooltip: Auktionspreis und Verkaufs-Hinweis
------------------------------------------------------------------------

function Auction.Money(c)
    c = math.floor((c or 0) + 0.5)
    if GetCoinTextureString then
        local ok, text = pcall(GetCoinTextureString, c)
        if ok and text then return text end
    end
    local g, sv, cu = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    if g > 0 then return string.format("%dg %ds", g, sv) end
    if sv > 0 then return string.format("%ds %dc", sv, cu) end
    return string.format("%dc", cu)
end

-- Zeilen { text, r, g, b } fuer ein Item; leer, wenn nichts bekannt
function Auction.TooltipLines(itemID)
    local lines = {}
    if not Auction.db or not Auction.db.settings.enabled or not Auction.db.settings.tooltip then return lines end
    local adv = Auction.SellAdvice(itemID)
    if not adv then return lines end
    local info = adv.info
    local tag = ""
    if info.thin then tag = tag .. " ~" end
    local text = string.format(L.AUC_TIP_PRICE, Auction.Money(info.price or info.gross)) .. tag
    if info.stale then
        text = text .. "  " .. string.format(L.AUC_TIP_OLD, info.age)
        lines[#lines + 1] = { text, 0.65, 0.65, 0.65 }
    else
        lines[#lines + 1] = { text, 1, 0.82, 0 }
    end
    if adv.vendor > 0 then
        if adv.better == "ah" then
            lines[#lines + 1] = { string.format(L.AUC_TIP_BETTER_AH, Auction.Money(adv.net), Auction.Money(adv.vendor), Auction.Money(adv.diff)), 0.3, 1, 0.3 }
        else
            lines[#lines + 1] = { string.format(L.AUC_TIP_BETTER_VENDOR, Auction.Money(adv.net), Auction.Money(adv.vendor)), 0.7, 0.7, 0.7 }
        end
    end
    return lines
end

local tipHooked = false
local function AddToTooltip(tt, itemID, guard)
    if not tt or not tt.AddLine or not itemID then return end
    if guard and tt.fwAucID == itemID then return end
    local lines = Auction.TooltipLines(itemID)
    if #lines == 0 then return end
    tt.fwAucID = itemID
    for _, ln in ipairs(lines) do tt:AddLine(ln[1], ln[2], ln[3], ln[4]) end
end

function Auction.HookTooltips()
    if tipHooked then return end
    tipHooked = true
    if _G.TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and _G.Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt, data)
            AddToTooltip(tt, data and data.id)
        end)
        return
    end
    local tt = _G.GameTooltip
    if tt and tt.HookScript then
        tt:HookScript("OnTooltipSetItem", function(self)
            local _, link = self:GetItem()
            AddToTooltip(self, ItemIDFromLink(link), true)
            self:Show()
        end)
        tt:HookScript("OnTooltipCleared", function(self) self.fwAucID = nil end)
    end
end

function Auction.Connect()
    local Codex = FW.Codex
    if not Codex then return false end
    Codex.AuctionProvider = function(id)
        if not Auction.db or not Auction.db.settings.enabled then return nil end
        return Auction.Price(id)
    end
    Codex.AuctionInfo = function(id)
        if not Auction.db or not Auction.db.settings.enabled then return nil end
        return Auction.Info(id)
    end
    Codex.ExtraItems = function()
        if not Auction.db or not Auction.db.settings.enabled then return nil end
        return Auction.Realm().items
    end
    Codex.ExtraItemName = function(id)
        return Auction.Realm().names[id]
    end
    return true
end

function Auction.Disconnect()
    local Codex = FW.Codex
    if not Codex then return end
    Codex.AuctionProvider, Codex.AuctionInfo, Codex.ExtraItems, Codex.ExtraItemName = nil, nil, nil, nil
end

function Auction:OnEnable()
    Auction.Connect()
    FW:RegisterEvent("AUCTION_HOUSE_SHOW", self.OnShow, self)
    FW:RegisterEvent("AUCTION_HOUSE_CLOSED", self.OnClosed, self)
    FW:RegisterEvent("REPLICATE_ITEM_LIST_UPDATE", self.OnReplicate, self)
    FW:RegisterEvent("PLAYER_LOGIN", function()
        pcall(Auction.FixRealmKeys)
        Auction.Connect()
        Auction.HookTooltips()
        if C_Timer and C_Timer.After then C_Timer.After(5, function() Auction.Purge() end) else Auction.Purge() end
    end, self)
    Auction.HookTooltips()
    Auction.Announce()
end

function Auction:OnDisable()
    for _, event in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "REPLICATE_ITEM_LIST_UPDATE", "PLAYER_LOGIN" }) do
        FW:UnregisterEvent(event, self)
    end
    Auction.Disconnect()
    Auction.Announce()
end
