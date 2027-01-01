# Liquid O Maker

Open LiquidOMaker.xcodeproj and run LiquidOMaker on My Mac with Xcode 27.3.
During tandem development the project expects the sibling checkout
../liquid-o with LiquidOSurface. Only Maker owns the editor and simulated inputs.
Switch to a shared exact version when LiquidO has a published release.

Simulation starts at 50% fill. Select Static and press New Wave, or choose
Spring and rotate the detached phone. Scroll over the phone to fill or drain it.
Flat reduces projected gravity to zero. Reset returns to half full and upright
while keeping the model, renderer and appearance. Use Command-P to reopen the phone.

Run `bash Tests/check.sh` to build the app and check gravity, wheel direction,
bounds and reset against the local package. Review the visual result in the app.
