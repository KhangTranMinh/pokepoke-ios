import PokePokeCollection
import UIKit

/// Phần `CollectionPageViewController` cần ở màn giữ engine; test thay bằng bản giả, không bật engine.
protocol CollectionEngineController: UIViewController {
    func update(config: CollectionConfig)
    func close()
}

extension CollectionViewController: CollectionEngineController {}
