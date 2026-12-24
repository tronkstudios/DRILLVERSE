-- Comparación reproducible con la creación previa de probabilidades por roca.
local D = require("../../studio/src/shared/Config/Drops")
local N = 100000
local function run(cached)
    math.randomseed(624)
    local total = 0
    local start = os.clock()
    for i=1,N do
        local mine = i%2 == 0
        local result
        if cached then
            result = D.roll(math.random,0,mine)
        else
            local odds = D.odds(0,mine)
            result = table.create(D.ROLLS)
            for k=1,D.ROLLS do result[k]=D.pick(odds,math.random()) end
        end
        for _,v in result do total += v.tier + v.amount end
    end
    return os.clock()-start,total
end
local before,after={},{}
for i=1,5 do
    local a,x = run(false)
    local b,y = run(true)
    assert(x==y)
    before[i],after[i]=a,b
end
table.sort(before)
table.sort(after)
print(string.format("%d rocas, mediana 5 rondas %.2f ms -> %.2f ms (%.1f%% menos)",N,before[3]*1000,after[3]*1000,100*(1-after[3]/before[3])))
