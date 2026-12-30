-- FormatNumber.luau
-- Placed in ReplicatedStorage.Modules.FormatNumber

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc" }

local function FormatNumber(n: number): string
	if n < 0 then
		return "-" .. FormatNumber(-n)
	end
	if n < 1000 then
		return tostring(math.floor(n))
	end

	local tier = math.floor(math.log10(n) / 3)
	if tier > #SUFFIXES - 1 then
		tier = #SUFFIXES - 1
	end

	local scaled = n / (10 ^ (tier * 3))
	if scaled >= 100 then
		return string.format("%.0f%s", scaled, SUFFIXES[tier + 1])
	elseif scaled >= 10 then
		return string.format("%.1f%s", scaled, SUFFIXES[tier + 1])
	else
		return string.format("%.2f%s", scaled, SUFFIXES[tier + 1])
	end
end

return FormatNumber
