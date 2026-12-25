// Core interaction prototype: apps in one long bed, a physically simulated quilt, tap = tucked in.
// usage: quilt <out-prefix>   (scripted: tucks app 2, then app 4, captures frames through the window server)
import AppKit
import MetalKit
import simd

final class Cloth {
  let cols:Int, rows:Int; var p:[SIMD3<Float>], q:[SIMD3<Float>]; let dx:Float, dy:Float; let x0:Float, foot:Float, restH:Float
  var links:[(Int32,Int32,Float,Float)]=[]
  init(x0:Float,width:Float,chin:Float,foot:Float,cols:Int){ self.x0=x0; self.foot=foot; self.cols=cols; dx=width/Float(cols-1); restH=(foot-chin)*1.02; rows=max(8,Int(restH/dx)+1); dy=restH/Float(rows-1)
    p=[]; for r in 0..<rows { for c in 0..<cols { p.append(.init(x0+Float(c)*dx, foot-restH+Float(r)*dy, 6+Float.random(in:0...2))) } }; q=p
    func id(_ c:Int,_ r:Int)->Int32{Int32(r*cols+c)}
    let dg=(dx*dx+dy*dy).squareRoot()
    for r in 0..<rows { for c in 0..<cols {
      if c+1<cols {links.append((id(c,r),id(c+1,r),dx,1))}; if r+1<rows {links.append((id(c,r),id(c,r+1),dy,1))}
      if c+1<cols && r+1<rows {links.append((id(c,r),id(c+1,r+1),dg,0.35)); links.append((id(c+1,r),id(c,r+1),dg,0.35))}
      if c+2<cols {links.append((id(c,r),id(c+2,r),2*dx,0.12))}; if r+2<rows {links.append((id(c,r),id(c,r+2),2*dy,0.16))} } } }
  func step(top:[Float], floor:(Float,Float)->Float){ let n=rows*cols, cols=cols, rows=rows, foot=foot, x0=x0, dx=dx
    p.withUnsafeMutableBufferPointer{p in q.withUnsafeMutableBufferPointer{q in links.withUnsafeBufferPointer{l in
      for i in cols..<n-cols { let v=(p[i]-q[i])*SIMD3(0.93,0.93,0.90); q[i]=p[i]; p[i]+=v+SIMD3(0,0.010,-0.055) }
      for _ in 0..<10 { for k in l { let a=Int(k.0),b=Int(k.1); let d=p[b]-p[a]; let len=simd_length(d); let e=(len-k.2)/max(len,1e-4)*0.5*k.3; let m=d*e; p[a]+=m; p[b]-=m }
        for c in 0..<cols { let x=x0+Float(c)*dx; let ty=top[c]; p[c]=SIMD3(x,ty,floor(x,ty)+7); q[c]=p[c]; let b=(rows-1)*cols+c; p[b]=SIMD3(x,foot,4); q[b]=p[b] } }
      for i in 0..<n { let f=floor(p[i].x,p[i].y)+2; if p[i].z<f { p[i].z=f; q[i].x+=(p[i].x-q[i].x)*0.5; q[i].y+=(p[i].y-q[i].y)*0.35 } }
    }}} }
}
struct U { var size:SIMD2<Float>; var time:Float; var lamp:Float; var lampPos:SIMD2<Float>; var slot:Float; var x0:Float; var n:Float; var yTop:Float; var s:Float; var stars:Float }
struct Inst { var rect:SIMD4<Float>; var a:SIMD4<Float>; var b:SIMD4<Float>; var p:SIMD4<Float>; var k:SIMD4<Float> } // k: kind, slice, rot, extra ; p: open, yawn, lookx, looky
struct Vtx { var pos:SIMD3<Float>; var n:SIMD3<Float>; var uv:SIMD2<Float> }
let msl = try! String(contentsOfFile: CommandLine.arguments[1]+"/quilt.metal", encoding:.utf8)

struct App { var name:String; var tint:SIMD3<Float>; var tint2:SIMD3<Float>; var t:Float=0, v:Float=0, target:Float=0; var open:Float=1; var yawn:Float=0; var blink:Float=0 }

final class R:NSObject,MTKViewDelegate {
  let dev=MTLCreateSystemDefaultDevice()!; let q:MTLCommandQueue; var wall,spr,clo:MTLRenderPipelineState!; var icons:MTLTexture!; var apps:[App]=[]; var cloth:Cloth!; var idx:MTLBuffer!; var nidx=0; var time:Float=0; var lamp:Float=1
  var s:Float=0, slot:Float=0, x0:Float=0, yP:Float=0, W:Float=0,H:Float=0; let vq:[MTLBuffer]; var fi=0; let sem=DispatchSemaphore(value:3)
  init(view:MTKView, paths:[String]){ q=dev.makeCommandQueue()!; vq=(0..<3).map{_ in MTLCreateSystemDefaultDevice()!.makeBuffer(length:4_000_000)!}; super.init()
    let lib=try! dev.makeLibrary(source:msl,options:nil)
    func pipe(_ v:String,_ f:String)->MTLRenderPipelineState{ let d=MTLRenderPipelineDescriptor(); d.vertexFunction=lib.makeFunction(name:v); d.fragmentFunction=lib.makeFunction(name:f); d.rasterSampleCount=4; let c=d.colorAttachments[0]!; c.pixelFormat = .bgra8Unorm_srgb; c.isBlendingEnabled=true; c.sourceRGBBlendFactor = .one; c.destinationRGBBlendFactor = .oneMinusSourceAlpha; c.sourceAlphaBlendFactor = .one; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha; return try! dev.makeRenderPipelineState(descriptor:d) }
    wall=pipe("wallV","wallF"); spr=pipe("sprV","sprF"); clo=pipe("cloV","cloF")
    let td=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm_srgb,width:512,height:512,mipmapped:true); td.textureType = .type2DArray; td.arrayLength=paths.count; td.usage=[.shaderRead]; icons=dev.makeTexture(descriptor:td)
    for (i,p) in paths.enumerated(){ let im=NSWorkspace.shared.icon(forFile:p); var px=[UInt8](repeating:0,count:512*512*4); let c=CGContext(data:&px,width:512,height:512,bitsPerComponent:8,bytesPerRow:2048,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
      NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current=NSGraphicsContext(cgContext:c,flipped:false); im.draw(in:.init(x:0,y:0,width:512,height:512)); NSGraphicsContext.restoreGraphicsState()
      icons.replace(region:MTLRegionMake2D(0,0,512,512),mipmapLevel:0,slice:i,withBytes:px,bytesPerRow:2048,bytesPerImage:2048*512)
      var bins=[Int:(Float,SIMD3<Float>)](); for k in stride(from:0,to:px.count,by:4*37) where px[k+3]>200 { let r=Float(px[k])/255,g=Float(px[k+1])/255,b=Float(px[k+2])/255; let mx=max(r,g,b),mn=min(r,g,b); let w=(mx-mn)*(mx-mn)+0.004; let key=Int(r*5)*36+Int(g*5)*6+Int(b*5); let o=bins[key] ?? (0,.zero); bins[key]=(o.0+w,o.1+SIMD3(r,g,b)*w) }
      let top=bins.values.sorted{$0.0>$1.0}.prefix(2).map{$0.1/$0.0}; apps.append(App(name:p,tint:top[0],tint2:top.count>1 ? top[1]:top[0])) }
    let cb=q.makeCommandBuffer()!; let bl=cb.makeBlitCommandEncoder()!; bl.generateMipmaps(for:icons); bl.endEncoding(); cb.commit()
  }
  func layout(_ w:Float,_ h:Float){ W=w;H=h; let n=Float(apps.count); s=min(w*0.80/(n*1.22),150); slot=s*1.22; x0=(w-n*slot)/2; yP=h*0.50
    cloth=Cloth(x0:x0-0.16*s,width:n*slot+0.32*s,chin:yP+0.27*s,foot:yP+2.35*s,cols:Int(n)*9+3)
    var ix:[UInt32]=[]; for r in 0..<cloth.rows-1{for c in 0..<cloth.cols-1{ let a=UInt32(r*cloth.cols+c),b=a+1,d=a+UInt32(cloth.cols),e=d+1; ix += [a,b,d,b,e,d] }}; nidx=ix.count; idx=dev.makeBuffer(bytes:ix,length:ix.count*4) }
  func mtkView(_ v:MTKView,drawableSizeWillChange s:CGSize){}
  func draw(in v:MTKView){ let w=Float(v.bounds.width),h=Float(v.bounds.height); if W != w || H != h {layout(w,h)}
    guard let rp=v.currentRenderPassDescriptor, let dr=v.currentDrawable else{return}; sem.wait(); let dt:Float=1/60; time+=dt
    for i in apps.indices { let k:Float=apps[i].target>0.5 ? 90:120; apps[i].v+=((apps[i].target-apps[i].t)*k-apps[i].v*13)*dt; apps[i].t+=apps[i].v*dt
      if apps[i].target>0.5 { apps[i].yawn=max(0,apps[i].yawn-dt*1.1); let o:Float=apps[i].yawn>0.35 ? 0.55:0; apps[i].open+=(o-apps[i].open)*0.09 } else {apps[i].open+=(1-apps[i].open)*0.15}
      apps[i].blink=max(0,apps[i].blink-dt*7); if Float.random(in:0...1)<0.004 {apps[i].blink=1} }
    let awake=apps.reduce(0){$0+(1-$1.target)}/Float(apps.count); lamp+=((0.18+0.82*awake)-lamp)*0.03
    let s=s,slot=slot,x0=x0,yP=yP,time=time,n=apps.count, asl=apps.map{$0.t}
    let floor:(Float,Float)->Float={x,y in let f=(x-x0)/slot; let i=min(n-1,max(0,Int(f.rounded(.down)))); let u=(f-Float(i)-0.5)/0.44; let a=max(0,1-u*u); let vy=(y-yP)/s; let len=simd_smoothstep(0.1,0.5,vy)*(1-simd_smoothstep(1.55,2.3,vy)*0.75); let br=1+0.10*sin(time*1.5+Float(i)*1.7)*asl[i]; return a.squareRoot()*a*0.30*s*len*br }
    let top:[Float]=(0..<cloth.cols).map{c in let f=(cloth.x0+Float(c)*cloth.dx-x0)/slot-0.5; let i=Int(f.rounded(.down)); let u=simd_smoothstep(0.18,0.82,f-Float(i)); let a=apps[min(n-1,max(0,i))].t,b=apps[min(n-1,max(0,i+1))].t; let t=a+(b-a)*u; let edge=abs(f-f.rounded()); return yP+s*(1.05+(0.27-1.05)*t)+edge*s*0.05 }
    for _ in 0..<2 { cloth.step(top:top,floor:floor) }
    // vertices
    let C=cloth.cols,Rr=cloth.rows; let vb=vq[fi%3]; let vp=vb.contents().bindMemory(to:Vtx.self,capacity:C*Rr)
    for r in 0..<Rr {for c in 0..<C { let i=r*C+c; let l=cloth.p[c>0 ? i-1:i],rr=cloth.p[c<C-1 ? i+1:i],u=cloth.p[r>0 ? i-C:i],d=cloth.p[r<Rr-1 ? i+C:i]; var nn=simd_cross(rr-l,d-u); if nn.z<0{nn = -nn}; vp[i]=Vtx(pos:cloth.p[i],n:simd_normalize(nn),uv:.init((Float(c)*cloth.dx-0.16*s)/slot,Float(r)*cloth.dy/slot)) } }
    var u=U(size:.init(w,h),time:time,lamp:lamp,lampPos:.init(w*0.085,h*0.40),slot:slot,x0:x0,n:Float(n),yTop:yP,s:s,stars:Float(n)*(1-awake))
    var ins:[Inst]=[]
    let bw=Float(n)*slot+0.75*s
    ins.append(Inst(rect:.init(w/2,yP+0.55*s,bw,3.2*s),a:.init(0.62,0.33,0.20,1),b:.zero,p:.zero,k:.init(1,0,0,0)))      // headboard
    ins.append(Inst(rect:.init(w/2,yP+1.25*s,bw-0.34*s,2.4*s),a:.init(0.93,0.90,0.86,1),b:.zero,p:.zero,k:.init(2,0,0,0))) // sheet
    for i in 0..<n { let cx=x0+(Float(i)+0.5)*slot; ins.append(Inst(rect:.init(cx,yP+0.02*s,1.30*s,1.06*s),a:.init(0.96,0.94,0.90,1),b:SIMD4(apps[i].tint,1),p:.init(apps[i].t,0,0,0),k:.init(3,Float(i),0,0))) }
    for i in 0..<n { let a=apps[i]; let cx=x0+(Float(i)+0.5)*slot; let bob=(1-a.t)*abs(sin(time*2.6+Float(i)*1.3))*0.05*s; let hy=yP-(1-a.t)*0.30*s-bob+a.t*0.02*s; let rot=(1-a.t)*sin(time*1.3+Float(i)*2.1)*0.05+a.t*(i%2==0 ? 0.07 : -0.06)
      ins.append(Inst(rect:.init(cx,hy+0.80*s,1.0*s,1.05*s),a:SIMD4(a.tint,1),b:SIMD4(a.tint2,1),p:.init(a.t,sin(time*2.6+Float(i)),0,0),k:.init(4,Float(i),rot*0.3,0)))
      let look=SIMD2<Float>(sin(time*0.5+Float(i)),0.25*cos(time*0.4+Float(i)))
      ins.append(Inst(rect:.init(cx,hy,2.0*s,2.0*s),a:SIMD4(a.tint,1),b:SIMD4(a.tint2,1),p:.init(a.open*(1-sin(min(1,a.blink)*Float.pi)),a.yawn,look.x,look.y),k:.init(5,Float(i),rot,a.t))) }
    let foot=Inst(rect:.init(w/2,yP+2.42*s,bw+0.1*s,0.62*s),a:.init(0.62,0.33,0.20,1),b:.zero,p:.zero,k:.init(6,0,0,0))
    let cb=q.makeCommandBuffer()!; let e=cb.makeRenderCommandEncoder(descriptor:rp)!
    e.setVertexBytes(&u,length:MemoryLayout<U>.stride,index:0); e.setFragmentBytes(&u,length:MemoryLayout<U>.stride,index:0)
    e.setRenderPipelineState(wall); e.drawPrimitives(type:.triangleStrip,vertexStart:0,vertexCount:4)
    e.setRenderPipelineState(spr); e.setFragmentTexture(icons,index:0); let ib=dev.makeBuffer(bytes:ins,length:ins.count*MemoryLayout<Inst>.stride)!; e.setVertexBuffer(ib,offset:0,index:1); e.drawPrimitives(type:.triangleStrip,vertexStart:0,vertexCount:4,instanceCount:ins.count)
    var pal=apps.flatMap{[SIMD4($0.tint,$0.t),SIMD4($0.tint2,0)]}; e.setRenderPipelineState(clo); e.setVertexBuffer(vb,offset:0,index:1); e.setFragmentBytes(&pal,length:pal.count*16,index:1); e.drawIndexedPrimitives(type:.triangle,indexCount:nidx,indexType:.uint32,indexBuffer:idx,indexBufferOffset:0)
    var f=foot; e.setRenderPipelineState(spr); e.setVertexBytes(&f,length:MemoryLayout<Inst>.stride,index:1); e.drawPrimitives(type:.triangleStrip,vertexStart:0,vertexCount:4,instanceCount:1)
    e.endEncoding(); cb.present(dr); cb.addCompletedHandler{_ in self.sem.signal()}; cb.commit(); fi+=1 }
  func toggle(_ i:Int){ apps[i].target=1-apps[i].target; if apps[i].target==1 {apps[i].yawn=1} }
}
final class MV:MTKView { var r:R!; override var acceptsFirstResponder:Bool{true}; override func mouseDown(with e:NSEvent){ let x=Float(convert(e.locationInWindow,from:nil).x); let i=Int(((x-r.x0)/r.slot).rounded(.down)); if i>=0&&i<r.apps.count{r.toggle(i)} }; override func keyDown(with e:NSEvent){ if let i=r.apps.firstIndex(where:{$0.target==0}){r.toggle(i)} } }
let app=NSApplication.shared; app.setActivationPolicy(.accessory)
let w=NSWindow(contentRect:.init(x:200,y:150,width:1180,height:760),styleMask:[.titled,.fullSizeContentView],backing:.buffered,defer:false); w.titlebarAppearsTransparent=true
let paths=["/System/Library/CoreServices/Finder.app","/Applications/Safari.app","/System/Applications/Mail.app","/System/Applications/Music.app","/Applications/Xcode.app","/System/Applications/Utilities/Terminal.app","/Applications/Spotify.app"].filter{FileManager.default.fileExists(atPath:$0)}
let mv=MV(frame:w.contentView!.bounds,device:MTLCreateSystemDefaultDevice()); mv.colorPixelFormat = .bgra8Unorm_srgb; mv.sampleCount=4; let r=R(view:mv,paths:paths); mv.r=r; mv.delegate=r; w.contentView=mv; w.orderFront(nil); print(w.windowNumber); fflush(stdout)
if CommandLine.arguments.count>2 { DispatchQueue.main.asyncAfter(deadline:.now()+2.2){r.toggle(1)}; DispatchQueue.main.asyncAfter(deadline:.now()+2.6){r.toggle(3)}; DispatchQueue.main.asyncAfter(deadline:.now()+2.9){r.toggle(4)}; DispatchQueue.main.asyncAfter(deadline:.now()+8){exit(0)} }
app.run()
