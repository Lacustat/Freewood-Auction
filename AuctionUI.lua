-- Freewood-Auction: Reiter "Auktion" (Scan, Status, Einstellungen, Daten loeschen)

local ADDON, NS = ...

local FW = _G.Freewood
local Auction = NS.Auction
if not FW or not Auction then
    return
end

local UI = FW.UI

local function Ago(t)
    local L = FW.L
    if not t or t <= 0 then return "-" end
    local s = math.max(0, (time and time() or 0) - t)
    if s < 60 then return L.AUC_AGE_NOW end
    if s < 3600 then return string.format(L.AUC_AGE_MIN, math.floor(s / 60)) end
    if s < 86400 then return string.format(L.AUC_AGE_HOUR, math.floor(s / 3600)) end
    return string.format(L.AUC_AGE_DAY, math.floor(s / 86400))
end
Auction.Ago = Ago

local KEEP_CHOICES = { 7, 14, 30 }
local WEEK_CHOICES = { 2, 4, 6, 8, 12, 26 }

local function Build(content)
    local L = FW.L
    local f = CreateFrame("Frame", nil, content)

    local title = UI.CreateLabel(f, L.AUC_HEADER, { font = "heading", size = 16, color = "goldLight" })
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -14)
    local divider = UI.CreateDivider(f)
    divider:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -42)
    divider:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -42)

    local realm = UI.CreateLabel(f, "", { size = 11, color = "textDim" })
    realm:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -54)
    local last = UI.CreateLabel(f, "", { size = 12 })
    last:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -76)
    local hist = UI.CreateLabel(f, "", { size = 12, color = "textDim" })
    hist:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -98)

    local scanButton = UI.CreateButton(f, L.AUC_SCAN, 240, 30, function()
        Auction.StartScan()
    end, "primary")
    scanButton:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -130)
    local status = UI.CreateLabel(f, "", { size = 12, color = "textDim" })
    status:SetPoint("LEFT", scanButton, "RIGHT", 14, 0)
    status:SetPoint("RIGHT", f, "RIGHT", -16, 0)
    status:SetWordWrap(false)

    -- Unterreiter: "Scan" und "Einstellungen". Die Einstellungen liegen in einem eigenen Rahmen, der je nach Seite
    -- passend verschoben wird (die Positionen darin sind unveraendert gegenueber dem frueheren Einzelreiter).
    local settings = CreateFrame("Frame", nil, f)
    settings:SetAllPoints(f)
    local SET_SHIFT = 124
    local divider2 = UI.CreateDivider(settings)
    divider2:SetPoint("TOPLEFT", settings, "TOPLEFT", 16, -178)
    divider2:SetPoint("TOPRIGHT", settings, "TOPRIGHT", -16, -178)
    local optTitle = UI.CreateLabel(settings, L.AUC_OPT_HEADER, { font = "heading", size = 14, color = "goldLight" })
    optTitle:SetPoint("TOPLEFT", settings, "TOPLEFT", 16, -190)
    -- Hinweis zu Preisen und Daten als "i" hinter der Ueberschrift (0.15.0, vorher Text ueber "Daten loeschen")
    if UI.CreateInfoIcon then
        local optInfo = UI.CreateInfoIcon(settings, L.AUC_OPT_HEADER, L.AUC_NOTE)
        optInfo:SetPoint("LEFT", optTitle, "RIGHT", 6, 0)
    end

    -- Optionen in zwei Spalten (links Einstellungen, rechts Qualitaeten); die Breite folgt dem Fenster
    local COL_TOP = 216
    local colL = CreateFrame("Frame", nil, settings)
    colL:SetPoint("TOPLEFT", settings, "TOPLEFT", 16, -COL_TOP)
    colL:SetSize(300, 10)
    local colR = CreateFrame("Frame", nil, settings)
    colR:SetPoint("TOPLEFT", settings, "TOPLEFT", 346, -COL_TOP)
    colR:SetSize(300, 10)
    local bottom = CreateFrame("Frame", nil, settings)
    bottom:SetPoint("TOPLEFT", settings, "TOPLEFT", 16, -420)
    bottom:SetSize(600, 10)
    local sL = UI.CreateStack(colL, { gap = 6 })
    local sR = UI.CreateStack(colR, { gap = 6 })
    local sB = UI.CreateStack(bottom, { gap = 10 })
    local hL, hR = 0, 0
    local function PlaceBottom()
        bottom:ClearAllPoints()
        bottom:SetPoint("TOPLEFT", settings, "TOPLEFT", 16, -(COL_TOP + math.max(hL, hR) + 20))
    end
    sL.onHeight = function(h) hL = h; colL:SetHeight(h); PlaceBottom() end
    sR.onHeight = function(h) hR = h; colR:SetHeight(h); PlaceBottom() end

    local modeLabel = UI.CreateLabel(colL, L.AUC_OPT_MODE, { size = 12 })
    sL:Add(modeLabel, { fit = true, gap = 0 })
    local modeDD = UI.CreateDropdown(colL, 200, 24, {
        getOptions = function()
            return { { value = "avg", text = L.AUC_MODE_avg }, { value = "min", text = L.AUC_MODE_min } }
        end,
        textOf = function(v) return L["AUC_MODE_" .. v] or v end,
        onChange = function(v)
            Auction.db.settings.mode = v
            Auction.Announce()
        end,
    })
    sL:Add(modeDD, { height = 24, gap = 6 })

    local feeBox = UI.CreateCheckbox(colL, L.AUC_OPT_FEE, function() return Auction.db.settings.fee end, function(on)
        Auction.db.settings.fee = on and true or false
        Auction.Announce()
    end)
    sL:Add(feeBox, { fit = true, gap = 4 })
    local autoBox = UI.CreateCheckbox(colL, L.AUC_OPT_AUTO, function() return Auction.db.settings.autoScan end, function(on)
        Auction.db.settings.autoScan = on and true or false
    end)
    sL:Add(autoBox, { fit = true, gap = 4 })
    local tipBox = UI.CreateCheckbox(colL, L.AUC_OPT_TIP, function() return Auction.db.settings.tooltip end, function(on)
        Auction.db.settings.tooltip = on and true or false
    end)
    sL:Add(tipBox, { fit = true, gap = 4 })

    local keepLabel = UI.CreateLabel(colL, L.AUC_OPT_KEEP, { size = 12 })
    sL:Add(keepLabel, { fit = true, gap = 16 })
    local keepDD = UI.CreateDropdown(colL, 120, 24, {
        getOptions = function()
            local list = {}
            for _, d in ipairs(KEEP_CHOICES) do list[#list + 1] = { value = d, text = string.format(L.AUC_KEEP_DAYS, d) } end
            return list
        end,
        textOf = function(v) return string.format(L.AUC_KEEP_DAYS, v) end,
        onChange = function(v)
            Auction.db.settings.keepDays = v
        end,
    })
    sL:Add(keepDD, { height = 24, gap = 6 })

    local function WeekDD(labelText, key, getter)
        local lab = UI.CreateLabel(colL, labelText, { size = 12 })
        sL:Add(lab, { fit = true, gap = 8 })
        local dd = UI.CreateDropdown(colL, 120, 24, {
            getOptions = function()
                local list = {}
                for _, w in ipairs(WEEK_CHOICES) do list[#list + 1] = { value = w, text = string.format(L.AUC_KEEP_WEEKS, w) } end
                return list
            end,
            textOf = function(v) return string.format(L.AUC_KEEP_WEEKS, v) end,
            onChange = function(v) Auction.db.settings[key] = v end,
        })
        sL:Add(dd, { height = 24, gap = 6 })
        return dd, getter
    end
    local endDD = WeekDD(L.AUC_OPT_WEEKEND, "weekendWeeks")
    local dayDD = WeekDD(L.AUC_OPT_WEEKDAY, "weekdayWeeks")

    -- Handwerksgewinn
    local craftLabel = UI.CreateLabel(colL, L.AUC_OPT_CRAFT, { font = "heading", size = 13, color = "goldLight" })
    sL:Add(craftLabel, { fit = true, gap = 20 })
    local cutLabel = UI.CreateLabel(colL, L.AUC_OPT_CUT, { size = 12 })
    sL:Add(cutLabel, { fit = true, gap = 6 })
    local cutDD = UI.CreateDropdown(colL, 200, 24, {
        getOptions = function()
            return { { value = 5, text = L.AUC_CUT_5 }, { value = 15, text = L.AUC_CUT_15 } }
        end,
        textOf = function(v) return string.format("%s %%", tostring(v)) end,
        onChange = function(v) if Auction.SetCutPercent then Auction.SetCutPercent(v) end end,
    })
    sL:Add(cutDD, { height = 24, gap = 6 })
    local craftAuto = UI.CreateCheckbox(colL, L.AUC_OPT_CRAFT_AUTO,
        function() return Auction.db.settings.craftAuto ~= false end,
        function(on) Auction.db.settings.craftAuto = on and true or false end)
    sL:Add(craftAuto, { fit = true, gap = 10 })
    local craftFollow = UI.CreateCheckbox(colL, L.AUC_OPT_CRAFT_FOLLOW,
        function() return Auction.db.settings.craftFollow ~= false end,
        function(on) Auction.db.settings.craftFollow = on and true or false end)
    sL:Add(craftFollow, { fit = true, gap = 4 })

    -- Qualitaeten (rechte Spalte)
    local qualLabel = UI.CreateLabel(colR, L.AUC_OPT_QUAL, { size = 12 })
    sR:Add(qualLabel, { fit = true, gap = 0 })
    local qualBoxes = {}
    for q = 0, 5 do
        local box = UI.CreateCheckbox(colR, L["AUC_Q_" .. q], function() return Auction.QualityOn(q) end, function(on)
            Auction.db.settings.qual = Auction.db.settings.qual or {}
            Auction.db.settings.qual[q] = on and true or false
            local n = Auction.Purge()
            if n > 0 then Auction.message = string.format(L.AUC_PURGED, n) end
        end)
        sR:Add(box, { fit = true, gap = q == 0 and 8 or 4 })
        qualBoxes[#qualBoxes + 1] = box
    end


    local armed = false
    local deleteButton
    deleteButton = UI.CreateButton(bottom, L.AUC_DELETE, 240, 28, function()
        if not armed then
            armed = true
            deleteButton:SetLabel(L.AUC_DELETE_SURE)
            deleteButton:SetStyle("danger")
            if C_Timer and C_Timer.After then
                C_Timer.After(5, function()
                    armed = false
                    deleteButton:SetLabel(L.AUC_DELETE)
                    deleteButton:SetStyle("default")
                end)
            end
            return
        end
        armed = false
        deleteButton:SetLabel(L.AUC_DELETE)
        deleteButton:SetStyle("default")
        Auction.Clear()
        Auction.message = L.AUC_DELETED
        f.Refresh()
    end, "default")
    sB:Add(deleteButton, { height = 28, gap = 4 })

    -- Seitenwahl (oben rechts neben der Ueberschrift)
    f.pages = {}
    local scanGroup = { realm, last, hist, scanButton, status }
    local page = "scan"
    local pageButtons = {}
    local function SetPage(p)
        page = p
        for _, w in ipairs(scanGroup) do if p == "scan" then w:Show() else w:Hide() end end
        for key, builder in pairs({ deals = "BuildDealsPage", post = "BuildPostPage", mine = "BuildMinePage", market = "BuildMarketPage", me = "BuildMePage", shop = "BuildShoppingPage" }) do
            if p == key and not f.pages[key] and Auction[builder] then
                local okd, pg = pcall(Auction[builder], f)
                if okd and pg then
                    f.pages[key] = pg
                    pg:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -54)
                    pg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 14)
                end
            end
            if f.pages[key] then if p == key then f.pages[key]:Show() else f.pages[key]:Hide() end end
        end
        settings:ClearAllPoints()
        if p ~= "settings" then
            settings:Hide()
        else
            settings:SetPoint("TOPLEFT", f, "TOPLEFT", 0, SET_SHIFT)
            settings:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
            settings:Show()
        end
        for key, b in pairs(pageButtons) do b:SetStyle(key == p and "primary" or "default") end
    end
    local prevBtn
    for _, def in ipairs({ { "settings", L.AUC_PAGE_SETTINGS, 100 }, { "mine", L.AUC_PAGE_MINE, 110 }, { "post", L.AUC_PAGE_POST, 84 },
        { "deals", L.AUC_PAGE_DEALS, 100 }, { "shop", L.SHOP_TAB, 110 }, { "market", L.AUC_PAGE_MARKET, 84 }, { "me", L.AUC_PAGE_ME, 90 }, { "scan", L.AUC_PAGE_SCAN, 70 } }) do
        local key = def[1]
        local b = UI.CreateButton(f, def[2], def[3], 24, function() SetPage(key) end, key == "scan" and "primary" or "default")
        if prevBtn then b:SetPoint("RIGHT", prevBtn, "LEFT", -6, 0) else b:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -12) end
        pageButtons[key] = b
        prevBtn = b
    end
    f.SetPage = SetPage

    local function LayoutCols()
        local inner = math.max(400, (f:GetWidth() or 0) - 32)
        local lw = math.floor(inner * 0.5)
        local rw = math.max(160, inner - lw - 30)
        colL:SetWidth(lw)
        colR:SetWidth(rw)
        colR:ClearAllPoints()
        colR:SetPoint("TOPLEFT", settings, "TOPLEFT", 16 + lw + 30, -COL_TOP)
        bottom:SetWidth(inner)
        sL:Layout()
        sR:Layout()
        sB:Layout()
    end
    f:SetScript("OnSizeChanged", function() LayoutCols() end)
    LayoutCols()
    SetPage("scan")

    function f.Refresh()
        local s = Auction.Stats()
        realm:SetText(string.format(L.AUC_REALM, s.key))
        if s.last > 0 then
            last:SetText(string.format(L.AUC_LAST_SCAN, Ago(s.last), s.items, s.listings))
            hist:SetText(string.format(L.AUC_HISTORY, Auction.KeepDays(), s.days))
        else
            last:SetText(L.AUC_NO_DATA)
            hist:SetText("")
        end
        local ok, why = Auction.CanScan()
        local text = Auction.message
        if Auction.scan then
            -- Fortschritt steht schon in der Meldung
        elseif ok then
            text = text or L.AUC_SCAN_READY
        elseif why == "throttle" then
            local c = Auction.Cooldown()
            text = string.format(L.AUC_SCAN_THROTTLE, string.format("%d:%02d", math.floor(c / 60), c % 60))
        elseif why == "closed" then
            text = L.AUC_SCAN_CLOSED
        elseif why == "unavailable" then
            text = L.AUC_SCAN_UNAVAILABLE
        end
        status:SetText(text or "")
        scanButton:SetStyle(ok and "primary" or "default")
        modeDD:SetValue(Auction.db.settings.mode)
        keepDD:SetValue(Auction.KeepDays())
        endDD:SetValue(Auction.WeekendWeeks())
        dayDD:SetValue(Auction.WeekdayWeeks())
        cutDD:SetValue(Auction.CutPercent())
        feeBox:Refresh()
        autoBox:Refresh()
        tipBox:Refresh()
        for _, b in ipairs(qualBoxes) do b:Refresh() end
    end

    -- Sekundentakt: Sperrzeit und Alter laufen mit, solange der Reiter sichtbar ist
    local acc = 0
    f:SetScript("OnUpdate", function(self, elapsed)
        acc = acc + (elapsed or 0)
        if acc >= 1 then
            acc = 0
            if self:IsVisible() then self.Refresh() end
        end
    end)
    FW:On("AUCTION_DATA_CHANGED", function() if f:IsVisible() then f.Refresh() end end, f)
    FW:On("AUCTION_STATUS", function() if f:IsVisible() then f.Refresh() end end, f)
    return f
end

UI:RegisterTab("auction", {
    label = function()
        return FW.L.AUC_TAB
    end,
    order = 70,
    build = Build,
    onShow = function(f)
        Auction.message = nil
        f.Refresh()
    end,
})

SLASH_FREEWOODAUCTION1 = "/fwauction"
SlashCmdList["FREEWOODAUCTION"] = function()
    UI:Toggle("auction")
end
