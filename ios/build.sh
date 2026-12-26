set -eu
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
app=Payload/PocketLens.app
ext=$app/PlugIns/Share.appex
mkdir -p "$ext"
cat >App.swift <<'EOF'
import UIKit
import WebKit
import ReplayKit
import AVFoundation
@main
class App: UIResponder, UIApplicationDelegate, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
 var window:UIWindow?
 let root = UIViewController()
 var web:WKWebView!
 var host = ""
 var timer:Timer?
 let picker = RPSystemBroadcastPickerView()
 let dir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:"group.com.timeturner.pocketlens")
 func application(_ application:UIApplication,didFinishLaunchingWithOptions launchOptions:[UIApplication.LaunchOptionsKey:Any]? = nil)->Bool {
  window = UIWindow(frame: UIScreen.main.bounds)
  window?.rootViewController = root
  root.view.backgroundColor = .systemBackground
  let cfg = WKWebViewConfiguration()
  cfg.allowsInlineMediaPlayback = true
  cfg.allowsPictureInPictureMediaPlayback = true
  cfg.mediaTypesRequiringUserActionForPlayback = []
  cfg.userContentController.add(self,name:"broadcast")
  web = WKWebView(frame:.zero,configuration:cfg)
  web.navigationDelegate = self
  web.uiDelegate = self
  root.view.addSubview(web)
  web.translatesAutoresizingMaskIntoConstraints = false
  let g = root.view.safeAreaLayoutGuide
  NSLayoutConstraint.activate([web.topAnchor.constraint(equalTo:g.topAnchor),web.bottomAnchor.constraint(equalTo:g.bottomAnchor),web.leadingAnchor.constraint(equalTo:g.leadingAnchor),web.trailingAnchor.constraint(equalTo:g.trailingAnchor)])
  window?.makeKeyAndVisible()
  try? AVAudioSession.sharedInstance().setCategory(.playAndRecord,mode:.videoChat,options:[.allowBluetooth,.defaultToSpeaker])
  DispatchQueue.main.async {self.start()}
  return true
 }
 func start(){
  let a = UIAlertController(title:"Pocket Lens",message:"Only enter your own trusted Cloudflare address. This site runs the phone and handles your calls.",preferredStyle:.alert)
  a.addTextField { f in f.placeholder = "https://your-app.example.workers.dev"; f.text = UserDefaults.standard.string(forKey:"url"); f.keyboardType = .URL; f.autocapitalizationType = .none }
  a.addAction(UIAlertAction(title:"Connect",style:.default){_ in
   guard let url = URL(string:a.textFields![0].text ?? ""),url.scheme == "https",let h = url.host,h.hasSuffix(".workers.dev"),url.user == nil,url.password == nil,url.port == nil,let base = URL(string:"https://"+h+"/") else {self.start();return}
   self.host = h
   UserDefaults.standard.set(base.absoluteString,forKey:"url")
   self.web.load(URLRequest(url:base))
  })
  root.present(a,animated:true)
 }
 func webView(_ w:WKWebView,decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping(WKNavigationActionPolicy)->Void){
  let u = action.request.url
  decisionHandler(u?.host == host && u?.scheme == "https" && u?.port == nil ? .allow : .cancel)
 }
 func webView(_ w:WKWebView,didFailProvisionalNavigation navigation:WKNavigation!,withError error:Error){start()}
 func webView(_ w:WKWebView,runJavaScriptConfirmPanelWithMessage message:String,initiatedByFrame frame:WKFrameInfo,completionHandler:@escaping(Bool)->Void){
  let a = UIAlertController(title:"Pocket Lens",message:message,preferredStyle:.alert)
  a.addAction(UIAlertAction(title:"Cancel",style:.cancel){_ in completionHandler(false)})
  a.addAction(UIAlertAction(title:"OK",style:.default){_ in completionHandler(true)})
  root.present(a,animated:true)
 }
 func userContentController(_ c:WKUserContentController,didReceive m:WKScriptMessage){
  guard m.frameInfo.isMainFrame,m.frameInfo.securityOrigin.host == host,let dir = dir else {web.evaluateJavaScript("window.plUnavailable?.()");return}
  timer?.invalidate()
  let flag = dir.appendingPathComponent("active")
  let file = dir.appendingPathComponent("frame")
  try? FileManager.default.removeItem(at:flag)
  try? FileManager.default.removeItem(at:file)
  guard m.body as? String == "start" else {return}
  picker.preferredExtension = "com.timeturner.pocketlens.share"
  picker.showsMicrophoneButton = false
  (picker.subviews.first{$0 is UIButton} as? UIButton)?.sendActions(for:.touchUpInside)
  timer = Timer.scheduledTimer(withTimeInterval:0.15,repeats:true){_ in
   try? Data(String(Date().timeIntervalSince1970).utf8).write(to:flag,options:.atomic)
   if let data = try? Data(contentsOf:file){
    try? FileManager.default.removeItem(at:file)
    self.web.evaluateJavaScript("window.plFrame?.('"+data.base64EncodedString()+"')")
   }
  }
 }
}
EOF
cat >Share.swift <<'EOF'
import ReplayKit
import CoreImage
@objc(SampleHandler)
class SampleHandler:RPBroadcastSampleHandler {
 let ctx = CIContext()
 var last:TimeInterval = 0
 let dir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:"group.com.timeturner.pocketlens")
 override func processSampleBuffer(_ sampleBuffer:CMSampleBuffer,with sampleBufferType:RPSampleBufferType){
  let now = Date().timeIntervalSince1970
  guard sampleBufferType == .video, now-last > 0.15,let dir = dir,let p = CMSampleBufferGetImageBuffer(sampleBuffer) else {return}
  last = now
  guard let s = try? String(contentsOf:dir.appendingPathComponent("active"),encoding:.utf8),let t = Double(s),abs(now-t)<2 else {return}
  let image = CIImage(cvPixelBuffer:p)
  let f = min(1,720/max(image.extent.width,image.extent.height))
  let small = image.transformed(by:CGAffineTransform(scaleX:f,y:f))
  try? ctx.jpegRepresentation(of:small,colorSpace:CGColorSpaceCreateDeviceRGB(),options:[:])?.write(to:dir.appendingPathComponent("frame"),options:.atomic)
 }
 override func broadcastFinished(){if let dir = dir {try? FileManager.default.removeItem(at:dir.appendingPathComponent("frame"))}}
}
EOF
compile(){ xcrun --sdk iphoneos swiftc -swift-version 5 -parse-as-library -O -target arm64-apple-ios16.0 -sdk "$(xcrun --sdk iphoneos --show-sdk-path)" "$@"; }
compile App.swift -o "$app/PocketLens"
compile Share.swift -application-extension -Xlinker -e -Xlinker _NSExtensionMain -o "$ext/Share"
python3 - <<'PY'
import plistlib
common=dict(CFBundleDevelopmentRegion='en',CFBundleInfoDictionaryVersion='6.0',CFBundleVersion='1',CFBundleShortVersionString='0.1',MinimumOSVersion='16.0',UIDeviceFamily=[1],CFBundleSupportedPlatforms=['iPhoneOS'])
for name,path,extra in [
 ('PocketLens','',dict(CFBundlePackageType='APPL',CFBundleIdentifier='com.timeturner.pocketlens',CFBundleDisplayName='Pocket Lens',CFBundleIconFiles=['Icon.png','Icon@2x.png','Icon@3x.png'],UILaunchScreen={},UIBackgroundModes=['audio'],NSMicrophoneUsageDescription='Talk to friends in calls.',NSCameraUsageDescription='Show your camera during video calls.')),
 ('Share','PlugIns/Share.appex/',dict(CFBundlePackageType='XPC!',CFBundleIdentifier='com.timeturner.pocketlens.share',CFBundleDisplayName='Lens Share',NSExtension=dict(NSExtensionPointIdentifier='com.apple.broadcast-services-upload',NSExtensionPrincipalClass='SampleHandler',RPBroadcastProcessMode='RPBroadcastProcessModeSampleBuffer')))]:
 with open('Payload/PocketLens.app/'+path+'Info.plist','wb') as f:plistlib.dump(dict(common,CFBundleName=name,CFBundleExecutable=name,**extra),f)
PY
for f in "$app/PocketLens" "$ext/Share"; do codesign --remove-signature "$f" || true; file "$f";done
echo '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' | base64 -D >"$app/Icon@3x.png"
sips -Z 120 "$app/Icon@3x.png" --out "$app/Icon@2x.png"
sips -Z 60 "$app/Icon@3x.png" --out "$app/Icon.png"
zip -qr "$OLDPWD/Pocket-Lens-Mobile-0.1.ipa" Payload
