--- Поверхностная копия map как обычная Lua-таблица.
-- Для правки tuple-полей внутри транзакции перед записью. nil -> {}.
--
local function copyMap(map)
  local copy = {}
  for key, value in pairs(map or {}) do
    copy[key] = value
  end
  return copy
end

return copyMap
