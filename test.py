from pathlib import Path
import json,subprocess,time,sys,os
root=Path(__file__).parent
subprocess.run([sys.executable,str(root/'build.py')],check=True)
def literal(s):
    eq='='
    while ']'+eq+']' in s:eq+='='
    return '['+eq+'['+s+']'+eq+']'
core=(root/'src/core.lua').read_text(encoding='utf-8')
bundle=(root/'tracker.lua').read_text(encoding='utf-8')
tests='''
local Core=(function() CORE_SOURCE end)()
local settings=Core.Validate({intervalSeconds=1,send={Pet={enabled=true,rules={{class="Exclusive",name="Huge",rarities="all"},{class="Pet",name="Huge Cat",rarities={"Rainbow"}}}},Potion={enabled=true,rules={{class="Potion",name="Coins",level="III"}}}}})
local count=0
local function check(value)assert(value);count+=1 end
for _,variant in ipairs({"Normal","Golden","Rainbow","Shiny","Shiny Golden","Shiny Rainbow"}) do
 check(Core.Wants(settings,{type="Pet",sourceClass="Pet",category="Exclusive",name="Huge Cat",size="Huge",variant=variant}))
end
check(not Core.Wants(settings,{type="Pet",sourceClass="Pet",category="Exclusive",name="Titanic Cat",size="Titanic",variant="Normal"}))
check(Core.Wants(settings,{type="Potion",sourceClass="Potion",name="Coins",level=3}))
check(not Core.Wants(settings,{type="Potion",sourceClass="Potion",name="Coins",level=2}))
check(not pcall(Core.Validate,{send={Pet={enabled=true,rules={{class="Pet",name="Huge",rarities=""}}}}}))
check(not pcall(Core.Validate,{send={Enchant={enabled=true,rules={{class="Enchant",name="all",level=""}}}}}))
check(not pcall(Core.Validate,{send={Item={enabled=true,rules={{class="",name="all",level="all"}}}}}))
check(pcall(Core.Validate,{send={Pet={enabled=false},Item={enabled=false}}}))
local maps=Core.NewMaps(settings)
local row={type="Pet",sourceClass="Pet",category="Exclusive",name="Huge Cat",itemId="Huge Cat",size="Huge",variant="Rainbow",qty=2}
Core.Add(maps,row)
local result=Core.Finish(maps)
check(#result.Pet==1 and result.Pet[1].qty==2)
check(#result.Potion==0)
local s=Core.Validate({send={Pet={enabled=true,rules={{class="Exclusive",name="gag",rarities="all"}}}}})
check(Core.Wants(s,{type="Pet",category="Exclusive",sourceClass="Pet",name="Gargantuan Cat",size="Gargantuan",variant="Rainbow"}))
print("Core filter checks PASS: "..count)
'''.replace('CORE_SOURCE',core)
fixture=r'''
local time=0
local realOs=os
os={clock=function()return time end}
local globals={}
function getgenv()return globals end
globals.DuyDuyTrackerConfig={url="https://fixture.invalid",writeToken="fixture-token-not-real",intervalSeconds=1,send={
 Pet={enabled=true,rules={{class="Exclusive",name="Huge",rarities="all"},{class="Exclusive",name="Titanic",rarities="all"},{class="Exclusive",name="Gargantuan",rarities="all"}}},
 Potion={enabled=true,rules={{class="Potion",name="Coins",level=3}}},
 Enchant={enabled=true,rules={{class="Enchant",name="all",level="all"}}},
 Item={enabled=true,rules={{class="Misc",name="all",level="all"},{class="Lootbox",name="all",level="all"}}}}}
local inv={
 Pet={a={id="Huge Cat",_am=2,pt=0},b={id="Huge Cat",_am=3,pt=2,sh=true},c={id="Titanic Cat",_am=1},d={id="Gargantuan Cat",_am=1},e={id="Dog",_am=9},f={id="Huge Cat",_am=4,pt=1},g={id="Huge Cat",_am=1,pt=2},h={id="Huge Cat",_am=1,sh=true},i={id="Huge Cat",_am=2,pt=1,sh=true}},
 Potion={a={id="Coins",_am=5,tn=3},b={id="Coins",_am=8,tn=1}},
 Enchant={a={id="Strong Pets",_am=6,tn=2}},Misc={a={id="Key",_am=42}},Lootbox={a={id="Gift",_am=2}},Unknown={a={id="Unrelated",_am=1}}}
local reads={}
local defs={}
for _,d in pairs(inv.Pet) do defs[d.id]={huge=d.id:find("Huge")~=nil,titanic=d.id:find("Titanic")~=nil,gargantuan=d.id:find("Gargantuan")~=nil,rarity={_id=d.id=="Dog" and "Basic" or "Exclusive"}} end
local function makeItem(class,d)
 assert(class~="Unknown","Reader touched an unselected unrelated class")
 reads[#reads+1]=time
 return {GetId=function()return d.id end,GetName=function()return d.id end,GetAmount=function()return d._am end,
 GetIcon=function()return "rbxassetid://123" end,GetType=function()return d.pt or 0 end,IsShiny=function()return d.sh==true end,
 GetTier=function()return d.tn or 0 end,GetDirectory=function()return {rarity={_id="Epic"}} end}
end
local lib={Client={Save={value={Get=function()return {Inventory=inv} end}}},Items={value={From=makeItem},PetItem={value={Types={Normal=0,Golden=1,Rainbow=2}}}},Directory={Pets={value=defs}},Balancing={CalcPetPower={value=function()return 100 end},Constants={value={DamageMultipliers={[0]=1,[1]=2,[2]=3},ShinyDamageMultiplier=2}}}}
require=function(module)return module.value end
local function encode(x)
 if type(x)=="string"then return '"'..x:gsub('\\','\\\\'):gsub('"','\\"'):gsub('\n','\\n')..'"'end
 if type(x)=="number"or type(x)=="boolean"then return tostring(x)end
 assert(type(x)=="table")
 local array=true;local n=0
 for k in pairs(x)do n+=1;if type(k)~="number"then array=false end end
 local fields={}
 if array then for i=1,#x do fields[#fields+1]=encode(x[i])end;return '['..table.concat(fields,',')..']'end
 local keys={};for k in pairs(x)do keys[#keys+1]=k end;table.sort(keys)
 for _,k in ipairs(keys)do fields[#fields+1]=encode(k)..':'..encode(x[k])end
 return '{'..table.concat(fields,',')..'}'
end
local services={Players={LocalPlayer={Name="ProbeTrackerFixture",DisplayName="Fixture"}},HttpService={JSONEncode=function(_,v)return encode(v)end},ReplicatedStorage={WaitForChild=function()return lib end}}
game={GetService=function(_,name)return services[name]end}
DateTime={now=function()return {UnixTimestampMillis=EPOCH+math.floor(time*1000)}end}
task={spawn=function(fn)local co=coroutine.create(fn);task.co=co;return co end,wait=function(seconds)return coroutine.yield(seconds or 1/120)end}
local packets={}
request=function(options)
 assert(options.Method=="POST" and options.Url=="https://fixture.invalid/api/report")
 assert(options.Headers.Authorization=="Bearer fixture-token-not-real")
 packets[#packets+1]={at=time,body=options.Body}
 if #packets==1 then inv.Pet.a._am=4 end
 return {StatusCode=200}
end
warn=function()end
local runtime=assert(loadstring(BUNDLE))
local controller=runtime()
for step=1,100000 do
 local ok,delay=coroutine.resume(task.co)
 assert(ok,tostring(delay))
 if coroutine.status(task.co)=="dead"then error(controller.lastError or "unexpected stop")end
 if #packets>=2 then break end
 time+=math.max(tonumber(delay)or 0,0.0001)
end
assert(#packets==2 and controller.sent==2)
assert(math.abs(packets[1].at-1)<0.05 and math.abs(packets[2].at-2)<0.05)
assert(reads[1]>=0.09 and reads[13]-reads[1]>=0.7,"Metadata work was not spread across interval")
for _,packet in ipairs(packets)do print("PACKET "..packet.body)end
controller.Stop()
local old=task.co
assert(coroutine.resume(old))
assert(coroutine.status(old)=="dead")
globals.DuyDuyTrackerConfig={send={Pet={enabled=false}}}
local paused=runtime()
assert(paused.status=="All groups off" and paused.cycles==0 and task.co==old)
paused.Stop();assert(paused.status=="Stopped")
print("Production runtime with simulated Save/Items/HTTP: pacing, quantity, metadata and cleanup PASS")
'''.replace('EPOCH',str(int(time.time()*1000)-3000)).replace('BUNDLE',literal(bundle))
code='assert(loadstring('+literal(bundle)+')); print("Production compile-only PASS")\n'+tests+'\ndo\n'+fixture+'\nend\n'
path=root/'.tools/test.luau';path.write_text(code,encoding='utf-8')
r=subprocess.run([os.environ.get('LUAU_BIN',str(root/'.tools/luau.exe')),str(path)],capture_output=True,text=True,encoding='utf-8')
if r.returncode:
 print(r.stdout);print(r.stderr);raise SystemExit(r.returncode)
packets=[]
for line in r.stdout.splitlines():
 if line.startswith('PACKET '):packets.append(json.loads(line[7:]))
 else:print(line)
assert len(packets)==2
for index,packet in enumerate(packets):
 g=packet['groups']
 assert len(g['Pet'])==8 and sum(r['qty'] for r in g['Pet'])==15+index*2
 assert {r['variant'] for r in g['Pet'] if r['size']=='Huge'}=={'Normal','Golden','Rainbow','Shiny','Shiny Golden','Shiny Rainbow'}
 assert any(r['variant']=='Shiny Rainbow' and r['qty']==3 for r in g['Pet'])
 assert len(g['Potion'])==1 and g['Potion'][0]['level']==3 and g['Potion'][0]['qty']==5
 assert len(g['Enchant'])==1 and len(g['Item'])==2
 assert packet['tracking']['intervalSeconds']==1
out=root/'.tools/packets.json';out.write_text(json.dumps(packets),encoding='utf-8')
print('JSON contract checks PASS; fixture packets saved privately for hosting test.')
