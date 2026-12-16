-- DistributorGroups/aim.lua: obiekt pod celownikiem.
-- Gra sama liczy cel śledzeniem promienia: komponent Interaction postaci. Mod tylko pyta, co wyszło.
local Aim = {}

local function try(fn, ...)
  local ok, r = pcall(fn, ...)
  if ok then return r end
  return nil
end

local function valid(o)
  if o == nil then return false end
  return try(function() return o:IsValid() == true end) == true
end

-- { actor, kind = "distributor" | "rack" } albo nil, gdy gracz nie celuje w nic takiego.
function Aim.target()
  local pc = DCT.player()
  local pawn = pc and try(function() return pc.Pawn end)
  local ic = valid(pawn) and try(function() return pawn.Interaction end) or nil
  local actor = valid(ic) and try(function() return ic:GetFocusedActor() end) or nil
  if not valid(actor) then return nil end
  if try(function() return actor:IsA("/Script/AITycoon.DCTServerRack") == true end) then
    return { actor = actor, kind = "rack" }
  end
  if try(function() return actor:IsA("/Script/AITycoon.DCTDistributor") == true end) then
    return { actor = actor, kind = "distributor" }
  end
  return nil
end

-- Czy gra pokazuje teraz kursor (menu gry albo moda): wtedy w celowanie nie wchodzimy.
function Aim.mouse_free()
  local pc = DCT.player()
  return pc == nil or not try(function() return pc.bShowMouseCursor == true end)
end

return Aim
