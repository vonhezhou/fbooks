import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    SystemFileOpenBridge.shared.enqueue(connectionOptions.urlContexts.map { $0.url })
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    let files = URLContexts.filter { $0.url.isFileURL }
    SystemFileOpenBridge.shared.enqueue(files.map { $0.url })
    let other = URLContexts.subtracting(files)
    if !other.isEmpty { super.scene(scene, openURLContexts: other) }
  }
}
