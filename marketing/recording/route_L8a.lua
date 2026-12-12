-- Level 8 (Server Room) ice patch, then the see-through hidden path. Lane z=-122.6, runs -X.
start(CFrame.new(324,131.5,-122.6), 128.5)
path({{319.7,-122.6,false,0.6},{308,-122.6,true,1.0},{304.6,-122.6,false,0.8},{295,-122.6,true,1.2},{281,-122.6,false,0.6}})
h:MoveTo(r.Position) task.wait(0.3)
path({{276.5,-122.6,true,0.6},{268.5,-122.6,true,0.6},{260.5,-122.6,true,0.6},{252.5,-122.6,true,0.6},{244,-122.6,true,1.2},{241,-122.6,false,1}})
local t=os.clock()-t0
finish()
return string.format("%s %.1fs bad=%s end@%.0f,%.0f,%.0f",STYLE,t,tostring(bad),r.Position.X,r.Position.Y,r.Position.Z)
