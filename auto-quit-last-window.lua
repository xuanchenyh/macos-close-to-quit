-- Windows-style close: only explicitly selected normal GUI apps, graceful quit.
-- No forced termination; a minimized/hidden/other tracked window prevents quit.
local M={pending={},closed=0,skipped=0,enabled=true}
_G.CloseToQuit=M
local function active()
 return M.enabled
end
local function appOf(w)
 local ok,a=pcall(function() return w and w:application() end)
 if ok then return a end
end
local function isAllowed(a)
 return a and a:isRunning() and _G.CloseToQuitRules and _G.CloseToQuitRules.enabled('close',a:bundleID(),false)
end
local function standard(w)
 local ok,b=pcall(function() return w:isStandard() end)
 return ok and b
end
local function status(last)
 local f=io.open(os.getenv('HOME')..'/.hammerspoon/close-to-quit/status.txt','w')
 if f then
  f:write('loaded=true\nactive='..tostring(active())..'\nquit_requested='..M.closed..'\nskipped='..M.skipped..'\nlast='..(last or 'ready')..'\n'); f:close()
 end
end
local filter=hs.window.filter.new(function(w)
 local ok,result=pcall(function() return isAllowed(appOf(w)) and standard(w) end)
 return ok and result or false
end,'OPDAutoQuit','warning')
M.filter=filter
local function hasRemaining(a,pid)
 -- Some systems may leave stale windows in hs.window.filter; query live AX and CG data.
 -- Recheck current AX windows to protect new windows and save/confirm dialogs.
 for _,w in ipairs(a:allWindows()) do
  if standard(w) or w:isMinimized() then return true end
  local role=w:subrole()
  if role=='AXDialog' or role=='AXSystemDialog' or role=='AXSheet' then return true end
 end
 -- If there's an inactive Space, don't quit when another normal-sized window
 -- of this app is still reported by the window server (AX can omit it).
 local ok,sp=pcall(hs.spaces.allSpaces)
 local needsCG=true
 if ok and sp then
  local count=0; for _,spaces in pairs(sp) do count=count+#spaces end
  needsCG=count>#hs.screen.allScreens()
 end
 if needsCG then
   local list=hs.window.list(true)
   if type(list)~='table' then return true end -- uncertainty: preserve process
   if type(list)=='table' then
    for _,x in pairs(list) do
     local b=x.kCGWindowBounds
     if x.kCGWindowOwnerPID==pid and x.kCGWindowLayer==0 and b and (b.Width or 0)>100 and (b.Height or 0)>100 then return true end
    end
   end
 end
 return false
end
local function schedule(a)
 if not active() or not isAllowed(a) then return end
 local pid=a:pid(); local id=a:bundleID()
 if M.pending[pid] then M.pending[pid]:stop() end
 M.pending[pid]=hs.timer.doAfter(1.2,function()
  M.pending[pid]=nil
  local ok,err=pcall(function()
   if not active() or not isAllowed(a) or a:pid()~=pid or a:bundleID()~=id then return end
   if hasRemaining(a,pid) then M.skipped=M.skipped+1; status('kept:'..id); return end
   M.closed=M.closed+1; status('quit:'..id)
   a:kill() -- graceful quit, never kill9
  end)
  if not ok then status('safe-skip:'..id) end
 end)
end
local function hasStandard(a)
 for _,w in ipairs(a:allWindows()) do if standard(w) and not w:isMinimized() then return true end end
 return false
end
local function destroyed(w,name)
 if not active() then return end
 local a=appOf(w)
 -- Destroyed AX objects may no longer resolve; use only an unambiguous app.
 if not isAllowed(a) then
  a=nil
  for _,candidate in ipairs(hs.application.runningApplications()) do
   if candidate:name()==name and isAllowed(candidate) then
    if a then return end
    a=candidate
   end
  end
 end
 if not isAllowed(a) then return end
 schedule(a)
end

filter:subscribe(hs.window.filter.windowDestroyed,destroyed)
-- Some macOS builds may not reliably deliver AXWindowDestroyed notifications.
-- Also watch actual close-button clicks and close-window shortcuts; never swallow
-- the input. A normal click elsewhere or a minimize has no effect.
local types=hs.eventtap.event.types
M.closeTap=hs.eventtap.new({types.leftMouseDown,types.keyDown},function(event)
 local ok=pcall(function()
  if not active() then return end
  if event:getType()==types.leftMouseDown then
   local point=event:location()
   local el=hs.axuielement.systemWideElement():elementAtPosition(point)
   if not el or el:attributeValue('AXSubrole')~='AXCloseButton' then return end
   local owner=hs.application.applicationForPID(el:pid())
   if not isAllowed(owner) or not hasStandard(owner) then return end
   local win=el:attributeValue('AXWindow')
   if win then
    local hswin=win:asHSWindow()
    if hswin and not standard(hswin) then return end
   end
   schedule(owner)
  elseif event:getKeyCode()==hs.keycodes.map.w then
   local flags=event:getFlags()
   if (flags.cmd or flags.ctrl) and not flags.alt and not flags.shift then
    local owner=hs.application.frontmostApplication()
    if isAllowed(owner) and hasStandard(owner) then schedule(owner) end
   end
  end
 end)
 return false
end):start()


-- Port-compatible fallback: detect a genuine transition from a real open
-- window to none. A minimized/hidden window remains in AX allWindows.
-- Sleep pauses polling; only running apps on the explicit allowlist are queried.
M.observed={}; M.screenAwake=true
local function poll()
 if not active() or not M.screenAwake then return end
 if _G.CloseToQuitRules and _G.CloseToQuitRules.refreshIfChanged then _G.CloseToQuitRules.refreshIfChanged() end
 local live={}
 for _,app in ipairs(hs.application.runningApplications()) do
  if isAllowed(app) then
   local pid=app:pid(); live[pid]=true
   local ok,open=pcall(function()
    for _,w in ipairs(app:allWindows()) do
     if standard(w) or w:isMinimized() then return true end
    end
    return false
   end)
   if ok then
    local prev=M.observed[pid]
    M.observed[pid]=open
    if prev==true and open==false then schedule(app) end
   end
  end
 end
 for pid,_ in pairs(M.observed) do if not live[pid] then M.observed[pid]=nil end end
end
M.pollTimer=hs.timer.doEvery(2,poll)
M.sleepWatch=hs.caffeinate.watcher.new(function(event)
 local w=hs.caffeinate.watcher
 if event==w.screensDidSleep or event==w.systemWillSleep then
  M.screenAwake=false; M.pollTimer:stop(); M.observed={}
  for pid,t in pairs(M.pending) do t:stop(); M.pending[pid]=nil end
 elseif event==w.screensDidWake or event==w.systemDidWake then
  M.screenAwake=true; M.observed={}; poll(); M.pollTimer:start()
 end
end):start()
poll()
status()
