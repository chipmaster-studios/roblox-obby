-- Level 5 second half (Factory): wind, two vanishing-tile rows, ice slide. Lane x=-92, runs +Z.
local L5=workspace.Course.Level05
local v1, v2 = L5["06_vanishing_tile"], L5["07_vanishing_tile"]
start(CFrame.new(-92,78,40.5), 74.5)
path({{-92,42.6,false,0.8},{-92,52,true,2},{-92.5,62},{-92,76.6,false,0.8},{-92,84,true,1.2},{-92,85.7,false,0.6}})
local ok1=crossTiles({v1.Tile1,v1.Tile2,v1.Tile3},{{-92,86.6,-92,95.4},{-92,99.6,-92,108.4},{-92,112.6,-92,121.4},{-92,125.6,-92,132.4}})
path({{-92,134.6,false,0.8},{-92,142,true,1.2},{-92,143.7,false,0.6}})
local ok2=crossTiles({v2.Tile1,v2.Tile2,v2.Tile3},{{-92,144.6,-92,153.4},{-92,157.6,-92,166.4},{-92,170.6,-92,179.4},{-92,183.6,-92,190.4}})
path({{-92,192.6,false,0.8},{-92,199.4,true,1.2},{-92,210},{-92,220.5,false,1.5}})
local t=os.clock()-t0
finish()
return string.format("%s %.1fs ok=%s/%s bad=%s end@%.0f,%.0f,%.0f",STYLE,t,tostring(ok1),tostring(ok2),tostring(bad),r.Position.X,r.Position.Y,r.Position.Z)
