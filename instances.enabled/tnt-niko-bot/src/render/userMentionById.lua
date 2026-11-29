--- Упоминание пользователя по id: читает модель из БД и рендерит ссылку.
-- Если записи нет (или ошибка чтения) - '#id' моноширинным.
--
local log = require('log')
local hdec = require('bot.libs.hdec')
local usersService = require('src.services.users')
local userMention = require('src.render.userMention')

--- @tparam number userId id пользователя
-- @tparam[opt] table opts
-- @tparam[opt=false] boolean opts.ignore_privacy ссылка даже при is_private
--   (как в списке друзей); по умолчанию учитывается приватность, см. userMention
-- @treturn string готовая HTML-разметка
local function userMentionById(userId, opts)
  local user, err = usersService.read(userId)

  if err then
    log.error(err)
  end

  if user then
    if opts and opts.ignore_privacy then
      return hdec.user(user)
    end

    return userMention(user)
  end

  return '<code>#'..userId..'</code>'
end

return userMentionById
