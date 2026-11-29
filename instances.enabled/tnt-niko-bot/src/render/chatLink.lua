--- Название чата: ссылка t.me/<username> для публичных, иначе title, иначе #id.
--
local hdec = require('bot.libs.hdec')

--- @tparam table chat запись чата или строка топа с полями title, username
-- @tparam number chatId id чата, подставляется если title пустой
-- @treturn string готовая HTML-разметка
local function chatLink(chat, chatId)
  local title = (chat.title ~= nil and chat.title ~= '') and chat.title
    or ('#'..tostring(chatId))

  if type(chat.username) == 'string' and chat.username ~= '' then
    return hdec.url('https://t.me/'..chat.username, title)
  end

  return hdec.escape(title)
end

return chatLink
