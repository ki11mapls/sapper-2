#include "ValleySignal.h"

UValleyVoice::UValleyVoice(const FObjectInitializer& Init):Super(Init)
{
    NumChannels=1;
    SetSampleRate(48000);
    Duration=INDEFINITELY_LOOPING_DURATION;
    bLooping=false;
    VirtualizationMode=EVirtualizationMode::PlayWhenSilent;
    Priority=8.f;
    if(!HasAnyFlags(RF_ClassDefaultObject)){
        const auto* S=GetDefault<UValleySignalSettings>();
        ToneLevel[0]=S->Idle;ToneLevel[1]=S->Scrap;ToneLevel[2]=S->Structure;ToneLevel[3]=S->PointLevel;
        Pitch=S->Pitch;Drive=S->Drive;PulseSpeed=S->PulseSpeed;
    }
}

void UValleyVoice::SetLayers(const FValleyLayers& L,float Level,bool Pop,float Effects)
{
    Goals[0].store(Level);
    Goals[1].store(Level>0?L.Scrap:0.f);
    Goals[2].store(Level>0?L.Structure:0.f);
    Goals[3].store(Level>0?L.Point:0.f);
    if(Pop)Accent.store(Effects);
}

int32 UValleyVoice::OnGeneratePCMAudio(TArray<uint8>& Out,int32 Count)
{
    Out.SetNumUninitialized(Count*sizeof(int16));
    auto* PCM=reinterpret_cast<int16*>(Out.GetData());
    const float Target[]={Goals[0].load(),Goals[1].load(),Goals[2].load(),Goals[3].load()};
    const float Hit=Accent.exchange(0);
    if(Hit>0){Transient=Body=Hit;Phase[7]=0;}
    auto Advance=[this](int Index,float Rate){
        float& P=Phase[Index];
        P+=Rate*(2.f*PI/48000.f);
        if(P>=2.f*PI)P-=2.f*PI;
        return P;
    };
    for(int I=0;I<Count;++I){
        for(int J=0;J<4;++J){
            const float Delta=Target[J]-Envelope[J];
            Envelope[J]+=Delta*(J==0?.0015f:J==1?.0011f:Delta>0?.00048f:.00025f);
        }
        const float Fine=Envelope[1],Wide=Envelope[2],Point=Envelope[3];
        const float Drift=FMath::Sin(Advance(0,.71f)),Flutter=FMath::Sin(Advance(1,4.26f));
        const float Timbre=Pitch*(1+.004f*Drift+.002f*Flutter);
        Random=Random*1664525u+1013904223u;
        const float Noise=float(Random>>8)*(2.f/16777216.f)-1.f;
        GrainHigh+=.31f*(Noise-GrainHigh);
        GrainLow+=.046f*(Noise-GrainLow);
        const float Grit=GrainHigh-GrainLow;
        const float Spindle=Advance(2,(221+2*Drift)*Timbre);
        const float Bed=ToneLevel[0]*(.26f*FMath::Sin(Spindle+.62f*FMath::Sin(Spindle*3))+.65f*Grit);
        const float Teeth=Advance(3,(285+64*Fine+11*Flutter+5*Drift)*Timbre);
        const float Grain=Advance(4,6.6f+2.9f*Drift+1.4f*Flutter);
        const float Brush=FMath::SmoothStep(-.56f,.76f,FMath::Sin(Grain)+.29f*Flutter);
        const float Buzz=Teeth+.23f*FMath::Sin(Teeth*4+.9f*Drift);
        const float Rust=ToneLevel[1]*Fine*Brush*(FMath::Sin(Buzz)+.19f*FMath::Sin(Teeth*2)+.16f*Noise);
        // A rolling, slightly uneven motor for scenery. Keep space between
        // its slower cycle and the harder, syncopated point sound.
        const float Chord=Advance(5,(169+56*Wide)*Timbre);
        const float Churn=.58f+.23f*FMath::Sin(Grain*2)+.16f*Flutter;
        const float Frame=ToneLevel[2]*Wide*Churn*(.43f*FMath::Sin(2*Chord+.54f*FMath::Sin(Chord*5))
            +.24f*FMath::Sin(3*Chord+.25f*Drift)+.92f*Grit+.13f*FMath::Sin(5*Chord+Flutter));

        // One synthesizer, phase-continuous even between the accented beats.
        const float Cycle=Advance(8,PulseSpeed*(2.5f+4.4f*Point))/(2*PI);
        const float Stroke=FMath::SmoothStep(0.f,.023f,Cycle)*(1-FMath::SmoothStep(.13f,.46f,Cycle));
        const float Tick=FMath::SmoothStep(0.f,.006f,Cycle)*(1-FMath::SmoothStep(.009f,.091f,Cycle));
        const float Return=FMath::SmoothStep(.54f,.56f,Cycle)*(1-FMath::SmoothStep(.58f,.70f,Cycle));
        const float Rotor=Advance(6,(307+109*Point)*Timbre);
        const float Gear=Advance(9,(697+241*Point)*Timbre);
        const float Ring=Advance(10,(1650+273*Point+45*Tick)*Timbre);
        const float TeethWave=FMath::Tanh(2.7f*FMath::Sin(Rotor+.28f*FMath::Sin(Gear)));
        const float Motor=.46f*TeethWave+.24f*FMath::Sin(Gear+.74f*FMath::Sin(Rotor*3))
            +.14f*FMath::Sin(2*Rotor+FMath::Sin(Ring))+.84f*Grit;
        const float Click=(Tick+.52f*Return)*(.57f*FMath::Sin(Ring)+.93f*Grit);
        const float Ratchet=ToneLevel[3]*Point*((.34f+.85f*Stroke)*Motor+Click);
        const float Music=Envelope[0]*(Bed+(Rust+Frame)*(1-.66f*Point)+Ratchet);
        const float Snap=Transient*1.35f*Noise+Body*.85f*FMath::Sin(Advance(7,74+166*Body));
        Transient*=.9981f;Body*=.99951f;
        if(Body<.00001f)Body=Transient=0;
        PCM[I]=int16(29200*FMath::Tanh(Music*(1+Drive)+Snap));
    }
    return Count;
}
