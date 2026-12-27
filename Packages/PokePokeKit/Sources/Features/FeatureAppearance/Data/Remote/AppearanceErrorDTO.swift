struct AppearanceErrorDTO: Decodable {
    struct Inner: Decodable {
        let code: String?
        let requiredPlan: String?
    }
    let error: Inner
}
