--- /syncchats - обход всех чатов: title, username, число участников и статус бота.
-- MAINTENANCE: только создатель бота (гейт в preCallCommand).
--
-- Обход идёт в фоне. Ход и итоги - в одном сообщении, оно обновляется.
-- Одновременно идёт только один обход.
--
local log = require('log')
local bot = require('bot')
local fiber = require('fiber')
local clock = require('clock')
local Command = require('bot.classes.Command')
local chatsService = require('src.services.chats')
local sync = require('src.commands.maint.syncchats.sync')
local render = require('src.commands.maint.syncchats.render')

local command = Command:new({
  commands = { '/syncchats' },
  flags = { Command.enum.MAINTENANCE },
})

-- Идёт ли обход сейчас (на весь инстанс).
local running = false

--- Обход в фоне с обновлением сообщения-отчёта.
-- @tparam number chatId куда слать отчёт
-- @tparam ?number messageId сообщение-отчёт (nil - отчёт не отправился)
-- @tparam table ids id чатов
local function runInBackground(chatId, messageId, ids)
  local started = clock.monotonic()

  --- Правка отчёта. Ошибки правки (в т.ч. 429) не важны - следующая правка догонит.
  local function edit(text)
    if not messageId then
      return
    end

    local _, err = bot:editMessageText({
      chat_id = chatId,
      message_id = messageId,
      text = text,
    })

    if err then
      log.verbose(err)
    end
  end

  local ok, result = pcall(sync.run, ids, function(stats)
    edit(render.report(stats))
  end)

  running = false

  if not ok then
    log.error('[syncChats] aborted: %s', tostring(result))
    bot:sendMessage({ chat_id = chatId, text = '⚠️ Обход чатов прервался с ошибкой, подробности в логе' })
    return
  end

  local duration = math.floor(clock.monotonic() - started)
  log.info('[syncChats] done: %d chats in %ds', result.total, duration)

  local text = render.report(result, duration)
  edit(text)

  -- Отчёт не отправился в начале - присылаем итог отдельно.
  if not messageId then
    bot:sendMessage({ chat_id = chatId, text = text })
  end
end

--- Точка входа команды.
-- @tparam table ctx контекст обновления
function command.call(ctx)
  if running then
    ctx:replyToMessage('⏳ Обход чатов уже идёт')
    return
  end

  local ids, err = chatsService.allIds()
  if err then
    log.error(err)
    ctx:replyToMessage('⚠️ Не удалось получить список чатов')
    return
  end

  if #ids == 0 then
    ctx:replyToMessage('🤷🏼‍♀️ Нет чатов для обхода')
    return
  end

  running = true

  local progress = ctx:replyToMessage(render.report(sync.newStats(#ids)))
  local messageId = progress and progress.message_id

  fiber.create(runInBackground, ctx:getChatId(), messageId, ids)
end

return command
