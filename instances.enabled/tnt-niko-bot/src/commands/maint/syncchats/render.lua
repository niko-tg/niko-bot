--- Рендер хода и итогов обхода чатов.
--
local hdec = require('bot.libs.hdec')

local render = {}

local TEMPLATE = [[
🔄 <b>Обход чатов</b> ${state}
${sep}
📋 Проверено: <b>${checked}</b> из <b>${total}</b>
✅ Бот в чате: <b>${active}</b>
⛔ Бота кикнули: <b>${kicked}</b>
🚪 Бота нет (вышел / чат удалён): <b>${gone}</b>
⬆️ Стали супергруппой: <b>${migrated}</b>
🔁 Статус бота изменился: <b>${status_changed}</b>
${sep}
✏️ Обновлено title: <b>${title}</b>
🔗 Обновлено username: <b>${username}</b>
👥 Обновлено участников: <b>${members}</b>
${sep}
⚠️ Ошибок: <b>${errors}</b>
⏳ Ожиданий 429: <b>${flood_waits}</b> (${flood_seconds} сек)${duration}
]]

--- Отчёт об обходе: промежуточный или итоговый.
-- @tparam table stats счётчики из sync.newStats
-- @tparam[opt] number duration длительность в секундах, задана - отчёт итоговый
-- @treturn string
function render.report(stats, duration)
  local values = table.copy(stats)
  values.sep = hdec.sep

  if duration then
    values.state = '- готово'
    values.duration = ('\n🕒 Заняло: <b>%d:%02d</b>'):format(math.floor(duration / 60), duration % 60)
  else
    values.state = '- идёт...'
    values.duration = ''
  end

  return TEMPLATE:f(values)
end

return render
