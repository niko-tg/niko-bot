--- Проверка сообщения на ссылки.
--
local entity_type = require('bot.enums.entity_type')

--- Типы сущностей-ссылок.
local LINK_ENTITY_TYPES = {
  [entity_type.URL] = true, -- ссылка текстом
  [entity_type.TEXT_LINK] = true, -- кликабельный текст со ссылкой
}

--- Есть ли среди сущностей сообщения ссылка.
-- @tparam ?table entities entities или caption_entities сообщения
-- @treturn boolean
local function hasLinks(entities)
  if entities == nil then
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
