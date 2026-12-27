import Localization

/// "Cần gói tháng" / "Cần gói năm"; gói lạ → "Cần gói subscription".
func requiredPlanText(_ plan: String) -> String {
    switch plan {
    case "monthly": L10n.string("appearance_requires_monthly")
    case "yearly": L10n.string("appearance_requires_yearly")
    default: L10n.string("appearance_requires_plan")
    }
}
