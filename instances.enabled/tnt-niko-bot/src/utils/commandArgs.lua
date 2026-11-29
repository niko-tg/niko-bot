--- Разбор аргументов текстовых команд.
--
-- Форматы: '/cmd arg1 arg2' и '/cmd key=value'.
--

local commandArgs = {}

--- Токены после самой команды.
-- @tparam string text текст сообщения
-- @treturn table массив токенов, пустой - аргументов нет
-- @usage
-- commandArgs.tokens('/ban @oxniko 1д') -- { '@oxniko', '1д' }
function commandArgs.tokens(text)
  local tokens = {}
  for token in text:gmatch('%S+') do
    table.insert(tokens, token)
  end

  -- Первый токен - сама команда.
  table.remove(tokens, 1)

  return tokens
end

--- Пары вида key=value из текста команды.
-- @tparam string text текст сообщения
-- @treturn table пары ключ-значение, пустая - пар нет
-- @usage
-- commandArgs.keyValues('/mkvip user_id=1 days=30') -- { user_id = '1', days = '30' }
function commandArgs.keyValues(text)
  local args = {}

  for key, value in text:gmatch('([%w_]+)=(%S+)') do
    args[key] = value
  end

  return args
end

--- Таргет из токена: @username или user_id.
-- username приводится к нижнему регистру, '@' отбрасывается.
-- @tparam string value токен
-- @treturn ?table { username = string } | { user_id = number }, nil - токен не таргет
function commandArgs.target(value)
  if value:sub(1, 1) == '@' then
    return { username = value:sub(2):lower() }
  end

  local id = tonumber(value)
  if id then
    return { user_id = id }
  end

  return nil
end

--- Таргет и длительность для /ban и /mute.
-- Контракт:
  -- 2 токена - первый таргет, второй длительность.
  -- 1 токен и reply - длительность для таргета из reply.
  -- 1 токен без reply - таргет без длительности.
  -- 0 токенов - таргет из reply, без длительности.
-- @tparam string text текст сообщения
-- @tparam boolean hasReply команда отправлена ответом на сообщение
-- @treturn ?table target, см. commandArgs.target
-- @treturn ?string durationStr строка для parseUntilDate
function commandArgs.targetAndDuration(text, hasReply)
  local tokens = commandArgs.tokens(text)

  if #tokens == 0 then
    return nil, nil
  end

  if #tokens == 1 then
    if hasReply then
      return nil, tokens[1]
    end

    return commandArgs.target(tokens[1]), nil
  end

  return commandArgs.target(tokens[1]), tokens[2]
end

--- Таргет из первого токена для /unban и /unmute.
-- @tparam string text текст сообщения
-- @treturn ?table target, см. commandArgs.target
function commandArgs.firstTarget(text)
  local token = commandArgs.tokens(text)[1]
  if token == nil then
    return nil
  end

  return commandArgs.target(token)
end

return commandArgs
