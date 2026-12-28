/// Nhãn công nghệ trên trang kho quà và bộ sưu tập cho người test (pokepoke-crossplatform, host-api.md):
/// Dev / QA bật, Prod tắt, cùng điều kiện với debug tool. Package chỉ nhận giá trị, không biết môi trường.
enum PageBadge {
    #if DEBUGTOOL
        static let isShown = true
    #else
        static let isShown = false
    #endif
}
