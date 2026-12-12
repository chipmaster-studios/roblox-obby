-- Level 3 (Factory): vanishing tiles, kill-brick strips, wind, kill bricks, wind. Lane x=99, runs -Z.
local L3=workspace.Course.Level03
local vt=L3["02_vanishing_tile"]
start(CFrame.new(99,42,81), 38.5)
path({{99,76},{99,71.5,false,1}})
local tp=crossTiles({vt.Tile1,vt.Tile2,vt.Tile3},{{99,69.8,99,61},{99,56.8,99,48},{99,43.8,99,35},{99,30.8,99,24}})
path({{99,21.8,false,0.8},{99,14.5,true,1.2},{99,13.2,false,0.8},{99,7,true,1.2},{99,5.3,false,0.8},{99,-1,true,1.2}})
path({{99,-3.2,false,0.8},{99,-12,true,2},{98.5,-22},{99,-31},{99,-36.2,false,0.8},{99,-43,true,1.2}})
path({{99,-44.6,false,0.8},{99,-51,true,1.2},{99,-52.8,false,0.8},{99,-59,true,1.2},{99,-61.2,false,0.8},{99,-70,true,2}})
path({{98.5,-80},{98.5,-87,false,2},{97,-90.5,false,1.5},{95.5,-92,false,1}})
local t=os.clock()-t0
finish()
return string.format("%s %.1fs plan=%s bad=%s end@%.0f,%.0f,%.0f",STYLE,t,tostring(tp),tostring(bad),r.Position.X,r.Position.Y,r.Position.Z)
