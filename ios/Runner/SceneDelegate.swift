import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  private let privacyTag = 984_221

  override func sceneWillResignActive(_ scene: UIScene) {
    super.sceneWillResignActive(scene)
    guard let window, window.viewWithTag(privacyTag) == nil else { return }
    let cover = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
    cover.frame = window.bounds
    cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    cover.tag = privacyTag
    window.addSubview(cover)
  }

  override func sceneDidBecomeActive(_ scene: UIScene) {
    super.sceneDidBecomeActive(scene)
    window?.viewWithTag(privacyTag)?.removeFromSuperview()
  }

}
