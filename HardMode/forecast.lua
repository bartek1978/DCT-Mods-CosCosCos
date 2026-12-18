local M = {}
local function clamp(x) return math.min(1, math.max(0, x)) end

-- ProjectManager release calculation, using Expected instead of rolling an outcome.
-- The two stored rates are hourly. Earnings is applied only at display time.
function M.predict(core, hype, e, factor)
  local share = clamp(e.CoreShare)
  local a, b = e.HypeDecayMinutes, e.CoreDecayMinutes
  if a <= 0 or b <= 0 then return nil end
  local duration = math.max(.5,a)*(1-share) + math.max(.5,b)*share
  local rate = math.max(0,e.Expected)*(1-clamp(e.LaunchPayoutShare))/math.max(.5,duration)
  local keep = 1-clamp(e.FlopChance)*clamp(e.UpdateFlopRevenueLoss)
  local after = (core*keep + rate*share) + (hype*keep + rate*(1-share))
  return after*factor/60, (after-core-hype)*factor/60
end

local function money(x,pl)
  local v = ("$%.2f/min"):format(math.abs(x))
  if pl then v = v:gsub("%.",",") end
  return v
end
local function rows(gs,factor,pl)
  local result = {}
  local products = gs.Products
  local projects = gs.Projects
  local byId = {}
  for i=1,#products do
    local p=products[i]
    byId[p.Id]=p
  end
  for i=1,#projects do
    local j=projects[i]
    local p=byId[j.ProductId]
    if p and j.Kind == 2 then
      local after,delta=M.predict(p.CoreRate,p.HypeRate,j.Estimate,factor)
      local name=p.Name
      if type(name)~="string" then name=name:ToString() end
      local line = name.."   "
      if after then
        line=line..(pl and "Po aktualizacji " or "After update ")..money(after,pl)
          ..(pl and "    Przyrost " or "    Change ")..(delta<0 and "-" or "+")..money(delta,pl)
      else
        line=line..(pl and "Brak danych o czasie zarabiania" or "Decay times unavailable")
      end
      result[#result+1]=line
    end
  end
  if #result==0 then return pl and "Brak aktywnych aktualizacji" or "No active updates" end
  return table.concat(result,"\n")
end

function M.start(config,language)
  local active,window,label,last,serial=false,nil,nil,nil,0
  local function new(class,outer)
    serial=serial+1
    return StaticConstructObject(StaticFindObject("/Script/UMG."..class),outer,FName("HMForecast"..serial))
  end
  local function close()
    active,last=false,nil
    if DCT.valid(window) then window:SetVisibility(1) end
  end
  local function render()
    local gs=DCT.game_state()
    if not DCT.valid(gs) then return close() end
    local pl=language()=="pl"
    local title=pl and "Prognoza aktualizacji  ·  F6" or "Update forecast  ·  F6"
    local text=title.."\n"..rows(gs,config().earnings,pl)
    if not DCT.valid(window) then
      local w=new("UserWidget",DCT.player())
      local tree=new("WidgetTree",w)
      w.WidgetTree=tree
      local canvas=new("CanvasPanel",tree)
      tree.RootWidget=canvas
      local panel=DCT.ui.box(tree,{R=.01,G=.02,B=.045,A=.97},{R=.03,G=.25,B=.55,A=1},8,1,
        {Left=14,Top=10,Right=14,Bottom=10})
      local slot=canvas:AddChildToCanvas(panel)
      slot:SetAnchors({Minimum={X=.5,Y=.8},Maximum={X=.5,Y=.8}})
      slot:SetAlignment({X=.5,Y=1})
      slot:SetAutoSize(true)
      label=DCT.ui.text(tree,"",16,DCT.ui.style().Text)
      panel:SetContent(label)
      w:AddToViewport(901)
      window,last=w,nil
    end
    if last~=text then
      label:SetText(FText(text))
      window:SetVisibility(3)
      last=text
    end
  end
  local function refresh()
    if not active then return end
    local ok,err=pcall(render)
    if not ok then close(); DCT.warn("Update forecast: %s",tostring(err)) end
  end
  DCT.key("F6",function()
    if active then close() else active=true; refresh() end
  end)
  DCT.every(1000,refresh)
  DCT.on("game_ready",close)
end
return M
