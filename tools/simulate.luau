--!strict
-- lune run tools/simulate  -> prints the table and writes tools/simulation-report.md.
-- Exits with an error if the build gates in tools/simcore.luau fail.
local fs = require("@lune/fs")
local process = require("@lune/process")
local SimCore = require("./simcore")

local function h(v: number?): string
	if not v then
		return "–"
	end
	return (string.gsub(string.format("%.1f h", v), "%.", ",", 1))
end

local results = SimCore.runAll()
local lines = {
	"# Simulering – City of Thieves (prototypens kvarter)",
	"",
	"Skapad av `lune run tools/simulate`. 100 % av K per kupp, 5 min per kupp inklusive pauser,",
	"gänget ger +25 % inkomst efter första kuppen, spelaren köper billigaste möjliga ställe/nivå.",
	"Rad 1 är speltid, rad 2–3 klocktid sedan start (besök var 4:e timme).",
	"",
	"| Spelare | Laundry | Arcade | Bossen öppen | Allt på nivå 10 | Kupper |",
	"| --- | --- | --- | --- | --- | --- |",
}
for _, r in results do
	table.insert(
		lines,
		string.format(
			"| %s | %s | %s | %s | %s | %d |",
			r.name,
			h(r.laundry),
			h(r.arcade),
			h(r.boss),
			h(r.allMax),
			r.heists
		)
	)
end
local ok, why = SimCore.check(results)
table.insert(lines, "")
table.insert(
	lines,
	string.format(
		"Spärrar: bossen tidigast %d h för aktiv spelare, senast %d h för idle-spelare → **%s**",
		SimCore.ActiveBossMinHours,
		SimCore.IdleBossMaxHours,
		if ok then "OK" else "FEL: " .. why
	)
)
local text = table.concat(lines, "\n") .. "\n"
print(text)
fs.writeFile("tools/simulation-report.md", text)
if not ok then
	process.exit(1)
end
