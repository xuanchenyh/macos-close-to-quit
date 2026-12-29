import AppKit
import Foundation

struct Rule: Codable { var name:String; var path:String; var close:Bool; var lockedClose:Bool }
struct Rules: Codable { var schema:Int=1; var apps:[String:Rule] }
let config = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".hammerspoon/close-to-quit/rules.json")
func loadRules(_ url:URL=config) throws -> Rules { if !FileManager.default.fileExists(atPath:url.path){return Rules(apps:[:])};return try JSONDecoder().decode(Rules.self,from:Data(contentsOf:url)) }
func saveRules(_ rules:Rules,_ url:URL=config) throws { try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true);let e=JSONEncoder(); e.outputFormatting=[.prettyPrinted,.sortedKeys]; try e.encode(rules).write(to:url,options:.atomic) }
let locked:Set<String>=["com.apple.finder","org.hammerspoon.Hammerspoon","com.apple.systemuiserver","com.apple.dock","com.apple.controlcenter","io.github.xuanchenyh.CloseToQuit"]
let nameOverrides:[String:String]=["com.apple.finder":"访达","com.apple.calculator":"计算器","com.apple.Photos":"照片","com.apple.weather":"天气","com.apple.Preview":"预览","com.apple.TextEdit":"文本编辑","com.apple.Terminal":"终端","com.tencent.xinWeChat":"微信","com.tencent.QQMusicMac":"QQ音乐","com.kingsoft.wpsoffice.mac":"WPS Office","com.bytedance.douyin.desktop":"抖音","com.quark.desktop":"夸克","com.bilibili.bilibiliPC":"哔哩哔哩","com.netease.uuremote":"UU远程","io.github.xuanchenyh.CloseToQuit":"窗口管理"]
func discovered(_ data:Rules)->Rules {
 var data=data
 let fm=FileManager.default
 let roots=["/Applications","/Applications/Utilities","/System/Applications","/System/Applications/Utilities",fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications").path]
 var paths=roots.flatMap { (try? fm.contentsOfDirectory(at:URL(fileURLWithPath:$0),includingPropertiesForKeys:nil,options:.skipsHiddenFiles)) ?? [] }.filter{$0.pathExtension=="app"}
 paths.append(URL(fileURLWithPath:"/System/Library/CoreServices/Finder.app"))
 for p in paths { guard let b=Bundle(url:p), let id=b.bundleIdentifier else {continue}; if data.apps[id] != nil {continue}
  let name=nameOverrides[id] ?? (b.object(forInfoDictionaryKey:"CFBundleDisplayName") as? String) ?? (b.object(forInfoDictionaryKey:"CFBundleName") as? String) ?? p.deletingPathExtension().lastPathComponent
  data.apps[id]=Rule(name:name,path:p.path,close:false,lockedClose:locked.contains(id))
 }
 for id in locked { if var r=data.apps[id] {r.close=false;r.lockedClose=true;data.apps[id]=r} }
 return data
}
final class Toggle:NSSwitch { var ruleID=""; var property="" }
final class Controller:NSObject,NSApplicationDelegate,NSTableViewDataSource,NSTableViewDelegate,NSSearchFieldDelegate {
 var data=Rules(apps:[:]); var ids:[String]=[]; var win:NSWindow!; var table=NSTableView(); var search=NSSearchField(); var status=NSTextField(labelWithString:""); var count=NSTextField(labelWithString:"")
 func applicationDidFinishLaunching(_ notification:Notification) {
  do { data=discovered(try loadRules());try saveRules(data) } catch { NSAlert(error:error).runModal(); NSApp.terminate(nil);return }
  win=NSWindow(contentRect:NSRect(x:0,y:0,width:700,height:650),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
  win.title="窗口管理"; win.minSize=NSSize(width:520,height:390);win.center();win.isReleasedWhenClosed=false
  let root=NSView();win.contentView=root
  let headline=NSTextField(labelWithString:"应用窗口规则");headline.font=NSFont.systemFont(ofSize:26,weight:.bold)
  let sub=NSTextField(labelWithString:"为每个应用单独设置关闭最后一个窗口后是否退出。");sub.font=NSFont.systemFont(ofSize:13);sub.textColor = .secondaryLabelColor
  search.placeholderString="搜索应用";search.delegate=self;search.controlSize = .large
  let reload=NSButton(title:"刷新应用列表",target:self,action:#selector(refreshApps));reload.bezelStyle = .rounded
  let tools=NSStackView(views:[search,reload,count]);tools.orientation = .horizontal;tools.spacing=12;tools.alignment = .centerY;search.widthAnchor.constraint(greaterThanOrEqualToConstant:210).isActive=true
  count.textColor = .secondaryLabelColor;count.setContentHuggingPriority(.required,for:.horizontal)
  let a=NSTableColumn(identifier:NSUserInterfaceItemIdentifier("app"));a.title="应用";a.width=410;a.minWidth=200
  let b=NSTableColumn(identifier:NSUserInterfaceItemIdentifier("close"));b.title="关闭即退出";b.width=200;b.minWidth=135
  [a,b].forEach {table.addTableColumn($0)};table.delegate=self;table.dataSource=self;table.rowHeight=46;table.intercellSpacing=NSSize(width:6,height:2);table.usesAlternatingRowBackgroundColors=true;table.allowsMultipleSelection=false;table.selectionHighlightStyle = .none;table.columnAutoresizingStyle = .firstColumnOnlyAutoresizingStyle
  let scroll=NSScrollView();scroll.documentView=table;scroll.hasVerticalScroller=true;scroll.borderType = .bezelBorder;scroll.autohidesScrollers=true
  let detail=NSTextField(labelWithString:"关闭即退出只在最后一个窗口关闭后正常退出。最小化和其他窗口不受影响。访达及规则宿主不可自动退出。");detail.textColor = .secondaryLabelColor;detail.font=NSFont.systemFont(ofSize:12);detail.lineBreakMode = .byWordWrapping;detail.maximumNumberOfLines=2
  status.font=NSFont.systemFont(ofSize:12,weight:.medium);status.textColor = .systemGreen;status.stringValue="✓ 当前设置已保存，修改立即生效"
  let views:[NSView]=[headline,sub,tools,scroll,detail,status];views.forEach{v in v.translatesAutoresizingMaskIntoConstraints=false;root.addSubview(v)}
  NSLayoutConstraint.activate([headline.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:24),headline.topAnchor.constraint(equalTo:root.topAnchor,constant:20),sub.leadingAnchor.constraint(equalTo:headline.leadingAnchor),sub.topAnchor.constraint(equalTo:headline.bottomAnchor,constant:6),tools.leadingAnchor.constraint(equalTo:headline.leadingAnchor),tools.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-24),tools.topAnchor.constraint(equalTo:sub.bottomAnchor,constant:19),scroll.topAnchor.constraint(equalTo:tools.bottomAnchor,constant:12),scroll.leadingAnchor.constraint(equalTo:headline.leadingAnchor),scroll.trailingAnchor.constraint(equalTo:tools.trailingAnchor),scroll.bottomAnchor.constraint(equalTo:detail.topAnchor,constant:-12),detail.leadingAnchor.constraint(equalTo:headline.leadingAnchor),detail.trailingAnchor.constraint(equalTo:tools.trailingAnchor),status.leadingAnchor.constraint(equalTo:headline.leadingAnchor),status.topAnchor.constraint(equalTo:detail.bottomAnchor,constant:10),status.bottomAnchor.constraint(equalTo:root.bottomAnchor,constant:-16)])
  filter();win.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)
 }
 func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {true}
 func filter(){let q=search.stringValue.trimmingCharacters(in:.whitespacesAndNewlines);ids=data.apps.keys.filter{ id in let r=data.apps[id]!;return q.isEmpty || r.name.localizedCaseInsensitiveContains(q) || id.localizedCaseInsensitiveContains(q)}.sorted{l,r in let x=data.apps[l]!,y=data.apps[r]!;return x.name.localizedStandardCompare(y.name) == .orderedAscending};count.stringValue="\(ids.count) 个应用";table.reloadData()}
 func controlTextDidChange(_ obj:Notification){filter()}
 @objc func refreshApps(){do{data=discovered(try loadRules());try saveRules(data);filter();status.stringValue="✓ 已刷新并保存";status.textColor = .systemGreen}catch{showError(error)}}
 func numberOfRows(in tableView:NSTableView)->Int {ids.count}
 func tableView(_ tableView:NSTableView,viewFor column:NSTableColumn?,row:Int)->NSView? { guard let col=column?.identifier.rawValue,row<ids.count,let rule=data.apps[ids[row]] else{return nil};let id=ids[row]
  let cell=NSView()
  if col=="app" {let icon=NSImageView();icon.image=rule.path.isEmpty ? NSImage(systemSymbolName:"app",accessibilityDescription:nil) : NSWorkspace.shared.icon(forFile:rule.path);icon.imageScaling = .scaleProportionallyDown;icon.translatesAutoresizingMaskIntoConstraints=false;let name=NSTextField(labelWithString:rule.name);name.font=NSFont.systemFont(ofSize:14,weight:.medium);name.lineBreakMode = .byTruncatingTail;name.translatesAutoresizingMaskIntoConstraints=false;name.toolTip=id;cell.addSubview(icon);cell.addSubview(name);NSLayoutConstraint.activate([icon.leadingAnchor.constraint(equalTo:cell.leadingAnchor,constant:8),icon.centerYAnchor.constraint(equalTo:cell.centerYAnchor),icon.widthAnchor.constraint(equalToConstant:30),icon.heightAnchor.constraint(equalToConstant:30),name.leadingAnchor.constraint(equalTo:icon.trailingAnchor,constant:12),name.trailingAnchor.constraint(lessThanOrEqualTo:cell.trailingAnchor,constant:-8),name.centerYAnchor.constraint(equalTo:cell.centerYAnchor)])}
  else {let sw=Toggle();sw.ruleID=id;sw.property=col;sw.state=rule.close ? .on:.off;sw.isEnabled = !rule.lockedClose;sw.target=self;sw.action=#selector(changed(_:));sw.translatesAutoresizingMaskIntoConstraints=false;sw.setAccessibilityLabel("\(rule.name) 关闭即退出");if !sw.isEnabled{sw.toolTip="系统组件，必须保持运行"};cell.addSubview(sw);NSLayoutConstraint.activate([sw.centerXAnchor.constraint(equalTo:cell.centerXAnchor),sw.centerYAnchor.constraint(equalTo:cell.centerYAnchor)])}
  return cell }
 @objc func changed(_ sender:Toggle){let id=sender.ruleID;guard var r=data.apps[id] else{return};let val=sender.state == .on, old=r;guard sender.property=="close", !r.lockedClose else{return};do{data=discovered(try loadRules());guard let latest=data.apps[id], !latest.lockedClose else{return};r=latest;r.close=val;data.apps[id]=r;try saveRules(data);status.stringValue="✓ \(r.name) 设置已保存，立即生效";status.textColor = .systemGreen;filter()}catch{data.apps[id]=old;sender.state=val ? .off:.on;showError(error)}}
 func showError(_ err:Error){status.stringValue="保存失败：\(err.localizedDescription)";status.textColor = .systemRed}
}
if CommandLine.arguments.contains("--self-test") {
 do {
  let base=FileManager.default.temporaryDirectory.appendingPathComponent("close-to-quit-test-\(UUID().uuidString)")
  let path=base.appendingPathComponent("rules.json")
  defer { try? FileManager.default.removeItem(at:base) }
  let first=try loadRules(path); precondition(first.apps.isEmpty)
  var fixture=Rules(apps:["example.app":Rule(name:"Example",path:"",close:false,lockedClose:false),"com.apple.finder":Rule(name:"Finder",path:"",close:true,lockedClose:false)])
  fixture=discovered(fixture);guard fixture.apps["com.apple.finder"]?.close==false,fixture.apps["com.apple.finder"]?.lockedClose==true else{throw NSError(domain:"CloseToQuit",code:1)}
  fixture.apps["example.app"]?.close=true;try saveRules(fixture,path)
  let round=try loadRules(path);guard round.apps["example.app"]?.close==true,round.apps["com.apple.finder"]?.close==false else{throw NSError(domain:"CloseToQuit",code:2)}
  let object=try JSONSerialization.jsonObject(with:Data(contentsOf:path)) as? [String:Any];guard let rows=object?["apps"] as? [String:[String:Any]],rows.values.allSatisfy({$0["fill"]==nil}) else{throw NSError(domain:"CloseToQuit",code:3)}
  print("PASS: fresh install, protected apps, independent close toggle, JSON round trip");exit(0)
 } catch {print(error);exit(1)}
}
let app=NSApplication.shared;let controller=Controller();app.delegate=controller;app.setActivationPolicy(.regular);app.run()
