--- Callback списка лайкнувших: пагинация.
--
local log = require('log')
local Command = require('bot.classes.Command')
local render = require('src.commands.public.likes.render')
local editView = require('src.utils.editView')

local command = Command:new({
  commands = { 'cb_likes' },
  flags = { Command.enum.CALLBACK },
  arguments_schema = { 'owner', 'page' },
})

--- Точка входа команды.
-- @tparam table ctx контекст обновления
function command.call(ctx)
  local arguments = command.arguments
  local owner = tonumber(arguments.owner)
  local page = tonumber(arguments.page) or 1

  ctx:answer()

  if not owner then
    return
  end

  local view, err = render.likers(owner, page)
  if err then
    log.error(err)
    return
  end

  if not view then
    return
  end

  editView(ctx, view)
end

return command
