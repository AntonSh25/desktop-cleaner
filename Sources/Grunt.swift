import AppKit

enum Grunt {
    static func make(effort: Bool) -> NSSound? {
        let sampleRate = 22_050
        let count = Int(Double(sampleRate) * (effort ? 0.38 : 0.54))
        let frames = UInt32(count * 2)
        var wave = Data()

        func append<T: FixedWidthInteger>(_ value: T) {
            var littleEndian = value.littleEndian
            withUnsafeBytes(of: &littleEndian) { wave.append(contentsOf: $0) }
        }

        wave.append(contentsOf: "RIFF".utf8)
        append(UInt32(36) + frames)
        wave.append(contentsOf: "WAVEfmt ".utf8)
        append(UInt32(16))
        append(UInt16(1))
        append(UInt16(1))
        append(UInt32(sampleRate))
        append(UInt32(sampleRate * 2))
        append(UInt16(2))
        append(UInt16(16))
        wave.append(contentsOf: "data".utf8)
        append(frames)

        var noiseState: UInt32 = 719
        var breath = 0.0
        var phase = 0.0
        for frame in 0..<count {
            let progress = Double(frame) / Double(count)
            let seconds = Double(frame) / Double(sampleRate)
            let pitch = (effort ? 108.0 : 96.0) - 31 * progress + 7 * sin(2 * .pi * 6 * seconds)
            phase += 2 * .pi * pitch / Double(sampleRate)
            let voice = sin(phase) * 0.30 + sin(2 * phase) * 0.17 + sin(3 * phase) * 0.12
                + sin(4 * phase) * 0.14 + sin(7 * phase) * 0.06 + sin(10 * phase) * 0.04
            noiseState = noiseState &* 1_664_525 &+ 1_013_904_223
            let noise = Double(noiseState >> 16) / 32_768 - 1
            breath = 0.67 * breath + 0.33 * noise
            let envelope = pow(sin(.pi * progress), 1.4)
            let pulse = effort ? 0.68 + 0.32 * cos(2 * .pi * 5 * seconds) : 1
            let sample = (voice * pulse * (1 - 0.65 * progress) + 0.34 * breath) * envelope
            append(Int16(sample * 27_000))
        }
        let sound = NSSound(data: wave)
        sound?.volume = 0.40
        return sound
    }
}
