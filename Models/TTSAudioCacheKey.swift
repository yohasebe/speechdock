struct TTSAudioCacheKey: Equatable {
    let text: String
    let provider: TTSProvider
    let model: String
    let voice: String
    var speed: Double
    let language: String
    let rules: [TextReplacementRule]
    let builtInSettings: [BuiltInPattern: BuiltInPatternSetting]

    /// Whether audio made for `other` can be played for this one: the speed is made up for in playback.
    func canPlay(audioFor other: TTSAudioCacheKey) -> Bool {
        var same = other
        same.speed = speed
        return same == self
    }
}
