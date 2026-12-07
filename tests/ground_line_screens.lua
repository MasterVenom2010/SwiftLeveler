local recs = {}
local function tex()
  local t = {}
  function t:SetTexture() end function t:SetBlendMode() end function t:ClearAllPoints() end
  function t:SetPoint(a,b,c,x,y) self.x, self.y, self.rel = x, y, b end
  function t:SetSize(w,h) self.w, self.h = w,h end
  function t:SetVertexColor(r,g,b,a) self.a = a or 1 end
  function t:SetRotation() end function t:SetColorTexture() end function t:SetDrawLayer() end
  function t:Show() self.shown=true end function t:Hide() self.shown=false end
  function t:SetShadowOffset() end function t:SetText(s) self.text=s end function t:SetTextColor() end
  recs[#recs+1]=t return t
end
local SCR = {}
CreateFrame = function(_, name, parent)
  local f = { scale = 1 }
  function f:SetAllPoints() end function f:SetFrameStrata() end function f:EnableMouse() end
  function f:CreateTexture() return tex() end function f:CreateFontString() return tex() end
  function f:SetScript() end function f:RegisterEvent() end function f:ClearAllPoints() end
  function f:SetScale(s) self.scale = s end
  -- a frame filling WorldFrame: its size in its own units
  function f:GetWidth() return SCR.px_w / (SCR.wf_eff * self.scale) end
  function f:GetHeight() return SCR.px_h / (SCR.wf_eff * self.scale) end
  return f
end
WorldFrame = { GetEffectiveScale = function() return SCR.wf_eff end }
UIParent = { GetEffectiveScale = function() return SCR.ui_eff end, IsShown = function() return true end }
CVARS = {}
GetCVar = function(n) return CVARS[n] end
SwiftLevelerDB = { guide = "line", lineLabel = false }
SwiftLevelerCharDB = {}
NS = { Core = { current = { target = { pt = {} } }, state = {} }, UI = {} }
NS.UI.Offset = function() return 0, -30 end   -- 30 yd straight ahead (bearing math: dy negative = north?)
GetPlayerFacing = function() return 0 end
GetCameraZoom = function() return 10 end
assert(loadfile("SwiftLeveler/GroundLine.lua"))("x", NS)
function run(px_w, px_h, wf_eff, ui_eff)
  SCR.px_w, SCR.px_h, SCR.wf_eff, SCR.ui_eff = px_w, px_h, wf_eff, ui_eff
  recs = {}
  -- fresh module each time so create() runs with the new screen
  NS.GroundLine = nil
  assert(loadfile("SwiftLeveler/GroundLine.lua"))("x", NS)
  NS.GroundLine.Update(1.0)
  -- frame units -> pixels: unit * wf_eff * frame scale(ui/wf) = unit * ui_eff
  local out = {}
  for _, r in ipairs(recs) do
    if r.shown and r.x and r.w then out[#out+1] = { r.x * ui_eff / px_w, r.y * ui_eff / px_h, r.h * ui_eff / px_h } end
  end
  return out
end
local cases = {
  {"1080p default", 1920,1080, 1, 768/1080},
  {"1440p default", 2560,1440, 1, 768/1440},
  {"4K default", 3840,2160, 1, 768/2160},
  {"4K pixel-perfect", 3840,2160, 1, 1},
  {"ultrawide 3440x1440", 3440,1440, 1, 768/1440},
  {"1280x720 big UI", 1280,720, 1, 1.1*768/720},
  {"1080p ElvUI 0.53", 1920,1080, 1, 0.53},
}
for _, c in ipairs(cases) do
  local o = run(c[2], c[3], c[4], c[5])
  local a = o[4]
  print(("%-22s marks=%d  4th mark at x=%.3f y=%.3f size=%.4f of screen height"):format(c[1], #o, a[1] * (c[2]/c[3]) / (c[2]/c[3]), a[2], a[3]))
end
CVARS.cameraFov = "70"
local o = run(1920,1080,1,768/1080) print("fov 70: 4th y", o[4][2])
CVARS.cameraFov = nil; CVARS.test_cameraOverShoulder = "1"
o = run(1920,1080,1,768/1080) print("over-shoulder 1: 4th x", o[4][1])
CVARS.test_cameraOverShoulder = nil
GetCameraZoom = function() return 0 end
o = run(1920,1080,1,768/1080) print("first person marks", #o, "firstPerson flag", NS.GroundLine.firstPerson)
