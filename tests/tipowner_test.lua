-- Test: Auction.TipOwner legt den Tooltip neben das Freewood-Fenster   texlua tests/tipowner_test.lua
local function Frame(l, r, t, scale)
    return { l = l, r = r, t = t, s = scale or 1, shown = true,
        GetLeft = function(f) return f.l end, GetRight = function(f) return f.r end, GetTop = function(f) return f.t end,
        GetEffectiveScale = function(f) return f.s end, IsVisible = function(f) return f.shown end,
        GetWidth = function(f) return f.r - f.l end }
end
local tt = { GetEffectiveScale = function() return 1 end }
function tt:SetOwner(o, a) self.owner, self.anchor, self.point = o, a, nil end
function tt:ClearAllPoints() self.point = nil end
function tt:SetPoint(p, rel, rp, x, y) self.point = { p, rel, rp, x, y } end
_G.GameTooltip = tt
_G.UIParent = Frame(0, 2000, 1000)
local NS = { Auction = {} }
_G.Freewood = { UI = {} }
local chunk = assert(io.open("AuctionCommon.lua")):read("*a")
-- nur die neue Funktion laden (der Rest der Datei braucht die ganze Oberflaeche)
local fn = chunk:sub((chunk:find("%-%- Tooltip neben das Freewood%-Fenster")))
assert(load("local G, Auction = _G, ...\n" .. fn))(NS.Auction)
local A = NS.Auction

-- Fenster links, rechts viel Platz: Tooltip rechts neben dem Fenster, auf Hoehe der Zeile
_G.FreewoodMainFrame = Frame(20, 1400, 900)
local row = Frame(300, 1300, 500)
A.TipOwner(row)
assert(tt.anchor == "ANCHOR_NONE" and tt.point[1] == "TOPLEFT" and tt.point[3] == "TOPRIGHT", "rechts")
assert(tt.point[4] == 1400 - 1300 + 6 and tt.point[5] == 0, "rechts neben dem Fenster: " .. tt.point[4])
-- Fenster rechts, links mehr Platz: links daneben
_G.FreewoodMainFrame = Frame(700, 1950, 900)
row = Frame(900, 1900, 500)
A.TipOwner(row)
assert(tt.point[1] == "TOPRIGHT" and tt.point[3] == "TOPLEFT" and tt.point[4] == 700 - 900 - 6, "links")
-- Fensterskalierung 0,85 wird umgerechnet
_G.FreewoodMainFrame = Frame(20, 1400, 900, 0.85)
row = Frame(300, 1300, 500, 0.85)
A.TipOwner(row)
assert(math.abs(tt.point[4] - ((1400 * 0.85 - 1300 * 0.85) + 6)) < 1e-9, "Skalierung")
-- Fenster nicht sichtbar: wie bisher
_G.FreewoodMainFrame.shown = false
A.TipOwner(row)
assert(tt.anchor == "ANCHOR_RIGHT", "ohne Fenster wie bisher")
print("tipowner_test OK")
