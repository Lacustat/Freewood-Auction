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

-- Qualitaet 0..7: erst was uebergeben wurde (z. B. aus den Taschen), dann der Scan, dann das Spiel
function Auction.ItemQuality(id, hint)
    local q = Num(hint)
    if q then return q end
    local ok, realm = pcall(Auction.Realm)
    if ok and realm and realm.qual and Num(realm.qual[id]) then return realm.qual[id] end
    if G.C_Item and G.C_Item.GetItemQualityByID then
        local ok2, v = pcall(G.C_Item.GetItemQualityByID, id)
        if ok2 and Num(v) then return v end
    end
    local fn = (G.C_Item and G.C_Item.GetItemInfo) or G.GetItemInfo
    if fn then
        local ok3, _, _, v = pcall(fn, id)
        if ok3 and Num(v) then return v end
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
