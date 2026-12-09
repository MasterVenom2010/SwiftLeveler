-- Swift Leveler: a short tour of the card window. A gold outline goes round each part in turn
-- with a note beside it. After the setup, from About or the ··· menu, or /sl tour.
-- Copyright (C) 2026 MasterVenom2010. GPL-3.0-or-later.
local _, NS = ...
local TR = {}
NS.Tour = TR

local bubble, ring, i
local STEPS = {
  { function(f) return f.head end, "Where you are", "The guide you're following and the part of it you're in. The tabs under it switch between your open guides." },
  { function(f) return f.now end, "What to do now", "The step you're on. The ring fills as you do it. Hover it for the full details, click it to see it on the map." },
  { function(f) return f.next[1]:IsShown() and f.next[1] or nil end, "What's next", "The steps after it. Click one to do it now instead." },
  { function(f) return f.logTitle:IsShown() and f.logTitle or nil end, "Your quest log", "Your other quests, finished ones first. Click to go there, Shift-click to link, right-click for more." },
  { function(f) return f.foot end, "Your pace", "Your level and XP an hour, how long to the next level and to 60, and how you're doing against the plan." },
  { function(f) return f.head end, "Buttons", "Hover the window for its buttons. The ··· menu has Pause, All steps, Quick settings and a session timer." },
  { function() return nil end, "That's it", "Follow the card and the line on the ground. /sl tour shows this again." },
}

local function build()
  local S = NS.Style
  ring = CreateFrame("Frame", nil, UIParent)
  ring:SetFrameStrata("TOOLTIP")
  ring.edges = {}
  for k, pts in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = ring:CreateTexture(nil, "OVERLAY")
    t:SetPoint(pts[1]) t:SetPoint(pts[2])
    if k <= 2 then t:SetHeight(2) else t:SetWidth(2) end
    ring.edges[k] = t
  end
  ring:SetScript("OnUpdate", function(self)
    local a = 0.55 + 0.45 * math.sin(GetTime() * 4)
    for _, t in ipairs(self.edges) do t:SetColorTexture(S.GOLD[1], S.GOLD[2], S.GOLD[3], a) end
  end)
  bubble = CreateFrame("Frame", "SwiftLevelerTour", UIParent)
  bubble:SetFrameStrata("TOOLTIP")
  bubble:SetSize(260, 130)
  bubble:EnableMouse(true)
  S.Rounded(bubble, 10, { 1, 1, 1, 0.12 })
  S.Rounded(bubble, 9, S.WINDOW, "BACKGROUND", 1, 1)
  bubble.step = S.Font(bubble, 10, S.GOLD, "LEFT", "GameFontNormalSmall")
  bubble.step:SetPoint("TOPLEFT", 14, -12)
  bubble.title = S.Font(bubble, 14, { 1, 1, 1 })
  bubble.title:SetPoint("TOPLEFT", bubble.step, "BOTTOMLEFT", 0, -3)
  bubble.text = S.Font(bubble, 11, S.DIM)
  bubble.text:SetPoint("TOPLEFT", bubble.title, "BOTTOMLEFT", 0, -6)
  bubble.text:SetWidth(232)
  bubble.text:SetWordWrap(true)
  bubble.next = S.Button(bubble, "Next", 70, 24, "primary")
  bubble.next:SetPoint("BOTTOMRIGHT", -12, 10)
  bubble.next:SetScript("OnClick", function() TR.Go(i + 1) end)
  bubble.back = S.Button(bubble, "Back", 60, 24, "ghost")
  bubble.back:SetPoint("RIGHT", bubble.next, "LEFT", -6, 0)
  bubble.back:SetScript("OnClick", function() TR.Go(i - 1) end)
  bubble.skip = S.Button(bubble, "End tour", 76, 24, "link")
  bubble.skip:SetPoint("BOTTOMLEFT", 6, 10)
  bubble.skip:SetScript("OnClick", function() TR.Stop() end)
end

function TR.Go(n)
  local f = NS.Cards and NS.Cards.Frame()
  if not f or n < 1 or n > #STEPS then TR.Stop() return end
  i = n
  local st = STEPS[n]
  local target = st[1](f)
  bubble.step:SetText(("TOUR  ·  %d OF %d"):format(n, #STEPS))
  bubble.title:SetText(st[2])
  bubble.text:SetText(st[3])
  bubble:SetHeight(64 + (bubble.text:GetStringHeight() or 30) + 30)
  bubble.back:SetShown(n > 1)
  bubble.next:SetLabel(n == #STEPS and "Done" or "Next")
  bubble:ClearAllPoints()
  if target then
    ring:ClearAllPoints()
    ring:SetPoint("TOPLEFT", target, "TOPLEFT", -4, 4)
    ring:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 4, -4)
    ring:Show()
    -- beside the window, on the side with room
    local left = f:GetLeft() or 0
    if left > 290 then bubble:SetPoint("RIGHT", target, "LEFT", -14, 0)
    else bubble:SetPoint("LEFT", target, "RIGHT", 14, 0) end
  else
    ring:Hide()
    bubble:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
  end
  bubble:Show()
end

function TR.Start()
  if not (NS.Cards and NS.Cards.On()) then
    if NS.Core then NS.Core.msg("The tour shows the card window: pick Cards in Settings > Card window > Layout first.") end
    return
  end
  if SwiftLevelerCharDB.hidden then SwiftLevelerCharDB.hidden = false NS.UI.ApplyVisibility() end
  NS.Cards.Refresh()
  if not bubble then build() end
  TR.Go(1)
end

function TR.Stop()
  if bubble then bubble:Hide() end
  if ring then ring:Hide() end
  SwiftLevelerDB.tourDone = true
end
