import AppearanceDomain

/// Body của PUT: field nào cũng phải có mặt, mặc định là `null` (api.md §20.2). `Encodable` tự sinh bỏ field nil.
struct AppearanceRequestDTO: Encodable {
    let selection: AppearanceSelection

    private enum CodingKeys: CodingKey { case avatarPokemonId, frameId, themeId, iconId }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(selection.avatarPokemonId, forKey: .avatarPokemonId)
        try container.encode(selection.frameId, forKey: .frameId)
        try container.encode(selection.themeId, forKey: .themeId)
        try container.encode(selection.iconId, forKey: .iconId)
    }
}
