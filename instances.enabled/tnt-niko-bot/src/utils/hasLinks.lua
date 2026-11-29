--- Есть ли среди сущностей сообщения ссылка (url или встроенная text_link).
--
local entity_type = require('bot.enums.entity_type')

local LINK_ENTITY_TYPES = {
  [entity_type.URL] = true,
  [entity_type.TEXT_LINK] = true,
}

--- @tparam ?table entities сущности сообщения (entities или caption_entities)
-- @treturn boolean
local function hasLinks(entities)
  if not entities then
    return false
  end

  for i = 1, #entities do
    local entity = entities[i]
    if LINK_ENTITY_TYPES[entity.type] then
      return true
    end
  end

  return false
end

return hasLinks
