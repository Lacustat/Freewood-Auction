-- Freewood-Auction: Seite "Fuer mich" - Ausruestung und Rezepte, die zum eigenen Charakter passen. UNGEPRUEFT im Spiel.

local ADDON, NS = ...

local FW = _G.Freewood
local Auction = NS and NS.Auction
local UI = FW and FW.UI
if not FW or not Auction or not UI or not Auction.ColorName or not Auction.ItemClassOf then
    return
end

local G = _G
local ROW_H = 22
local MAX_ROWS = 300

local function Secret(v) return FW.Util and FW.Util.IsSecret and FW.Util.IsSecret(v) or false end
local function Num(v) if type(v) == "number" and not Secret(v) then return v end return nil end
local function Str(v) if type(v) == "string" and v ~= "" and not Secret(v) then return v end return nil end
local function Now() return G.GetTime and G.GetTime() or 0 end
local function Log(s) if Auction.Log then Auction.Log(s) end end

------------------------------------------------------------------------
-- Charakter
------------------------------------------------------------------------

local STATS = {
    { key = "ITEM_MOD_STRENGTH_SHORT", fb = "Stärke" },
    { key = "ITEM_MOD_AGILITY_SHORT", fb = "Beweglichkeit" },
    { key = "ITEM_MOD_STAMINA_SHORT", fb = "Ausdauer" },
    { key = "ITEM_MOD_INTELLECT_SHORT", fb = "Intelligenz" },
    { key = "ITEM_MOD_SPIRIT_SHORT", fb = "Willenskraft" },
    { key = "ITEM_MOD_ATTACK_POWER_SHORT", fb = "Angriffskraft" },
    { key = "ITEM_MOD_SPELL_POWER_SHORT", fb = "Zaubermacht", alias = { "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT", "ITEM_MOD_SPELL_HEALING_DONE_SHORT" } },
    { key = "ITEM_MOD_CRIT_RATING_SHORT", fb = "Kritisch" },
    { key = "ITEM_MOD_HIT_RATING_SHORT", fb = "Trefferwertung" },
    { key = "RESISTANCE0_NAME", fb = "Rüstung" },
    { key = "ITEM_MOD_DAMAGE_PER_SECOND_SHORT", fb = "Waffen-DPS" },
}

local function StatLabel(s)
    return Str(G[s.key]) or s.fb
end

-- Vorschlaege je Klasse (nur Startwerte; der Spieler stellt selbst ein)
local S, A_, ST, IN, SP, AP, AR, DPS, SPW = "ITEM_MOD_STRENGTH_SHORT", "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_STAMINA_SHORT", "ITEM_MOD_INTELLECT_SHORT",
    "ITEM_MOD_SPIRIT_SHORT", "ITEM_MOD_ATTACK_POWER_SHORT", "RESISTANCE0_NAME", "ITEM_MOD_DAMAGE_PER_SECOND_SHORT", "ITEM_MOD_SPELL_POWER_SHORT"
local DEFAULTS = {
    WARRIOR = { [S] = 1, [A_] = 0.5, [ST] = 0.7, [AP] = 0.5, [AR] = 0.03, [DPS] = 4 },
    PALADIN = { [S] = 1, [IN] = 0.5, [ST] = 0.6, [SP] = 0.3, [SPW] = 0.7, [AR] = 0.03, [DPS] = 3 },
    HUNTER = { [A_] = 1, [ST] = 0.6, [IN] = 0.4, [S] = 0.2, [AP] = 0.5, [AR] = 0.02, [DPS] = 4 },
    ROGUE = { [A_] = 1, [S] = 0.6, [ST] = 0.6, [AP] = 0.5, [AR] = 0.02, [DPS] = 4 },
    PRIEST = { [IN] = 1, [SP] = 0.8, [ST] = 0.6, [SPW] = 1 },
    SHAMAN = { [IN] = 0.8, [S] = 0.5, [A_] = 0.4, [ST] = 0.6, [SP] = 0.4, [SPW] = 0.8, [AR] = 0.03, [DPS] = 2 },
    MAGE = { [IN] = 1, [SP] = 0.5, [ST] = 0.6, [SPW] = 1 },
    WARLOCK = { [IN] = 0.8, [ST] = 0.8, [SP] = 0.3, [SPW] = 1 },
    DRUID = { [IN] = 0.8, [A_] = 0.6, [S] = 0.4, [ST] = 0.6, [SP] = 0.6, [SPW] = 0.8, [AP] = 0.4, [AR] = 0.02, [DPS] = 2 },
}
local FALLBACK = { [S] = 1, [A_] = 1, [ST] = 1, [IN] = 1, [SP] = 1, [AR] = 0.03, [DPS] = 3 }

function Auction.MeInfo()
    local name = G.UnitName and G.UnitName("player") or "?"
    -- leerer Realmname vom Spiel zaehlt nicht (0.12.3, Forever_Failure F-37)
    local realm = (FW.Util and FW.Util.RealmName and FW.Util.RealmName()) or (G.GetRealmName and G.GetRealmName()) or ""
    local className, token
    if G.UnitClass then className, token = G.UnitClass("player") end
    return { key = tostring(name) .. "-" .. tostring(realm), name = name, class = Str(className) or "?", token = token,
        level = Num(G.UnitLevel and G.UnitLevel("player")) or 1 }
end

-- Berufe: { { name, rank, max } }
function Auction.MyProfessions()
    local out, seen = {}, {}
    local function Add(name, rank, max)
        name = Str(name)
        if name and not seen[name] and Num(rank) then seen[name] = true; out[#out + 1] = { name = name, rank = rank, max = Num(max) or rank } end
    end
    if G.GetProfessions and G.GetProfessionInfo then
        local ok, a, b, c, d, e = pcall(G.GetProfessions)
        if ok then
            for _, idx in ipairs({ a, b, c, d, e }) do
                if idx then
                    local ok2, name, _, rank, max = pcall(G.GetProfessionInfo, idx)
                    if ok2 then Add(name, rank, max) end
                end
            end
        end
    end
    if #out == 0 and G.GetNumSkillLines and G.GetSkillLineInfo then
        local okN, n = pcall(G.GetNumSkillLines)
        n = okN and Num(n) or 0
        for i = 1, n do
            local ok, name, header, _, rank, _, _, max = pcall(G.GetSkillLineInfo, i)
            if ok and not header and Num(max) and max >= 75 then Add(name, rank, max) end
        end
    end
    return out
end

local function MeDB()
    local db = Auction.db
    if not db then return {} end
    db.me = db.me or {}
    local info = Auction.MeInfo()
    local m = db.me[info.key]
    if not m then
        m = { weights = {}, weapons = {}, range = 5, ahead = 25 }
        local def = DEFAULTS[info.token or ""] or FALLBACK
        for k, v in pairs(def) do m.weights[k] = v end
        db.me[info.key] = m
    end
    return m
end
Auction.MeSettings = MeDB

local function ApplyClassDefaults()
    local m = MeDB()
    local info = Auction.MeInfo()
    local def = DEFAULTS[info.token or ""] or FALLBACK
    m.weights = {}
    for k, v in pairs(def) do m.weights[k] = v end
end

------------------------------------------------------------------------
-- Ausruestung
------------------------------------------------------------------------

-- Platz im Inventar: Liste der Plaetze, mit denen verglichen wird; mode "min" = schlechtester, "sum" = alle zusammen
local SLOTS = {
    INVTYPE_HEAD = { { 1 } }, INVTYPE_NECK = { { 2 } }, INVTYPE_SHOULDER = { { 3 } }, INVTYPE_CHEST = { { 5 } }, INVTYPE_ROBE = { { 5 } },
    INVTYPE_WAIST = { { 6 } }, INVTYPE_LEGS = { { 7 } }, INVTYPE_FEET = { { 8 } }, INVTYPE_WRIST = { { 9 } }, INVTYPE_HAND = { { 10 } },
    INVTYPE_FINGER = { { 11, 12 }, "min" }, INVTYPE_TRINKET = { { 13, 14 }, "min" }, INVTYPE_CLOAK = { { 15 } },
    INVTYPE_WEAPON = { { 16 } }, INVTYPE_WEAPONMAINHAND = { { 16 } }, INVTYPE_2HWEAPON = { { 16, 17 }, "sum" },
    INVTYPE_SHIELD = { { 17 } }, INVTYPE_WEAPONOFFHAND = { { 17 } }, INVTYPE_HOLDABLE = { { 17 } },
    INVTYPE_RANGED = { { 18 } }, INVTYPE_RANGEDRIGHT = { { 18 } }, INVTYPE_THROWN = { { 18 } }, INVTYPE_RELIC = { { 18 } },
}

-- Gelesene Werte bleiben fuer die Sitzung erhalten: das Spiel gibt Itemdaten zwischendurch wieder frei oder liefert
-- sie noch leer. Ohne Merken wechselte die Trefferzahl bei jeder Suche (leere Werte zaehlten als 0).
local infoCache, statsCache = {}, {}

local function ItemInfoFull(id)
    local c = infoCache[id]
    if c then return c end
    local fn = (G.C_Item and G.C_Item.GetItemInfo) or G.GetItemInfo
    if not fn then return nil end
    local ok, name, link, quality, ilvl, minLevel, _, _, _, equipLoc = pcall(fn, id)
    if ok and Str(name) then
        c = { name = name, link = Str(link), quality = Num(quality), ilvl = Num(ilvl), minLevel = Num(minLevel) or 0, equipLoc = Str(equipLoc) }
        infoCache[id] = c
        return c
    end
    if G.C_Item and G.C_Item.RequestLoadItemDataByID then pcall(G.C_Item.RequestLoadItemDataByID, id) end
    return nil
end

-- Werte eines Items; nil, wenn (noch) keine gelesen werden koennen (leere Tabelle = noch nicht geladen)
local function ItemStats(link)
    if not link then return nil end
    local c = statsCache[link]
    if c then return c end
    local fn = (G.C_Item and G.C_Item.GetItemStats) or G.GetItemStats
    if not fn then return nil end
    local ok, t = pcall(fn, link)
    if not ok or type(t) ~= "table" or next(t) == nil then return nil end
    statsCache[link] = t
    return t
end

local function Score(stats, w)
    if not stats then return nil end
    local total = 0
    for _, s in ipairs(STATS) do
        local wt = w[s.key]
        if wt and wt ~= 0 then
            local v = Num(stats[s.key])
            if not v and s.alias then
                for _, a in ipairs(s.alias) do v = math.max(v or 0, Num(stats[a]) or 0) end
            end
            if v then total = total + v * wt end
        end
    end
    return total
end

local function EquippedScore(slotInfo, w, cache)
    local slots, mode = slotInfo[1], slotInfo[2]
    local vals = {}
    for _, sl in ipairs(slots) do
        local v = cache[sl]
        if v == nil then
            v = 0
            local link = G.GetInventoryItemLink and G.GetInventoryItemLink("player", sl)
            if link and not Secret(link) then
                v = Score(ItemStats(link), w)
                if v == nil then cache[sl] = false; return nil end -- getragenes Item noch nicht lesbar: nicht raten
            end
            cache[sl] = v
        end
        if v == false then return nil end
        vals[#vals + 1] = v
    end
    if mode == "min" then return math.min(unpack(vals)) end
    if mode == "sum" then local t = 0 for _, v in ipairs(vals) do t = t + v end return t end
    return vals[1]
end

-- Hoechste tragbare Stoffart: 1 Stoff, 2 Leder, 3 Kette, 4 Platte
local function MaxArmor(token, level)
    if token == "WARRIOR" or token == "PALADIN" then return level >= 40 and 4 or 3 end
    if token == "HUNTER" or token == "SHAMAN" then return level >= 40 and 3 or 2 end
    if token == "ROGUE" or token == "DRUID" then return 2 end
    return 1
end
local SHIELD = { WARRIOR = true, PALADIN = true, SHAMAN = true }

local function Price(id)
    local l = Auction.Latest(id)
    return l and l.min or nil, l
end

-- Suche Ausruestung -> Liste { id, name, link, quality, slot, minLevel, score, eq, gain, price, value, tag }, Zaehler
function Auction.MeSearchGear()
    local me, m = Auction.MeInfo(), MeDB()
    local out, noStats, loading = {}, 0, 0
    local eqCache = {}
    local maxArmor = MaxArmor(me.token, me.level)
    local anyWeapon = next(m.weapons) ~= nil
    m.armor = m.armor or {}
    local anyArmor = next(m.armor) ~= nil
    local lo, hi = me.level - (m.range or 5), me.level + (m.range or 5)
    for id in pairs(Auction.Realm().items) do
        local cls, sub = Auction.ItemClassOf(id)
        if cls == 2 or cls == 4 then
            local price = Price(id)
            if price and price > 0 then
                local info = ItemInfoFull(id)
                if not info then loading = loading + 1
                elseif info.minLevel >= lo and info.minLevel <= hi and info.equipLoc and SLOTS[info.equipLoc] then
                    local ok = true
                    if cls == 2 then
                        ok = (not anyWeapon) or m.weapons[sub] == true
                        if info.equipLoc == "INVTYPE_SHIELD" and not SHIELD[me.token or ""] then ok = false end
                    else
                        if info.equipLoc == "INVTYPE_SHIELD" or sub == 6 then ok = SHIELD[me.token or ""] == true
                        elseif info.equipLoc ~= "INVTYPE_CLOAK" and sub >= 1 and sub <= 4 then
                            if sub > maxArmor then ok = false
                            elseif anyArmor and m.armor[sub] ~= true then ok = false end
                        end
                    end
                    if ok then
                        local score = Score(ItemStats(info.link or ("item:" .. id)), m.weights)
                        if not score then noStats = noStats + 1
                        else
                            local eq = EquippedScore(SLOTS[info.equipLoc], m.weights, eqCache)
                            local gain = eq and (score - eq) or 0
                            if not eq then loading = loading + 1
                            elseif gain > 0.0001 then
                                out[#out + 1] = { id = id, name = info.name, quality = info.quality, slot = info.equipLoc, minLevel = info.minLevel,
                                    score = score, eq = eq, gain = gain, price = price, value = price / gain }
                            end
                        end
                    end
                end
            end
        end
    end
    -- Markierung: die groessten Verbesserungen und das beste Preis-Leistungs-Verhaeltnis
    table.sort(out, function(a, b) return a.gain > b.gain end)
    for i = 1, math.min(3, #out) do out[i].tag = "best" end
    local byValue = {}
    for _, r in ipairs(out) do byValue[#byValue + 1] = r end
    table.sort(byValue, function(a, b) return a.value < b.value end)
    for i = 1, math.min(3, #byValue) do
        byValue[i].tag = byValue[i].tag and "both" or "cheap"
    end
    return out, { noStats = noStats, loading = loading }
end

------------------------------------------------------------------------
-- Berufe
------------------------------------------------------------------------

local tipFrame
local recipeCache = {}

local function TooltipLines(id)
    local lines = {}
    if G.C_TooltipInfo and G.C_TooltipInfo.GetItemByID then
        local ok, data = pcall(G.C_TooltipInfo.GetItemByID, id)
        if ok and type(data) == "table" and type(data.lines) == "table" then
            for _, ln in ipairs(data.lines) do
                local t = Str(ln.leftText)
                if t then lines[#lines + 1] = t end
            end
        end
    end
    if #lines == 0 and G.CreateFrame and G.GameTooltip then
        if not tipFrame then
            local ok, f = pcall(G.CreateFrame, "GameTooltip", "FWAuctionScanTip", G.UIParent, "GameTooltipTemplate")
            if ok then tipFrame = f end
        end
        if tipFrame then
            pcall(tipFrame.SetOwner, tipFrame, G.UIParent, "ANCHOR_NONE")
            local ok = pcall(tipFrame.SetHyperlink, tipFrame, "item:" .. id)
            if ok then
                local n = tipFrame.NumLines and tipFrame:NumLines() or 0
                for i = 1, n do
                    local fs = G["FWAuctionScanTipTextLeft" .. i]
                    local t = fs and Str(fs:GetText())
                    if t then lines[#lines + 1] = t end
                end
            end
        end
    end
    return lines
end

local function SkillPattern()
    local p = Str(G.ITEM_MIN_SKILL)
    if p then
        -- nummerierte Platzhalter ("%1$s (%2$d)") zuerst zu "%s (%d)": sonst entsteht ein ungueltiges Muster und die
        -- Rezeptsuche brach mit einem Lua-Fehler ab (0.12.1)
        p = string.gsub(p, "%%%d+%$([sd])", "%%%1")
        p = string.gsub(p, "([%(%)%.%[%]%*%+%-%?%^%$])", "%%%1")
        p = string.gsub(p, "%%s", "(.+)")
        p = string.gsub(p, "%%d", "(%%d+)")
        return p
    end
    return nil
end

-- Rezept lesen: { skill, prof, known } ; nil, solange der Tooltip nichts liefert
function Auction.RecipeInfo(id)
    local c = recipeCache[id]
    if c then return c end
    local lines = TooltipLines(id)
    if #lines == 0 then
        if G.C_Item and G.C_Item.RequestLoadItemDataByID then pcall(G.C_Item.RequestLoadItemDataByID, id) end
        return nil
    end
    local pat = SkillPattern()
    local known = Str(G.ITEM_SPELL_KNOWN) or "Already known"
    local skill, prof, isKnown
    for _, t in ipairs(lines) do
        if t == known or string.find(t, "Bereits bekannt", 1, true) then isKnown = true end
        if not skill then
            local a, b
            if pat then
                local okM, x, y = pcall(string.match, t, pat)
                if okM then a, b = x, y end
            end
            if not a then a, b = string.match(t, "^Benötigt (.+) %((%d+)%)") end
            if not a then a, b = string.match(t, "^Requires (.+) %((%d+)%)") end
            if a and tonumber(b) then prof, skill = a, tonumber(b) end
        end
    end
    c = { skill = skill, prof = prof, known = isKnown == true }
    -- nur merken, wenn der Tooltip vollstaendig war (Skill gefunden oder schon bekannt). Ein halb geladener Tooltip
    -- wurde frueher als "kein Skill" gemerkt, das Rezept fehlte dann bis zum /reload (0.12.0).
    if skill or isKnown then
        recipeCache[id] = c
    elseif G.C_Item and G.C_Item.RequestLoadItemDataByID then
        pcall(G.C_Item.RequestLoadItemDataByID, id)
    end
    return c
end

local function SameProf(a, b)
    a, b = string.lower(a or ""), string.lower(b or "")
    if a == "" or b == "" then return false end
    return a == b or string.find(a, b, 1, true) ~= nil or string.find(b, a, 1, true) ~= nil
end

-- Rezepte, die der Charakter noch nicht kann: Liste { id, name, prof, skill, rank, price, minLevel }, Zaehler
function Auction.MeSearchRecipes()
    local m = MeDB()
    local profs = Auction.MyProfessions()
    local out, noTip = {}, 0
    if #profs == 0 then return out, { noProf = true, noTip = 0 }, profs end
    for id in pairs(Auction.Realm().items) do
        local cls = Auction.ItemClassOf(id)
        if cls == 9 then
            local price = Price(id)
            if price and price > 0 then
                local rec = Auction.RecipeInfo(id)
                if not rec or (not rec.skill and not rec.known) then noTip = noTip + 1
                elseif not rec.known and rec.skill then
                    for _, p in ipairs(profs) do
                        if SameProf(p.name, rec.prof) and rec.skill <= p.rank + (m.ahead or 25) then
                            out[#out + 1] = { id = id, name = Auction.ItemName(id), prof = p.name, skill = rec.skill, rank = p.rank, price = price }
                            break
                        end
                    end
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.prof ~= b.prof then return a.prof < b.prof end
        if a.skill ~= b.skill then return a.skill < b.skill end
        return a.price < b.price
    end)
    return out, { noTip = noTip }, profs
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
    function box:SetText(t) e:SetText(t) end
    return box
end

local function Colour(t, r, g, b, a)
    if t.SetColorTexture then t:SetColorTexture(r, g, b, a or 1) else t:SetTexture(r, g, b, a or 1) end
end

local function Tip(self)
    if not self.id or not G.GameTooltip then return end
    Auction.TipOwner(self)
    local ok = G.GameTooltip.SetHyperlink and pcall(G.GameTooltip.SetHyperlink, G.GameTooltip, "item:" .. self.id)
    if not ok then G.GameTooltip:AddLine("#" .. tostring(self.id)) end
    G.GameTooltip:Show()
end

local function SlotText(equipLoc)
    return Str(G[equipLoc]) or tostring(equipLoc or "")
end

local function NumText(v)
    if v >= 100 then return string.format("%d", math.floor(v + 0.5)) end
    return string.format("%.1f", v)
end

function Auction.BuildMePage(parent)
    local L = FW.L
    local page = CreateFrame("Frame", nil, parent)
    local mode = "gear"
    local rows = {}
    local results, extra, profs, searched = {}, {}, {}, false
    local sortKey, sortDesc = "gain", true
    local dirty, dirtyAt = false, 0
    local retries = 0

    ---------------- Kopfzeile
    local bGear, bProf
    local function Colours()
        bGear:SetStyle(mode == "gear" and "primary" or "default")
        bProf:SetStyle(mode == "prof" and "primary" or "default")
    end
    bGear = UI.CreateButton(page, L.ME_GEAR, 110, 24, function() mode = "gear"; results = {}; searched = false; page.Update() end)
    bGear:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    bProf = UI.CreateButton(page, L.ME_PROF, 110, 24, function() mode = "prof"; results = {}; searched = false; page.Update() end)
    bProf:SetPoint("LEFT", bGear, "RIGHT", 6, 0)
    local bSearch = UI.CreateButton(page, L.ME_SEARCH, 140, 24, function() page.Search(true) end, "primary")
    bSearch:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, 0)
    local bSet = UI.CreateButton(page, L.ME_SETTINGS, 120, 24, function() if page.panel:IsShown() then page.panel:Hide() else page.panel:Show() end end)
    bSet:SetPoint("RIGHT", bSearch, "LEFT", -6, 0)

    local me = UI.CreateLabel(page, "", { size = 12 })
    me:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -32)
    me:SetPoint("RIGHT", page, "RIGHT", 0, 0)
    me:SetWordWrap(false)
    me:SetJustifyH("LEFT")
    local info = UI.CreateLabel(page, "", { size = 11, color = "textDim" })
    info:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -50)
    info:SetPoint("RIGHT", page, "RIGHT", 0, 0)
    info:SetWordWrap(false)
    info:SetJustifyH("LEFT")

    ---------------- Spaltenkoepfe
    local heads = {}
    local function Head(key, w)
        local b = UI.CreateButton(page, "", w, 20, function()
            if mode ~= "gear" or key == "buy" then return end
            if sortKey == key then sortDesc = not sortDesc else sortKey, sortDesc = key, (key ~= "slot") end
            page.Update()
        end)
        heads[key] = b
        return b
    end
    local hBuy = Head("buy", 62); hBuy:Hide()
    local hValue = Head("value", 96); hValue:SetPoint("TOPRIGHT", page, "TOPRIGHT", -68, -74)
    local hPrice = Head("price", 96); hPrice:SetPoint("RIGHT", hValue, "LEFT", -2, 0)
    local hGain = Head("gain", 90); hGain:SetPoint("RIGHT", hPrice, "LEFT", -2, 0)
    local hLevel = Head("minLevel", 56); hLevel:SetPoint("RIGHT", hGain, "LEFT", -2, 0)
    local hSlot = Head("slot", 110); hSlot:SetPoint("RIGHT", hLevel, "LEFT", -2, 0)
    local hName = Head("name", 120); hName:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -74)

    local scroll = UI.CreateScrollFrame(page)
    scroll:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -98)
    scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)

    local function GetRow(i)
        local r = rows[i]
        if r then return r end
        r = CreateFrame("Frame", nil, scroll.child)
        r:SetHeight(ROW_H)
        r.tint = r:CreateTexture(nil, "BACKGROUND")
        r.tint:SetAllPoints(r)
        r.tint:Hide()
        r.buy = UI.CreateButton(r, L.DEAL_SHOW, 60, 18, function(_, btn)
            if btn == "RightButton" then return end   -- Rechtsklick: Einkaufsliste (unten)
            local d = r.data
            if d and Auction.ShowInAH then Auction.ShowInAH(d.id) end
        end)
        -- Rechtsklick: auf die Einkaufsliste (0.13.0)
        if r.buy.RegisterForClicks then r.buy:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
        r.buy:HookScript("OnClick", function(_, btn)
            local id = r.data and r.data.id
            if btn == "RightButton" and id and Auction.Shop then Auction.Shop.AddItemID(id) end
        end)
        if UI.AttachTooltip then UI.AttachTooltip(r.buy, function() return FW.L.DEAL_SHOW end, function() return FW.L.SHOW_TIP end) end
        r.buy:SetPoint("RIGHT", r, "RIGHT", -2, 0)
        r.value = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" }); r.value:SetPoint("RIGHT", r.buy, "LEFT", -6, 0); r.value:SetWidth(96)
        r.price = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" }); r.price:SetPoint("RIGHT", r.value, "LEFT", -2, 0); r.price:SetWidth(96)
        r.gain = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" }); r.gain:SetPoint("RIGHT", r.price, "LEFT", -2, 0); r.gain:SetWidth(90)
        r.level = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" }); r.level:SetPoint("RIGHT", r.gain, "LEFT", -2, 0); r.level:SetWidth(56)
        r.slot = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" }); r.slot:SetPoint("RIGHT", r.level, "LEFT", -2, 0); r.slot:SetWidth(110)
        r.name = UI.CreateLabel(r, "", { size = 12 })
        r.name:SetPoint("LEFT", r, "LEFT", 2, 0)
        r.name:SetPoint("RIGHT", r.slot, "LEFT", -4, 0)
        r.name:SetWordWrap(false)
        r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetAllPoints(r); Colour(r.hl, 1, 1, 1, 0.12); r.hl:Hide()
        r:EnableMouse(true)
        r:SetScript("OnEnter", function(self) if self.isHeader then return end self.hl:Show() Tip(self) end)
        r:SetScript("OnLeave", function(self) self.hl:Hide() if G.GameTooltip then G.GameTooltip:Hide() end end)
        rows[i] = r
        return r
    end

    local function SetHeaders()
        if mode == "gear" then
            hName:SetLabel(L.DEAL_COL_NAME); hSlot:SetLabel(L.ME_COL_SLOT); hLevel:SetLabel(L.ME_COL_LEVEL)
            hGain:SetLabel(L.ME_COL_GAIN); hPrice:SetLabel(L.MKT_COL_PRICE); hValue:SetLabel(L.ME_COL_VALUE)
        else
            hName:SetLabel(L.DEAL_COL_NAME); hSlot:SetLabel(L.ME_COL_PROF); hLevel:SetLabel(L.ME_COL_SKILL)
            hGain:SetLabel(L.ME_COL_MYSKILL); hPrice:SetLabel(L.MKT_COL_PRICE); hValue:SetLabel("")
        end
    end

    local function ShowRows(list)
        local n = math.min(#list, MAX_ROWS)
        for i = 1, n do
            local d = list[i]
            local r = GetRow(i)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", scroll.child, "TOPLEFT", 0, -(i - 1) * ROW_H)
            r:SetPoint("TOPRIGHT", scroll.child, "TOPRIGHT", 0, -(i - 1) * ROW_H)
            r.data, r.id, r.isHeader = d, d.id, d.header == true
            if d.header then
                r.tint:Show(); Colour(r.tint, 0.78, 0.6, 0.24, 0.20)
                r.name:SetText("|cffe6c26e" .. d.text .. "|r")
                r.slot:SetText(""); r.level:SetText(""); r.gain:SetText(""); r.price:SetText(""); r.value:SetText("")
                r.buy:Hide()
            else
                r.buy:Show()
                if d.tag == "best" or d.tag == "both" then r.tint:Show(); Colour(r.tint, 0.9, 0.75, 0.2, 0.18)
                elseif d.tag == "cheap" then r.tint:Show(); Colour(r.tint, 0.3, 0.8, 0.35, 0.16)
                else r.tint:Hide() end
                local tag = ""
                if d.tag == "best" then tag = "|cffffd100[" .. L.ME_BEST .. "]|r "
                elseif d.tag == "cheap" then tag = "|cff66dd66[" .. L.ME_CHEAP .. "]|r "
                elseif d.tag == "both" then tag = "|cffffd100[" .. L.ME_BEST .. " + " .. L.ME_CHEAP .. "]|r " end
                r.name:SetText(tag .. Auction.ColorName(d.id, d.name, d.quality))
                r.price:SetText(Auction.Money(d.price))
                if mode == "gear" then
                    r.slot:SetText(SlotText(d.slot))
                    r.level:SetText(tostring(d.minLevel))
                    r.gain:SetText("|cff66dd66+" .. NumText(d.gain) .. "|r")
                    r.value:SetText(Auction.Money(math.floor(d.value + 0.5)))
                else
                    r.slot:SetText(d.prof)
                    r.level:SetText(tostring(d.skill))
                    r.gain:SetText(tostring(d.rank))
                    r.value:SetText("")
                end
            end
            r:Show()
        end
        for i = n + 1, #rows do rows[i]:Hide() end
        scroll:SetContentHeight(math.max(n * ROW_H, 10))
    end

    function page.Update()
        dirty = false
        Colours(); SetHeaders()
        local mi = Auction.MeInfo()
        local t = string.format(L.ME_CHAR, mi.class, mi.level)
        local pf = Auction.MyProfessions()
        if #pf > 0 then
            local parts = {}
            for _, p in ipairs(pf) do parts[#parts + 1] = string.format("%s %d", p.name, p.rank) end
            t = t .. "  |  " .. table.concat(parts, ", ")
        end
        me:SetText(t)
        if not searched then
            info:SetText(L.ME_NOTYET)
            ShowRows({})
            return
        end
        if mode == "gear" then
            local list = results
            table.sort(list, function(a, b)
                local x, y
                if sortKey == "slot" then x, y = SlotText(a.slot), SlotText(b.slot) else x, y = a[sortKey], b[sortKey] end
                if x == y then return a.id < b.id end
                if sortDesc then return x > y end
                return x < y
            end)
            ShowRows(list)
            info:SetText(#list == 0 and L.ME_NONE or string.format(L.ME_GEAR_INFO, #list, extra.noStats or 0, extra.loading or 0))
        else
            local list, lastProf, lastBand = {}, nil, nil
            for _, r in ipairs(results) do
                if r.prof ~= lastProf then
                    lastProf, lastBand = r.prof, nil
                    list[#list + 1] = { header = true, text = string.format(L.ME_HEAD_PROF, r.prof, r.rank) }
                end
                local band = math.floor((r.skill - 1) / 25)
                if band ~= lastBand then
                    lastBand = band
                    list[#list + 1] = { header = true, text = "    " .. string.format(L.ME_BAND, band * 25 + 1, band * 25 + 25) }
                end
                list[#list + 1] = r
            end
            ShowRows(list)
            if extra.noProf then info:SetText(L.ME_NO_PROF)
            else info:SetText(#results == 0 and L.ME_NONE or string.format(L.ME_PROF_INFO, #results, extra.noTip or 0)) end
        end
    end

    function page.Search(manual)
        if manual then retries = 0 else retries = retries + 1 end
        searched = true
        -- Fehler zeigen statt still abzubrechen (vorher blieb dann der Hinweis "druecke Jetzt suchen" stehen; 0.12.1)
        local ok, err = pcall(function()
            if mode == "gear" then results, extra = Auction.MeSearchGear()
            else results, extra, profs = Auction.MeSearchRecipes() end
        end)
        if not ok then
            results, extra = {}, {}
            Log("Fuer mich: Suche fehlgeschlagen: " .. tostring(err))
            page.Update()
            info:SetText("|cffff6060" .. string.format(L.ME_SEARCH_ERROR, tostring(err)) .. "|r")
            return
        end
        page.Update()
    end

    ---------------- Einstellungen
    local panel = UI.CreatePanel(page, "card", "bronze")
    panel:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -74)
    panel:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    panel:SetFrameStrata("DIALOG")
    panel:Hide()
    page.panel = panel
    local wEdits = {}
    local function Lbl(text, x, y, opts) local f = UI.CreateLabel(panel, text, opts or { size = 12 }); f:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y); return f end
    Lbl(L.ME_WEIGHTS, 14, -12, { font = "heading", size = 13, color = "goldLight" })
    for i, s in ipairs(STATS) do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local x, y = 14 + col * 200, -44 - row * 30
        Lbl(StatLabel(s), x, y - 4)
        local e = Edit(panel, 56, 22)
        e:SetPoint("TOPLEFT", panel, "TOPLEFT", x + 110, y)
        e.onChange = function()
            local v = tonumber((string.gsub(e:GetText(), ",", "."))) or 0
            MeDB().weights[s.key] = math.max(0, math.min(100, v))
        end
        wEdits[s.key] = e
    end
    local bSug = UI.CreateButton(panel, L.ME_SUGGEST, 240, 24, function() ApplyClassDefaults(); page.panel.Refresh() end)
    bSug:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -44 - 6 * 30 - 6)

    Lbl(L.ME_WEAPONS, 440, -12, { font = "heading", size = 13, color = "goldLight" })
    local wBoxes = {}
    local WEAPON_SUBS = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18, 19, 20 }
    for i, sub in ipairs(WEAPON_SUBS) do
        local fn = (G.C_Item and G.C_Item.GetItemSubClassInfo) or G.GetItemSubClassInfo
        local ok, nm = false, nil
        if fn then ok, nm = pcall(fn, 2, sub) end
        nm = (ok and Str(nm)) or ("#" .. sub)
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local cb = UI.CreateCheckbox(panel, nm, function() return MeDB().weapons[sub] == true end, function(on)
            MeDB().weapons[sub] = on and true or nil
        end)
        cb:SetPoint("TOPLEFT", panel, "TOPLEFT", 440 + col * 190, -40 - row * 26)
        wBoxes[#wBoxes + 1] = cb
    end

    Lbl(L.ME_GENERAL, 840, -12, { font = "heading", size = 13, color = "goldLight" })
    Lbl(L.ME_RANGE, 840, -44)
    local rangeDD = UI.CreateDropdown(panel, 100, 24, {
        getOptions = function() local l = {} for _, v in ipairs({ 0, 1, 2, 3, 5, 8, 10 }) do l[#l + 1] = { value = v, text = "± " .. v } end return l end,
        textOf = function(v) return "± " .. tostring(v) end,
        onChange = function(v) MeDB().range = v end,
    })
    rangeDD:SetPoint("TOPLEFT", panel, "TOPLEFT", 840, -64)
    Lbl(L.ME_AHEAD, 840, -104)
    local aheadDD = UI.CreateDropdown(panel, 100, 24, {
        getOptions = function() local l = {} for _, v in ipairs({ 0, 10, 25, 50, 75 }) do l[#l + 1] = { value = v, text = "+ " .. v } end return l end,
        textOf = function(v) return "+ " .. tostring(v) end,
        onChange = function(v) MeDB().ahead = v end,
    })
    aheadDD:SetPoint("TOPLEFT", panel, "TOPLEFT", 840, -124)
    Lbl(L.ME_ARMOR, 840, -172, { font = "heading", size = 13, color = "goldLight" })
    local aBoxes = {}
    local ARMOR_FB = { [1] = "Stoff", [2] = "Leder", [3] = "Kette", [4] = "Platte" }
    for sub = 1, 4 do
        local fn = (G.C_Item and G.C_Item.GetItemSubClassInfo) or G.GetItemSubClassInfo
        local ok, nm = false, nil
        if fn then ok, nm = pcall(fn, 4, sub) end
        nm = (ok and Str(nm)) or ARMOR_FB[sub]
        local cb = UI.CreateCheckbox(panel, nm, function() local a = MeDB().armor; return a ~= nil and a[sub] == true end, function(on)
            local d = MeDB(); d.armor = d.armor or {}
            d.armor[sub] = on and true or nil
        end)
        cb:SetPoint("TOPLEFT", panel, "TOPLEFT", 840, -196 - (sub - 1) * 26)
        cb.sub = sub
        aBoxes[#aBoxes + 1] = cb
    end
    local bDone = UI.CreateButton(panel, L.ME_DONE, 120, 26, function() panel:Hide() page.Search(true) end, "primary")   -- Fertig sucht gleich (0.12.1)
    bDone:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -14, 12)

    function panel.Refresh()
        local m = MeDB()
        for _, s in ipairs(STATS) do
            local v = m.weights[s.key] or 0
            wEdits[s.key]:SetText(v == 0 and "0" or tostring(v))
        end
        for _, cb in ipairs(wBoxes) do if cb.Refresh then cb:Refresh() end end
        local mi = Auction.MeInfo()
        local maxA = MaxArmor(mi.token, mi.level)
        for _, cb in ipairs(aBoxes) do
            if cb.sub > maxA then cb:Hide(); m.armor = m.armor or {}; m.armor[cb.sub] = nil
            else cb:Show(); if cb.Refresh then cb:Refresh() end end
        end
        rangeDD:SetValue(m.range or 5)
        aheadDD:SetValue(m.ahead or 25)
    end
    panel:SetScript("OnShow", function() panel.Refresh() end)

    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function()
        -- nur nachladen, solange bei der letzten Suche noch Items fehlten (sonst springt die Liste bei jedem Fremd-Ereignis)
        if searched and page:IsVisible() and ((extra.loading or 0) > 0 or (extra.noTip or 0) > 0) and retries < 12 then dirty, dirtyAt = true, Now() end
    end)
    page:SetScript("OnUpdate", function()
        if dirty and Now() - dirtyAt > 1.5 then page.Search() end
    end)
    page:SetScript("OnShow", function() page.Update() end)
    return page
end

------------------------------------------------------------------------
-- Lesetest: /fwauction charprobe
------------------------------------------------------------------------

function Auction.CharProbe()
    local mi = Auction.MeInfo()
    Log(string.format("--- Charakter-Test: %s, Klasse %s (%s), Stufe %d ---", tostring(mi.name), tostring(mi.class), tostring(mi.token), mi.level))
    for _, p in ipairs(Auction.MyProfessions()) do Log(string.format("Beruf: %s %d/%d", p.name, p.rank, p.max)) end
    local g, r = 0, 0
    for id in pairs(Auction.Realm().items) do
        local cls, sub = Auction.ItemClassOf(id)
        if (cls == 2 or cls == 4) and g < 4 then
            local info = ItemInfoFull(id)
            if info then
                g = g + 1
                local st = ItemStats(info.link or ("item:" .. id))
                local keys = {}
                if st then for k, v in pairs(st) do keys[#keys + 1] = tostring(k) .. "=" .. tostring(Num(v)) end end
                Log(string.format("Ausruestung %d: %s, Stufe %d, Platz %s, Unterklasse %s, Werte: %s", id, info.name, info.minLevel, tostring(info.equipLoc), tostring(sub), table.concat(keys, ", ")))
            end
        elseif cls == 9 and r < 4 then
            local lines = TooltipLines(id)
            if #lines > 0 then
                r = r + 1
                local rec = Auction.RecipeInfo(id)
                Log(string.format("Rezept %d (%s): Skill %s, Beruf %s, bekannt %s, Zeilen: %s", id, tostring(Auction.ItemName(id)), tostring(rec and rec.skill), tostring(rec and rec.prof), tostring(rec and rec.known), table.concat(lines, " | ")))
            end
        end
    end
    if g == 0 then Log("Keine Ausruestung mit lesbaren Daten gefunden") end
    if r == 0 then Log("Kein Rezept mit lesbarem Tooltip gefunden") end
end

-- /fwauction rezepte (0.12.0): jedes Rezept aus den Scandaten mit Grund, warum es (nicht) unter "Fuer mich" steht.
-- Rueckgabe: Liste { id, name, reason, skill, prof } ; reason: "ok" | "notip" | "known" | "prof" | "high" | "noprice"
function Auction.RecipeDiag()
    local m = MeDB()
    local profs = Auction.MyProfessions()
    local out = {}
    for id in pairs(Auction.Realm().items) do
        if Auction.ItemClassOf(id) == 9 then
            local price = Price(id)
            local rec = Auction.RecipeInfo(id)
            local reason
            if not (price and price > 0) then reason = "noprice"
            elseif not rec or (not rec.skill and not rec.known) then reason = "notip"
            elseif rec.known then reason = "known"
            else
                reason = "prof"
                for _, p in ipairs(profs) do
                    if SameProf(p.name, rec.prof) then
                        reason = (rec.skill <= p.rank + (m.ahead or 25)) and "ok" or "high"
                        break
                    end
                end
            end
            out[#out + 1] = { id = id, name = Auction.ItemName(id), reason = reason, skill = rec and rec.skill, prof = rec and rec.prof }
        end
    end
    table.sort(out, function(a, b) if a.reason ~= b.reason then return a.reason < b.reason end return a.id < b.id end)
    return out, profs
end

function Auction.RecipeProbe()
    local list, profs = Auction.RecipeDiag()
    local m = MeDB()
    local pl = {}
    for _, p in ipairs(profs) do pl[#pl + 1] = p.name .. " " .. p.rank end
    Log(string.format("--- Rezepte im Scan: %d, Berufe: %s, Vorlauf +%d ---", #list, table.concat(pl, ", "), m.ahead or 25))
    local count = {}
    for _, e in ipairs(list) do
        count[e.reason] = (count[e.reason] or 0) + 1
        Log(string.format("Rezept %d (%s): %s, Beruf %s, Skill %s", e.id, tostring(e.name), e.reason, tostring(e.prof), tostring(e.skill)))
    end
    local parts = {}
    for _, k in ipairs({ "ok", "high", "prof", "known", "notip", "noprice" }) do parts[#parts + 1] = k .. " " .. (count[k] or 0) end
    local sum = table.concat(parts, ", ")
    Log("Summe: " .. sum)
    return sum
end

local prevSlash = G.SlashCmdList and G.SlashCmdList["FREEWOODAUCTION"]
G.SlashCmdList = G.SlashCmdList or {}
G.SlashCmdList["FREEWOODAUCTION"] = function(msg)
    if string.lower(tostring(msg or "")) == "rezepte" then
        local sum = Auction.RecipeProbe()
        FW:Print(string.format(FW.L.ME_RECIPE_PROBE, sum))
    elseif string.lower(tostring(msg or "")) == "charprobe" then
        Auction.CharProbe()
        FW:Print("Charakter-Test steht im Protokoll (nach /reload in SavedVariables).")
    elseif prevSlash then
        prevSlash(msg)
    end
end

-- Einstellungen von "Fuer mich" unter "Name-" (leerer Realm) in den richtigen Charakter uebernehmen (0.12.3)
function Auction.FixEmptyRealmMe()
    local U = FW.Util
    local raw = FW.db and FW.db.modules and FW.db.modules.Auction
    local realm = U and U.RealmName and U.RealmName()
    if not (raw and realm and U.FixEmptyRealmEntry) then return false end
    return U.FixEmptyRealmEntry(raw.me, "-", realm)
end
if FW.Util and FW.Util.OnRealmFix then
    FW.Util.OnRealmFix("Auktion", Auction.FixEmptyRealmMe)
end
