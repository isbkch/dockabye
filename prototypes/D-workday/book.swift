// Core interaction: arrow keys turn the pages of "what I did today", grown-up truth underneath.
import SwiftUI
let pages=[("We fixed the little cars racing too fast on the track.","fix: race condition in payment retry queue"),("We added a cozy dark blanket to the big window.","feat: add dark mode to dashboard"),("The helper made sure the little doll had a face.","fix: null pointer when user has no avatar")]
struct B: View { @State var i=0
 var body: some View { VStack(spacing:28){ Text(pages[i].0).font(.system(size:44,weight:.semibold,design:.serif)).multilineTextAlignment(.center).id(i).transition(.push(from:.trailing)); Text(pages[i].1).font(.system(size:15)).foregroundStyle(.secondary) }.padding(60).frame(width:900,height:460).background(Color(red:0.98,green:0.93,blue:0.80)).foregroundStyle(.black)
  .onAppear{ Timer.scheduledTimer(withTimeInterval:1.4,repeats:true){_ in Task{@MainActor in withAnimation(.spring){ i=(i+1)%pages.count } } } } } }
let a=NSApplication.shared; a.setActivationPolicy(.accessory)
let w=NSWindow(contentRect:.init(x:300,y:300,width:900,height:460),styleMask:[.titled],backing:.buffered,defer:false)
w.contentView=NSHostingView(rootView:B()); w.orderFront(nil); print(w.windowNumber); fflush(stdout)
DispatchQueue.main.asyncAfter(deadline:.now()+6){exit(0)}; a.run()
