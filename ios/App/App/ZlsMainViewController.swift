// 在溧水 iOS 主视图控制器：注册本地原生插件（系统 Speech 字幕桥）。
// Main.storyboard 的 customClass 指向本类、customModule=App。
// 插件默认不启动：JS 桥开关关闭时不会调用 start，不抢麦、不弹权限。
import Capacitor
import UIKit

class ZlsMainViewController: CAPBridgeViewController {
    override func capacitorDidLoad() {
        bridge?.registerPluginInstance(ZlsSpeechCaptionsPlugin())
    }
}
