local Random = {}

---@param amount number
---@return number between -amount and amount
function Random.spread(amount)
   return (math.random() * 2 - 1) * amount
end

return Random
