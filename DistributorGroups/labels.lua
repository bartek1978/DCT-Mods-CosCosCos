local Labels = {}

local CANVAS = "/Script/UMG.CanvasPanel"
local OVERLAY = "/Script/UMG.Overlay"
local BORDER = "/Script/UMG.Border"
local COLOR = { R = 0.96, G = 0.89, B = 0.52, A = 1 }

function Labels.new(game, groups, texts)
  local cache = {}
  local warned = {}
  local overlay_count = 0

  local function screen_panel(tree, root)
    if root:IsA(CANVAS) or root:IsA(OVERLAY) then return root end
    if not root:IsA(BORDER) then return nil end
    local content = root:GetContent()
    if not game.valid(content) then return nil end
    if content:IsA(CANVAS) or content:IsA(OVERLAY) then return content end

    overlay_count = overlay_count + 1
    local panel = StaticConstructObject(StaticFindObject(OVERLAY), tree,
      FName("DistributorGroupsScreenOverlay_" .. overlay_count))
    if not game.valid(panel) then return nil end
    local old_slot = content.Slot
    local padding, horizontal, vertical = old_slot.Padding, old_slot.HorizontalAlignment, old_slot.VerticalAlignment
    local function apply(slot)
      slot:SetPadding(padding)
      slot:SetHorizontalAlignment(horizontal)
      slot:SetVerticalAlignment(vertical)
    end
    local function restore()
      if game.same(root:GetContent(), panel) or not game.valid(root:GetContent()) then
        if game.valid(content) then
          content:RemoveFromParent()
          apply(root:SetContent(content))
        end
      end
    end
    local ok, err = pcall(function()
      content:RemoveFromParent()
      apply(root:SetContent(panel))
      local slot = panel:AddChildToOverlay(content)
      slot:SetHorizontalAlignment(0)
      slot:SetVerticalAlignment(0)
    end)
    if not ok then pcall(restore); error(err, 0) end
    return panel, restore
  end

  local function add_label(screen, tree, panel)
    local canvas = panel:IsA(CANVAS)
    local draw_size = screen:GetDrawSize()
    local font_size = math.max(10, math.floor(draw_size.Y * 0.12 + 0.5))
    local inset = math.max(4, math.floor(draw_size.Y * 0.06 + 0.5))
    local label = DCT.ui.text(tree, "", font_size, COLOR)
    label:SetVisibility(3)
    if canvas then
      local slot = panel:AddChildToCanvas(label)
      slot:SetAnchors({ Minimum = { X = 1, Y = 1 }, Maximum = { X = 1, Y = 1 } })
      slot:SetAlignment({ X = 1, Y = 1 })
      slot:SetPosition({ X = -inset, Y = -inset })
      slot:SetAutoSize(true)
      slot:SetZOrder(1)
    else
      local slot = panel:AddChildToOverlay(label)
      slot:SetHorizontalAlignment(3)
      slot:SetVerticalAlignment(3)
      slot:SetPadding({ Left = 0, Right = inset, Top = 0, Bottom = inset })
    end
    return label
  end

  local function forget(id, item)
    if game.valid(item.label) then pcall(function() item.label:RemoveFromParent() end) end
    if item.restore and game.valid(item.root) then pcall(item.restore) end
    cache[id] = nil
  end

  local function update(actor, id)
    local screen = actor.Screen
    local widget = game.valid(screen) and screen:GetUserWidgetObject()
    local item = cache[id]
    if not game.valid(widget) then return end
    local tree = widget.WidgetTree
    local root = game.valid(tree) and tree.RootWidget
    if not game.valid(root) then return end
    if item and (not game.same(item.root, root) or not game.valid(item.label)) then
      forget(id, item)
      item = nil
    end
    local letter = texts.letter(groups.of(actor))
    if not item and letter then
      local panel, restore = screen_panel(tree, root)
      if not panel then
        local class = root:GetClass():GetFullName()
        if not warned[class] then
          warned[class] = true
          DCT.warn("DistributorGroups: unsupported device screen root %s", class)
        end
        return
      end
      local ok, label = pcall(add_label, screen, tree, panel)
      if not ok then
        if restore then pcall(restore) end
        error(label, 0)
      end
      item = { label = label, root = root, restore = restore }
      cache[id] = item
    end
    local value = letter and (texts.get().group_label .. " " .. letter) or ""
    if item and item.value ~= value then
      item.label:SetText(FText(value))
      item.label:SetVisibility(letter and 3 or 1)
      item.value = value
      screen:RequestRedraw()
    end
  end

  local function refresh()
    if not DCT.game_state() then return end
    local seen = {}
    for _, actor in ipairs(game.distributors()) do
      local id = actor:GetFullName()
      seen[id] = true
      local ok, err = pcall(update, actor, id)
      if not ok and not warned[tostring(err)] then
        warned[tostring(err)] = true
        DCT.warn("DistributorGroups screen label: %s", tostring(err))
      end
    end
    for id, item in pairs(cache) do
      if not seen[id] then forget(id, item) end
    end
  end

  return {
    refresh = refresh,
    reset = function()
      for id, item in pairs(cache) do forget(id, item) end
      warned = {}
    end,
  }
end

return Labels
