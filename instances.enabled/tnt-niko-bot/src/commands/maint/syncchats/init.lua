--- /syncchats - обход всех чатов: title, username, число участников и статус бота.
--
-- Только для создателя бота, гейт в preCallCommand.
-- Обход идёт в фоне, ход и итоги выводятся в одном обновляемом сообщении.
-- Одновременно идёт только один обход.
--
local log = require('log')
local fiber = require('fiber')
local clock = require('clock')
local bot = require('bot')
local Command = require('bot.classes.Command')
local chatsService = require('src.services.chats')
local sync = require('src.commands.maint.syncchats.sync')
local render = require('src.commands.maint.syncchats.render')

local command = Command:new({
  commands = { '/syncchats' },
  flags = { Command.enum.MAINTENANCE },
})

local running = false -- идёт ли обход, на весь инстанс

--- Обход в фоне с обновлением сообщения-отчёта.
-- @tparam number chatId чат для отчёта
-- @tparam ?number messageId сообщение-отчёт, nil - отчёт не отправился
-- @tparam table ids id чатов
local function runInBackground(chatId, messageId, ids)
  local started = clock.monotonic()

  --- Правка отчёта.
  -- Ошибки правки, в том числе 429, не важны: следующая правка догонит.
  local function edit(text)
    if messageId == nil then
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

  -- Если отчёт не отправился в начале, итог приходит отдельным сообщением.
  if messageId == nil then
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

  -- Флаг ставится до первого запроса: иначе два быстрых вызова оба прошли бы проверку.
  running = true

  local ok, progress = pcall(ctx.replyToMessage, ctx, render.report(sync.newStats(#ids)))
  if not ok then
    running = false
    log.error('[syncChats] report not sent: %s', tostring(progress))
    return
  end

  local messageId = progress and progress.message_id

  fiber.create(runInBackground, ctx:getChatId(), messageId, ids)
end

return command
