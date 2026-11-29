--- Название чата для вывода.
--
local hdec = require('bot.libs.hdec')

--- Ссылка t.me/<username> для публичного чата, иначе экранированный title.
-- Пустой title заменяется на '#chatId'.
-- @tparam table chat запись чата или строка топа с полями title, username
-- @tparam number chatId id чата для подстановки вместо пустого title
-- @treturn string HTML-разметка
local function chatLink(chat, chatId)
  local title = chat.title
  if title == nil or title == '' then
    title = '#' .. tostring(chatId)
  end

  if type(chat.username) == 'string' and chat.username ~= '' then
    return hdec.url('https://t.me/' .. chat.username, title)
  end

  return hdec.escape(title)
end

return chatLink
