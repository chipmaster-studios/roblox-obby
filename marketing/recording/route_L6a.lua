-- Level 6 (Server Room) beat blocks: two colour sets swap on a beat. Lane z=220.4, runs +X.
local bb=workspace.Course.Level06["02_beat_block"]
start(CFrame.new(-79,79.5,220.4), 76.5)
path({{-74.6,220.4,false,0.8},{-67,220.4,true,1.2},{-63.7,220.4,false,0.6}})
local tp=crossBeats(bb.Beat1, bb.Beat2, {{-62.6,220.4,-56,220.4},{-51.8,220.4,-43,220.4},{-38.8,220.4,-30,220.4},{-25.8,220.4,-17,220.4},{-12.8,220.4,-6,220.4}})
path({{-2,220.4,false,0.8},{4,220.4,true,1.5}})
local t=os.clock()-t0
finish()
return string.format("%s %.1fs plan=%s bad=%s end@%.0f,%.0f,%.0f",STYLE,t,tostring(tp),tostring(bad),r.Position.X,r.Position.Y,r.Position.Z)
