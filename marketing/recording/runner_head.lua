-- Shared head for recording passes (Client datamodel, one execute_luau call, synchronous).
-- Replace __STYLE__ (drone/front/side) and __DRY__ (true = no CUT overlay, faster dry run),
-- then append a level route file (route_*.lua). Routes use: path(), jump(), waitSolidEdge().
local STYLE = "__STYLE__"
local DRY = __DRY__
local P=game.Players.LocalPlayer repeat task.wait(0.2) until P.Character and P.Character:FindFirstChild("HumanoidRootPart")
local ch=P.Character local h=ch.Humanoid local r=ch.HumanoidRootPart
local RS=game:GetService("RunService")
local cut=Instance.new("ScreenGui") cut.Name="CUT" cut.IgnoreGuiInset=true cut.DisplayOrder=999
local fr=Instance.new("Frame",cut) fr.Size=UDim2.fromScale(1,1) fr.BackgroundColor3=Color3.new(0,0,0) fr.BorderSizePixel=0
local function hideAll()
 pcall(function() game.StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All,false) end)
 pcall(function() game.StarterGui:SetCore("TopbarEnabled",false) end)
 for _,g in ipairs(P.PlayerGui:GetChildren()) do if g:IsA("LayerCollector") and g~=cut then g.Enabled=false end end
 for _,d in ipairs(workspace:GetDescendants()) do if d:IsA("ProximityPrompt") then d.Enabled=false end end
end
cut.Enabled=not DRY cut.Parent=P.PlayerGui
hideAll()
local guiConn=P.PlayerGui.ChildAdded:Connect(function(g) if g:IsA("LayerCollector") and g~=cut then g.Enabled=false end end)
local ppConn=workspace.DescendantAdded:Connect(function(d) if d:IsA("ProximityPrompt") then d.Enabled=false end end)
task.wait(DRY and 0.5 or 1.5) hideAll()
local cam=workspace.CurrentCamera cam.CameraType=Enum.CameraType.Scriptable cam.FieldOfView=70
local camPos local fwdS=Vector3.new(0,0,-1)
local conn=RS.RenderStepped:Connect(function(dt)
 local p=r.Position local v=r.AssemblyLinearVelocity v=Vector3.new(v.X,0,v.Z)
 if v.Magnitude>3 then fwdS=fwdS:Lerp(v.Unit,math.min(1,dt*1.5)).Unit end
 local want,look
 if STYLE=="drone" then want=p+Vector3.new(-12,24,-12) look=p+fwdS*5
 elseif STYLE=="front" then want=p+fwdS*12+Vector3.new(0,5,0) look=p+Vector3.new(0,1.5,0)
 else local right=fwdS:Cross(Vector3.yAxis) want=p+right*14+Vector3.new(0,4,0)-fwdS*3 look=p+fwdS*4 end
 camPos=camPos and camPos:Lerp(want,math.min(1,dt*2.5)) or want
 cam.CFrame=CFrame.lookAt(camPos,look)
end)
-- fall / death watch: any drop below minY or a death marks the pass bad
local minY=-math.huge local bad=nil
local died=h.Died:Connect(function() bad=bad or "died" end)
local fallConn=RS.Heartbeat:Connect(function() if r.Position.Y<minY then bad=bad or string.format("fell y=%.1f",r.Position.Y) end end)
local function jump() local s=os.clock() while h.FloorMaterial==Enum.Material.Air and os.clock()-s<0.8 do task.wait() end
 if h.FloorMaterial~=Enum.Material.Air then h:ChangeState(Enum.HumanoidStateType.Jumping) end end
-- waypoint = {x, z, jumpFirst?, tolerance?}
local function path(pts) for _,p in ipairs(pts) do
  if bad then return end
  h:MoveTo(Vector3.new(p[1],r.Position.Y,p[2])) if p[3] then jump() end local s=os.clock()
  while (Vector3.new(p[1],0,p[2])-Vector3.new(r.Position.X,0,r.Position.Z)).Magnitude>(p[4] or 2.5) and os.clock()-s<5 do
   h:MoveTo(Vector3.new(p[1],r.Position.Y,p[2])) task.wait() end end end
-- stand still until `part` switches from not-collidable to collidable (start of its solid window)
local function waitSolidEdge(part, timeout)
 local s=os.clock() h:MoveTo(r.Position)
 while part.CanCollide and os.clock()-s<(timeout or 6) do task.wait() end
 while not part.CanCollide and os.clock()-s<(timeout or 6) do task.wait() end
end
-- Vanishing tiles: each runs its own 3 s loop (2.6 s collidable incl. jitter, 0.4 s gone) and they
-- drift out of phase. Watch the rising edges, then plan a departure time plus a dwell on each tile
-- so every tile is collidable while we stand on it; then run that plan.
-- hops = { {edgeX,edgeZ, centerX,centerZ}, ... } : one per tile, then one onto the exit pad.
local function crossTiles(tiles, hops)
 local edges, prev = {}, {}
 for i, t in ipairs(tiles) do edges[i] = {} prev[i] = t.CanCollide end
 local hb = RS.Heartbeat:Connect(function()
  for i, t in ipairs(tiles) do
   if t.CanCollide and not prev[i] then table.insert(edges[i], os.clock()) end
   prev[i] = t.CanCollide end end)
 h:MoveTo(r.Position)
 local s = os.clock()
 local function ready() for i=1,#tiles do if #edges[i]==0 then return false end end return true end
 while not ready() and os.clock()-s<8 do task.wait() end
 local function solid(i, a, b)
  local e = edges[i] local T = #e>=2 and (e[#e]-e[#e-1]) or 3.06
  local n = math.floor((a - e[#e]) / T) local st = e[#e] + n*T
  return st <= a and b <= st + 2.45
 end
 local plan
 local now = os.clock()
 for d0 = now+0.1, now+4, 0.05 do
  for w1 = 0, 1.6, 0.1 do
   local arr1 = d0 + 0.65
   if solid(1, arr1-0.15, arr1+w1+0.4) then
    for w2 = 0, 1.6, 0.1 do
     local arr2 = arr1 + w1 + 0.8
     local arr3 = arr2 + w2 + 0.8
     if solid(2, arr2-0.15, arr2+w2+0.4) and solid(3, arr3-0.15, arr3+0.45) then plan = {d0, w1, w2} break end
    end
   end
   if plan then break end
  end
  if plan then break end
 end
 hb:Disconnect()
 if not plan then bad = bad or "no tile plan" return false end
 local deps = {plan[1], plan[1]+0.65+plan[2], plan[1]+0.65+plan[2]+0.8+plan[3], plan[1]+0.65+plan[2]+0.8+plan[3]+0.8}
 for i, hp in ipairs(hops) do
  h:MoveTo(r.Position)
  while os.clock() < deps[i] do task.wait() end
  path({{hp[1],hp[2],false,0.8},{hp[3],hp[4],true,1.5}})
 end
 return string.format("%.2f/%.1f/%.1f", plan[1]-now, plan[2], plan[3])
end
-- Beat blocks: two sets swap every ~2.5 s. Watch swaps (rising edges on a block of each set),
-- board block 1 right after its set turns solid, then leave each block ~0.5 s before the next swap.
-- hops = { {edgeX,edgeZ, centerX,centerZ}, ... } for blocks 1..n then the exit pad.
local function crossBeats(a, b, hops)
 local swaps, pa, pb = {}, a.CanCollide, b.CanCollide
 local hb = RS.Heartbeat:Connect(function()
  if (a.CanCollide and not pa) or (b.CanCollide and not pb) then table.insert(swaps, {os.clock(), a.CanCollide}) end
  pa, pb = a.CanCollide, b.CanCollide end)
 h:MoveTo(r.Position)
 local s = os.clock()
 while (#swaps < 3 or not swaps[#swaps][2]) and os.clock()-s < 12 do task.wait() end
 if not (#swaps >= 3 and swaps[#swaps][2]) then hb:Disconnect() bad = bad or "no beat sync" return false end
 local T = (swaps[#swaps][1] - swaps[#swaps-2][1]) / 2
 local base = swaps[#swaps][1]
 for i, hp in ipairs(hops) do
  if i > 1 then
   local now = os.clock()
   local S = base + math.ceil((now + 0.55 - base) / T) * T
   if i == #hops then S = now + 0.5 end -- exit pad is always solid: just go
   while os.clock() < S - 0.5 do task.wait() end
  end
  path({{hp[1],hp[2],false,0.8},{hp[3],hp[4],true,1.2}})
  if bad then break end
 end
 hb:Disconnect()
 return string.format("T=%.2f", T)
end
local function start(cf, floorY)
 ch:PivotTo(cf) task.wait(1.2) minY=floorY-4 camPos=nil task.wait(0.3) cut.Enabled=false
end
local function finish()
 task.wait(1) cut.Enabled=not DRY
 conn:Disconnect() guiConn:Disconnect() ppConn:Disconnect() died:Disconnect() fallConn:Disconnect()
 task.wait(0.5) cut:Destroy() cam.CameraType=Enum.CameraType.Custom
end
local t0=os.clock()
