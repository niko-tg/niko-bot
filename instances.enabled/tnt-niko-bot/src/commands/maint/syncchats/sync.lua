--- Обход всех известных чатов: свежие данные из Telegram в БД.
--
-- На каждый чат до трёх запросов:
--   1. getChatMember(бот) - статус бота. Бота нет (кикнули, вышел, чат удалён,
--      стал супергруппой) - пишем kicked/left в user_in_chat, остальное не трогаем.
--   2. getChat - title и username.
--   3. getChatMemberCount - число участников.
-- В chats записываем только то, что изменилось.
--
-- Запросы идут строго по одному с паузой. На 429 ждём retry_after и повторяем
-- тот же запрос.
--
local log = require('log')
local bot = require('bot')
local fiber = require('fiber')
local chat_member_status = require('bot.enums.chat_member_status')
local Permissions = require('src.models.Permissions')
local chatsService = require('src.services.chats')
local userInChatService = require('src.services.user_in_chat')
local tgErrors = require('src.utils.tgErrors')

-- Пауза перед каждым запросом: ~10 запросов в секунду, втрое ниже общего
-- лимита бота (~30/сек), чтобы обход не мешал обычной работе бота.
local REQUEST_INTERVAL = 0.1
-- Сколько раз повторяем запрос, если Telegram просит подождать (429).
local MAX_FLOOD_RETRIES = 5
-- Добавка к запрошенному Telegram времени ожидания.
local RETRY_PADDING = 2
-- Через сколько чатов сообщать о ходе обхода.
local PROGRESS_EVERY = 25

local sync = {}

--- Счётчики обхода.
-- @tparam number total сколько чатов обходим
-- @treturn table
function sync.newStats(total)
  return {
    total = total,
    checked = 0,
    active = 0,          -- бот в чате
    kicked = 0,          -- бота кикнули (заблокировали)
    gone = 0,            -- бота нет: вышел, чат удалён или не найден
    migrated = 0,        -- группа стала супергруппой (старый id мёртв)
    status_changed = 0,  -- статус бота в БД был другим
    title = 0,
    username = 0,
    members = 0,
    errors = 0,
    flood_waits = 0,
    flood_seconds = 0,
  }
end

--- nil и box.NULL - одно и то же 'нет значения'.
local function orNil(value)
  if value == nil or value == box.NULL then
    return nil
  end

  return value
end

--- Запрос к Bot API с паузой перед ним и ожиданием на 429.
-- @tparam table stats счётчики (учитываем ожидания)
-- @tparam string method метод Bot API
-- @tparam table fields поля запроса
-- @treturn[1] table ответ
-- @treturn[2] table err
local function call(stats, method, fields)
  local res, err

  for _ = 1, MAX_FLOOD_RETRIES do
    fiber.sleep(REQUEST_INTERVAL)

    res, err = bot[method](bot, fields)

    if not tgErrors.isFloodWait(err) then
      return res, err
    end

    local wait = tgErrors.retryAfter(err) + RETRY_PADDING
    stats.flood_waits = stats.flood_waits + 1
    stats.flood_seconds = stats.flood_seconds + wait

    log.warn('[syncChats] 429 on %s for chat %s, waiting %ss',
      method, tostring(fields.chat_id), tostring(wait))

    fiber.sleep(wait)
  end

  return res, err
end

--- Запись статуса бота в user_in_chat. Считает, если статус в БД был другим.
-- @tparam table stats
-- @tparam number chatId
-- @tparam string status см. bot.enums.chat_member_status
-- @tparam[opt] table member ChatMember бота (для прав), nil - бота в чате нет
local function saveBotStatus(stats, chatId, status, member)
  local botId = bot:getBotId()

  local uic, readErr = userInChatService.read(chatId, botId)
  if readErr then
    log.error(readErr)
  end

  if not uic or uic.status ~= status then
    stats.status_changed = stats.status_changed + 1
  end

  local _, err = userInChatService.upsert({
    chat_id = chatId,
    user_id = botId,
    status = status,
    permissions = member and Permissions(member) or {},
  })

  if err then
    log.error(err)
  end
end

--- Бота в чате нет: какой статус писать и что посчитать.
-- @tparam table stats
-- @tparam table chat запись чата
-- @tparam table err ошибка getChatMember
local function markBotAbsent(stats, chat, err)
  if tgErrors.isBotKicked(err) then
    stats.kicked = stats.kicked + 1
    saveBotStatus(stats, chat.id, chat_member_status.KICKED)
    return
  end

  if tgErrors.migrateToChatId(err) then
    stats.migrated = stats.migrated + 1
  else
    stats.gone = stats.gone + 1
  end

  saveBotStatus(stats, chat.id, chat_member_status.LEFT)
end

--- Обход одного чата.
-- @tparam table stats
-- @tparam table chat запись чата из БД
local function syncOne(stats, chat)
  local memberRes, memberErr = call(stats, 'getChatMember', {
    chat_id = chat.id,
    user_id = bot:getBotId(),
  })

  if memberErr then
    if tgErrors.isBotNotInChat(memberErr) then
      markBotAbsent(stats, chat, memberErr)
    else
      log.warn(memberErr)
      stats.errors = stats.errors + 1
    end

    return
  end

  local member = memberRes.result
  saveBotStatus(stats, chat.id, member.status, member)

  if member.status == chat_member_status.KICKED then
    stats.kicked = stats.kicked + 1
    return
  end

  if member.status == chat_member_status.LEFT then
    stats.gone = stats.gone + 1
    return
  end

  stats.active = stats.active + 1

  local fields = {}
  local failed = false

  local infoRes, infoErr = call(stats, 'getChat', { chat_id = chat.id })
  if infoErr then
    log.warn(infoErr)
    failed = true
  else
    local info = infoRes.result

    local title = info.title or ''
    if title ~= chat.title then
      fields.title = title
      stats.title = stats.title + 1
    end

    -- В БД username хранится в нижнем регистре (см. models/Chat).
    local username = orNil(info.username) and info.username:lower()
    if username ~= orNil(chat.username) then
      fields.username = username or box.NULL
      stats.username = stats.username + 1
    end
  end

  local countRes, countErr = call(stats, 'getChatMemberCount', { chat_id = chat.id })
  if countErr then
    log.warn(countErr)
    failed = true
  else
    local members = math.max(0, tonumber(countRes.result) or 0)
    if members ~= chat.members then
      fields.members = members
      stats.members = stats.members + 1
    end
  end

  if failed then
    stats.errors = stats.errors + 1
  end

  if next(fields) then
    local _, updateErr = chatsService.update(fields, { id = chat.id })
    if updateErr then
      log.error(updateErr)
      stats.errors = stats.errors + 1
    end
  end
end

--- Обход списка чатов.
-- @tparam table ids id чатов
-- @tparam[opt] function onProgress (stats) - вызывается каждые PROGRESS_EVERY чатов
-- @treturn table stats итоговые счётчики
function sync.run(ids, onProgress)
  local stats = sync.newStats(#ids)

  for i = 1, #ids do
    -- Читаем прямо перед обходом: запись могли изменить или удалить, пока шли.
    local chat, readErr = chatsService.read(ids[i])

    if readErr then
      log.error(readErr)
      stats.errors = stats.errors + 1
    elseif chat then
      -- Ошибка в одном чате не должна обрывать весь обход.
      local ok, syncErr = pcall(syncOne, stats, chat)
      if not ok then
        log.error('[syncChats] chat %s: %s', tostring(chat.id), tostring(syncErr))
        stats.errors = stats.errors + 1
      end
    end

    stats.checked = i

    if onProgress and i % PROGRESS_EVERY == 0 and i < #ids then
      onProgress(stats)
    end
  end

  return stats
end

return sync
