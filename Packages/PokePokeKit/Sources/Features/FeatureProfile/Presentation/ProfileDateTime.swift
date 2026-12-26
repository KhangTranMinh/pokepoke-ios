import Foundation
import Localization

/// Ngày giờ theo ngôn ngữ app.
func profileDateTime(_ date: Date) -> String {
    date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(Locale(identifier: L10n.language)))
}
