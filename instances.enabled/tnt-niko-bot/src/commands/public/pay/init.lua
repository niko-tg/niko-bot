--- Перевод валюты или кристаллов другому участнику ответом на его сообщение.
--
-- Ответ на сообщение + "дать 10к" -> переводит 10000 автору сообщения.
-- Ответ на сообщение + "дать 5 кристаллов" / "дать кристаллы 5" -> 5 💎.
--
local log = require('log')
local utf8 = require('utf8')
local hdec = require('bot.libs.hdec')
local Command = require('bot.classes.Command')
local separateNumbers = require('src.utils.separateNumbers')
local decodeMoneyString = require('src.utils.decodeMoneyString')
local commandArgs = require('src.utils.commandArgs')
local usersService = require('src.services.users')
local getErrType = require('src.utils.services.getErrType')
local services_error_type = require('src.enums.services.services_error_type')

local command = Command:new({
  commands = { '/pay', 'дать' },
  flags = {
    Command.enum.IN_CHAT,
    Command.enum.REPLY,
  },
})

local USAGE = ([[
ℹ️ <b>Перевод</b>
${sep}
Ответь на сообщение и напиши:
💵 <code>дать 10к</code> - переведёт 10.000р
💎 <code>дать 5 кристаллов</code> - передаст 5 кристаллов
]]):f({ sep = hdec.sep })

local TEMPLATE = [[
${title}
  ╰ ${label}: <b>${value}</b>${unit}
  ╰ От: ${user_from}
  ╰ Кому: ${user_reply}
]]

-- Что переводим: колонка в users, функция перевода и тексты.
local CURRENCIES = {
  money = {
    column = 'balance',
    transfer = usersService.transfer,
    title = '💸 <b>Перевод выполнен</b>',
    label = 'Сумма',
    unit = 'р',
    funds = '💵 Баланс: <b>${value}</b>р',
    insufficient = 'ℹ️ <b>Недостаточно средств</b>',
  },
  crystals = {
    column = 'crystals',
    transfer = usersService.transferCrystals,
    title = '💎 <b>Кристаллы переданы</b>',
    label = 'Количество',
    unit = '',
    funds = '💎 Кристаллы: <b>${value}</b>',
    insufficient = 'ℹ️ <b>Недостаточно кристаллов</b>',
  },
}

--- Слово-маркер кристаллов: 'кристалл', 'кристаллы', 'кристаллов', 'кр', '💎'.
-- @tparam ?string token
-- @treturn boolean
local function isCrystalWord(token)
  if token == nil then
    return false
  end

  local word = utf8.lower(token)
  return word == 'кр' or word == '💎' or word:sub(1, #'крист') == 'крист'
end

--- Количество кристаллов: только целое >= 1 цифрами (без '10к', дробей, '1e3').
-- @tparam ?string token
-- @treturn ?number
local function parseCount(token)
  if token == nil or not token:match('^%d+$') then
    return nil
  end

  local count = tonumber(token)
  if count < 1 then
    return nil
  end

  return count
end

--- Разбирает аргументы после "дать".
--   'дать 10к'            -> 'money', 10000
--   'дать 5 кристаллов'   -> 'crystals', 5
--   'дать кристаллы 5'    -> 'crystals', 5
--   'дать 5💎'            -> 'crystals', 5
-- @tparam string text текст сообщения
-- @treturn string 'money' | 'crystals'
-- @treturn ?number сумма / количество, nil - не разобрали
local function parseArgs(text)
  local tokens = commandArgs.tokens(text)
  local first, second = tokens[1], tokens[2]

  if isCrystalWord(first) then
    return 'crystals', parseCount(second)
  end

  if isCrystalWord(second) then
    return 'crystals', parseCount(first)
  end

  local glued = first and first:match('^(%d+)💎$')
  if glued then
    return 'crystals', parseCount(glued)
  end

  local amount = decodeMoneyString(first)
  if amount and amount > 0 then
    return 'money', amount
  end

  return 'money', nil
end

--- Точка входа команды.
-- @tparam table ctx контекст обновления
function command.call(ctx)
  local message = ctx.message
  local reply = message.reply_to_message

  -- Флаг REPLY в preCallCommand не enforced - проверяем здесь.
  if not reply or not reply.from then
    ctx:replyToMessage(USAGE)
    return
  end

  local sender = command.user
  local recipient = reply.from

  if recipient.is_bot then
    ctx:replyToMessage('Спасибо! Я и так богатая, потому что у меня есть ты ❤️')
    return
  end

  if recipient.id == sender.id then
    ctx:replyToMessage('🤷🏼‍♀️ Нельзя перевести самому себе')
    return
  end

  local kind, amount = parseArgs(message.text)
  if not amount then
    ctx:replyToMessage(USAGE)
    return
  end

  local currency = CURRENCIES[kind]
  local have = sender[currency.column]

  if have < amount then
    ctx:replyToMessage(currency.insufficient..'\n'..currency.funds:f({ value = separateNumbers(have) }))
    return
  end

  -- Гарантируем запись получателя: мог писать только обычные сообщения,
  -- без команд (users-запись создаёт preCallCommand, а не onChatMessage).
  -- На update баланс не трогается (нет в data), на insert - дефолт.
  local _, ensureErr = usersService.upsert(recipient)
  if ensureErr then
    log.error(ensureErr)
    ctx:replyToMessage('⚠️ Ошибка перевода')
    return
  end

  -- Атомарный перевод.
  local _, transferErr = currency.transfer(sender.id, recipient.id, amount)
  if transferErr then
    -- Пре-чек выше смотрел на command.user - к моменту транзакции средства
    -- могли уйти (параллельные переводы/игры). Штатный отказ, в лог не пишем.
    if getErrType(transferErr) == services_error_type.INSUFFICIENT_FUNDS then
      ctx:replyToMessage(currency.insufficient)
      return
    end

    log.error(transferErr)
    ctx:replyToMessage('⚠️ Не удалось выполнить перевод')
    return
  end

  ctx:replyToMessage(TEMPLATE:f({
    title = currency.title,
    label = currency.label,
    value = separateNumbers(amount),
    unit = currency.unit,
    user_from = hdec.user(sender),
    user_reply = hdec.user(recipient),
  }))
end

return command
