--- Ответ на команду: в группе реплаем (видно, кому ответ), в ЛС обычным сообщением.
--
local chat_type = require('bot.enums.chat_type')

--- @tparam table ctx контекст обновления
-- @tparam string|table fields текст или поля sendMessage
-- @treturn[1] table ответ Telegram Bot API
-- @treturn[2] table err
local function replyInGroup(ctx, fields)
  if ctx:getChatType() == chat_type.PRIVATE then
    return ctx:reply(fields)
  end

  return ctx:replyToMessage(fields)
end

return replyInGroup
