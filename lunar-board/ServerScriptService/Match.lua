--!strict
-- Pure server state machine. Dice and shuffled deck order never come from a player.
type Tile = {name:string, kind:string, district:string, color:string, price:number, build:number, rent:{number}}
type Card = {text:string, cash:number?, move:number?, pass:boolean?}
type Board = {make:(string)->{Tile}, decks:{[string]:{Card}}}
export type Seat = {id:number, name:string, bot:boolean}
type PlayerState = {id:number, name:string, bot:boolean, cash:number, pos:number, jail:number, passes:number, out:boolean, permits:number}
type Lot = {owner:number, level:number, pledged:boolean}
type Offer = {target:number, give:number, want:number, pay:number, ask:number}
type Action = {kind:string, tile:number?, offer:Offer?}
export type State = {
    mode:string, rules:{[string]:boolean}, tiles:{Tile}, lots:{Lot}, players:{PlayerState},
    current:number, turn:number, phase:string, pot:number, winner:number, dice:{number},
    round:number, priority:number, resumeRoll:boolean,
    debtTo:number, offer:Offer?, log:{string}, route:{number}, boughtOut:boolean,
    decks:{[string]:{number}}, cards:{[string]:{Card}},
}
local M = {}

function M.new(board: Board, mode:string, rules:{[string]:boolean}, seats:{Seat}): State
    assert(#seats>=2 and #seats<=4 and (mode=="Standard" or mode=="Long"))
    local s: State = {
        mode=mode, rules=table.clone(rules), tiles=board.make(mode), lots={}, players={},
        current=1, turn=1, round=1, priority=0, phase="roll", pot=0, winner=0, dice={}, debtTo=0, offer=nil,
        log={"Launch clearance granted. Roll to start."}, route={}, boughtOut=false, resumeRoll=false,
        decks={chance={}, cache={}}, cards=board.decks,
    }
    for _ in s.tiles do table.insert(s.lots,{owner=0, level=0, pledged=false}) end
    for _,seat in seats do
        table.insert(s.players, {id=seat.id, name=seat.name, bot=seat.bot, cash=if mode=="Long" then 1900 else 1250,
            pos=1, jail=0, passes=0, out=false, permits=0})
    end
    return s
end

local function note(s:State, msg:string)
    table.insert(s.log,1,msg)
    if #s.log>12 then table.remove(s.log) end
end

local function district(s:State, i:number): (boolean,number,number)
    local low: number = 3
    local high: number = 0
    local active = true
    for j,tile in s.tiles do
        if tile.district==s.tiles[i].district then
            local lot=s.lots[j]
            if lot.owner~=s.lots[i].owner or lot.pledged then active=false end
            low=math.min(low,lot.level)
            high=math.max(high,lot.level)
        end
    end
    return active,low,high
end

function M.rent(s:State,i:number): number
    local lot=s.lots[i]
    if lot.owner==0 or lot.pledged or (s.rules.noRentInJail and s.players[lot.owner].jail>0) then return 0 end
    local base=s.tiles[i].rent[lot.level+1]
    return if lot.level==0 and s.rules.setBonus and district(s,i) then base*2 else base
end

local function finish(s:State)
    if s.mode=="Long" then
        local owner=0
        for i,t in s.tiles do
            if t.kind=="site" then
                local n=s.lots[i].owner
                if n==0 or (owner~=0 and n~=owner) then return end
                owner=n
            end
        end
        s.winner=owner
    else
        local survivor=0
        for n,p in s.players do
            if not p.out then
                if survivor~=0 then return end
                survivor=n
            end
        end
        s.winner=survivor
    end
    if s.winner>0 then
        s.phase="over"
        note(s,s.players[s.winner].name.." wins the expedition!")
    end
end

local function advance(s:State)
    finish(s)
    if s.phase=="over" then return end
    local old=s.current
    repeat s.current=s.current%#s.players+1 until not s.players[s.current].out
    if s.current<=old then
        s.round+=1
        if s.mode=="Long" and s.round>=61 and (s.round-61)%40==0 then
            if s.priority==0 then
                local best=-1
                for n,p in s.players do
                    local score=0
                    for _,l in s.lots do if l.owner==n then score+=1 end end
                    if score>best or (score==best and p.cash>s.players[s.priority].cash) then
                        s.priority=n
                        best=score
                    end
                end
            else
                s.priority=s.priority%#s.players+1
            end
            note(s,s.players[s.priority].name.." has acquisition priority for 40 rounds.")
        end
    end
    if s.priority==s.current then
        local pilot=s.players[s.current]
        pilot.permits+=1
        pilot.cash+=850
    end
    s.phase="roll"
    s.turn+=1
    s.debtTo=0
    s.boughtOut=false
    s.resumeRoll=false
    s.dice={}
end

local function pay(s:State,n:number,amount:number)
    if n>0 then s.players[n].cash+=amount
    elseif n==-1 and s.rules.loungePot then s.pot+=amount end
end

local function charge(s:State, amount:number, to:number)
    local p=s.players[s.current]
    pay(s,to,math.min(p.cash,amount))
    p.cash-=amount
    if p.cash<0 then
        if s.mode=="Long" then
            -- Insurance pays the shortfall, but never gives spendable cash.
            pay(s,to,-p.cash)
            p.cash=0
            note(s,"Mutual insurance covered the shortfall.")
        else
            s.debtTo=to
            s.phase="debt"
            note(s,"Sell habitats or mortgage sites to clear the debt.")
        end
    end
end

local function income(s:State, amount:number)
    local p=s.players[s.current]
    if p.cash<0 then pay(s,s.debtTo,math.min(amount,-p.cash)) end
    p.cash+=amount
    if s.phase=="debt" and p.cash>=0 then
        s.phase=if s.resumeRoll then "roll" else "end"
        s.resumeRoll=false
        s.debtTo=0
    end
end

local function move(s:State, steps:number, depth:number)
    local p=s.players[s.current]
    local size=#s.tiles
    local start=p.pos
    for _=1,math.abs(steps) do
        p.pos=(p.pos-1+math.sign(steps))%size+1
        table.insert(s.route,p.pos)
    end
    if start+steps>size then
        local bonus=if s.mode=="Long" then 480 else 180
        if p.pos==1 and s.rules.doubleLaunch then bonus*=2 end
        p.cash+=bonus
        if s.mode=="Long" then p.permits+=3 end
        note(s,"Launch Pad  +"..bonus.." cr"..(if s.mode=="Long" then " and 3 permits" else ""))
    end
    local tile,lot=s.tiles[p.pos],s.lots[p.pos]
    local kind=tile.kind
    s.phase="end"
    note(s,p.name.." reached "..tile.name..".")
    if kind=="site" then
        if lot.owner==0 then s.phase="buy"
        elseif lot.owner~=s.current then
            local rent=M.rent(s,p.pos)
            note(s,"Rent to "..s.players[lot.owner].name.."  ·  "..rent.." cr")
            charge(s,rent,lot.owner)
        end
    elseif kind=="breach" then
        p.jail=2
        p.pos=1+math.floor(size/4)
        table.insert(s.route,-p.pos)
        note(s,"Airlock sealed. Quarantine for up to two turns.")
    elseif kind=="grant" then
        p.cash+=85
        note(s,"Survey grant  +85 cr")
    elseif kind=="levy" then
        charge(s,90,-1)
    elseif kind=="lounge" then
        local gift=s.pot+50
        p.cash+=gift
        s.pot=0
        note(s,"Lounge payout  +"..gift.." cr")
    elseif (kind=="chance" or kind=="cache") and depth<6 then
        local deck=s.decks[kind]
        if #deck==0 then
            for i in s.cards[kind] do
                local j=math.random(i)
                deck[i]=i
                deck[i],deck[j]=deck[j],deck[i]
            end
        end
        local card=s.cards[kind][table.remove(deck) :: number]
        note(s,card.text)
        if card.pass then p.passes+=1 end
        local cash=card.cash or 0
        if cash<0 then charge(s,-cash,0) else p.cash+=cash end
        if card.move then move(s,card.move,depth+1) end
    end
end

local function validInt(v:any,maximum:number):boolean
    return type(v)=="number" and v>=0 and v<=maximum and v%1==0
end

local function allowed(s:State, o:Offer):boolean
    if type(o)~="table" or not validInt(o.target,#s.players) or o.target==0 or o.target==s.current then return false end
    if not validInt(o.give,#s.tiles) or not validInt(o.want,#s.tiles) or (o.give==0 and o.want==0) then return false end
    local a,b=s.players[s.current],s.players[o.target]
    if b.out or not validInt(o.pay,a.cash) or not validInt(o.ask,b.cash) then return false end
    local function clear(i:number,owner:number):boolean
        if i==0 then return true end
        local _,_,high=district(s,i)
        return s.lots[i].owner==owner and not s.lots[i].pledged and high==0
    end
    return clear(o.give,s.current) and clear(o.want,o.target)
end

function M.price(s:State,i:number):number
    -- A compulsory purchase also buys out all habitats in that district.
    local cost=s.tiles[i].price*2
    for j,tile in s.tiles do
        if tile.district==s.tiles[i].district then cost+=tile.build*s.lots[j].level end
    end
    return cost
end

function M.act(s:State, actor:number, a:Action): (boolean,string)
    local p=s.players[s.current]
    local k=a.kind
    local function reject(why:string):(boolean,string) return false,why end
    if s.phase=="over" then return reject("Match complete") end
    local o=s.offer
    if o then
        if k=="Cancel" and actor==s.current then s.offer=nil
        elseif actor==o.target and (k=="Accept" or k=="Decline") then
            if k=="Accept" and allowed(s,o) then
                local other=s.players[actor]
                p.cash+=o.ask-o.pay
                other.cash+=o.pay-o.ask
                if o.give>0 then s.lots[o.give].owner=actor end
                if o.want>0 then s.lots[o.want].owner=s.current end
                note(s,other.name.." accepted the exchange.")
                finish(s)
            else note(s,"Exchange declined.") end
            s.offer=nil
        else return reject("Waiting for trade response") end
        return true,""
    end
    if actor~=s.current then return reject("Wait for your turn") end
    local i=a.tile or 0
    if not validInt(i,#s.tiles) then return reject("Invalid site") end
    if k=="Roll" and s.phase=="roll" then
        local one=math.random(6)
        local two=if s.mode=="Long" then 0 else math.random(6)
        s.dice=if two==0 then {one} else {one,two}
        s.route={}
        if p.jail>0 then
            if (two==0 and one==6) or one==two then p.jail=0
            else
                p.jail-=1
                s.phase="end"
                note(s,"Quarantine check failed. "..p.jail.." turns left.")
                return true,""
            end
        end
        move(s,one+two,0)
    elseif k=="Release" and s.phase=="roll" and p.jail>0 then
        local fee=if s.rules.freeRelease then 0 else 60
        if p.passes>0 and fee>0 then p.passes-=1
        elseif p.cash>=fee then p.cash-=fee
        else return reject("Roll to attempt release") end
        p.jail=0
    elseif k=="Buy" and s.phase=="buy" then
        local t=s.tiles[p.pos]
        if p.cash<t.price then return reject("Insufficient credits") end
        p.cash-=t.price
        s.lots[p.pos].owner=actor
        s.phase="end"
        note(s,p.name.." bought "..t.name..".")
    elseif k=="End" and (s.phase=="end" or s.phase=="buy") then
        advance(s)
    elseif k=="Bankrupt" and s.phase=="debt" and s.mode=="Standard" then
        p.out=true
        for _,lot in s.lots do
            if lot.owner==actor then
                lot.owner=math.max(0,s.debtTo)
                lot.level=0
                lot.pledged=false
            end
        end
        p.cash=0
        note(s,p.name.." declared bankruptcy.")
        advance(s)
    elseif k=="Offer" and a.offer and allowed(s,a.offer) then
        s.offer=table.clone(a.offer)
    elseif i>0 and s.tiles[i].kind=="site" then
        local lot,t=s.lots[i],s.tiles[i]
        local active,low,high=district(s,i)
        local loan=math.floor(t.price/2)
        local recovery=if s.rules.cheapRecovery then loan else loan+math.ceil(loan/10)
        if k=="Acquire" and s.mode=="Long" and not s.boughtOut and lot.owner~=actor then
            if s.priority~=0 and s.priority~=actor then return reject("Another pilot has acquisition priority") end
            local cost=M.price(s,i)
            if p.permits<1 or p.cash<cost then return reject("Need a permit and "..cost.." cr") end
            p.permits-=1
            s.boughtOut=true
            p.cash-=cost
            if lot.owner~=0 then pay(s,lot.owner,cost) end
            for j,site in s.tiles do
                if site.district==t.district then s.lots[j].level=0 end
            end
            lot.owner=actor
            lot.pledged=false
        elseif lot.owner~=actor then return reject("You do not own this site")
        elseif k=="Build" and active and lot.level<3 and (not s.rules.evenBuild or lot.level==low) and p.cash>=t.build then
            lot.level+=1
            p.cash-=t.build
        elseif k=="Sell" and lot.level>0 and (not s.rules.evenBuild or lot.level==high) then
            lot.level-=1
            income(s,math.floor(t.build/2))
        elseif k=="Mortgage" and not lot.pledged and high==0 then
            lot.pledged=true
            income(s,loan)
        elseif k=="Recover" and lot.pledged and p.cash>=recovery then
            lot.pledged=false
            p.cash-=recovery
        else return reject("Check funds, set ownership, mortgages and habitat balance") end
        note(s,k.."  ·  "..t.name)
    else return reject("Action unavailable") end
    finish(s)
    if k=="End" or k=="Bankrupt" then
        if s.mode=="Standard" and s.round>20 and s.winner==0 then
            local amount=math.min(450,15*(s.round-20))
            note(s,"Station upkeep  −"..amount.." cr")
            charge(s,amount,0)
            if s.phase=="debt" then s.resumeRoll=true end
        end
    end
    return true,""
end
-- Also used for timeouts. Never accept a deal or spend a human's money automatically.
function M.auto(s:State,bot:boolean)
    local n=s.current
    local p=s.players[n]
    local function try(kind:string,i:number?):boolean
        local ok=M.act(s,n,{kind=kind,tile=i})
        return ok
    end
    if s.offer then
        M.act(s,s.offer.target,{kind="Decline"})
    elseif s.phase=="debt" then
        for i,l in s.lots do
            if l.owner==n and (try("Sell",i) or try("Mortgage",i)) then return end
        end
        try("Bankrupt")
    elseif s.phase=="roll" then
        try("Roll")
    elseif bot and s.phase=="buy" and try("Buy") then
        return
    else
        if bot then
            for i,l in s.lots do
                if l.owner==n and p.cash>300 and (try("Recover",i) or try("Build",i)) then break end
            end
            if s.mode=="Long" and p.permits>0 then
                for i,l in s.lots do
                    if (l.owner==0 or s.priority==n) and try("Acquire",i) then break end
                end
            end
        end
        try("End")
    end
end
return M
