--- Форматирование оставшегося времени (ASCII).
--
-- Отрицательное время показывается как ноль.
--

local countdown = {}

--- Секунды в 'HH:MM:SS'.
-- @tparam number sec остаток в секундах
-- @treturn string
function countdown.hms(sec)
  if sec < 0 then
    sec = 0
  end

  local hours = math.floor(sec / 3600)
  local minutes = math.floor((sec % 3600) / 60)
  local seconds = sec % 60

  return ('%02d:%02d:%02d'):format(hours, minutes, seconds)
end

--- Секунды в 'M:SS'.
-- @tparam number sec остаток в секундах
-- @treturn string
function countdown.ms(sec)
  if sec < 0 then
    sec = 0
  end

  return ('%d:%02d'):format(math.floor(sec / 60), sec % 60)
end

return countdown
