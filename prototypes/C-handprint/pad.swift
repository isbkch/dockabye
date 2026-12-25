// Riskiest part: does the trackpad report contact position + size in real millimetres, and what can be tested with no hand?
import Foundation
let h=dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport",RTLD_NOW)
print("framework",h != nil)
typealias L=@convention(c)()->Unmanaged<CFArray>?
let list=unsafeBitCast(dlsym(h,"MTDeviceCreateList"),to:L.self)()!.takeRetainedValue() as [AnyObject]
typealias D=@convention(c)(AnyObject,UnsafeMutablePointer<Int32>,UnsafeMutablePointer<Int32>)->Int32
let dim=unsafeBitCast(dlsym(h,"MTDeviceGetSensorSurfaceDimensions"),to:D.self)
for d in list { var w=Int32(0),hh=Int32(0); _=dim(d,&w,&hh); print("surface mm",Double(w)/100,Double(hh)/100) }
