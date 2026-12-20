local M = {}

-- DCT.ui is private to each mod. Keep its menu/input/style handling, but use
-- unique widget names so UE4SS need not search for an unused object name.
function M.install(DCT, id)
  local ui = DCT.ui
  if not ui or type(StaticConstructObject) ~= "function" or
     type(StaticFindObject) ~= "function" then return end

  local namespace = id .. "_UI_" .. os.time() .. "_" ..
    tostring(ui):gsub("[^%w]", "") .. "_"
  local count = 0
  local warned = {}
  local function valid(obj)
    local ok, result = pcall(function() return obj:IsValid() end)
    return ok and result == true
  end
  local function new(class, tree)
    count = count + 1
    local widget = StaticConstructObject(StaticFindObject("/Script/UMG." .. class),
      tree, FName(namespace .. class .. count))
    if not valid(widget) then error("could not create " .. class, 0) end
    return widget
  end
  local function optional(label, fn)
    local ok, err = pcall(fn)
    if not ok and not warned[label] then
      warned[label] = true
      DCT.warn("%s: %s", label, tostring(err))
    end
  end

  function ui.text(tree, value, size, color, face)
    local style = ui.style()
    local text = new("TextBlock", tree)
    optional("font", function()
      if valid(style.font) then
        text.Font.FontObject = style.font
        text.Font.TypefaceFontName = FName(face or "Regular")
      end
      text.Font.Size = size * ui.font_scale
    end)
    text:SetText(FText(value))
    text:SetColorAndOpacity({ SpecifiedColor = color, ColorUseRule = 0 })
    text:SetVisibility(3)
    return text
  end

  function ui.box(tree, fill, outline, radius, width, padding)
    local border = new("Border", tree)
    optional("rounded box", function()
      local brush = border.Background
      brush.OutlineSettings.CornerRadii = { X = radius, Y = radius, Z = radius, W = radius }
      brush.OutlineSettings.RoundingType = 0
      brush.OutlineSettings.Width = width
      brush.OutlineSettings.Color.SpecifiedColor = outline
      brush.TintColor.SpecifiedColor = { R = 1, G = 1, B = 1, A = 1 }
      brush.DrawAs = 4
    end)
    border:SetBrushColor(fill)
    border:SetPadding(padding)
    return border
  end
end

return M
