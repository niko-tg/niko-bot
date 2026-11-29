--- Навигация справочника команд (callback): меню / категория / закрыть.
--
local auth = require('src.auth')
local Command = require('bot.classes.Command')
local render = require('src.commands.public.commands.render')
local editView = require('src.utils.editView')

local command = Command:new({
  commands = { 'cb_commands' },
  flags = { Command.enum.CALLBACK },
  arguments_schema = { 'action' },
})

--- Точка входа команды.
-- @tparam table ctx контекст обновления
function command.call(ctx)
  local action = command.arguments.action
  local isOwner = auth.isBotOwner(command.user)

  if action == 'menu' then
    ctx:answer()
    editView(ctx, render.menu(isOwner))
    return
  end

  local view = render.category(action, isOwner)
  if not view then
    ctx:answer({
      text = 'Недоступно',
      show_alert = true,
    })
    return
  end

  ctx:answer()
  editView(ctx, view)
end

return command
