/// What the Cast to TV feature is doing.
enum CastState: Equatable, Sendable {
    case idle
    case connecting(device: String)
    case casting(device: String)
    case failed(String)
}
