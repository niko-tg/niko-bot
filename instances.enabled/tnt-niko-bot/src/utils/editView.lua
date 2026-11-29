--- Перерисовка карточки на месте (правка исходного сообщения).
--
-- Для callback'ов: правит сообщение с кнопкой, на которую нажали.
--
local bot = require('bot')

--- @tparam table ctx контекст обновления
-- @tparam table view { text, keyboard }
-- @treturn[1] table ответ Telegram Bot API
-- @treturn[2] table err
local function editView(ctx, view)
  return bot:editMessageText({
    chat_id = ctx:getChatId(),
    message_id = ctx:getMessageId(),
    text = view.text,
    reply_markup = view.keyboard,
  })
end

return editView
