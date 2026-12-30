#ifndef WAVE_BRIDGE_H
#define WAVE_BRIDGE_H
#include "WaterBridge.h"
#ifdef __cplusplus
extern "C" {
#endif
typedef struct WaveWorld WaveWorld;
WaveWorld *WaveCreate(void);
WaveWorld *GlassCreate(void);
void GlassSetTilt(WaveWorld *world, float degrees);
int GlassRunChecks(void);
void WaveDestroy(WaveWorld *world);
void WaveStep(WaveWorld *world);
int WaveCopyLines(WaveWorld *world, WaterPoint *vertices, int capacity);
int WaveRunChecks(void);
#ifdef __cplusplus
}
#endif
#endif
