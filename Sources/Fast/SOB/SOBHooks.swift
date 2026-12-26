/// SOB's entry points into Yab. Each hook in a Yab file is one line, marked
/// with the SOB hook comment, that calls a static function here; SOB.md
/// lists them all and scripts/sob/hooks.sh checks the list.
enum SOBHooks {
    static let name = "SOB"
}
