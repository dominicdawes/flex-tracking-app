import FlexCore
import Foundation

/// Stand-ins for progress photos, drawn from FLEX's own dot art.
enum DemoPicture {
    /// A plain bitmap, because Foundation cannot make a JPEG.
    static func make(_ pose: Pose, _ side: BodySide = .front, size: Double, warmth: Int) -> Data {
        let width = 240, height = 320 // rows of a bitmap must be a multiple of 4 bytes
        var data = Data([0x42, 0x4D])
        func add(_ value: Int, bytes: Int) { for index in 0..<bytes { data.append(UInt8(truncatingIfNeeded: value >> (8 * index))) } }
        let bytes = width * height * 3
        for value in [54 + bytes, 0, 54, 40, width, height] { add(value, bytes: 4) }
        add(1, bytes: 2)
        add(24, bytes: 2)
        for value in [0, bytes, 2_835, 2_835, 0, 0] { add(value, bytes: 4) }

        var dots = [UInt8](repeating: 0, count: bytes)
        for index in 0..<(width * height) {
            let shade = 40 + index / width / 8 // blue, green, red, from the bottom row up
            (dots[index * 3], dots[index * 3 + 1], dots[index * 3 + 2]) = (UInt8(shade), UInt8(shade), UInt8(shade + warmth))
        }
        if let figure = DotFigure.figure(pose, side, .male) {
            let scale = Double(height) * size / figure.height
            let left = (Double(width) - figure.width * scale) / 2, top = (Double(height) - figure.height * scale) / 2
            for dot in figure.dots {
                let color: (UInt8, UInt8, UInt8) = dot.muscle == nil ? (190, 190, 190) : (90, 236, 198)
                let x = Int(left + dot.x * scale), y = Int(top + dot.y * scale)
                for (x, y) in [(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)] where (0..<width).contains(x) && (0..<height).contains(y) {
                    let place = ((height - 1 - y) * width + x) * 3
                    (dots[place], dots[place + 1], dots[place + 2]) = color
                }
            }
        }
        data.append(contentsOf: dots)
        return data
    }
}

extension FlexStore {
    func fillWithDemoProgress(from date: Date) throws {
        func add(_ kind: ProgressEntry.Kind, weeks: Double, _ note: String, _ picture: Data?, _ sprint: ProgressEntry.Sprint? = nil) throws {
            try save(ProgressEntry(date: date - weeks * 7 * 86_400, kind: kind, note: note, sprint: sprint, thumbnail: picture), picture: picture)
        }
        try add(.physique, weeks: 0, "Front, end of the block", DemoPicture.make(.classic, size: 0.92, warmth: 30))
        try add(.physique, weeks: 6, "Front, halfway", DemoPicture.make(.classic, size: 0.87, warmth: 15))
        try add(.physique, weeks: 12, "Front, first day", DemoPicture.make(.classic, size: 0.82, warmth: 0))
        try add(.dunk, weeks: 1, "Two hands", DemoPicture.make(.jump, size: 0.9, warmth: 20))
        try add(.dunk, weeks: 9, "Touched the rim", DemoPicture.make(.jump, size: 0.75, warmth: 0))
        try add(.sprint, weeks: 1, "Hand timed", nil, .init(distance: .yards40, time: 471))
        try add(.sprint, weeks: 5, "", nil, .init(distance: .yards40, time: 489))
    }

    /// A picture on some of the newest workouts, for the month in Logs.
    func fillWithDemoStories() throws {
        let newest = try sessionSummaries(limit: 9)
        for (index, look) in [(0, (Pose.classic, 35)), (1, (.run, 55)), (3, (.jump, 15)), (4, (.classic, 5)), (6, (.run, 70)), (8, (.jump, 40))] where index < newest.count {
            let picture = DemoPicture.make(look.0, size: 0.8, warmth: look.1)
            try save(StoryRecord(id: newest[index].id, date: newest[index].day.utcDate + 64_800, thumbnail: picture, picture: picture))
        }
    }
}
