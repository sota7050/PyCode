import CoreMotion
import UIKit

// 画面の向きを一時的に固定するための部分
final class AppDelegate: NSObject, UIApplicationDelegate {
    static var lockedOrientations: UIInterfaceOrientationMask?

    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        if let locked = AppDelegate.lockedOrientations { return locked }
        return UIDevice.current.userInterfaceIdiom == .pad ? .all : .allButUpsideDown
    }
}

// 傾きやゆれを調べる。Pythonの motion モジュールから使う
@MainActor
final class Motion {
    private let manager = CMMotionManager()

    var supported: Bool { manager.isDeviceMotionAvailable }

    func start(lockRotation: Bool, keepAwake: Bool) {
        guard supported else { return }
        if !manager.isDeviceMotionActive {
            manager.deviceMotionUpdateInterval = 1.0 / 60.0
            manager.startDeviceMotionUpdates()
        }
        // 傾けて遊ぶ間は、画面が暗くならないようにする(設定で変えられる)
        UIApplication.shared.isIdleTimerDisabled = keepAwake
        if lockRotation { lockCurrentOrientation() } else { unlockOrientation() }
    }

    func stop() {
        if manager.isDeviceMotionActive { manager.stopDeviceMotionUpdates() }
        UIApplication.shared.isIdleTimerDisabled = false
        unlockOrientation()
    }

    // [重力x,y,z, ゆれx,y,z, 回転x,y,z]。向きは画面に合わせる(xは右、yは下、zは画面の奥)
    func values() -> [Double]? {
        guard let data = manager.deviceMotion else { return nil }
        let orientation = scene?.interfaceOrientation ?? .portrait
        func onScreen(_ x: Double, _ y: Double, _ z: Double) -> [Double] {
            switch orientation {
            case .portraitUpsideDown: return [-x, y, -z]
            case .landscapeRight: return [-y, -x, -z]
            case .landscapeLeft: return [y, x, -z]
            default: return [x, -y, -z]
            }
        }
        let g = data.gravity
        let a = data.userAcceleration
        let r = data.rotationRate
        let toDegrees = 180.0 / Double.pi
        return onScreen(g.x, g.y, g.z) + onScreen(a.x, a.y, a.z)
            + [r.x * toDegrees, r.y * toDegrees, r.z * toDegrees]
    }

    private var scene: UIWindowScene? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
    }

    private func lockCurrentOrientation() {
        guard AppDelegate.lockedOrientations == nil, let scene else { return }
        let mask: UIInterfaceOrientationMask
        switch scene.interfaceOrientation {
        case .portraitUpsideDown: mask = .portraitUpsideDown
        case .landscapeLeft: mask = .landscapeLeft
        case .landscapeRight: mask = .landscapeRight
        default: mask = .portrait
        }
        AppDelegate.lockedOrientations = mask
        apply(mask, to: scene)
    }

    private func unlockOrientation() {
        guard AppDelegate.lockedOrientations != nil else { return }
        AppDelegate.lockedOrientations = nil
        if let scene {
            apply(UIDevice.current.userInterfaceIdiom == .pad ? .all : .allButUpsideDown, to: scene)
        }
    }

    private func apply(_ mask: UIInterfaceOrientationMask, to scene: UIWindowScene) {
        for window in scene.windows {
            window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
        }
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
    }
}
