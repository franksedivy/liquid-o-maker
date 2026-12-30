# Liquid O Maker — half-filled glass

The active study is an open 2 × 3 solver-unit glass, with the Wave Machine water parameters and particle-outline view. Tilt controls rotate the actual dynamic vessel around its centre; gravity remains fixed. A motor follows the selected angle with a 1 rad/s speed cap. Slider range is ±30°, with −20°, Upright and +20° buttons. Pause freezes physics; Step advances one frame; Reset restores settled upright water.

Water remains at gravity 10, radius 0.025, damping 0.2, default water flags and 1/60 s steps (8 velocity, 3 position, 1 particle iteration). The new geometry necessarily changes its sloshing response. The initial grid contains 3,773 particles and settles for 180 steps; measured upright occupancy is approximately 47.5%, within the study's 46–54% half-fill tolerance. No foam, surface reconstruction or visual effects are applied.

Build with the command below, using `/tmp/liquid-o-maker-glass` as derived data. Run `--check-glass` for half-fill, water settings, ±30° tilt and return, containment over 1,800 frames, and reset checks. `--glass-snapshot /tmp/glass.png` renders the glass after 180 steps toward +20°. These checks passed on the development Apple Silicon Mac. The reference check also remains available. Visual acceptance and phone performance remain unverified.

## Preserved Wave Machine baseline

A private Mac workshop. The preserved reference experiment reproduces Google's Wave Machine setup in native LiquidFun C++, with a Metal particle-outline renderer and SwiftUI controls. Review this reference motion before adapting it to a glass.

## Run

Open `LiquidOMaker.xcodeproj`, select **LiquidOMaker / My Mac**, then Run to open the glass study. The following controls and parameters describe the preserved reference baseline.

- **Pause / Play:** also Space.
- **Reset to initial block:** restores the original un-settled particle block, preserving play/pause state.
- **Step one frame:** advances 1/60 s while paused.
- **Open browser reference:** opens the [LiquidFun testbed](https://google.github.io/liquidfun/testbed/index.html); choose Wave Machine.

## Reference setup

| Property | Value |
| --- | --- |
| World gravity | (0, −10) |
| Tank | Dynamic body at (0, 1), sleeping disabled |
| Walls | Four box fixtures, density 5; side half-extents (0.05, 1) at x = ±2; top/bottom half-extents (2, 0.05) at local y = ±1 |
| Joint | Revolute, world anchor (0, 1), motor enabled, maximum torque 10,000,000 |
| Motor | Initial speed 0.05π; after each step, time increases by 1/60 and speed becomes 0.05π cos(time) |
| Particles | Radius 0.025, damping 0.2, default water flags (0), other system defaults |
| Initial block | Half-extents (0.9, 0.9), centre (0, 1), 2,256 particles; no pre-settling |
| Step | 1/60 s, 8 velocity iterations, 3 position iterations, 1 particle iteration |

The tank physically rotates under motor control. Gravity stays fixed. One physics step runs per displayed frame, targeting 60 FPS, following the browser testbed's stepping model. Rendering stalls can therefore slow simulated time. There are no custom material controls or visual effects.

The renderer uses the browser's three-segment particle glyphs and transformed fixture outlines. Its projection follows the reference camera at y = 1, z = 2.5 and 70° vertical field of view, with a fit-width fallback for narrow windows. Metal line rasterization, colours and application framing are not pixel-identical to the browser.

Native motor arithmetic uses upstream C++ float precision. The JavaScript wrapper uses double precision for its time and cosine calculation, so long-running browser trajectories are not expected to be bit-for-bit identical.

## Dependency and validation

Google LiquidFun core is vendored unmodified at revision `7f20402173fd143a3988c921bc384459c6a858f2`, with original license notices. See [provenance](Vendor/LiquidFun/PROVENANCE.md) and [reference source files](Vendor/LiquidFun/Reference/README.md). No dependency download or CMake installation is required. C++ sources are optimized in Debug. Metal shader source compiles once at launch, avoiding the optional standalone Metal toolchain.

```sh
xcodebuild -project LiquidOMaker.xcodeproj -scheme LiquidOMaker -configuration Debug -destination 'platform=macOS,arch=arm64' -derivedDataPath /tmp/liquid-o-maker-wave CODE_SIGNING_ALLOWED=NO build
/tmp/liquid-o-maker-wave/Build/Products/Debug/LiquidOMaker.app/Contents/MacOS/LiquidOMaker --check-wave
/tmp/liquid-o-maker-wave/Build/Products/Debug/LiquidOMaker.app/Contents/MacOS/LiquidOMaker --wave-snapshot /tmp/wave.png 180
```

The integration check compiles the unmodified upstream `WaveMachine.h` against a minimal testbed adapter using the browser's one-particle-iteration step. It compares every particle position after each of 600 frames, checks reference settings, containment, particle count, rocking amplitude and the initial reset state. On the development Apple Silicon Mac, all positions matched exactly for these 10 simulated seconds, with no boundary violations. This establishes parity with that native reference fixture and step configuration, not a measured frame-by-frame match against the browser executable.

The Debug build and Metal snapshots at frames 0, 60 and 180 passed. Native UI pause, reset and resume were inspected. Visual motion acceptance remains with Frank; physical-device performance and glass adaptation are not part of this study.

Earlier glass and latte experiments remain in the repository but are inactive. Their checks and snapshot entry points remain available as `--check-water`, `--water-snapshot`, and the latte commands. They do not alter this reference setup.
