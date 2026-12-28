--!strict

local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc" }

function Format.Number(amount: number, money: boolean?): string
	if amount ~= amount then
		return "0"
	end
	local sign = if amount < 0 then "-" else ""
	local absVal = math.abs(amount)
	if absVal >= 1e30 then
		return string.format("%.2e", amount)
	end
	if absVal < 1000 then
		return sign .. tostring(math.floor(absVal + 0.5))
	end

	local tier = 1
	while absVal >= 1000 and tier < #SUFFIXES do
		absVal /= 1000
		tier += 1
	end
	if money then
		-- Carry a rounded 1000.00 into the next suffix.
		if absVal >= 999.995 and tier < #SUFFIXES then
			absVal /= 1000
			tier += 1
		end
		return string.format("%s%.2f%s", sign, absVal, SUFFIXES[tier])
	end

	if absVal >= 100 then
		return string.format("%s%.0f%s", sign, absVal, SUFFIXES[tier])
	elseif absVal >= 10 then
		return string.format("%s%.1f%s", sign, absVal, SUFFIXES[tier])
	else
		return string.format("%s%.2f%s", sign, absVal, SUFFIXES[tier])
	end
end

function Format.Cash(amount: number): string
	return "$" .. Format.Number(amount, true)
end

function Format.CashPerSec(amount: number): string
	return "$" .. Format.Number(amount, true) .. "/s"
end

function Format.Tokens(amount: number): string
	return Format.Number(amount) .. " Tokens"
end

function Format.Odds(chanceZeroToOne: number): string
	local pct = math.clamp(chanceZeroToOne, 0, 1) * 100
	if pct >= 10 then
		return string.format("%.1f%%", pct)
	elseif pct >= 1 then
		return string.format("%.2f%%", pct)
	else
		return string.format("%.3f%%", pct)
	end
end

return Format
