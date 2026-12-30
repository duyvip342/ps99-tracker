local Core={}
local names={"Pet","Item","Potion","Enchant"}
local function norm(v) return string.lower((tostring(v):gsub("^%s+",""):gsub("%s+$",""):gsub("%s+"," "))) end
Core.norm=norm
local function text(v,label)
    assert(type(v)=="string" and #v<=120 and norm(v)~="",label.." is required (use all explicitly)")
    return v:match("^%s*(.-)%s*$")
end
local variants={normal="Normal",gold="Golden",golden="Golden",rainbow="Rainbow",rb="Rainbow",shiny="Shiny",["shiny golden"]="Shiny Golden",["shiny gold"]="Shiny Golden",["shiny rainbow"]="Shiny Rainbow"}
local roman={I=1,II=2,III=3,IV=4,V=5,VI=6,VII=7,VIII=8,IX=9,X=10,XI=11,XII=12,XIII=13,XIV=14,XV=15}
local function list(v,convert,label)
    if type(v)=="string" and norm(v)=="all" then return "all" end
    local input=type(v)=="table" and v or {v}
    assert(#input>0 and #input<=64,label.." cannot be empty")
    local out,seen={},{}
    for _,x in ipairs(input) do
        local value=convert(x)
        if not seen[value] then seen[value]=true;out[#out+1]=value end
    end
    return out
end
function Core.Validate(config)
    assert(type(config)=="table","Tracker settings missing")
    local interval=config.intervalSeconds or 180
    assert(type(interval)=="number" and interval>0 and interval<=86400,"intervalSeconds must be >0 and <=86400")
    assert(type(config.send)=="table","send settings missing")
    local result={intervalSeconds=interval,groups={}}
    for _,group in ipairs(names) do
        local src=config.send[group] or {enabled=false}
        assert(type(src)=="table" and type(src.enabled)=="boolean",group..".enabled must be true/false")
        local dst={enabled=src.enabled,rules={}};result.groups[group]=dst
        if not src.enabled then continue end
        assert(type(src.rules)=="table" and #src.rules>0 and #src.rules<=128,group.." needs rules")
        for _,rule in ipairs(src.rules) do
            assert(type(rule)=="table",group.." rule must be a table")
            local r={class=text(rule.class,group.." class"),name=text(rule.name,group.." name")}
            if group=="Pet" then
                r.rarities=list(rule.rarities,function(v)
                    v=norm(text(v,"Pet rarities"))
                    return assert(variants[v],"Unknown pet variant: "..v)
                end,"Pet rarities")
            else
                r.level=list(rule.level,function(v)
                    local n=type(v)=="string" and (roman[v:upper()] or tonumber(v)) or v
                    assert(type(n)=="number" and n>=1 and n<=1000 and n%1==0,"level must be a positive tier or all")
                    return n
                end,group.." level")
            end
            dst.rules[#dst.rules+1]=r
        end
    end
    return result
end
local function includes(values,value)
    if values=="all" then return true end
    for _,v in ipairs(values) do if norm(v)==norm(value) then return true end end
    return false
end
function Core.Match(row,rule)
    local cls,name=norm(rule.class),norm(rule.name)
    local isPet=row.type=="Pet"
    local aliases={row.type,row.sourceClass or "",row.category or "",isPet and (row.rarity or "") or ""}
    if isPet then
        aliases[#aliases+1]=row.size
        if row.size~="Damage" or row.category=="Exclusive" then aliases[#aliases+1]="Exclusive" end
    elseif row.type=="Item" then
        aliases[#aliases+1]="Item";aliases[#aliases+1]="Inventory"
        if row.sourceClass=="Misc" then aliases[#aliases+1]="Miscellaneous" end
    end
    local classMatches=cls=="all"
    for _,v in pairs(aliases) do if norm(v)==cls then classMatches=true end end
    if not classMatches then return false end
    local size=norm(row.size or "")
    local displayBase=norm(row.displayName or row.name)
    if not isPet and row.level then displayBase=displayBase:gsub(" [ivx]+$",""):gsub(" %d+$","") end
    if name~="all" and name~=norm(row.name) and name~=norm(row.itemId) and name~=norm(row.displayName)
        and name~=displayBase and name~=displayBase:gsub(" potion$","")
        and not (isPet and (name==size or name=="titan" and size=="titanic" or (name=="gag" or name=="gargantua") and size=="gargantuan")) then return false end
    return isPet and includes(rule.rarities,row.variant) or not isPet and includes(rule.level,row.level)
end
function Core.Wants(settings,row)
    local group=settings.groups[row.type]
    if not group or not group.enabled then return false end
    for _,rule in ipairs(group.rules) do if Core.Match(row,rule) then return true end end
    return false
end
function Core.Add(maps,row)
    assert(type(row.qty)=="number" and row.qty>=0 and row.qty%1==0 and row.qty<=9007199254740991,"Invalid quantity")
    if row.qty==0 then return end
    local key=table.concat({row.sourceClass or "",row.itemId or row.name,row.variant or "",tostring(row.level or ""),row.rarity or ""},"\31")
    local group=maps[row.type];local old=group[key]
    if old then old.qty+=row.qty;assert(old.qty<=9007199254740991,"Quantity overflow")
    else group[key]=row end
end
function Core.NewMaps(settings)
    local out={}
    for name,group in pairs(settings.groups) do if group.enabled then out[name]={} end end
    return out
end
function Core.Finish(maps)
    local out={};local count=0
    for name,group in pairs(maps) do
        local rows={};out[name]=rows
        for _,row in pairs(group) do rows[#rows+1]=row;count+=1 end
        table.sort(rows,function(a,b)return table.concat({a.name,a.variant or "",tostring(a.level or 0)})<table.concat({b.name,b.variant or "",tostring(b.level or 0)})end)
    end
    assert(count<=5000,"Selected report exceeds web limit of 5000 rows; narrow your rules")
    return out
end
return Core
