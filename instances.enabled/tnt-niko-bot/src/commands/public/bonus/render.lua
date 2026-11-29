--- Рендер ежедневного бонуса.
--
local hdec = require('bot.libs.hdec')
local separateNumbers = require('src.utils.separateNumbers')
local countdown = require('src.utils.countdown')

local render = {}

local CLAIMED = [[
🎁 <b>Ежедневный бонус</b>
${sep}
💰 Начислено: <b>${amount}</b>р${crystal}
💵 Баланс: <b>${balance}</b>р
]]

local ALREADY = [[
Похоже, что ты уже получал(а) бонус :3
Следующий через ${remaining}
]]

--- Успешное начисление бонуса.
-- @tparam number amount сумма начисления
-- @tparam number balance новый баланс
-- @tparam number crystals сколько кристаллов выпало (0 = не выпал)
function render.claimed(amount, balance, crystals)
  local crystal = ''
  if crystals and crystals > 0 then
    crystal = '\n💎 Выпал кристалл! <b>+'..crystals..'</b>'
  end

  return CLAIMED:f({
    sep = hdec.sep,
    amount = separateNumbers(amount),
    balance = separateNumbers(balance),
    crystal = crystal,
  })
end

--- Бонус уже получен: обратный отсчёт до nextAvailableTs (unix-секунды).
-- @tparam number nextAvailableTs время следующего получения, unix-секунды
function render.alreadyClaimed(nextAvailableTs)
  return ALREADY:f({
    remaining = countdown.hms(nextAvailableTs - os.time()),
  })
end

return render
