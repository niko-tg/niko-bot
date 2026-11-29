--- Упоминание пользователя по id.
--
local log = require('log')
local hdec = require('bot.libs.hdec')
local usersService = require('src.services.users')
local userMention = require('src.render.userMention')

--- Упоминание пользователя по id из БД.
-- Нет записи или ошибка чтения - '#id' моноширинным.
-- @tparam number userId id пользователя
-- @tparam[opt] table opts
-- @tparam[opt=false] boolean opts.ignore_privacy ссылка даже при is_private, как в списке друзей
-- @treturn string HTML-разметка
local function userMentionById(userId, opts)
  local user, err = usersService.read(userId)
  if err then
    log.error(err)
  end

  if user == nil then
    return '<code>#' .. userId .. '</code>'
  end

  if opts and opts.ignore_privacy then
    return hdec.user(user)
  end

  return userMention(user)
end

return userMentionById
