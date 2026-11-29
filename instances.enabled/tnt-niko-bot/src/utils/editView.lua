--- Перерисовка карточки на месте для callback-команд.
--
local bot = require('bot')

--- Правка сообщения с нажатой кнопкой под новый view.
-- @tparam table ctx контекст callback-обновления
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
