// Riskiest part 1: what can we truthfully know about each running app with zero permissions,
// and can we hide / quit / relaunch without a prompt? Only touches Chess and Calculator, launched here.
import AppKit
import Darwin
func kids(_ p: pid_t)->[pid_t]{ var b=[pid_t](repeating:0,count:4096); let n=proc_listchildpids(p,&b,Int32(b.count*4)); return Array(b.prefix(max(0,Int(n)))) }
func usage(_ p: pid_t)->(mem:UInt64,cpu:Double){ var r=rusage_info_v4(); let k=withUnsafeMutablePointer(to:&r){$0.withMemoryRebound(to:rusage_info_t?.self,capacity:1){proc_pid_rusage(p,RUSAGE_INFO_V4,$0)}}
 var tb=mach_timebase_info(); mach_timebase_info(&tb)
 return k==0 ? (r.ri_phys_footprint, Double(r.ri_user_time+r.ri_system_time)*Double(tb.numer)/Double(tb.denom)/1e9):(0,0) }
let t0=Date()
let wins=(CGWindowListCopyWindowInfo([.excludeDesktopElements],kCGNullWindowID) as? [[String:Any]] ?? [])
let regs=NSWorkspace.shared.runningApplications.filter{$0.activationPolicy == .regular}
print("regular apps:",regs.count)
for a in regs.prefix(4){ var m=UInt64(0),c=0.0; for p in [a.processIdentifier]+kids(a.processIdentifier){let u=usage(p);m+=u.mem;c+=u.cpu}
 let w=wins.filter{($0[kCGWindowOwnerPID as String] as? pid_t)==a.processIdentifier && ($0[kCGWindowLayer as String] as? Int)==0 && (($0[kCGWindowBounds as String] as? [String:Double])?["Height"] ?? 0)>100}.count
 print(a.bundleIdentifier ?? "?", "launch",a.launchDate.map{Int(-$0.timeIntervalSinceNow/60)} as Any,"min  mem",m/1_000_000,"MB cpu",Int(c),"s windows",w, Bundle(url:a.bundleURL!)?.infoDictionary?["LSApplicationCategoryType"] ?? "-") }
print("facts took",-t0.timeIntervalSinceNow)
let id="com.apple.Chess"
guard regs.first(where:{$0.bundleIdentifier==id})==nil else { print("chess already open; skip"); exit(0)}
let cfg=NSWorkspace.OpenConfiguration(); cfg.activates=false
let url=NSWorkspace.shared.urlForApplication(withBundleIdentifier:id)!
Task{ @MainActor in
 let a=try await NSWorkspace.shared.openApplication(at:url,configuration:cfg); try await Task.sleep(for:.seconds(2))
 print("hide ->",a.hide()); try await Task.sleep(for:.seconds(0.6)); print("isHidden",a.isHidden)
 print("unhide ->",a.unhide()); try await Task.sleep(for:.seconds(0.6)); print("isHidden",a.isHidden)
 print("terminate ->",a.terminate()); try await Task.sleep(for:.seconds(1.5)); print("terminated",a.isTerminated); exit(0)}
RunLoop.main.run()
