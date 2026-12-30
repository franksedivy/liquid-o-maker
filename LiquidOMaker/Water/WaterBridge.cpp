#include "WaterBridge.h"
#include <Box2D/Box2D.h>
#include <algorithm>
#include <cmath>
#include <vector>

// One solver unit represents one centimetre, keeping Box2D's tolerances small
// relative to the 8 × 12 cm vessel. Gravity is consequently 981 units/s².
struct WaterWorld {
    b2World world;
    b2ParticleSystem *particles;
    WaterWorld() : world(b2Vec2(0, -981)) {
        b2BodyDef body;
        b2Body *glass = world.CreateBody(&body);
        b2PolygonShape shape;
        shape.SetAsBox(4.5f, 0.25f, b2Vec2(4, -0.25f), 0);
        glass->CreateFixture(&shape, 0);
        shape.SetAsBox(0.25f, 6.25f, b2Vec2(-0.25f, 6), 0);
        glass->CreateFixture(&shape, 0);
        shape.SetAsBox(0.25f, 6.25f, b2Vec2(8.25f, 6), 0);
        glass->CreateFixture(&shape, 0);
        b2ParticleSystemDef system;
        system.radius = WaterParticleRadius();
        system.dampingStrength = 0.35f;
        system.strictContactCheck = true;
        particles = world.CreateParticleSystem(&system);
        b2PolygonShape water;
        water.SetAsBox(3.90f, 2.95f, b2Vec2(4, 3.05f), 0);
        b2ParticleGroupDef group;
        group.flags = b2_waterParticle | b2_staticPressureParticle;
        group.shape = &water;
        particles->CreateParticleGroup(group);
        // Settle the initial regular particle packing before the study begins.
        for (int i = 0; i < 240; ++i) step(0);
    }
    void step(float angle) {
        float radians = std::max(-30.0f, std::min(30.0f, angle)) * b2_pi / 180.0f;
        world.SetGravity(b2Vec2(981 * std::sin(radians), -981 * std::cos(radians)));
        const float dt = 1.0f / 120.0f;
        world.Step(dt, 8, 3, std::max(3, world.CalculateReasonableParticleIterations(dt)));
    }
};
float WaterParticleRadius(void) { return 0.12f; }
WaterWorld *WaterCreate(void) { return new WaterWorld(); }
void WaterDestroy(WaterWorld *world) { delete world; }
void WaterStep(WaterWorld *world, float tiltDegrees) { world->step(tiltDegrees); }
int WaterCopyPositions(WaterWorld *world, WaterPoint *points, int capacity) {
    int count = std::min(capacity, world->particles->GetParticleCount());
    const b2Vec2 *positions = world->particles->GetPositionBuffer();
    for (int i=0; i<count; ++i) points[i] = {positions[i].x, positions[i].y};
    return count;
}
WaterStats WaterGetStats(WaterWorld *world) {
    WaterStats result = {};
    result.count = world->particles->GetParticleCount();
    result.minX = result.minY = 1e9f;
    result.maxX = result.maxY = -1e9f;
    const b2Vec2 *p = world->particles->GetPositionBuffer();
    const b2Vec2 *v = world->particles->GetVelocityBuffer();
    float heights[24] = {};
    for (int i=0; i<result.count; ++i) {
        result.minX=std::min(result.minX,p[i].x); result.maxX=std::max(result.maxX,p[i].x);
        result.minY=std::min(result.minY,p[i].y); result.maxY=std::max(result.maxY,p[i].y);
        result.meanSpeed += v[i].Length();
        int bin=std::max(0,std::min(23,int(p[i].x/8*24)));
        heights[bin]=std::max(heights[bin],p[i].y);
    }
    result.meanSpeed /= std::max(1,result.count);
    float sx=0, sy=0, sxx=0, sxy=0;
    // Ignore wall-adjacent bins to avoid boundary packing bias.
    for (int i=2; i<22; ++i) {
        float x=(i+0.5f)*8/24;
        sx+=x; sy+=heights[i]; sxx+=x*x; sxy+=x*heights[i];
    }
    result.surfaceSlope=(20*sxy-sx*sy)/(20*sxx-sx*sx);
    return result;
}
