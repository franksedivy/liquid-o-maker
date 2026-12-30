# LiquidFun source

Source: https://github.com/google/liquidfun
Revision: `7f20402173fd143a3988c921bc384459c6a858f2`

Only the core `liquidfun/Box2D/Box2D` sources are vendored, plus the upstream NOTICE. Source license notices are retained. Build-system files for other platforms are omitted. The C++ source is unmodified. Our bridge is in `LiquidOMaker/Water/WaterBridge.cpp`.

The app compiles this source directly, without a download at build time. Vendor C++ is compiled with `-O2`, including Debug, to keep the interactive experiment responsive.
