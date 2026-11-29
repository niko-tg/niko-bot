--- Рендер карточки брака пользователя.
--
local hdec = require('bot.libs.hdec')
local timeToDays = require('src.utils.timeToDays')
local inlineCallbackKeyboard = require('bot.middlewares.inlineCallbackKeyboard')
local marriagesService = require('src.services.marriages')
local userMentionById = require('src.render.userMentionById')

local CARD = [[
💍 <b>Твой брак</b>
${sep}
Партнёр: ${partner}
Вместе: <b>${days}</b> дн.
]]

local NOT_MARRIED = ([[
💍 <b>Брак</b>
${sep}
Ты пока ни с кем не в браке 🥺
Чтобы пожениться - ответь на сообщение человека и напиши <code>вбрак</code>
]]):f({ sep = hdec.sep })

local render = {}

--- Карточка брака вызвавшего: партнёр, сколько дней вместе + кнопка развода.
-- @tparam number ownerId
-- @treturn[1] table { text, keyboard }
-- @treturn[2] table err
function render.card(ownerId)
  local marriage, err = marriagesService.read(ownerId)
  if err then
    return nil, err
  end

  if not marriage then
    return { text = NOT_MARRIED, keyboard = nil }, nil
  end

  local text = CARD:f({
    sep = hdec.sep,
    partner = userMentionById(marriage.partner_id),
    days = timeToDays(marriage.created.timestamp),
  })

  local keyboard = inlineCallbackKeyboard({
    {
      {
        text = '💔 Развестись',
        callback = {
          command = 'cb_divorce',
          arguments = { action = 'ask' },
        },
      },
    },
  })

  return { text = text, keyboard = keyboard }, nil
end

return render
