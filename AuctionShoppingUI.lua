-- Freewood-Auction: Seite "Einkaufsliste" (seit 0.13.0), im Freewood-Fenster und als Reiter im Auktionshaus
--
-- Aufbau seit 0.14.0: oben die Listenwahl als Aufklappmenue mit Neu / Umbenennen / Loeschen und "Liste durchsuchen"
-- (live im offenen Auktionshaus, sonst aus den Scan-Daten). Links die Eintraege der Liste (Klick = bearbeiten,
-- X beim Drueberfahren = entfernen), darunter nur bei Bedarf das Bearbeitungsfeld (Suchbegriff oder Shift-Klick auf
-- ein Item, genauer Name, Hoechstpreis, Stufe von/bis, Mindestqualitaet). Rechts breit die Ergebnisse; Klick auf eine
-- Zeile oder "Anzeigen" zeigt das Item im Auktionshaus.

local ADDON, NS = ...

local FW = _G.Freewood
local Auction = NS.Auction
if not FW or not Auction or not Auction.Shop then
    return
end

local G = _G
local UI = FW.UI
local Shop = Auction.Shop

local LIST_W = 270
local EDIT_H = 212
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

-- Kleines "i": Erklaerung im Tooltip statt als Text daneben (0.14.2). Nimmt UI.CreateInfoIcon aus dem Core,
-- sobald es den gibt.
local function InfoIcon(parent, title, lines)
    if UI.CreateInfoIcon then return UI.CreateInfoIcon(parent, title, lines) end
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(16, 16)
    local t = b:CreateTexture(nil, "ARTWORK")
    t:SetAllPoints(b)
    t:SetTexture("Interface\\common\\help-i")
    t:SetTexCoord(0.2, 0.8, 0.2, 0.8)
    b.icon = t
    if UI.AttachTooltip then UI.AttachTooltip(b, title, lines) end
    return b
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
    -- Oben: Listenwahl (Aufklappmenue), Neu / Umbenennen / Loeschen, Durchsuchen (0.14.0)
    ------------------------------------------------------------------
    local top = CreateFrame("Frame", nil, page)
    top:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    top:SetPoint("RIGHT", page, "RIGHT", 0, 0)
    top:SetHeight(26)
    local listLabel = UI.CreateLabel(top, L.SHOP_LIST_LABEL, { size = 13, color = "gold" })
    listLabel:SetPoint("LEFT", top, "LEFT", 0, 0)
    local listDD = UI.CreateDropdown(top, 220, 24, {
        getOptions = function()
            local o = {}
            for _, l in ipairs(Shop.Lists()) do o[#o + 1] = { value = l.name, text = string.format("%s (%d)", l.name, #l.items) } end
            return o
        end,
        textOf = function(v)
            local l = Shop.Find(v)
            return l and string.format("%s (%d)", l.name, #l.items) or tostring(v)
        end,
        onChange = function(v) if v then Shop.Select(v) end end,
    })
    listDD:SetPoint("LEFT", listLabel, "RIGHT", 8, 0)
    -- Namensfeld fuer Neu / Umbenennen liegt an derselben Stelle wie das Menue
    local nameBox = Edit(top, 220, 24)
    nameBox:SetPoint("LEFT", listLabel, "RIGHT", 8, 0)
    nameBox:Hide()
    local nameHint = UI.CreateLabel(nameBox, L.SHOP_NAME_HINT, { size = 11, color = "textDim" })
    nameHint:SetPoint("LEFT", nameBox, "LEFT", 8, 0)
    nameBox.edit:HookScript("OnTextChanged", function() if nameBox:GetText() == "" then nameHint:Show() else nameHint:Hide() end end)
    local bNew = UI.CreateButton(top, L.SHOP_NEW, 50, 22, nil)
    bNew:SetPoint("LEFT", listDD, "RIGHT", 8, 0)
    local bRen = UI.CreateButton(top, L.SHOP_RENAME, 96, 22, nil)
    bRen:SetPoint("LEFT", bNew, "RIGHT", 4, 0)
    local bDel = UI.CreateButton(top, L.SHOP_DELETE, 64, 22, nil)
    bDel:SetPoint("LEFT", bRen, "RIGHT", 4, 0)
    local bSearch = UI.CreateButton(top, L.SHOP_SEARCH, 160, 24, nil, "primary")
    bSearch:SetPoint("RIGHT", top, "RIGHT", 0, 0)
    for _, b in ipairs({ bNew, bRen, bDel, bSearch }) do
        if b.label and b.label.GetStringWidth then
            local w = math.ceil((b.label:GetStringWidth() or 0) + 16)
            if w > (tonumber(b:GetWidth()) or 0) then b:SetWidth(w) end
        end
    end

    ------------------------------------------------------------------
    -- Links: Eintraege der Liste, darunter bei Bedarf das Bearbeitungsfeld
    ------------------------------------------------------------------
    -- Hintergruende sind selbst die Eltern der Inhalte: Beschriftungen auf einem Rahmen darunter wuerden vom
    -- Hintergrund verdeckt (0.14.1: "Eintraege (1)", "Hoechstpreis", "Stufe" waren unsichtbar)
    local left = UI.CreatePanel(page, "card", "bronze")
    left:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -10)
    left:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 0)
    left:SetWidth(LIST_W)
    local title = UI.CreateLabel(left, "", { size = 12, color = "gold" })
    title:SetPoint("TOPLEFT", left, "TOPLEFT", 8, -9)
    local bAddEntry = UI.CreateButton(left, L.SHOP_ADD_ENTRY, 90, 20, nil, "primary")
    bAddEntry:SetPoint("TOPRIGHT", left, "TOPRIGHT", -6, -5)
    local emptyHint = UI.CreateLabel(left, L.SHOP_ENTRIES_EMPTY, { size = 11, color = "textDim" })
    emptyHint:SetPoint("TOPLEFT", left, "TOPLEFT", 8, -34)
    emptyHint:SetPoint("RIGHT", left, "RIGHT", -8, 0)
    local entryScroll = UI.CreateScrollFrame(left)
    entryScroll:SetPoint("TOPLEFT", left, "TOPLEFT", 4, -30)
    entryScroll:SetPoint("RIGHT", left, "RIGHT", -4, 0)
    local entryRows = {}

    -- Bearbeitungsfeld (nur sichtbar bei "+ Eintrag" oder Klick auf eine Zeile): Formular, links Beschriftung,
    -- rechts Feld, jede Angabe eine Zeile (0.14.1)
    local editor = UI.CreatePanel(left, "bgDeep", "gold")
    editor:SetPoint("BOTTOMLEFT", left, "BOTTOMLEFT", 6, 6)
    editor:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -6, 6)
    editor:SetHeight(EDIT_H)
    editor:Hide()
    local edTitle = UI.CreateLabel(editor, "", { size = 12, color = "gold" })
    edTitle:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, -8)

    local FIELD_X = 96
    local function RowY(n) return -28 - (n - 1) * 30 end
    local function RowLabel(text, n)
        local l = UI.CreateLabel(editor, text, { size = 12 })
        l:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, RowY(n) - 4)
        return l
    end

    local term = Edit(editor, 200, 22)
    term:SetPoint("TOPLEFT", editor, "TOPLEFT", 10, RowY(1))
    term:SetPoint("RIGHT", editor, "RIGHT", -10, 0)
    term.edit:SetScript("OnEditFocusGained", function() activeTerm = term end)
    term.edit:SetScript("OnTextChanged", function(_, user) if user then term.exactFromLink = nil end end)
    local termHint = UI.CreateLabel(term, L.SHOP_TERM_HINT, { size = 11, color = "textDim" })
    termHint:SetPoint("LEFT", term, "LEFT", 8, 0)
    termHint:SetPoint("RIGHT", term, "RIGHT", -8, 0)
    termHint:SetWordWrap(false)
    term.edit:HookScript("OnTextChanged", function() if term:GetText() == "" then termHint:Show() else termHint:Hide() end end)

    local exact = UI.CreateCheckbox(editor, L.SHOP_EXACT, function() return editor.exact == true end, function(v) editor.exact = v and true or false end)
    exact:SetPoint("TOPLEFT", editor, "TOPLEFT", 8, RowY(2))
    exact:SetWidth(200)

    RowLabel(L.SHOP_MAX, 3)
    local maxBox = Edit(editor, 110, 22)
    maxBox:SetPoint("TOPLEFT", editor, "TOPLEFT", FIELD_X, RowY(3))
    local maxInfo = InfoIcon(editor, L.SHOP_MAX, L.SHOP_MAX_HINT)
    maxInfo:SetPoint("LEFT", maxBox, "RIGHT", 6, 0)

    RowLabel(L.SHOP_LEVEL, 4)
    local lvlMin = Edit(editor, 40, 22)
    lvlMin:SetPoint("TOPLEFT", editor, "TOPLEFT", FIELD_X, RowY(4))
    lvlMin.edit:SetNumeric(true) lvlMin.edit:SetMaxLetters(2)
    local dash = UI.CreateLabel(editor, "–", { size = 12, color = "textDim" })
    dash:SetPoint("LEFT", lvlMin, "RIGHT", 6, 0)
    local lvlMax = Edit(editor, 40, 22)
    lvlMax:SetPoint("LEFT", lvlMin, "RIGHT", 20, 0)
    lvlMax.edit:SetNumeric(true) lvlMax.edit:SetMaxLetters(2)

    RowLabel(L.SHOP_QUALITY, 5)
    local qualDD = UI.CreateDropdown(editor, 140, 22, {
        getOptions = function()
            local o = {}
            for i = 1, 6 do o[#o + 1] = { value = QUALS[i] or -1, text = QualText(QUALS[i]) } end
            return o
        end,
        textOf = function(v) return QualText(v ~= -1 and v or nil) end,
        onChange = function(v) editor.minQuality = (v ~= -1) and v or nil end,
    })
    qualDD:SetPoint("TOPLEFT", editor, "TOPLEFT", FIELD_X, RowY(5))
    qualDD:SetValue(-1)

    local bAdd = UI.CreateButton(editor, L.SHOP_ADD, 100, 22, nil, "primary")
    bAdd:SetPoint("BOTTOMRIGHT", editor, "BOTTOMRIGHT", -10, 10)
    local bCancel = UI.CreateButton(editor, L.SHOP_CANCEL_EDIT, 90, 22, nil)
    bCancel:SetPoint("RIGHT", bAdd, "LEFT", -6, 0)

    local function Layout()
        entryScroll:ClearAllPoints()
        entryScroll:SetPoint("TOPLEFT", left, "TOPLEFT", 4, -30)
        if editor:IsShown() then
            entryScroll:SetPoint("BOTTOMRIGHT", editor, "TOPRIGHT", 2, 6)
        else
            entryScroll:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", -4, 4)
        end
    end

    ------------------------------------------------------------------
    -- Rechts: Ergebnisse
    ------------------------------------------------------------------
    local right = CreateFrame("Frame", nil, page)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 12, 0)
    right:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    local resTitle = UI.CreateLabel(right, L.SHOP_RESULTS, { size = 12, color = "gold" })
    resTitle:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -8)
    local status = UI.CreateLabel(right, "", { size = 11, color = "textDim" })
    status:SetPoint("LEFT", resTitle, "RIGHT", 10, 0)
    status:SetPoint("RIGHT", right, "RIGHT", 0, 0)
    status:SetWordWrap(false)
    local head = CreateFrame("Frame", nil, right)
    head:SetPoint("TOPLEFT", right, "TOPLEFT", 0, -30)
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
        editor.exact = false
        exact:Refresh()
        maxBox:SetText("")
        lvlMin:SetText("") lvlMax:SetText("")
        editor.minQuality = nil
        qualDD:SetValue(-1)
        bAdd:SetLabel(L.SHOP_ADD)
        edTitle:SetText(L.SHOP_EDIT_NEW)
    end

    local function CloseEditor()
        ClearForm()
        editor:Hide()
        if term.edit:HasFocus() then term.edit:ClearFocus() end
        Layout()
    end

    local function OpenEditor()
        editor:Show()
        Layout()
    end

    local function FillForm(e, i)
        editIndex = i
        term:SetText(e.term)
        editor.exact = e.exact and true or false
        exact:Refresh()
        maxBox:SetText(Shop.MoneyText(e.maxPrice))
        lvlMin:SetText(e.minLevel and tostring(e.minLevel) or "")
        lvlMax:SetText(e.maxLevel and tostring(e.maxLevel) or "")
        editor.minQuality = e.minQuality
        qualDD:SetValue(e.minQuality or -1)
        bAdd:SetLabel(L.SHOP_SAVE)
        edTitle:SetText(L.SHOP_EDIT_OLD)
        OpenEditor()
    end

    local function FormEntry()
        local t, linkExact, id = Shop.TermFromText(term:GetText())
        if t == "" then return nil end
        local e = { term = t, exact = (editor.exact or linkExact or term.exactFromLink) and true or false, itemID = id,
            maxPrice = Shop.ParseMoney(maxBox:GetText()), minLevel = tonumber(lvlMin:GetText()),
            maxLevel = tonumber(lvlMax:GetText()), minQuality = editor.minQuality }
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
        -- Klick auf die Zeile zeigt das Item wie "Anzeigen" (0.14.0)
        r:SetScript("OnMouseUp", function(self, button)
            if button == "LeftButton" and self.data and Auction.ShowInAH then Auction.ShowInAH(self.data.id) end
        end)
        r.hl = r:CreateTexture(nil, "BACKGROUND")
        r.hl:SetAllPoints(r)
        r.hl:SetColorTexture(1, 0.82, 0, 0.08)
        r.hl:Hide()
        r:HookScript("OnEnter", function(self) self.hl:Show() end)
        r:HookScript("OnLeave", function(self) self.hl:Hide() end)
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
                r.bg:SetColorTexture(1, 0.82, 0, 0.12)
                r.hl = r:CreateTexture(nil, "BACKGROUND")
                r.hl:SetAllPoints(r)
                r.hl:SetColorTexture(1, 1, 1, 0.05)
                r.hl:Hide()
                r.del = UI.CreateButton(r, "X", 20, 18, function()
                    local l = Shop.Selected()
                    if l and r.index then
                        local wasEdit = editIndex == r.index
                        Shop.RemoveItem(l.name, r.index)
                        if wasEdit then CloseEditor() end
                    end
                end, "danger")
                r.del:SetPoint("RIGHT", r, "RIGHT", 0, 0)
                r.del:Hide()
                -- X nur beim Drueberfahren
                local function Over() return (r.IsMouseOver and r:IsMouseOver()) or (r.del.IsMouseOver and r.del:IsMouseOver()) end
                r:SetScript("OnEnter", function() r.hl:Show() r.del:Show() end)
                r:SetScript("OnLeave", function() if not Over() then r.hl:Hide() r.del:Hide() end end)
                if r.del.HookScript then
                    r.del:HookScript("OnLeave", function() if not Over() then r.hl:Hide() r.del:Hide() end end)
                end
                r.text = UI.CreateLabel(r, "", { size = 12 })
                r.text:SetPoint("LEFT", r, "LEFT", 4, 0)
                r.text:SetPoint("RIGHT", r, "RIGHT", -24, 0)
                r.text:SetWordWrap(false)
                r:SetScript("OnClick", function(self)
                    local l = Shop.Selected()
                    local en = l and l.items[self.index]
                    if en then FillForm(en, self.index) FillEntries(l) end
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
        if list and #items == 0 then emptyHint:Show() else emptyHint:Hide() end
    end

    -- Namensmodus fuer Neu / Umbenennen: Feld statt Menue, Knoepfe werden zu OK / Abbrechen
    local nameMode       -- nil | "new" | "rename"
    local delArmed

    local function SetNameMode(mode)
        nameMode = mode
        if mode then
            listDD:Hide()
            nameBox:Show()
            local sel = Shop.Selected()
            nameBox:SetText(mode == "rename" and sel and sel.name or "")
            nameBox.edit:SetFocus()
            bNew:SetLabel(L.SHOP_OK)
            bNew:SetStyle("primary")
            bRen:SetLabel(L.SHOP_CANCEL_EDIT)
            bDel:Hide()
        else
            nameBox:Hide()
            if nameBox.edit:HasFocus() then nameBox.edit:ClearFocus() end
            listDD:Show()
            bNew:SetLabel(L.SHOP_NEW)
            bNew:SetStyle("default")
            bRen:SetLabel(L.SHOP_RENAME)
            bDel:Show()
        end
    end

    function page.Refresh()
        local sel = Shop.Selected()
        if sel then
            listDD:SetValue(sel.name)
            title:SetText(string.format(L.SHOP_ENTRIES, #sel.items))
            bAddEntry:Show()
        else
            listDD:SetValue(nil)
            listDD:SetLabel(L.SHOP_NO_LIST)
            title:SetText("")
            bAddEntry:Hide()
            if editor:IsShown() then CloseEditor() end
        end
        bRen:SetAlpha((sel or nameMode) and 1 or 0.5)
        bDel:SetAlpha(sel and 1 or 0.5)
        if delArmed and (not sel or sel.name ~= delArmed) then
            delArmed = nil
            bDel:SetLabel(L.SHOP_DELETE)
            bDel:SetStyle("default")
        end
        FillEntries(sel)
        local live = Shop.CanSearchLive()
        bSearch:SetLabel(Shop.queue and L.SHOP_CANCEL or (live and L.SHOP_SEARCH or L.SHOP_SEARCH_SCAN))
        if not Shop.queue then
            status:SetText(live and L.SHOP_STATUS_LIVE or L.SHOP_STATUS_SCAN)
        end
        FillResults()
    end

    local function ConfirmName()
        local name = nameBox:GetText()
        if nameMode == "new" then
            if name == "" then name = L.SHOP_DEFAULT_LIST .. " " .. (#Shop.Lists() + 1) end
            local l, why = Shop.NewList(name)
            if not l and why == "exists" then FW:Print(string.format(L.SHOP_LIST_EXISTS, name)) return end
            results = {}
            CloseEditor()
        elseif nameMode == "rename" then
            local sel = Shop.Selected()
            if sel then
                local ok, why = Shop.RenameList(sel.name, name)
                if not ok and why == "exists" then FW:Print(string.format(L.SHOP_LIST_EXISTS, name)) return end
            end
        end
        SetNameMode(nil)
        page.Refresh()
    end

    -- Knoepfe
    bNew:SetScript("OnClick", function()
        if nameMode then ConfirmName() else SetNameMode("new") end
    end)
    bRen:SetScript("OnClick", function()
        if nameMode then SetNameMode(nil) page.Refresh() return end
        if Shop.Selected() then SetNameMode("rename") end
    end)
    nameBox.onEnter = ConfirmName
    nameBox.edit:SetScript("OnEscapePressed", function() SetNameMode(nil) page.Refresh() end)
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
        results = {}
        CloseEditor()
    end)
    listDD.fwOnChange = function(v)
        if v and Shop.Select(v) then results = {} CloseEditor() page.Refresh() end
    end
    bAddEntry:SetScript("OnClick", function()
        ClearForm()
        OpenEditor()
        term.edit:SetFocus()
        FillEntries(Shop.Selected())
    end)
    bCancel:SetScript("OnClick", function() CloseEditor() FillEntries(Shop.Selected()) end)
    bAdd:SetScript("OnClick", function()
        local e = FormEntry()
        if not e then return end
        local sel = Shop.Selected()
        if editIndex and sel then
            Shop.UpdateItem(sel.name, editIndex, { term = e.term, exact = e.exact, itemID = e.itemID or false,
                maxPrice = e.maxPrice or false, minLevel = e.minLevel or false, maxLevel = e.maxLevel or false,
                minQuality = e.minQuality or false })
            CloseEditor()
        else
            local ok, why = Shop.AddItem(nil, e)
            if not ok and why == "exists" then FW:Print(string.format(L.SHOP_EXISTS, e.term)) return end
            -- neuer Eintrag: Feld bleibt offen fuer den naechsten
            ClearForm()
            term.edit:SetFocus()
        end
        page.Refresh()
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
    Layout()
    return page
end
