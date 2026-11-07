-- Freewood-Auction: Fenster "Handwerksgewinn" neben dem Berufefenster. /fwcraft oeffnet es auch von Hand.
-- Spalten: Rezept | Gewinn selbst gefarmt | Gewinn alles im AH. Klick auf eine Spaltenueberschrift sortiert.
-- UNGEPRUEFT im Spiel.

local ADDON, NS = ...

local FW = _G.Freewood
local Auction = NS and NS.Auction
local UI = FW and FW.UI
if not FW or not Auction or not UI or not Auction.CraftRecipes then
    return
end

local G = _G
local ROW_H = 20
local win, rows = nil, {}
local list, sortKey, sortDesc = {}, "farm", true
-- Schwierigkeit: Stufe -> Farbe (4 orange, 3 gelb, 2 gruen, 1 grau)
local DIFF_HEX = { [4] = "ffff8040", [3] = "ffffd24a", [2] = "ff40bf40", [1] = "ff9a978c" }
local SKILL_FILTERS = { "all", "skill", "sure" }
local dirty, dirtyAt = true, 0

local function Setting(k, d)
    local s = Auction.db and Auction.db.settings
    if s and s[k] ~= nil then return s[k] end
    return d
end

local function Set(k, v)
    if Auction.db and Auction.db.settings then Auction.db.settings[k] = v end
end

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

local function Name(rec)
    local nm = rec.name
    if rec.out then
        local ci = G.C_Item
        local n2 = ci and ci.GetItemNameByID and select(2, pcall(ci.GetItemNameByID, rec.out))
        if type(n2) == "string" and n2 ~= "" then nm = n2 end
    end
    return nm
end

local function Sorted()
    local q = string.lower(win.filter:GetText() or "")
    local onlyProfit = Setting("craftOnlyProfit", false)
    local out = {}
    for _, rec in ipairs(list) do
        local c = rec.calc
        local show = true
        if q ~= "" and not string.find(string.lower(rec.name or ""), q, 1, true) then show = false end
        if onlyProfit and not (c.profitFarm and c.profitFarm > 0) then show = false end
        local mf = Setting("craftMat", "all")
        if mf == "farm" and rec.calc.vendorKinds then show = false end
        if mf == "vendor" and not rec.calc.vendorKinds then show = false end
        local sf = Setting("craftSkill", "all")
        -- unbekannte Schwierigkeit bleibt sichtbar (sonst waere der Filter bei falscher Zuordnung leer)
        if sf == "skill" and rec.diff and rec.diff < 2 then show = false end
        if sf == "sure" and rec.diff and rec.diff < 3 then show = false end
        if show then out[#out + 1] = rec end
    end
    local function val(rec)
        local c = rec.calc
        if sortKey == "name" then return string.lower(rec.name or "") end
        if sortKey == "diff" then return rec.diff or 0 end
        if sortKey == "vend" then return c.vendorCost or 0 end
        if sortKey == "ah" then return c.profitAH end
        return c.profitFarm
    end
    table.sort(out, function(a, b)
        local x, y = val(a), val(b)
        if x == nil and y == nil then return (a.name or "") < (b.name or "") end
        if x == nil then return false end
        if y == nil then return true end
        if x == y then return (a.name or "") < (b.name or "") end
        if sortKey == "name" then return (not sortDesc) == (x < y) end
        if (sortKey == "diff" or sortKey == "vend") and x == y then return (a.name or "") < (b.name or "") end
        if sortDesc then return x > y end
        return x < y
    end)
    return out
end

local function Tooltip(self)
    local rec = self.rec
    if not rec or not G.GameTooltip then return end
    local L = FW.L
    local c = rec.calc
    local tt = G.GameTooltip
    tt:SetOwner(self, "ANCHOR_LEFT")
    tt:AddLine(rec.name or "?", 1, 0.82, 0)
    for _, m in ipairs(c.lines) do
        local nm = (FW.Watch and FW.Watch.ItemName and FW.Watch.ItemName(m.i)) or ("#" .. m.i)
        local how
        if m.src == "vendor" then how = L.CRAFT_SRC_VENDOR .. " " .. Auction.Money(m.vendorBuy)
        elseif m.src == "farm" then how = L.CRAFT_SRC_FARM .. ", AH " .. Auction.Money(m.ah)
        else how = L.CRAFT_SRC_NONE end
        tt:AddDoubleLine(string.format("%dx %s", m.n, nm), how, 1, 1, 1, 0.8, 0.8, 0.8)
    end
    tt:AddLine(" ")
    tt:AddDoubleLine(L.CRAFT_COST_FARM, Auction.Money(c.costFarm), 0.8, 0.8, 0.8, 1, 1, 1)
    tt:AddDoubleLine(L.CRAFT_COST_AH, c.unknownAH and "?" or Auction.Money(c.costAH), 0.8, 0.8, 0.8, 1, 1, 1)
    if c.outAH then tt:AddDoubleLine(L.CRAFT_SELL_AH, Auction.Money(c.outAH), 0.8, 0.8, 0.8, 1, 1, 1) end
    if c.outVendor then tt:AddDoubleLine(L.CRAFT_SELL_VENDOR, Auction.Money(c.outVendor), 0.8, 0.8, 0.8, 1, 1, 1) end
    if c.rawNet and c.rawNet > 0 then tt:AddDoubleLine(L.CRAFT_RAW, Auction.Money(c.rawNet), 0.8, 0.8, 0.8, 1, 1, 1) end
    if c.moreThanRaw then
        local good = c.moreThanRaw > 0
        tt:AddLine((good and L.CRAFT_BETTER_THAN_RAW or L.CRAFT_WORSE_THAN_RAW), good and 0.4 or 0.93, good and 0.87 or 0.4, good and 0.4 or 0.33)
    end
    tt:AddLine(string.format(L.CRAFT_CUT, Auction.CutPercent()), 0.6, 0.6, 0.6)
    if c.age and c.age > 0 then tt:AddLine(string.format(L.CRAFT_AGE, c.age), 0.9, 0.7, 0.3) end
    if c.thin then tt:AddLine(L.CRAFT_THIN, 0.9, 0.7, 0.3) end
    if c.unknownMats then tt:AddLine(L.CRAFT_UNKNOWN_MATS, 0.9, 0.7, 0.3) end
    tt:Show()
end

local function GetRow(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, win.scroll.child)
    r:SetHeight(ROW_H)
    r:EnableMouse(true)
    r.ah = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" })
    r.ah:SetPoint("RIGHT", r, "RIGHT", -2, 0)
    r.ah:SetWidth(100)
    r.farm = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" })
    r.farm:SetPoint("RIGHT", r.ah, "LEFT", -4, 0)
    r.farm:SetWidth(100)
    r.vend = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" })
    r.vend:SetPoint("RIGHT", r.farm, "LEFT", -4, 0)
    r.vend:SetWidth(84)
    r.name = UI.CreateLabel(r, "", { size = 12 })
    r.name:SetPoint("LEFT", r, "LEFT", 2, 0)
    r.name:SetPoint("RIGHT", r.vend, "LEFT", -4, 0)
    r.name:SetWordWrap(false)
    r:SetScript("OnEnter", Tooltip)
    r:SetScript("OnLeave", function() if G.GameTooltip then G.GameTooltip:Hide() end end)
    rows[i] = r
    return r
end

local function Rebuild()
    list = Auction.CraftRecipes() or {}
    dirty = false
end

local function Refresh()
    if not win or not win:IsShown() then return end
    if dirty then Rebuild() end
    local shown = Sorted()
    for i, rec in ipairs(shown) do
        local r = GetRow(i)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", win.scroll.child, "TOPLEFT", 0, -(i - 1) * ROW_H)
        r:SetPoint("TOPRIGHT", win.scroll.child, "TOPRIGHT", 0, -(i - 1) * ROW_H)
        r.rec = rec
        local hex = rec.diff and DIFF_HEX[rec.diff]
        r.name:SetText(hex and ("|c" .. hex .. (Name(rec) or "?") .. "|r") or (Name(rec) or "?"))
        local vc = rec.calc.vendorCost
        r.vend:SetText(vc and ("|cffd9b45a" .. Auction.Money(vc) .. "|r") or ("|cff66aa66" .. FW.L.CRAFT_ALL_FARM .. "|r"))
        r.farm:SetText(Auction.SignedMoney(rec.calc.profitFarm))
        r.ah:SetText(Auction.SignedMoney(rec.calc.profitAH))
        r:Show()
    end
    for i = #shown + 1, #rows do rows[i]:Hide() end
    win.scroll:SetContentHeight(math.max(#shown * ROW_H, 10))
    win.info:SetText(#list == 0 and FW.L.CRAFT_EMPTY or string.format(FW.L.CRAFT_COUNT, #shown, #list, Auction.CutPercent()))
end

local function Mark()
    dirty, dirtyAt = true, (G.GetTime and G.GetTime() or 0)
end

-- Standardabstand rechts vom Berufefenster: die Beruf-Reiter des Fensters ragen etwa 80 Pixel heraus
local FOLLOW_DX, FOLLOW_DY = 84, 0

local function Anchor()
    win:ClearAllPoints()
    local pf = G.ProfessionsFrame
    local pos = Setting("craftPos", nil)
    if Setting("craftFollow", true) and pf and pf.IsShown and pf:IsShown() then
        local dx = (type(pos) == "table" and tonumber(pos.fdx)) or FOLLOW_DX
        local dy = (type(pos) == "table" and tonumber(pos.fdy)) or FOLLOW_DY
        win:SetPoint("TOPLEFT", pf, "TOPRIGHT", dx, dy)
    elseif type(pos) == "table" and tonumber(pos.x) and tonumber(pos.y) then
        win:SetPoint("BOTTOMLEFT", G.UIParent, "BOTTOMLEFT", pos.x, pos.y)
    else
        win:SetPoint("CENTER", G.UIParent, "CENTER", 300, 0)
    end
end

-- Position merken: neben dem Berufefenster als Abstand dazu, sonst absolut
local function SavePos(self)
    local pos = Setting("craftPos", nil)
    pos = type(pos) == "table" and pos or {}
    local pf = G.ProfessionsFrame
    if Setting("craftFollow", true) and pf and pf.IsShown and pf:IsShown() and pf.GetRight and pf.GetTop then
        local l, t, r, pt = self:GetLeft(), self:GetTop(), pf:GetRight(), pf:GetTop()
        if l and t and r and pt then
            pos.fdx, pos.fdy = math.floor(l - r + 0.5), math.floor(t - pt + 0.5)
        end
    else
        local x, y = self:GetLeft(), self:GetBottom()
        if x and y then pos.x, pos.y = math.floor(x + 0.5), math.floor(y + 0.5) end
    end
    Set("craftPos", pos)
    Anchor()
end

local function Build()
    if win then return win end
    local L = FW.L
    win = UI.CreatePanel(G.UIParent, "panel", "bronze")
    win:SetSize(560, 520)
    win:SetFrameStrata("HIGH")
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", function(self) self:StartMoving() end)
    win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePos(self) end)
    win:Hide()
    win.title = UI.CreateLabel(win, L.CRAFT_TITLE, { size = 14, color = "gold" })
    win.title:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -10)
    win.close = UI.CreateButton(win, "X", 22, 20, function() win:Hide() end)
    win.close:SetPoint("TOPRIGHT", win, "TOPRIGHT", -8, -8)
    win.info = UI.CreateLabel(win, "", { size = 11, color = "textDim" })
    win.info:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -32)
    win.info:SetPoint("RIGHT", win, "RIGHT", -14, 0)
    win.filter = Edit(win, 200, 22)
    win.filter:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -54)
    win.filter.onChange = function() Refresh() end
    win.skill = UI.CreateDropdown(win, 190, 22, {
        getOptions = function()
            return { { value = "all", text = L.CRAFT_SKILL_all }, { value = "skill", text = L.CRAFT_SKILL_skill }, { value = "sure", text = L.CRAFT_SKILL_sure } }
        end,
        textOf = function(v) return L["CRAFT_SKILL_" .. tostring(v)] or tostring(v) end,
        onChange = function(v) Set("craftSkill", v); Refresh() end,
    })
    win.skill:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -54)
    win.skill:SetValue(Setting("craftSkill", "all"))
    win.mat = UI.CreateDropdown(win, 250, 22, {
        getOptions = function()
            return { { value = "all", text = L.CRAFT_MAT_all }, { value = "farm", text = L.CRAFT_MAT_farm }, { value = "vendor", text = L.CRAFT_MAT_vendor } }
        end,
        textOf = function(v) return L["CRAFT_MAT_" .. tostring(v)] or tostring(v) end,
        onChange = function(v) Set("craftMat", v); Refresh() end,
    })
    win.mat:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -82)
    win.mat:SetValue(Setting("craftMat", "all"))
    win.filter:ClearAllPoints()
    win.filter:SetPoint("LEFT", win.skill, "RIGHT", 8, 0)
    win.filter:SetWidth(120)
    win.only = UI.CreateCheckbox(win, L.CRAFT_ONLY_PROFIT,
        function() return Setting("craftOnlyProfit", false) end,
        function(v) Set("craftOnlyProfit", v and true or false); Refresh() end)
    win.only:SetPoint("LEFT", win.filter, "RIGHT", 10, 0)
    local function Head(text, key, w, anchorTo, point, rel, x)
        local b = UI.CreateButton(win, text, w, 20, function()
            if sortKey == key then sortDesc = not sortDesc else sortKey, sortDesc = key, (key ~= "name") end
            Refresh()
        end)
        b:SetPoint(point, anchorTo, rel, x, 0)
        return b
    end
    win.hAH = Head(L.CRAFT_COL_AH, "ah", 104, win, "TOPRIGHT", "TOPRIGHT", -22)
    win.hAH:SetPoint("TOPRIGHT", win, "TOPRIGHT", -22, -112)
    win.hFarm = Head(L.CRAFT_COL_FARM, "farm", 104, win.hAH, "RIGHT", "LEFT", -2)
    win.hVend = UI.CreateButton(win, L.CRAFT_COL_VENDOR, 88, 20, function()
        if sortKey == "vend" then sortDesc = not sortDesc else sortKey, sortDesc = "vend", false end
        Refresh()
    end)
    win.hVend:SetPoint("RIGHT", win.hFarm, "LEFT", -2, 0)
    -- "Rezept": erster Klick sortiert nach Schwierigkeit (orange zuerst), naechster nach Name
    win.hName = UI.CreateButton(win, L.CRAFT_COL_NAME, 120, 20, function()
        if sortKey == "diff" then sortKey, sortDesc = "name", false else sortKey, sortDesc = "diff", true end
        Refresh()
    end)
    win.hName:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -112)
    win.scroll = UI.CreateScrollFrame(win)
    win.scroll:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -136)
    win.scroll:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -14, 14)
    win:SetScript("OnShow", function() Mark(); Refresh() end)
    win:SetScript("OnUpdate", function(self, elapsed)
        if dirty and (G.GetTime and G.GetTime() or 0) - dirtyAt > 0.5 then Refresh() end
    end)
    return win
end

function Auction.ToggleCraft(forceShow)
    Build()
    if win:IsShown() and not forceShow then win:Hide() return end
    Anchor()
    Mark()
    win:Show()
end

FW:On("AUCTION_DATA_CHANGED", function() Mark() end, Auction)

-- Berufefenster: mit oeffnen, wenn eingestellt
local ev = CreateFrame("Frame")
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_CLOSE" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event)
    if event == "TRADE_SKILL_CLOSE" then
        if win and Setting("craftFollow", true) then win:Hide() end
    elseif event == "TRADE_SKILL_SHOW" then
        if Setting("craftAuto", true) then Auction.ToggleCraft(true) end
    else
        Mark()
    end
end)

SLASH_FREEWOODCRAFT1 = "/fwcraft"
SlashCmdList["FREEWOODCRAFT"] = function(msg)
    msg = tostring(msg or "")
    if FW.craftSlashHandler and FW.craftSlashHandler(msg) then return end
    if string.lower(msg) == "probe" then
        for _, l in ipairs(Auction.ProbeRecipe()) do FW:Print(l) end
        return
    end
    if string.lower(msg) == "reset" then
        Set("craftPos", nil)
        if win then Anchor() end
        FW:Print(FW.L.CRAFT_POS_RESET)
        return
    end
    if string.lower(msg) == "auto" then
        Set("craftAuto", not Setting("craftAuto", true))
        FW:Print(Setting("craftAuto", true) and FW.L.CRAFT_AUTO_ON or FW.L.CRAFT_AUTO_OFF)
        return
    end
    Auction.ToggleCraft()
end
