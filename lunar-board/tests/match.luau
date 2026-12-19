--!strict
local Engine = require("../ServerScriptService/Match")
local Board = require("../ReplicatedStorage/Board")
local Rules = require("../ReplicatedStorage/HouseRules")
math.randomseed(5678)
local function new(mode:string,count:number)
    local seats:{Engine.Seat}={}
    for i=1,count do table.insert(seats,{id=i,name="Pilot "..i,bot=false}) end
    return Engine.new(Board,mode,Rules.read(mode,nil),seats)
end
local function act(s:Engine.State,kind:string,tile:number?)
    return Engine.act(s,s.current,{kind=kind,tile=tile})
end
local function testMode(mode:string,n:number)
    local s=new(mode,2)
    local seen:{[string]:boolean}={}
    for _,tile in s.tiles do
        if tile.kind=="site" then
            assert(not seen[tile.name] and #tile.rent==4)
            seen[tile.name]=true
        end
    end
    assert(#s.tiles==n and s.tiles[n/4+1].kind=="jail" and s.tiles[3*n/4+1].kind=="breach")
    assert(not Engine.act(s,2,{kind="Roll"}))
    assert(not act(s,"Buy") and not act(s,"Build",0/0))
    local p=s.players[1]
    local other=if mode=="Long" then 9 else 5
    s.lots[2].owner=1
    assert(not act(s,"Build",2))
    s.lots[other].owner=1
    assert(Engine.rent(s,2)==24)
    p.jail=1
    assert(Engine.rent(s,2)==(if mode=="Long" then 24 else 0))
    assert(act(s,"Release") and p.cash==(if mode=="Long" then 1900 else 1190))
    assert(act(s,"Build",2) and not act(s,"Mortgage",other))
    if mode=="Standard" then assert(not act(s,"Build",2)) end
    assert(act(s,"Sell",2) and act(s,"Mortgage",2))
    assert(Engine.rent(s,2)==0 and not act(s,"Build",other))
    assert(act(s,"Recover",2))
    local amount=p.cash
    s.lots[3].owner=2
    local offer={target=2,pay=10,ask=0,give=2,want=3}
    assert(Engine.act(s,1,{kind="Offer",offer=offer}))
    assert(not act(s,"Accept") and not act(s,"Mortgage",2))
    assert(Engine.act(s,2,{kind="Accept"}))
    assert(s.lots[2].owner==2 and s.lots[3].owner==1 and p.cash==amount-10)
    offer.give=3
    offer.want=2
    offer.ask=math.huge
    assert(not Engine.act(s,1,{kind="Offer",offer=offer}))
    p.pos=n
    assert(act(s,"Roll") and #s.dice==(if mode=="Long" then 1 else 2))
    assert(s.route[1]==1 and p.cash>amount)
    if mode=="Long" then
        assert(p.permits==3 and not act(s,"Bankrupt"))
        for i,t in s.tiles do if t.kind=="site" then s.lots[i].owner=1 end end
        s.lots[2].owner=2
        assert(act(s,"Acquire",2) and s.winner==1 and s.phase=="over")
    else
        s.phase="debt"
        p.cash=-25
        s.debtTo=2
        local before=s.players[2].cash
        assert(act(s,"Mortgage",3) and s.players[2].cash==before+25 and s.phase=="end")
        s.phase="debt"
        s.debtTo=2
        p.cash=-130
        assert(act(s,"Bankrupt") and s.winner==2 and s.lots[3].owner==2)
    end
    print(mode,"rules and ownership OK")
end
testMode("Standard",32)
testMode("Long",48)
local options=Rules.read("Standard",{noRentInJail=false,evenBuild=2,mystery=true})
assert(not options.noRentInJail and options.evenBuild and not options.mystery and Rules.defaults.Standard.noRentInJail)
for _,mode in {"Standard","Long"} do
    local ended=0
    for n=2,4 do
        for gameNumber=1,8 do
            local s=new(mode,n)
            for _=1,5000 do
                local p=s.players[s.current]
                if mode=="Long" and p.permits>0 and s.phase=="end" then
                    for i,l in s.lots do
                        if l.owner~=s.current and act(s,"Acquire",i) then break end
                    end
                end
                if s.phase~="over" then Engine.auto(s,true) end
                for _,seat in s.players do
                    assert(seat.pos>=1 and seat.pos<=#s.tiles)
                    if mode=="Long" then assert(not seat.out and seat.cash>=0) end
                end
                if s.phase=="over" then
                    assert(s.winner>0)
                    ended+=1
                    break
                end
            end
        end
    end
    print(mode,"simulations completed within 5000 actions",ended,"of 24")
end
