-- 1234567 -> "1.23M". Con decimals = true, los números pequeños enseñan hasta dos decimales (1.05).
local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

return function(n: number, decimals: boolean?): string
	if n ~= n then
		return "0"
	end
	if math.abs(n) < 1000 then
		if decimals and math.abs(n) < 100 and n % 1 > .0001 then
			return (string.format("%.2f",n):gsub("0+$",""):gsub("%.$",""))
		end
		return tostring(math.floor(n))
	end
	local i = math.min(math.floor(math.log10(math.abs(n)) / 3), #SUFFIXES - 1)
	local scaled = n / 10 ^ (i * 3)
	local text = string.format("%.2f", scaled)
	text = text:gsub("0+$", "")
	text = text:gsub("%.$", "")
	return text .. SUFFIXES[i + 1]
end
