-- Copy this before tracker.lua. Keep writeToken private; do not commit it.
getgenv().DuyDuyTrackerConfig={
    url="https://ps99.duyvip453.workers.dev",
    writeToken="PASTE_HOSTING_WRITE_TOKEN_HERE",
    intervalSeconds=180, -- 60 / 120 / 180; testing may use 1 or 2.
    send={
        Pet={enabled=true,rules={
            {class="Exclusive",name="Huge",rarities="all"},
            {class="Exclusive",name="Titanic",rarities="all"},
            {class="Exclusive",name="Gargantuan",rarities="all"},
            -- Exact pet example:
            -- {class="Pet",name="Huge Cat",rarities={"Rainbow","Shiny Rainbow"}},
        }},
        Potion={enabled=false,rules={
            -- {class="Potion",name="all",level="all"},
            -- {class="Potion",name="Coins Potion",level={2,3}},
        }},
        Enchant={enabled=false,rules={
            -- {class="Enchant",name="all",level="all"},
        }},
        Item={enabled=false,rules={
            -- Class is the actual Save.Inventory class, e.g. Misc, Lootbox.
            -- {class="Misc",name="all",level="all"},
            -- {class="all",name="all",level="all"},
        }},
    },
}

-- PS99 read-only inventory reporter. No gameplay remotes, purchases or item changes.
local Core=(function()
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

end)()
-- Core is embedded above this runtime by build.py. This file only reads local
-- PS99 data modules and POSTs selected data to the configured dashboard.
local env=getgenv and getgenv() or _G
local config=assert(env.DuyDuyTrackerConfig,"Set getgenv().DuyDuyTrackerConfig first")
local selection=Core.Validate(config)
local anyEnabled=false
for _,group in pairs(selection.groups) do if group.enabled then anyEnabled=true end end
if not anyEnabled then
    local old=env.DuyDuyTracker
    if type(old)=="table" and type(old.Stop)=="function" then old.Stop() end
    local paused={status="All groups off",sent=0,cycles=0}
    function paused.Stop() paused.status="Stopped" end
    env.DuyDuyTracker=paused
    return paused
end
local endpoint=assert(config.url,"url missing")
assert(type(endpoint)=="string" and endpoint:match("^https://[^/]+") and not endpoint:find("@",1,true),"url must be HTTPS without embedded credentials")
endpoint=endpoint:gsub("/+$",""):gsub("/api/report$","").."/api/report"
local token=assert(config.writeToken,"writeToken missing")
assert(type(token)=="string" and #token>=16 and not token:find("PASTE",1,true),"Fill your hosting writeToken privately")
local requestFn=request or http_request or env.http and env.http.request or syn and syn.request
assert(type(requestFn)=="function","Executor has no request/http_request; use the same HTTP capability as Camp")
local old=env.DuyDuyTracker
if type(old)=="table" and type(old.Stop)=="function" then old.Stop() end
local players=game:GetService("Players")
local json=game:GetService("HttpService")
local controller={status="Starting",sent=0,cycles=0,lastError=nil}
local alive=true
env.DuyDuyTracker=controller
function controller.Stop() alive=false;controller.status="Stopped" end
local function running() return alive and env.DuyDuyTracker==controller end
local function sleepUntil(at)
    while running() and os.clock()<at do task.wait(math.min(0.2,at-os.clock())) end
    return running()
end
local function unix() return DateTime.now().UnixTimestampMillis end
local function native()
    local lib=assert(game:GetService("ReplicatedStorage"):WaitForChild("Library",30),"PS99 Library unavailable")
    local save=require(lib.Client.Save)
    local items=require(lib.Items)
    local petDefinitions,variants,calc,constants
    if selection.groups.Pet.enabled then
        petDefinitions=require(lib.Directory.Pets)
        local types=require(lib.Items.PetItem).Types
        variants={[types.Normal]="Normal",[types.Golden]="Golden",[types.Rainbow]="Rainbow"}
        pcall(function()calc=require(lib.Balancing.CalcPetPower);constants=require(lib.Balancing.Constants)end)
    end
    local function inventory()
        local data=save.Get()
        assert(type(data)=="table" and type(data.Inventory)=="table","PS99 Save.Inventory not ready; previous web data kept")
        return data.Inventory
    end
    local function groupOf(class)
        if class=="Pet" or class=="Potion" or class=="Enchant" then return class end
        return "Item"
    end
    local function row(class,data)
        assert(type(data)=="table","Invalid inventory record")
        local item=items.From(class,table.clone(data))
        assert(item,"Items.From failed for class "..class)
        local name=item:GetId()
        assert(type(name)=="string" and #name>0 and #name<=120,"Invalid item ID/name")
        local qty=item:GetAmount()
        local out={type=groupOf(class),sourceClass=class,name=name,itemId=name,qty=qty,category=class}
        local display=item:GetName()
        if type(display)=="string" and #display<=120 then out.displayName=display end
        local icon=item:GetIcon()
        if type(icon)=="string" then out.id=icon:match("^rbxassetid://([1-9]%d*)$") end
        local def
        if class=="Pet" then
            def=assert(petDefinitions[name],"Pet definition not found: "..name)
            out.size=def.gargantuan and "Gargantuan" or def.titanic and "Titanic" or def.huge and "Huge" or "Damage"
            out.variant=assert(variants[item:GetType()],"Unknown pet variant")
            if item:IsShiny() then out.variant=out.variant=="Normal" and "Shiny" or "Shiny "..out.variant end
            if out.size~="Damage" or (def.exclusiveLevel or 0)>0 then out.category="Exclusive" end
            if out.size=="Damage" and (def.exclusiveLevel or 0)==0 and calc and constants then
                local ok,power=pcall(function()
                    local mult=constants.DamageMultipliers[item:GetType()] or 1
                    if item:IsShiny() then mult*=constants.ShinyDamageMultiplier end
                    return calc(def,mult)
                end)
                if ok and type(power)=="number" and power>=0 and power%1==0 and power<=9007199254740991 then out.power=power end
            end
        else
            if type(item.GetTier)=="function" then
                local tier=item:GetTier()
                if type(tier)=="number" and tier>=1 then out.level=tier end
            end
            if type(item.GetDirectory)=="function" then def=item:GetDirectory() end
        end
        local rarity=def and (def.rarity or def.Rarity)
        if type(rarity)=="table" then rarity=rarity._id or rarity.Name end
        if type(rarity)=="string" then out.rarity=rarity end
        return out
    end
    local function candidate(class,data)
        if class~="Pet" then
            local group=groupOf(class)
            for _,rule in ipairs(selection.groups[group].rules) do
                local cls=Core.norm(rule.class)
                if cls=="all" or cls==Core.norm(class) or cls==Core.norm(group)
                    or group=="Item" and (cls=="inventory" or class=="Misc" and cls=="miscellaneous") then return true end
            end
            return false
        end
        if type(data)~="table" then return true end
        local def=petDefinitions[data.id]
        local variant=variants[data.pt or 0]
        if not def or not variant then return true end -- let full reader validate it
        if data.sh==true then variant=variant=="Normal" and "Shiny" or "Shiny "..variant end
        local size=def.gargantuan and "Gargantuan" or def.titanic and "Titanic" or def.huge and "Huge" or "Damage"
        local rarity=def.rarity or def.Rarity
        if type(rarity)=="table" then rarity=rarity._id or rarity.Name end
        local probe={type="Pet",sourceClass="Pet",name=data.id,itemId=data.id,size=size,variant=variant,rarity=type(rarity)=="string" and rarity or nil,
            category=(size~="Damage" or (def.exclusiveLevel or 0)>0) and "Exclusive" or "Pet"}
        for _,rule in ipairs(selection.groups.Pet.rules) do
            local name=Core.norm(rule.name)
            local family=name=="huge" or name=="titanic" or name=="titan" or name=="gargantuan" or name=="gargantua" or name=="gag"
            -- Exact display names may differ from IDs. Keep a superset here;
            -- the full Item reader below makes the final exact decision.
            probe.displayName=family and data.id or rule.name
            if Core.Match(probe,rule) then return true end
        end
        return false
    end
    inventory() -- defer the first cycle until Save.Inventory is actually ready
    return {inventory=inventory,groupOf=groupOf,row=row,candidate=candidate}
end
local function collect(adapter,started,deadline)
    local maps=Core.NewMaps(selection)
    local inv=adapter.inventory()
    local keys={}
    local budgetAt=os.clock()
    for class,bucket in pairs(inv) do
        local group=selection.groups[adapter.groupOf(class)]
        if not group or not group.enabled then continue end
        assert(type(bucket)=="table","Inventory bucket is not a table")
        local visited=0
        for uid,data in pairs(bucket) do
            if not running() then return end
            visited+=1
            if adapter.candidate(class,data) then keys[#keys+1]={class,uid} end
            assert(#keys<=100000,"Inventory too large for bounded scan")
            if visited%64==0 or os.clock()-budgetAt>=0.0005 then
                task.wait();budgetAt=os.clock()
                assert(os.clock()<deadline,"Cannot finish key scan in this interval; increase intervalSeconds")
            end
        end
    end
    local readStart=math.max(os.clock(),started+selection.intervalSeconds*0.1)
    local readEnd=started+selection.intervalSeconds*0.95
    assert(readStart<readEnd,"Key scan consumed this interval; increase intervalSeconds")
    for i,key in ipairs(keys) do
        assert(os.clock()<=deadline,"Scan missed its deadline; increase intervalSeconds")
        if not sleepUntil(readStart+(readEnd-readStart)*(i-1)/math.max(1,#keys)) then return end
        local current=adapter.inventory()
        local data=current[key[1]] and current[key[1]][key[2]]
        if data then
            local row=adapter.row(key[1],data)
            if Core.Wants(selection,row) then Core.Add(maps,row) end
        end
        controller.progress={done=i,total=#keys}
        task.wait() -- never catch up by processing a large batch in one frame
    end
    assert(os.clock()<=deadline+0.1,"Scan missed its deadline; increase intervalSeconds")
    return Core.Finish(maps)
end
controller.thread=task.spawn(function()
    local enabled=false
    for _,group in pairs(selection.groups) do if group.enabled then enabled=true end end
    if not enabled then controller.status="All groups off";return end
    local ok,adapter
    local startupDeadline=os.clock()+45
    repeat
        ok,adapter=pcall(native)
        if ok then break end
        controller.status="Waiting for PS99 modules"
        if not sleepUntil(os.clock()+1) then return end
    until os.clock()>=startupDeadline
    if not running() then return end
    if not ok then controller.lastError=tostring(adapter);controller.status="Read error";warn("[PS99 Tracker] "..controller.lastError);return end
    print("[PS99 Tracker] Started; first report in "..selection.intervalSeconds.." seconds. Reading slowly.")
    local nextStarted=os.clock()
    while running() do
        local started=nextStarted
        local deadline=started+selection.intervalSeconds
        controller.status="Reading slowly";controller.cycles+=1
        local ok,groups=pcall(collect,adapter,started,deadline)
        if not running() then break end
        if not sleepUntil(deadline) then break end
        if ok and groups then
            local body={user=players.LocalPlayer.Name,displayName=players.LocalPlayer.DisplayName,groups=groups,sentAt=unix(),tracking=selection}
            controller.status="Sending"
            local encoded=json:JSONEncode(body)
            if #encoded>2097152 then
                controller.lastError="Report exceeds 2 MiB; narrow selection";controller.status="Too large"
            else
                local sent,response=pcall(requestFn,{Url=endpoint,Method="POST",Headers={["Content-Type"]="application/json",Authorization="Bearer "..token},Body=encoded,Timeout=15})
                if not running() then break end
                local code=sent and type(response)=="table" and tonumber(response.StatusCode or response.Status)
                if code==200 then
                    controller.sent+=1;controller.lastSentAt=unix();controller.lastError=nil;controller.status="Sent"
                    print("[PS99 Tracker] Report "..controller.sent.." accepted by web.")
                else
                    controller.lastError=code and ("HTTP "..code) or "HTTP request failed";controller.status="Send failed"
                    warn("[PS99 Tracker] "..controller.lastError.."; next report at next cycle")
                end
            end
        else
            controller.lastError=tostring(groups);controller.status="Read error; previous data kept"
            warn("[PS99 Tracker] "..controller.lastError)
        end
        nextStarted=deadline
        if os.clock()-nextStarted>selection.intervalSeconds*0.5 then nextStarted=os.clock() end
    end
end)
return controller
