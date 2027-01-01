import Testing
@testable import FlexCore

@Test func theCameraOffersOnlyWhatTheIPhoneCanDo() {
    #expect(CameraSetup(sides: [], supportsBoth: true) == nil)
    #expect(CameraSetup(sides: [.front, .back], supportsBoth: true)?.modes == [.front, .back, .both])
    #expect(CameraSetup(sides: [.front, .back], supportsBoth: true)?.mode == .front)
    #expect(CameraSetup(sides: [.front, .back], supportsBoth: false)?.modes == [.front, .back])
    #expect(CameraSetup(sides: [.front, .back], supportsBoth: false)?.mode == .front)
    let selfie = CameraSetup(sides: [.front], supportsBoth: true)
    #expect(selfie?.modes == [.front])
    #expect(selfie?.main == .front)
    #expect(selfie?.canTurn == false)
}

@Test func turningSwapsTheTwoPictures() throws {
    var setup = try #require(CameraSetup(sides: [.front, .back], supportsBoth: true))
    #expect(setup.main == .front && setup.small == nil && setup.sides == [.front]) // only one camera starts
    setup.choose(.back)
    setup.choose(.both)
    #expect(setup.main == .back && setup.small == .front)
    let running = setup.sides
    setup.turn()
    #expect(setup.main == .front && setup.small == .back && setup.mode == .both)
    #expect(setup.sides == running) // so the cameras need not start again
    setup.choose(.back)
    #expect(setup.main == .back && setup.small == nil && setup.sides == [.back])
    setup.turn()
    #expect(setup.mode == .front && setup.main == .front)
    setup.choose(.both)
    #expect(setup.main == .front && setup.small == .back)
}

@Test func theCameraTimerGoesRound() throws {
    var setup = try #require(CameraSetup(sides: [.back], supportsBoth: false))
    #expect((0..<4).map { _ in setup.nextDelay(); return setup.delay } == [3, 10, 0, 3])
    setup.choose(.both)
    #expect(setup.mode == .back) // not offered
}

@Test func quickZoomsFollowTheLensesOfTheIPhone() {
    // Three lenses, and sharp crops at 2 and 8.
    #expect(CameraZoom.steps(least: 0.5, most: 40, lenses: [1, 4, 2, 8]) == [0.5, 1, 2, 4, 8])
    #expect(CameraZoom.steps(least: 0.5, most: 15, lenses: [1, 3]) == [0.5, 1, 2, 3])
    #expect(CameraZoom.steps(least: 0.5, most: 10, lenses: [1]) == [0.5, 1, 2])
    #expect(CameraZoom.steps(least: 1, most: 5, lenses: []) == [1, 2])
    #expect(CameraZoom.steps(least: 1, most: 1, lenses: []) == [1])
    #expect(CameraZoom.text(0.5) == "0.5")
    #expect(CameraZoom.text(2) == "2")
}

@Test func theSmallPictureAlwaysEndsOnASide() {
    var place = SmallPicturePlace()
    #expect(place.isLeft && place.height == 0)
    place.settle(x: 0.51, y: 0.4)
    #expect(!place.isLeft && place.height == 0.4)
    place.settle(x: -3, y: 9) // thrown off the screen
    #expect(place.isLeft && place.height == 1)
    place.settle(x: 0.2, y: .nan)
    #expect(place.height == 0)
    place.changeSide()
    #expect(!place.isLeft)
}
