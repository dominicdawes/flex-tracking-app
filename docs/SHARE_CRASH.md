# Share crash: handover

Temporary. Delete this file in the commit that fixes the crash.

**Status:** not fixed. The cause below comes from reading the code. No crash report has been seen, so confirm it first. Work on `milestone-9d`.

## What happens

FLEX closes within seconds of opening Share, for a workout and for a split. In the GitHub run of commit `0defb41` (Xcode's iOS 26.5 simulator), it failed `testSharesAWorkout` and `testSharesASplitAndAddsAPlan` in `UITests/ShareTests.swift`. That log only says "Lost connection to the application".

## Likely cause: dividing by zero

`dragged(_:)` in `App/Share/ShareView.swift` (line 83) divides the drag by `scale`. `GeometryReader` can report a size of zero on its first layout, for example while the sheet opens. Then:

1. `scale` is 0, and the drag is 0, so the result is 0 / 0 = NaN (not a number).
2. `ShareSpot.init` in `Packages/FlexCore/Sources/FlexCore/Models/ShareCard.swift` (line 129) clamps with `min(max(x, 0.2), 0.8)`. By Swift's comparison rules, NaN should pass through that.
3. `ShareCanvas` passes NaN to `.position(x:y:)`. Core Animation stops an app that gives a layer a NaN position.

This fits both cards crashing at once, before any tap.

## 1. Confirm it

Build with `scripts/sim.sh phone`, then:

```sh
xcrun simctl launch --console-pty --terminate-running-process booted com.dominicdawes.flex -FLEXDemo YES -FLEXScreen share
ls -t ~/Library/Logs/DiagnosticReports/FLEX*.ips | head -1
```

`CALayerInvalidGeometry` or "position contains NaN" confirms it. Anything else means the cause is different: go to "If it is something else".

## 2. Fix it

In `ShareView.swift`, do not divide before there is a size:

```swift
private func dragged(_ scale: CGFloat) -> ShareSpot {
    guard scale > 0 else { return spot }
    return spot.moved(x: drag.width / (ShareCanvas.size.width * scale), y: drag.height / (ShareCanvas.size.height * scale))
}
```

In `ShareCard.swift`, make `ShareSpot` safe on its own:

```swift
public func moved(x: Double, y: Double) -> ShareSpot {
    guard x.isFinite, y.isFinite else { return self }
    return ShareSpot(x: self.x + x, y: self.y + y)
}
```

In `Packages/FlexCore/Tests/FlexCoreTests/ShareTests.swift`, next to the other `ShareSpot` checks:

```swift
#expect(ShareSpot().moved(x: .nan, y: .nan) == ShareSpot())
```

Run that test before changing `moved`, to see it fail.

## 3. Check it

- `swift test --package-path Packages/FlexCore`
- `-FLEXScreen share` and `-FLEXScreen share-split` both stay open. Look at them in light, dark and the largest text size.
- By hand: drag the text, pick a photo, then tap Share and Save to Photos. None of this has ever run on a simulator or an iPhone.
- `testSharesAWorkout` and `testSharesASplitAndAddsAPlan` pass.
- Update `docs/STATUS.md`, `docs/DECISIONS.md` and `CHANGELOG.md`.

## If it is something else

Read the crashed thread in the `.ips` file. Next suspect: `PhotosPicker` (line 99), whose label runs outside the main actor. An isolation failure such as `_dispatch_assert_queue_fail` points there. To test it, replace the picker with a plain button for one run.

`ImageRenderer` is an unlikely cause, because it only runs after a tap.
