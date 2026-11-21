-- Freewood-Auction: Seite "Einkaufsliste" (seit 0.13.0), im Freewood-Fenster und als Reiter im Auktionshaus
--
-- Aufbau: links die Listen (neu, umbenennen, loeschen), rechts oben die Eingabe eines Eintrags (Suchbegriff oder
-- Shift-Klick auf ein Item, genauer Name, Hoechstpreis, Stufe von/bis, Mindestqualitaet), darunter die Eintraege der
-- Liste (Klick = bearbeiten, X = entfernen), unten die Ergebnisse ("Liste durchsuchen": live im offenen Auktionshaus,
-- sonst aus den Scan-Daten).

local ADDON, NS = ...

local FW = _G.Freewood
local Auction = NS.Auction
if not FW or not Auction or not Auction.Shop then
    return
end

local G = _G
local UI = FW.UI
local Shop = Auction.Shop

local LIST_W = 196
local ROW_H = 20
local QUALS = { nil, 0, 1, 2, 3, 4 }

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
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() if box.onEnter then box.onEnter() end end)
    box.edit = e
    function box:GetText() return e:GetText() or "" end
    function box:SetText(t) e:SetText(t or "") end
    return box
end

local function QualText(q)
    if q == nil then return FW.L.SHOP_Q_ANY end
    local hex = UI.RarityHex and UI.RarityHex(q) or "ffffff"
    return "|cff" .. hex .. (G["ITEM_QUALITY" .. q .. "_DESC"] or tostring(q)) .. "|r"
end

-- Shift-Klick auf ein Item: Link in das aktive Suchfeld einer sichtbaren Einkaufsseite
local activeTerm
local function HookLinks()
    if Shop.linkHooked or not G.hooksecurefunc then return end
    Shop.linkHooked = true
    local function Insert(link)
        if activeTerm and activeTerm.edit:HasFocus() and activeTerm:IsVisible() and type(link) == "string" then
            local name = Shop.TermFromText(link)
            activeTerm:SetText(name)
            activeTerm.exactFromLink = true
            return true
        end
    end
    if G.ChatEdit_InsertLink then pcall(G.hooksecurefunc, "ChatEdit_InsertLink", Insert) end
    if G.ChatFrameUtil and G.ChatFrameUtil.InsertLink then pcall(G.hooksecurefunc, G.ChatFrameUtil, "InsertLink", Insert) end
end

function Auction.BuildShoppingPage(parent)
    local L = FW.L
    local page = CreateFrame("Frame", nil, parent)
    HookLinks()

    ------------------------------------------------------------------
    -- Links: Listen
    ------------------------------------------------------------------
    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 0)
    left:SetWidth(LIST_W)
    local lh = UI.CreateLabel(left, L.SHOP_LISTS, { size = 13, color = "gold" })
    lh:SetPoint("TOPLEFT", left, "TOPLEFT", 0, 0)
    local nameBox = Edit(left, LIST_W, 22)
    nameBox:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -20)
    -- Knoepfe passend zur Beschriftung (vorher zu schmal fuer "Umbenennen", 0.13.1)
    local bNew = UI.CreateButton(left, L.SHOP_NEW, 44, 20, nil)
    bNew:SetPoint("TOPLEFT", nameBox, "BOTTOMLEFT", 0, -4)
    local bRen = UI.CreateButton(left, L.SHOP_RENAME, 88, 20, nil)
    bRen:SetPoint("LEFT", bNew, "RIGHT", 4, 0)
    local bDel = UI.CreateButton(left, L.SHOP_DELETE, 56, 20, nil)
    bDel:SetPoint("LEFT", bRen, "RIGHT", 4, 0)
    for _, b in ipairs({ bNew, bRen, bDel }) do
        if b.label and b.label.GetStringWidth then
            local w = math.ceil((b.label:GetStringWidth() or 0) + 14)
            if w > (tonumber(b:GetWidth()) or 0) then b:SetWidth(w) end
        end
    end
    local listScroll = UI.CreateScrollFrame(left)
    listScroll:SetPoint("TOPLEFT", bNew, "BOTTOMLEFT", 0, -8)
    listScroll:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", 0, 0)
    local listButtons = {}

    ------------------------------------------------------------------
    -- Rechts oben: Eintrag
    ------------------------------------------------------------------
    local right = CreateFrame("Frame", nil, page)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 14, 0)
    right:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    local title = UI.CreateLabel(right, "", { size = 13, color = "gold" })
    title:SetPoint("TOPLEFT", right, "TOPLEFT", 0, 0)
    title:SetPoint("RIGHT", right, "RIGHT", 0, 0)
    title:SetWordWrap(false)

    local term = Edit(right, 200, 22)
    term:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -20)
    term:SetPoint("RIGHT", right, "RIGHT", -110, 0)
    term.edit:SetScript("OnEditFocusGained", function() activeTerm = term end)
    term.edit:SetScript("OnTextChanged", function(_, user) if user then term.exactFromLink = nil end end)
    local termHint = UI.CreateLabel(term, L.SHOP_TERM_HINT, { size = 11, color = "textDim" })
    termHint:SetPoint("LEFT", term, "LEFT", 8, 0)
    term.edit:HookScript("OnTextChanged", function() if term:GetText() == "" then termHint:Show() else termHint:Hide() end end)
    local bAdd = UI.CreateButton(right, L.SHOP_ADD, 104, 22, nil, "primary")
    bAdd:SetPoint("LEFT", term, "RIGHT", 6, 0)

    local exact = UI.CreateCheckbox(right, L.SHOP_EXACT, function() return right.exact == true end, function(v) right.exact = v and true or false end)
    exact:SetPoint("TOPLEFT", term, "BOTTOMLEFT", 0, -6)
    exact:SetWidth(120)
    local maxLabel = UI.CreateLabel(right, L.SHOP_MAX, { size = 12 })
    maxLabel:SetPoint("LEFT", exact, "RIGHT", 6, 0)
    local maxBox = Edit(right, 90, 22)
    maxBox:SetPoint("LEFT", maxLabel, "RIGHT", 6, 0)
    local lvlLabel = UI.CreateLabel(right, L.SHOP_LEVEL, { size = 12 })
    lvlLabel:SetPoint("LEFT", maxBox, "RIGHT", 12, 0)
    local lvlMin = Edit(right, 34, 22)
    lvlMin:SetPoint("LEFT", lvlLabel, "RIGHT", 6, 0)
    lvlMin.edit:SetNumeric(true) lvlMin.edit:SetMaxLetters(2)
    local lvlMax = Edit(right, 34, 22)
    lvlMax:SetPoint("LEFT", lvlMin, "RIGHT", 4, 0)
    lvlMax.edit:SetNumeric(true) lvlMax.edit:SetMaxLetters(2)
    local qualDD = UI.CreateDropdown(right, 110, 22, {
        getOptions = function()
            local o = {}
            for i = 1, 6 do o[#o + 1] = { value = QUALS[i] or -1, text = QualText(QUALS[i]) } end
            return o
        end,
        textOf = function(v) return QualText(v ~= -1 and v or nil) end,
        onChange = function(v) right.minQuality = (v ~= -1) and v or nil end,
    })
    qualDD:SetPoint("LEFT", lvlMax, "RIGHT", 10, 0)
    qualDD:SetValue(-1)

    ------------------------------------------------------------------
    -- Rechts Mitte: Eintraege der Liste
    ------------------------------------------------------------------
    local entryScroll = UI.CreateScrollFrame(right)
    entryScroll:SetPoint("TOPLEFT", exact, "BOTTOMLEFT", 0, -6)
    entryScroll:SetPoint("RIGHT", right, "RIGHT", 0, 0)
    entryScroll:SetHeight(ROW_H * 4 + 4)
    local entryRows = {}

    ------------------------------------------------------------------
    -- Rechts unten: Suchen und Ergebnisse
    ------------------------------------------------------------------
    local bSearch = UI.CreateButton(right, L.SHOP_SEARCH, 150, 24, nil, "primary")
    bSearch:SetPoint("TOPLEFT", entryScroll, "BOTTOMLEFT", 0, -8)
    local status = UI.CreateLabel(right, "", { size = 11, color = "textDim" })
    status:SetPoint("LEFT", bSearch, "RIGHT", 10, 0)
    status:SetPoint("RIGHT", right, "RIGHT", 0, 0)
    status:SetWordWrap(false)
    local head = CreateFrame("Frame", nil, right)
    head:SetPoint("TOPLEFT", bSearch, "BOTTOMLEFT", 0, -6)
    head:SetPoint("RIGHT", right, "RIGHT", 0, 0)
    head:SetHeight(16)
    local function HeadLabel(text, x, w, justify)
        local l = UI.CreateLabel(head, text, { size = 11, color = "textDim", justify = justify })
        l:SetPoint("TOPRIGHT", head, "TOPRIGHT", x, 0)
        l:SetWidth(w)
        return l
    end
    local hItem = UI.CreateLabel(head, L.SHOP_COL_ITEM, { size = 11, color = "textDim" })
    hItem:SetPoint("TOPLEFT", head, "TOPLEFT", 22, 0)
    HeadLabel(L.SHOP_COL_PRICE, -276, 80, "RIGHT")
    HeadLabel(L.SHOP_COL_QTY, -226, 46, "RIGHT")
    HeadLabel(L.SHOP_COL_AVG, -130, 92, "RIGHT")
    local resScroll = UI.CreateScrollFrame(right)
    resScroll:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -2)
    resScroll:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", 0, 0)
    local resRows = {}

    ------------------------------------------------------------------
    -- Verhalten
    ------------------------------------------------------------------
    local editIndex       -- Nummer des bearbeiteten Eintrags (nil = neu)
    local results = {}

    local function ClearForm()
        editIndex = nil
        term:SetText("")
        term.exactFromLink = nil
        right.exact = false
        exact:Refresh()
        maxBox:SetText("")
        lvlMin:SetText("") lvlMax:SetText("")
        right.minQuality = nil
        qualDD:SetValue(-1)
        bAdd:SetLabel(L.SHOP_ADD)
    end

    local function FillForm(e, i)
        editIndex = i
        term:SetText(e.term)
        right.exact = e.exact and true or false
        exact:Refresh()
        maxBox:SetText(Shop.MoneyText(e.maxPrice))
        lvlMin:SetText(e.minLevel and tostring(e.minLevel) or "")
        lvlMax:SetText(e.maxLevel and tostring(e.maxLevel) or "")
        right.minQuality = e.minQuality
        qualDD:SetValue(e.minQuality or -1)
        bAdd:SetLabel(L.SHOP_SAVE)
    end

    local function FormEntry()
        local t, linkExact, id = Shop.TermFromText(term:GetText())
        if t == "" then return nil end
        local e = { term = t, exact = (right.exact or linkExact or term.exactFromLink) and true or false, itemID = id,
            maxPrice = Shop.ParseMoney(maxBox:GetText()), minLevel = tonumber(lvlMin:GetText()),
            maxLevel = tonumber(lvlMax:GetText()), minQuality = right.minQuality }
        return e
    end

    local function EntryText(e)
        local parts = { e.term }
        if e.exact then parts[#parts + 1] = "|cff9a9aa3[" .. L.SHOP_EXACT_SHORT .. "]|r" end
        if e.maxPrice then parts[#parts + 1] = "|cffffd100" .. L.SHOP_MAX_SHORT .. " " .. Auction.Money(e.maxPrice) .. "|r" end
        if e.minLevel or e.maxLevel then parts[#parts + 1] = "|cff9a9aa3" .. L.SHOP_LEVEL .. " " .. (e.minLevel or "1") .. "-" .. (e.maxLevel or "60") .. "|r" end
        if e.minQuality then parts[#parts + 1] = QualText(e.minQuality) .. "+" end
        return table.concat(parts, "  ")
    end

    local function ResultRow(i)
        local r = resRows[i]
        if r then return r end
        r = CreateFrame("Frame", nil, resScroll.child)
        r:SetHeight(ROW_H)
        r:SetPoint("TOPLEFT", resScroll.child, "TOPLEFT", 0, -(i - 1) * ROW_H)
        r:SetPoint("RIGHT", resScroll, "RIGHT", -14, 0)
        r:EnableMouse(true)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(16, 16)
        r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
        r.show = UI.CreateButton(r, L.DEAL_SHOW, 60, 18, function()
            if r.data and Auction.ShowInAH then Auction.ShowInAH(r.data.id) end
        end)
        r.show:SetPoint("RIGHT", r, "RIGHT", 0, 0)
        r.avg = UI.CreateLabel(r, "", { size = 11, color = "textDim", justify = "RIGHT" })
        r.avg:SetPoint("RIGHT", r, "RIGHT", -116, 0) r.avg:SetWidth(92)
        r.qty = UI.CreateLabel(r, "", { size = 11, justify = "RIGHT" })
        r.qty:SetPoint("RIGHT", r, "RIGHT", -212, 0) r.qty:SetWidth(46)
        r.price = UI.CreateLabel(r, "", { size = 12, justify = "RIGHT" })
        r.price:SetPoint("RIGHT", r, "RIGHT", -262, 0) r.price:SetWidth(80)
        r.name = UI.CreateLabel(r, "", { size = 12 })
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
        r.name:SetPoint("RIGHT", r.price, "LEFT", -6, 0)
        r.name:SetWordWrap(false)
        r:SetScript("OnEnter", function(self)
            if self.data and G.GameTooltip then
                G.GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                pcall(G.GameTooltip.SetItemByID, G.GameTooltip, self.data.id)
                G.GameTooltip:Show()
            end
        end)
        r:SetScript("OnLeave", function() if G.GameTooltip then G.GameTooltip:Hide() end end)
        resRows[i] = r
        return r
    end

    local function FillResults()
        for i, m in ipairs(results) do
            local r = ResultRow(i)
            r.data = m
            r.icon:SetTexture(Auction.Icon and Auction.Icon(m.id) or (G.C_Item and G.C_Item.GetItemIconByID and G.C_Item.GetItemIconByID(m.id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
            r.name:SetText(Auction.ColorName(m.id, m.name))
            r.price:SetText(m.under and ("|cff66dd66" .. Auction.Money(m.price) .. "|r") or Auction.Money(m.price))
            r.qty:SetText(tostring(m.qty or ""))
            r.avg:SetText(m.avg and Auction.Money(m.avg) or "-")
            r:Show()
        end
        for i = #results + 1, #resRows do resRows[i].data = nil resRows[i]:Hide() end
        resScroll:SetContentHeight(#results * ROW_H + 4)
    end

    local function FillEntries(list)
        local items = list and list.items or {}
        for i, e in ipairs(items) do
            local r = entryRows[i]
            if not r then
                r = CreateFrame("Button", nil, entryScroll.child)
                r:SetHeight(ROW_H)
                r:SetPoint("TOPLEFT", entryScroll.child, "TOPLEFT", 0, -(i - 1) * ROW_H)
                r:SetPoint("RIGHT", entryScroll, "RIGHT", -14, 0)
                r.bg = r:CreateTexture(nil, "BACKGROUND")
                r.bg:SetAllPoints(r)
                r.bg:SetColorTexture(1, 0.82, 0, 0.08)
                r.del = UI.CreateButton(r, "X", 20, 18, function()
                    local l = Shop.Selected()
                    if l and r.index then Shop.RemoveItem(l.name, r.index) if editIndex == r.index then ClearForm() end end
                end, "danger")
                r.del:SetPoint("RIGHT", r, "RIGHT", 0, 0)
                r.text = UI.CreateLabel(r, "", { size = 12 })
                r.text:SetPoint("LEFT", r, "LEFT", 4, 0)
                r.text:SetPoint("RIGHT", r.del, "LEFT", -4, 0)
                r.text:SetWordWrap(false)
                r:SetScript("OnClick", function(self)
                    local l = Shop.Selected()
                    local en = l and l.items[self.index]
                    if en then FillForm(en, self.index) end
                end)
                entryRows[i] = r
            end
            r.index = i
            r.text:SetText(EntryText(e))
            if editIndex == i then r.bg:Show() else r.bg:Hide() end
            r:Show()
        end
        for i = #items + 1, #entryRows do entryRows[i]:Hide() end
        entryScroll:SetContentHeight(math.max(1, #items) * ROW_H + 4)
    end

    function page.Refresh()
        local lists = Shop.Lists()
        local sel = Shop.Selected()
        for i, l in ipairs(lists) do
            local b = listButtons[i]
            if not b then
                b = UI.CreateButton(listScroll.child, "", LIST_W - 16, 22, function(self)
                    if self.listName then Shop.Select(self.listName) ClearForm() results = {} FillResults() end
                end)
                b:SetPoint("TOPLEFT", listScroll.child, "TOPLEFT", 0, -(i - 1) * 24)
                listButtons[i] = b
            end
            b.listName = l.name
            b:SetLabel(string.format("%s (%d)", l.name, #l.items))
            b:SetStyle(sel and sel.name == l.name and "primary" or "default")
            b:Show()
        end
        for i = #lists + 1, #listButtons do listButtons[i]:Hide() end
        listScroll:SetContentHeight(#lists * 24 + 4)
        if sel then
            title:SetText(string.format(L.SHOP_ENTRIES, sel.name))
            if not nameBox.edit:HasFocus() then nameBox:SetText(sel.name) end
        else
            title:SetText(L.SHOP_NO_LIST)
        end
        FillEntries(sel)
        local live = Shop.CanSearchLive()
        bSearch:SetLabel(Shop.queue and L.SHOP_CANCEL or (live and L.SHOP_SEARCH or L.SHOP_SEARCH_SCAN))
        if not Shop.queue then
            status:SetText(live and L.SHOP_STATUS_LIVE or L.SHOP_STATUS_SCAN)
        end
        FillResults()
    end

    -- Knoepfe
    bNew:SetScript("OnClick", function()
        local name = nameBox:GetText()
        local sel = Shop.Selected()
        if name == "" or (sel and sel.name == name) then name = L.SHOP_DEFAULT_LIST .. " " .. (#Shop.Lists() + 1) end
        local l, why = Shop.NewList(name)
        if not l and why == "exists" then FW:Print(string.format(L.SHOP_LIST_EXISTS, name)) end
        ClearForm()
    end)
    bRen:SetScript("OnClick", function()
        local sel = Shop.Selected()
        if not sel then return end
        local ok, why = Shop.RenameList(sel.name, nameBox:GetText())
        if not ok and why == "exists" then FW:Print(string.format(L.SHOP_LIST_EXISTS, nameBox:GetText())) end
    end)
    local delArmed
    bDel:SetScript("OnClick", function()
        local sel = Shop.Selected()
        if not sel then return end
        if delArmed ~= sel.name then
            delArmed = sel.name
            bDel:SetLabel(L.SHOP_DELETE_SURE)
            bDel:SetStyle("danger")
            return
        end
        delArmed = nil
        bDel:SetLabel(L.SHOP_DELETE)
        bDel:SetStyle("default")
        Shop.DeleteList(sel.name)
        ClearForm()
    end)
    nameBox.onEnter = function() bRen:GetScript("OnClick")(bRen) end
    bAdd:SetScript("OnClick", function()
        local e = FormEntry()
        if not e then return end
        local sel = Shop.Selected()
        if editIndex and sel then
            Shop.UpdateItem(sel.name, editIndex, { term = e.term, exact = e.exact, itemID = e.itemID or false,
                maxPrice = e.maxPrice or false, minLevel = e.minLevel or false, maxLevel = e.maxLevel or false,
                minQuality = e.minQuality or false })
        else
            local ok, why = Shop.AddItem(nil, e)
            if not ok and why == "exists" then FW:Print(string.format(L.SHOP_EXISTS, e.term)) end
        end
        ClearForm()
    end)
    term.onEnter = function() bAdd:GetScript("OnClick")(bAdd) end
    bSearch:SetScript("OnClick", function()
        if Shop.queue then Shop.Cancel() page.Refresh() return end
        local sel = Shop.Selected()
        if not sel or #sel.items == 0 then status:SetText(L.SHOP_EMPTY) return end
        if Shop.CanSearchLive() then
            results = {}
            FillResults()
            local ok = Shop.SearchLive(sel, function(res, aborted)
                results = res
                FillResults()
                status:SetText(string.format(aborted and L.SHOP_DONE_ABORTED or L.SHOP_DONE, #res))
                page.Refresh()
            end, function(i, n)
                status:SetText(string.format(L.SHOP_PROGRESS, i, n))
            end)
            if ok then bSearch:SetLabel(L.SHOP_CANCEL) end
        else
            results = Shop.ScanListMatches(sel)
            table.sort(results, function(a, b) return a.price < b.price end)
            FillResults()
            status:SetText(string.format(L.SHOP_DONE_SCAN, #results))
        end
    end)

    FW:On("AUCTION_SHOP_CHANGED", function() if page:IsVisible() then page.Refresh() end end, page)
    FW:On("AUCTION_SHOP_RESULTS", function(_, res) if page:IsVisible() and res then results = res FillResults() end end, page)
    page:SetScript("OnShow", function() page.Refresh() end)
    ClearForm()
    return page
end
