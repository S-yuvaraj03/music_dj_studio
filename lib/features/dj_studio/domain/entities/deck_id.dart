/// The two decks of the DJ workspace.
///
/// [DeckId.index] (0 for [a], 1 for [b]) is what the native engine
/// addresses a deck by - the enum exists so no other code passes a bare,
/// meaningless `0` or `1` around.
enum DeckId { a, b }
