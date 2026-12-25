// Core interaction: press a hand on the trackpad, a true-size print fades in like a stamp. Real NSTouch path + a synthetic hand for unattended runs.
import AppKit
final class V: NSView {
  struct C { var p: CGPoint; var r: CGFloat }
  var prints:[(String,NSColor,[C])]=[]
  let mm: CGFloat = 72/25.4 * (NSScreen.main.map{ s in let d=s.deviceDescription[.init("NSScreenNumber")] as! CGDirectDisplayID; return s.frame.width/(CGDisplayScreenSize(d).width) * 25.4/72 } ?? 1)
  override var acceptsFirstResponder: Bool {true}
  func synth(_ k: CGFloat)->[C]{ [(-32,8,6.5),(-15,34,6),(0,39,6.2),(14,35,5.8),(27,22,5)].map{C(p:.init(x:$0.0*k,y:$0.1*k),r:$0.2*k)} + [(-14,-8,12),(10,-10,13),(0,-20,14)].map{C(p:.init(x:$0.0*k,y:$0.1*k),r:$0.2*k)} }
  override func touchesMoved(with e: NSEvent){ let t=e.touches(matching:.touching,in:self); guard t.count>=4 else{return}
    prints=[("today",.systemOrange,t.map{ C(p:.init(x:($0.normalizedPosition.x-0.5)*$0.deviceSize.width/72*25.4,y:($0.normalizedPosition.y-0.5)*$0.deviceSize.height/72*25.4),r:6) })]; needsDisplay=true }
  override func draw(_ r: NSRect){ NSColor(white:0.97,alpha:1).setFill(); r.fill()
    for (i,(n,c,h)) in prints.enumerated(){ let cx=bounds.width*(CGFloat(i)+0.5)/CGFloat(prints.count)
      c.withAlphaComponent(0.75).setFill()
      for k in h { NSBezierPath(ovalIn:.init(x:cx+(k.p.x-k.r)*mm,y:bounds.midY+(k.p.y-k.r*1.15)*mm,width:2*k.r*mm,height:2.3*k.r*mm)).fill() }
      (n as NSString).draw(at:.init(x:cx-30,y:40),withAttributes:[.font:NSFont.systemFont(ofSize:17,weight:.medium)]) } } }
let a=NSApplication.shared; a.setActivationPolicy(.accessory)
let w=NSWindow(contentRect:.init(x:200,y:200,width:900,height:460),styleMask:[.titled],backing:.buffered,defer:false)
let v=V(); v.allowedTouchTypes=[.indirect]; v.prints=[("9 months",.systemRed,v.synth(0.62)),("14 months",.systemTeal,v.synth(0.74)),("2 years",.systemIndigo,v.synth(0.88))]
w.contentView=v; w.orderFront(nil); print(w.windowNumber); fflush(stdout)
DispatchQueue.main.asyncAfter(deadline:.now()+6){exit(0)}; a.run()
