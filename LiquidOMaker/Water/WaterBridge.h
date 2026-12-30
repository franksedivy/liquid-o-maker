#ifndef WATER_BRIDGE_H
#define WATER_BRIDGE_H
#ifdef __cplusplus
extern "C" {
#endif
typedef struct WaterWorld WaterWorld;
typedef struct { float x, y; } WaterPoint;
typedef struct {
    int count;
    float minX, maxX, minY, maxY, meanSpeed, surfaceSlope;
} WaterStats;
WaterWorld *WaterCreate(void);
void WaterDestroy(WaterWorld *world);
void WaterStep(WaterWorld *world, float tiltDegrees);
int WaterCopyPositions(WaterWorld *world, WaterPoint *points, int capacity);
WaterStats WaterGetStats(WaterWorld *world);
float WaterParticleRadius(void);
#ifdef __cplusplus
}
#endif
#endif
