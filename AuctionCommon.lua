-- Freewood-Auction: gemeinsame Helfer fuer die Listen (Qualitaetsfarbe, Zeilen-Hervorhebung). UNGEPRUEFT im Spiel.

local ADDON, NS = ...

local FW = _G.Freewood
local Auction = NS and NS.Auction
if not FW or not Auction then
    return
end

local G = _G

local QUAL_HEX = { [0] = "ff9d9d9d", [1] = "ffffffff", [2] = "ff1eff00", [3] = "ff0070dd", [4] = "ffa335ee", [5] = "ffff8000", [6] = "ffe6cc80", [7] = "ff00ccff" }

local function IsSecret(v)
    return FW.Util and FW.Util.IsSecret and FW.Util.IsSecret(v) or false
end

local function Num(v)
    if type(v) == "number" and not IsSecret(v) then return v end
    return nil
end

-- Qualitaet aus der Farbe eines Item-Links ("|cffa335ee|Hitem:..."): auch fuer Items, die das Spiel noch nicht geladen hat
local HEX_QUAL = {}
for q, hex in pairs(QUAL_HEX) do HEX_QUAL[string.lower(hex)] = q end
function Auction.QualityFromLink(link)
    if type(link) ~= "string" or IsSecret(link) then return nil end
    local hex = string.match(link, "|c(%x%x%x%x%x%x%x%x)")
    if not hex then return nil end
    return HEX_QUAL[string.lower(hex)]
end

-- Qualitaet 0..7 (seit 0.12.0 in dieser Reihenfolge): uebergebener Wert, das Spiel (nur wenn das Item geladen ist),
-- das Item-Gedaechtnis des Codex, der Scan. Vorher kam der Scan zuerst; der lieferte fuer ungeladene Items oft "weiss"
-- und ueberdeckte danach die richtige Farbe (z. B. Hurrikan weiss statt lila).
local requested = {}
function Auction.ItemQuality(id, hint)
    local q = Num(hint)
    if q then return q end
    local fn = (G.C_Item and G.C_Item.GetItemInfo) or G.GetItemInfo
    if fn then
        local ok3, name, _, v = pcall(fn, id)
        if ok3 and type(name) == "string" and Num(v) then return v end
    end
    local C = FW.Codex
    if C and C.db and C.db.iq and Num(C.db.iq[id]) then return C.db.iq[id] end
    local ok, realm = pcall(Auction.Realm)
    local scanQ = ok and realm and realm.qual and Num(realm.qual[id]) or nil
    if not requested[id] and G.C_Item and G.C_Item.RequestLoadItemDataByID then
        requested[id] = true
        pcall(G.C_Item.RequestLoadItemDataByID, id)
    end
    if scanQ then return scanQ end
    if G.C_Item and G.C_Item.GetItemQualityByID then
        local ok2, v = pcall(G.C_Item.GetItemQualityByID, id)
        if ok2 and Num(v) then return v end
    end
    return nil
end

function Auction.QualityHex(q)
    return QUAL_HEX[q or 1] or "ffffffff"
end

-- Name in Qualitaetsfarbe
function Auction.ColorName(id, name, hint)
    local q = Auction.ItemQuality(id, hint)
    return "|c" .. Auction.QualityHex(q) .. tostring(name or ("#" .. tostring(id))) .. "|r"
end

-- Zeile unter der Maus hervorheben; onEnter/onLeave sind die bisherigen Skripte der Zeile (Tooltip)
function Auction.AddHover(row, onEnter, onLeave)
    local hl = row:CreateTexture(nil, "BACKGROUND")
    hl:SetAllPoints(row)
    if hl.SetColorTexture then hl:SetColorTexture(1, 1, 1, 0.12) else hl:SetTexture(1, 1, 1, 0.12) end
    hl:Hide()
    row.hl = hl
    row:EnableMouse(true)
    row:SetScript("OnEnter", function(self)
        hl:Show()
        if onEnter then onEnter(self) end
    end)
    row:SetScript("OnLeave", function(self)
        hl:Hide()
        if onLeave then onLeave(self) end
    end)
end

-- Tooltip neben das Freewood-Fenster statt mitten hinein (0.9.4): auf Hoehe der Zeile, auf der Seite mit mehr Platz.
-- Ohne sichtbares Hauptfenster wie bisher rechts an der Zeile.
Auction.TIP_GAP = 6
Auction.TIP_MIN_ROOM = 320
function Auction.TipOwner(owner)
    local tt = G.GameTooltip
    if not tt then return nil end
    local win = G.FreewoodMainFrame
    local ok = win and win.IsVisible and win:IsVisible() and win:GetRight() and owner and owner.GetTop and owner:GetTop()
    if not ok then
        tt:SetOwner(owner, "ANCHOR_RIGHT")
        return tt
    end
    tt:SetOwner(owner, "ANCHOR_NONE")
    tt:ClearAllPoints()
    Auction.tipOwner = owner
    local ws, os, ts = win:GetEffectiveScale(), owner:GetEffectiveScale(), tt:GetEffectiveScale()
    local us = G.UIParent:GetEffectiveScale()
    local screenW = G.UIParent:GetWidth() * us
    local roomR = screenW - win:GetRight() * ws
    local roomL = win:GetLeft() * ws
    if roomR >= Auction.TIP_MIN_ROOM * ts or roomR >= roomL then
        local dx = (win:GetRight() * ws - owner:GetRight() * os) / ts + Auction.TIP_GAP
        tt:SetPoint("TOPLEFT", owner, "TOPRIGHT", dx, 0)
    else
        local dx = (win:GetLeft() * ws - owner:GetLeft() * os) / ts - Auction.TIP_GAP
        tt:SetPoint("TOPRIGHT", owner, "TOPLEFT", dx, 0)
    end
    return tt
end

-- Vergleichs-Tooltips ("Ausgeruestet") ueber den Haupt-Tooltip legen statt daneben (0.10.2); nur bei unseren Tooltips.
-- Reicht der Platz oben nicht, kommen sie darunter. Zwei Vergleiche (Ringe, Schmuck) werden gestapelt.
function Auction.AnchorCompare()
    local tt = G.GameTooltip
    if not (tt and Auction.tipOwner and tt.IsShown and tt:IsShown() and tt.GetOwner and tt:GetOwner() == Auction.tipOwner) then return false end
    local s1, s2 = G.ShoppingTooltip1, G.ShoppingTooltip2
    if not (s1 and s1:IsShown()) then return false end
    local two = s2 and s2:IsShown()
    local ts = tt:GetEffectiveScale()
    local top = (tt:GetTop() or 0) * ts
    local screenTop = (G.UIParent:GetTop() or 0) * G.UIParent:GetEffectiveScale()
    local need = (s1:GetHeight() or 0) * s1:GetEffectiveScale() + (two and ((s2:GetHeight() or 0) * s2:GetEffectiveScale() + 4) or 0) + 4
    s1:ClearAllPoints()
    if screenTop - top >= need then
        s1:SetPoint("BOTTOMLEFT", tt, "TOPLEFT", 0, 4)
        if two then s2:ClearAllPoints() s2:SetPoint("BOTTOMLEFT", s1, "TOPLEFT", 0, 4) end
        return "above"
    end
    s1:SetPoint("TOPLEFT", tt, "BOTTOMLEFT", 0, -4)
    if two then s2:ClearAllPoints() s2:SetPoint("TOPLEFT", s1, "BOTTOMLEFT", 0, -4) end
    return "below"
end

-- Das Spiel setzt die Vergleiche beim Anzeigen (und teils laufend) neu: danach wieder umsetzen
do
    local function Re() Auction.AnchorCompare() end
    if G.hooksecurefunc then
        local CM = G.TooltipComparisonManager
        if CM and type(CM.AnchorShoppingTooltips) == "function" then pcall(G.hooksecurefunc, CM, "AnchorShoppingTooltips", Re) end
        if type(G.GameTooltip_ShowCompareItem) == "function" then pcall(G.hooksecurefunc, "GameTooltip_ShowCompareItem", Re) end
    end
    local tt = G.GameTooltip
    if tt and tt.HookScript then
        tt:HookScript("OnUpdate", function(self)
            if Auction.tipOwner and self:GetOwner() == Auction.tipOwner then Re() end
        end)
        tt:HookScript("OnHide", function() Auction.tipOwner = nil end)
    end
end

------------------------------------------------------------------------
-- Letzter Scan (seit 0.12.0): war ein Item beim letzten Scan im Angebot?
------------------------------------------------------------------------

-- true / false; nil, wenn es noch keinen Scan mit dieser Angabe gibt (Daten von vor 0.12.0)
function Auction.InLastScan(id)
    local ok, r = pcall(Auction.Realm)
    if not ok or not r or not r.scanID or type(r.seen) ~= "table" then return nil end
    return r.seen[id] == r.scanID
end

------------------------------------------------------------------------
-- Anzeigen im Blizzard-Auktionshaus (seit 0.12.0, ersetzt "Kaufen")
-- Wechselt auf den Reiter "Kaufen" und sucht das Item mit seinem Namen (wie von Hand eingetippt): findet auch
-- Varianten ("... des Adlers"), keine Preisgrenze. Gekauft wird im Blizzard-Fenster.
------------------------------------------------------------------------

-- Grundname zum Suchen (ohne Zufallswerte), sonst der gespeicherte Name
function Auction.SearchName(id)
    if G.C_Item and G.C_Item.GetItemNameByID then
        local ok, n = pcall(G.C_Item.GetItemNameByID, id)
        if ok and type(n) == "string" and n ~= "" and not IsSecret(n) then return n end
    end
    local fn = (G.C_Item and G.C_Item.GetItemInfo) or G.GetItemInfo
    if fn then
        local ok, n = pcall(fn, id)
        if ok and type(n) == "string" and n ~= "" and not IsSecret(n) then return n end
    end
    return Auction.ItemName and Auction.ItemName(id) or nil
end

-- Rueckgabe: true, Weg ("searchbar" | "browse") oder false, Grund
function Auction.ShowInAH(id)
    local L = FW.L
    local function Say(t) if t then FW:Print(t) end end
    if not (Auction.IsOpen and Auction.IsOpen()) then Say(L.TRADE_CLOSED) return false, "closed" end
    local name = Auction.SearchName(id)
    if not name then Say(L.SHOW_NO_NAME) return false, "noname" end
    local root = G.AuctionHouseFrame
    if root then
        -- Reiter "Kaufen"
        local mode = G.AuctionHouseFrameDisplayMode and G.AuctionHouseFrameDisplayMode.Buy
        if mode and root.SetDisplayMode then pcall(root.SetDisplayMode, root, mode) end
        local bar = root.SearchBar
        if bar and bar.SetSearchText and bar.StartSearch then
            local ok1 = pcall(bar.SetSearchText, bar, name)
            local ok2 = ok1 and pcall(bar.StartSearch, bar)
            if ok2 then
                Say(string.format(L.SHOW_DONE, name))
                return true, "searchbar"
            end
        end
    end
    -- Ersatz: Suchanfrage direkt (die Blizzard-Liste zeigt das Ergebnis, wenn sie offen ist)
    local AH = G.C_AuctionHouse
    if AH and AH.SendBrowseQuery then
        local ok = pcall(AH.SendBrowseQuery, { searchString = name, sorts = {}, filters = {} })
        if ok then
            Say(string.format(L.SHOW_DONE, name))
            return true, "browse"
        end
    end
    Say(string.format(L.TRADE_API_MISSING, "AuctionHouseFrame.SearchBar"))
    return false, "api"
end
