local M = {}

function M.cooling_kind(entry)
  if entry and entry.mode == "array" then return "none" end
  if entry and (tonumber(entry.tier) or 0) >= 4 then return "liquid" end
  return "air"
end

function M.cooling_issues(entry, state)
  state = state or {}
  local kind = M.cooling_kind(entry)
  local throttled = state.tf ~= nil and (state.tf.cool or 1) < 1
  if kind == "liquid" then
    local missing_drain = state.drain_connected == false
    local missing_water = state.water_connected == false
    return false, missing_water or (throttled and not missing_drain), missing_drain
  end
  if kind == "air" then
    return state.cool_src == "None" or throttled, false, false
  end
  return false, false, false
end

return M
