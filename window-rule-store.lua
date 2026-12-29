-- Local settings shared with the native Window Manager panel.
local M={data=nil}; _G.CloseToQuitRules=M
local base=os.getenv('HOME')..'/.hammerspoon/close-to-quit/'
local path=base..'rules.json'
local protected={['com.apple.finder']=true,['org.hammerspoon.Hammerspoon']=true,['com.apple.systemuiserver']=true,['com.apple.dock']=true,['com.apple.controlcenter']=true,['io.github.xuanchenyh.CloseToQuit']=true}
function M.reload()
 local ok,value=pcall(hs.json.read,path)
 if ok and type(value)=='table' and value.schema==1 and type(value.apps)=='table' then
  M.data=value.apps
  local count,close=0,0
  for id,row in pairs(M.data) do if type(row)=='table' then count=count+1; if row.close==true and not protected[id] and not row.lockedClose then close=close+1 end end end
  local f=io.open(base..'window-rule-store-status.txt','w'); if f then f:write('loaded=true\napps='..count..'\nclose='..close..'\n');f:close() end
 end
end
function M.enabled(kind,id,default)
 if kind~='close' or protected[id] then return false end
 local row=M.data and M.data[id]
 if type(row)=='table' then
  if kind=='close' and row.lockedClose then return false end
  if type(row[kind])=='boolean' then return row[kind] end
 end
 return false -- no implicit opt-in on fresh install
end
M.reload()
M.watch=hs.pathwatcher.new(base,function(paths)
 for _,p in ipairs(paths) do if p==path then M.reload(); return end end
end):start()

local lastStamp=hs.fs.attributes(path,'modification')
function M.refreshIfChanged()
 local stamp=hs.fs.attributes(path,'modification')
 if stamp and stamp~=lastStamp then lastStamp=stamp; M.reload() end
end
