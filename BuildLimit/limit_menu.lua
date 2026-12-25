local M = {}
local CATALOG = "/Game/DCT/Data/DA_DCT_BuildCatalog.DA_DCT_BuildCatalog"

local function get(fn)
  local ok, value = pcall(fn)
  if ok then return value end
end

local function valid(obj)
  return obj and get(function() return obj:IsValid() end) == true
end

local function text(value)
  if type(value) == "string" then return value end
  return get(function() return value:ToString() end)
end

local function name(def)
  if valid(def) then return text(def:GetFName()) end
end

local function index_titles()
  local catalog = DCT.object(CATALOG)
  if not valid(catalog) then return nil end
  local entries, titles = catalog.Entries, {}
  for i = 1, #entries do
    local def = entries[i]
    if valid(def) then
      local title = text(def.DisplayName)
      local id = name(def)
      if title and id then
        local previous = titles[title]
        if previous == nil then titles[title] = def
        elseif previous and name(previous) ~= id then titles[title] = false end
      end
    end
  end
  return titles
end

local function limit_line(rule, pool, counts, level, top, pl)
  local cap = rule:limit(pool, level, top)
  if cap == math.huge then return nil end
  return (pl and "Limit budowy %d/%d" or "Build limit %d/%d"):format(counts[pool] or 0, cap)
end

local function create(player)
  local function new(class, outer)
    return StaticConstructObject(StaticFindObject("/Script/UMG." .. class), outer)
  end

  local view = new("UserWidget", player)
  local tree = new("WidgetTree", view)
  view.WidgetTree = tree
  local canvas = new("CanvasPanel", tree)
  tree.RootWidget = canvas
  local style = DCT.ui.style()
  local box = DCT.ui.box(tree, {R=0.01,G=0.02,B=0.04,A=0.98},
    {R=0.15,G=0.28,B=0.45,A=1}, 8, 1, {Left=12,Top=6,Right=12,Bottom=6})
  local label = DCT.ui.text(tree, "", style.BodySize or 17, style.Text)
  box:SetContent(label)
  local slot = canvas:AddChildToCanvas(box)
  -- Ograniczenie: kotwica Y=0.96 może kolidować z tooltipami kart menu budowy;
  -- ewentualne przesunięcie wymaga testu w grze, nie zmieniamy na ślepo.
  slot:SetAnchors({Minimum={X=0.5,Y=0.96},Maximum={X=0.5,Y=0.96}})
  slot:SetAlignment({X=0.5,Y=1})
  slot:SetAutoSize(true)
  view:SetVisibility(1)
  view:AddToViewport(900)
  return view, label
end

function M.start(game, get_rule, get_lang)
  local view, label, shown, titles, pages
  local ticks, failed = 0, false
  local hovered, hovered_page, next_refresh

  local function show(line)
    if line == shown or not valid(view) then return end
    if line then label:SetText(FText(line)) end
    view:SetVisibility(line and 3 or 1)
    shown = line
  end

  local function hovered_card()
    ticks = ticks + 1
    if valid(hovered_page) and hovered_page:IsVisible()
      and valid(hovered) and hovered:IsHovered() then
      return hovered, hovered_page
    end
    if not pages or ticks % 20 == 0 then pages = FindAllOf("DCTBuildPageWidget") or {} end
    for _, page in ipairs(pages) do
      if valid(page) and page:IsVisible() and valid(page.Grid) then
        local grid = page.Grid
        for i = 0, grid:GetChildrenCount() - 1 do
          local card = grid:GetChildAt(i)
          if valid(card) and card:IsHovered() then return card, page end
        end
      end
    end
  end

  local function update()
    local player = DCT.player()
    local hud = valid(player) and get(function() return player:GetHUD() end)
    if not valid(hud) and valid(player) then hud = get(function() return player.MyHUD end) end
    local open = valid(hud) and get(function() return hud:IsCompanyMenuOpen() end)
    if not open then
      hovered, hovered_page, next_refresh = nil, nil, nil
      show(nil)
      return
    end

    local card, page = hovered_card()
    if not card then
      hovered, hovered_page, next_refresh = nil, nil, nil
      show(nil)
      return
    end
    if valid(hovered) and card:GetAddress() == hovered:GetAddress()
      and next_refresh and ticks < next_refresh then return end
    hovered, hovered_page, next_refresh = card, page, ticks + 5

    local level, top = game.levels()
    if not level or not DCT.has_authority() then show(nil) return end
    local title = get(function() return text(card.TitleText:GetText()) end)
    local def = get(function() return card.Data.Definition end)
    if not valid(def) then def = titles and titles[title] end
    local rule = get_rule()
    local pool = valid(def) and game.pool(def)
    local counts = pool and game.pool_counts()
    local line = counts and limit_line(rule, pool, counts, level, top, get_lang() == "pl")
    if line and not valid(view) then view, label = create(player) end
    show(line and title and (title .. "   ·   " .. line) or line or nil)
  end

  local function reset()
    if valid(view) then view:RemoveFromParent() end
    view, label, shown, titles, pages, ticks, failed = nil, nil, nil, nil, nil, 0, false
    hovered, hovered_page, next_refresh = nil, nil, nil
  end

  DCT.every(100, function()
    if failed then return end
    local ok, err = pcall(update)
    if not ok then
      pcall(reset)
      failed = true
      DCT.warn("BuildLimit hover: %s", tostring(err))
    end
  end)
  DCT.on("map_loaded", reset)
  DCT.on("game_ready", function()
    DCT.after(300, function() titles = index_titles() end)
  end)
end

return M
