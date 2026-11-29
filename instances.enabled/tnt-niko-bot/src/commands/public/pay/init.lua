--- Перевод денег или кристаллов другому участнику.
--
-- Команда отправляется ответом на сообщение получателя:
  -- 'дать 10к' - 10.000р.
  -- 'дать 5 кристаллов', 'дать кристаллы 5', 'дать 5 кр', 'дать 5💎' - 5 кристаллов.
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

--- Что переводится: колонка в users, функция перевода и тексты.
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

--- Слова-маркеры кристаллов.
-- Список закрытый: по префиксу 'крист' под кристаллы попали бы имена вроде 'Кристине'.
local CRYSTAL_WORDS = {
  ['кр'] = true,
  ['💎'] = true,
  ['кристалл'] = true,
  ['кристалла'] = true,
  ['кристаллов'] = true,
  ['кристаллы'] = true,
}

--- Слово-маркер кристаллов.
-- Регистр и точка или запятая в конце не учитываются: 'Кристаллы', 'кр.'.
-- @tparam ?string token
-- @treturn boolean
local function isCrystalWord(token)
  if token == nil then
    return false
  end

  local word = utf8.lower(token):gsub('[%.,!]+$', '')
  return CRYSTAL_WORDS[word] == true
end

--- Количество кристаллов из токена.
-- Только целое от 1, записанное цифрами: '10к', дроби и '1e3' не проходят.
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

--- Что и сколько переводится.
-- Примеры:
  -- 'дать 10к' -> 'money', 10000.
  -- 'дать 5 кристаллов' -> 'crystals', 5.
  -- 'дать кристаллы 5' -> 'crystals', 5.
  -- 'дать 5💎' -> 'crystals', 5.
-- @tparam string text текст сообщения
-- @treturn string 'money' | 'crystals'
-- @treturn ?number сумма или количество, nil - не разобрано
local function parseArgs(text)
  local tokens = commandArgs.tokens(text)
  local first = tokens[1]
  local second = tokens[2]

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

  -- Флаг REPLY в preCallCommand не проверяется.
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
    ctx:replyToMessage(currency.insufficient
      .. '\n' .. currency.funds:f({ value = separateNumbers(have) }))
    return
  end

  -- Запись получателя может отсутствовать: её создаёт preCallCommand, а получатель мог не вызывать команд.
  -- При обновлении баланс не меняется, при вставке ставится дефолтный.
  local _, ensureErr = usersService.upsert(recipient)
  if ensureErr then
    log.error(ensureErr)
    ctx:replyToMessage('⚠️ Ошибка перевода')
    return
  end

  -- Атомарный перевод
  local _, transferErr = currency.transfer(sender.id, recipient.id, amount)
  if transferErr then
    -- Проверка выше смотрела на command.user, а к транзакции средства могли уйти в параллельные переводы и игры.
    -- Это штатный отказ, в лог он не пишется.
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
