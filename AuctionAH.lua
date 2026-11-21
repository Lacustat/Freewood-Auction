-- Freewood-Auction: Reiter im Blizzard-Auktionshaus (seit 0.13.0)
--
-- "Einkaufsliste", "Maerkte", "Fuer mich" und "Schnaeppchen" als eigene Reiter neben "Kaufen / Verkaufen / Auktionen".
-- Die Reiter entstehen ueber LibAHTab (MIT, Libs/LibAHTab): der uebliche Weg ueber die Reiter-Funktionen des Spiels
-- verseucht die Blizzard-Oberflaeche (Taint, Fehler bei den Taschen bis in den Kampf). Ist Auctionator geladen, teilen
-- sich beide dieselbe Bibliothek, die Reiter liegen nebeneinander.
-- Die Seiten sind dieselben wie im Freewood-Fenster (Auction.Build*Page). "Anzeigen" springt in die Kaufansicht.

local ADDON, NS = ...

local FW = _G.Freewood
local Auction = NS.Auction
if not FW or not Auction then
    return
end

local G = _G
local UI = FW.UI
local AHT = {}
Auction.AHTabs = AHT

AHT.TABS = {
    { id = "FreewoodShopping", builder = "BuildShoppingPage", label = "SHOP_TAB" },
    { id = "FreewoodMarkets", builder = "BuildMarketPage", label = "AUC_PAGE_MARKET", markets = true },
    { id = "FreewoodForMe", builder = "BuildMePage", label = "AUC_PAGE_ME" },
    { id = "FreewoodDeals", builder = "BuildDealsPage", label = "AUC_PAGE_DEALS" },
}
AHT.frames = {}
AHT.TOP = -60

local function Lib()
    local LS = G.LibStub
    if not LS then return nil end
    local ok, lib = pcall(LS.GetLibrary, LS, "LibAHTab-1-0", true)
    if ok then return lib end
    return nil
end

local function Label(def)
    return FW.L[def.label] or def.label
end

-- Huelle eines Reiters: dunkler Hintergrund, Seite mit Rand
local function MakeHolder(def)
    local root = G.AuctionHouseFrame
    local f = CreateFrame("Frame", "FreewoodAH_" .. def.id, root)
    -- wie Blizzards eigene Reiter: Inhalt unter dem runden Portraet beginnen (0.14.0, vorher -28 und Portraet verborgen)
    f:SetPoint("TOPLEFT", root, "TOPLEFT", 8, AHT.TOP)
    f:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -8, 28)
    f:SetFrameLevel((root:GetFrameLevel() or 1) + 5)
    local bg = UI.CreatePanel(f, "bgDeep", "bronze")
    bg:SetAllPoints(f)
    f.bg = bg
    f:Hide()
    f:SetScript("OnShow", function(self)
        if not self.page then
            local fn = Auction[def.builder]
            local ok, pg = false, nil
            -- Maerkte: schmalere Kategorien, Seitenleiste rechts ausserhalb des Fensters (0.13.1)
            local opts = def.markets and { compact = true, sideOutside = G.AuctionHouseFrame } or { compact = true }
            if fn then ok, pg = pcall(fn, self, opts) end
            if ok and pg then
                self.page = pg
                pg:SetPoint("TOPLEFT", self, "TOPLEFT", 10, -10)
                pg:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -10, 8)
            elseif not ok and FW.Print then
                FW:Print("Freewood-Auction: " .. tostring(pg))
            end
        end
        if self.page then
            self.page:Show()
            if self.page.Refresh then pcall(self.page.Refresh) end
        end
        -- falls eine alte Fassung es verborgen hatte: Portraet sichtbar lassen
        AHT.SetPortrait(true)
    end)
    return f
end

-- Das runde Portraet oben links im Auktionshaus: seit 0.14.0 beginnen unsere Seiten darunter (wie bei Blizzard),
-- das Portraet bleibt sichtbar. Verbergen (0.13.1) liess den Ring stehen. Nur Anzeige, kein Taint.
function AHT.SetPortrait(show)
    local root = G.AuctionHouseFrame
    if type(root) ~= "table" then return false end
    local p
    for _, cand in ipairs({ rawget(root, "PortraitContainer"), rawget(root, "portrait") }) do
        if type(cand) == "table" then p = cand break end
    end
    if not p and type(root.GetPortrait) == "function" then
        local ok, v = pcall(root.GetPortrait, root)
        if ok and type(v) == "table" then p = v end
    end
    if not (p and type(p.Show) == "function" and type(p.Hide) == "function") then return false end
    if show then
        for _, fr in pairs(AHT.frames) do if fr:IsShown() then return true end end
        p:Show()
    else
        p:Hide()
    end
    return true
end

function AHT.Create()
    if AHT.created then return true end
    local lib = Lib()
    if not (lib and G.AuctionHouseFrame and G.AuctionHouseFrame.Tabs) then return false end
    for _, def in ipairs(AHT.TABS) do
        local f = MakeHolder(def)
        local ok, err = pcall(lib.CreateTab, lib, def.id, f, Label(def), Label(def))
        if ok then
            AHT.frames[def.id] = f
        elseif FW.Print then
            FW:Print("Freewood-Auction: " .. tostring(err))
        end
    end
    AHT.created = true
    AHT.UpdateHits()
    return true
end

-- Zahl der Treffer am Reiter "Einkaufsliste"
function AHT.UpdateHits()
    local lib = Lib()
    if not (lib and AHT.created and lib.DoesIDExist and lib:DoesIDExist("FreewoodShopping")) then return end
    local b = lib:GetButton("FreewoodShopping")
    local n = Auction.Shop and #(Auction.Shop.hits or {}) or 0
    local text = FW.L.SHOP_TAB .. (n > 0 and (" |cff66dd66(" .. n .. ")|r") or "")
    if b and b.SetText then
        b:SetText(text)
        if G.PanelTemplates_TabResize then pcall(G.PanelTemplates_TabResize, b, 20, nil, 70) end
    end
end

FW:RegisterEvent("AUCTION_HOUSE_SHOW", function() pcall(AHT.Create) end)
FW:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(kind)
    local auctioneer = G.Enum and G.Enum.PlayerInteractionType and G.Enum.PlayerInteractionType.Auctioneer
    if auctioneer == nil or kind == auctioneer then pcall(AHT.Create) end
end)
FW:On("AUCTION_SHOP_HITS", function() pcall(AHT.UpdateHits) end)
