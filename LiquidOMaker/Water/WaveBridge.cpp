// Native translation of Google's LiquidFun testWaveMachine.js at revision
// 7f20402173fd143a3988c921bc384459c6a858f2. Upstream notices are retained
// in Vendor/LiquidFun/Reference. This wrapper and validation are local additions.
#include "WaveBridge.h"
#include <Box2D/Box2D.h>
#include <cmath>
#include <cstdio>
#include <algorithm>
#include <initializer_list>

struct WaveWorld {
    b2World world;
    b2Body *tank;
    b2RevoluteJoint *joint;
    b2ParticleSystem *particles;
    bool glass;
    float target = 0;
    float time;
    WaveWorld(bool isGlass=false) : world(b2Vec2(0,-10)), glass(isGlass), time(0) {
        b2BodyDef bd;
        b2Body *ground=world.CreateBody(&bd);
        bd.type=b2_dynamicBody;
        bd.allowSleep=false;
        bd.position.Set(0,glass ? 1.5f : 1);
        tank=world.CreateBody(&bd);
        b2PolygonShape shape;
        const float halfWidth = glass ? 1.0f : 2.0f;
        const float halfHeight = glass ? 1.5f : 1.0f;
        shape.SetAsBox(0.05f,halfHeight,b2Vec2(halfWidth,0),0); tank->CreateFixture(&shape,5);
        shape.SetAsBox(0.05f,halfHeight,b2Vec2(-halfWidth,0),0); tank->CreateFixture(&shape,5);
        if (!glass) { shape.SetAsBox(halfWidth,0.05f,b2Vec2(0,halfHeight),0); tank->CreateFixture(&shape,5); }
        shape.SetAsBox(halfWidth,0.05f,b2Vec2(0,-halfHeight),0); tank->CreateFixture(&shape,5);
        b2RevoluteJointDef jd;
        jd.motorSpeed=glass ? 0 : 0.05f*b2_pi;
        jd.maxMotorTorque=1e7;
        jd.enableMotor=true;
        jd.Initialize(ground,tank,bd.position);
        joint=static_cast<b2RevoluteJoint*>(world.CreateJoint(&jd));
        b2ParticleSystemDef psd;
        psd.radius=0.025f;
        psd.dampingStrength=0.2f;
        particles=world.CreateParticleSystem(&psd);
        b2PolygonShape box;
        if (glass) box.SetAsBox(0.925f,1.44f,b2Vec2(0,1.515f),0);
        else box.SetAsBox(0.9f,0.9f,b2Vec2(0,1),0);
        b2ParticleGroupDef pgd;
        pgd.shape=&box;
        particles->CreateParticleGroup(pgd);
        // Settle the half-filled glass without altering the water parameters.
        if (glass) for (int i=0;i<180;++i) step();
    }
    void step() {
        // The JavaScript testbed calls the three-argument overload: one particle iteration.
        if (glass) joint->SetMotorSpeed(std::max(-1.0f,std::min(1.0f,6.0f*(target-tank->GetAngle()))));
        world.Step(1.0f/60.0f,8,3);
        time+=1.0f/60.0f;
        if (!glass) joint->SetMotorSpeed(0.05f*cosf(time)*b2_pi);
    }
};
WaveWorld *WaveCreate(void) { return new WaveWorld(); }
WaveWorld *GlassCreate(void) { return new WaveWorld(true); }
void GlassSetTilt(WaveWorld *w, float degrees) {
    if (std::isfinite(degrees)) w->target=std::max(-30.0f,std::min(30.0f,degrees))*b2_pi/180;
}
void WaveDestroy(WaveWorld *world) { delete world; }
void WaveStep(WaveWorld *world) { world->step(); }
int WaveCopyLines(WaveWorld *w, WaterPoint *out, int capacity) {
    int count=0;
    auto line=[&](b2Vec2 a,b2Vec2 b) {
        if(w->glass) { a.y-=0.5f; b.y-=0.5f; a=0.8f*(a-b2Vec2(0,1))+b2Vec2(0,1); b=0.8f*(b-b2Vec2(0,1))+b2Vec2(0,1); }
        if(count+2<=capacity) { out[count++]={a.x,a.y}; out[count++]={b.x,b.y}; }
    };
    for(b2Fixture *f=w->tank->GetFixtureList();f;f=f->GetNext()) {
        auto shape=static_cast<const b2PolygonShape*>(f->GetShape());
        for(int i=0;i<shape->m_count;++i)
            line(w->tank->GetWorldPoint(shape->m_vertices[i]),w->tank->GetWorldPoint(shape->m_vertices[(i+1)%shape->m_count]));
    }
    const b2Vec2 *positions=w->particles->GetPositionBuffer();
    const float r=w->particles->GetRadius();
    // Same three-segment particle glyph used in the browser's renderer.js.
    for(int i=0;i<w->particles->GetParticleCount();++i) {
        for(int j=0;j<3;++j) {
            double a=j*2.0*3.141592653589793/3.0, b=(j+1)*2.0*3.141592653589793/3.0;
            line(positions[i]+b2Vec2(float(std::cos(a))*r,float(std::sin(a))*r),
                 positions[i]+b2Vec2(float(std::cos(b))*r,float(std::sin(b))*r));
        }
    }
    return count;
}

// Compile the unmodified upstream C++ fixture against a minimal testbed adapter.
// This independently checks the native translation against the reference trajectory.
namespace reference {
struct Settings { float hz=60; };
struct TestMain { static uint32 GetParticleParameterValue() { return b2_waterParticle; } };
struct Test {
    b2World *m_world;
    b2ParticleSystem *m_particleSystem;
    Test() : m_world(new b2World(b2Vec2(0,-10))) { b2ParticleSystemDef d; m_particleSystem=m_world->CreateParticleSystem(&d); }
    ~Test() { delete m_world; }
    void Step(Settings *s) { m_world->Step(1/s->hz,8,3); }
    void ColorParticleGroup(b2ParticleGroup*,int) {}
};
#include <Reference/WaveMachine.h>
}
int WaveRunChecks(void) {
    WaveWorld native;
    reference::WaveMachine upstream;
    reference::Settings settings;
    const int count=native.particles->GetParticleCount();
    if(count!=upstream.m_particleSystem->GetParticleCount() || count==0) return 1;
    if(native.world.GetBodyCount()!=2 || native.world.GetJointCount()!=1 ||
       native.particles->GetRadius()!=0.025f || native.particles->GetDamping()!=0.2f ||
       native.particles->GetAllParticleFlags()!=0 || native.particles->GetAllGroupFlags()!=0) return 2;
    double maxRMS=0, maxAngle=0;
    int boundaryViolations=0;
    for(int frame=0;frame<600;++frame) {
        native.step(); upstream.Step(&settings);
        double sum=0;
        const b2Vec2 *a=native.particles->GetPositionBuffer();
        const b2Vec2 *b=upstream.m_particleSystem->GetPositionBuffer();
        for(int i=0;i<count;++i) {
            b2Vec2 delta=a[i]-b[i]; sum+=delta.LengthSquared();
            b2Vec2 local=native.tank->GetLocalPoint(a[i]);
            if(!std::isfinite(a[i].x)||!std::isfinite(a[i].y)||std::abs(local.x)>2.06f||std::abs(local.y)>1.06f) ++boundaryViolations;
        }
        maxRMS=std::max(maxRMS,std::sqrt(sum/count));
        if(frame==0||frame==59||frame==119||frame==299) std::printf("frame %d: RMS %.9f; motor %.9f / %.9f; angle %.9f / %.9f\n",frame+1,std::sqrt(sum/count),native.joint->GetMotorSpeed(),upstream.m_joint->GetMotorSpeed(),native.tank->GetAngle(),upstream.m_joint->GetBodyB()->GetAngle());
        maxAngle=std::max(maxAngle,double(std::abs(native.tank->GetAngle())));
        if(native.particles->GetParticleCount()!=count) return 3;
    }
    std::printf("600 frames / 10 s: %d particles; max reference position RMS %.8f solver units; peak rocking %.3f degrees; boundary violations %d\n",count,maxRMS,maxAngle*180/3.141592653589793,boundaryViolations);
    // Match the upstream native fixture arithmetic exactly; browser JS uses double time.
    if(maxRMS!=0 || maxAngle<0.14 || maxAngle>0.18 || boundaryViolations) return 4;
    WaveWorld reset;
    reference::WaveMachine fresh;
    const b2Vec2 *a=reset.particles->GetPositionBuffer(), *b=fresh.m_particleSystem->GetPositionBuffer();
    for(int i=0;i<count;++i) if(a[i]!=b[i]) return 5;
    std::puts("PASS: reference settings, default water flags, initial block, 600-frame upstream comparison, rocking, containment and particle count");
    return 0;
}

int GlassRunChecks(void) {
    WaveWorld w(true);
    const int count=w.particles->GetParticleCount();
    if(w.particles->GetRadius()!=0.025f || w.particles->GetDamping()!=0.2f || w.particles->GetAllParticleFlags()!=0) return 1;
    float minY=10,maxY=-10;
    for(int i=0;i<count;++i) { float y=w.particles->GetPositionBuffer()[i].y; minY=std::min(minY,y); maxY=std::max(maxY,y); }
    const float fill=(maxY-minY+0.05f)/2.95f;
    std::printf("Initial fill %.4f\n",fill);
    if(fill<0.46f || fill>0.54f) return 2;
    for(float tilt : {30.0f,-30.0f,0.0f}) {
        GlassSetTilt(&w,tilt);
        for(int frame=0;frame<600;++frame) {
            w.step();
            if(w.particles->GetParticleCount()!=count) return 3;
            for(int i=0;i<count;++i) {
                b2Vec2 q=w.tank->GetLocalPoint(w.particles->GetPositionBuffer()[i]);
                if(!std::isfinite(q.x)||!std::isfinite(q.y)||std::abs(q.x)>1.06f||q.y < -1.56f||q.y>1.56f) return 4;
            }
        }
        if(std::abs(w.tank->GetAngle()-tilt*b2_pi/180)>0.01f) return 5;
    }
    WaveWorld reset(true);
    if(reset.particles->GetParticleCount()!=count || std::abs(reset.tank->GetAngle())>0.001f) return 6;
    std::printf("PASS: glass %.1f%% fill, %d particles, unchanged water settings, +/-30 degree tilt and return, containment over 1800 frames, upright reset\n",fill*100,count);
    return 0;
}
