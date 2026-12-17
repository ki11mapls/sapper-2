#include "StationMode.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/World.h"

// Drive attention and reaction accents on the seated take.
void AStationWalker::DirectOperator(float Dt)
{
    const FVector Seat=Anchor(TEXT("operator"),FVector(9593,14414,3057.4));
    const FVector ToActor=Foot()-Seat;
    if(Dt>0 && ToActor.SizeSquared()>FMath::Square(2400.)) return;
    const bool InScene=Story.Id==TEXT("operator") && Story.Line.IsValid();
    const int Line=InScene?Story.Index:-1;
    if(GestureLine!=Line){
        GestureLine=Line;
        GestureTime=0;
        LastGesture=InScene?StationData::Str(Story.Line,TEXT("animation")):FString();
    }
    GestureTime+=Dt;
    const double T=GetWorld()->GetTimeSeconds();
    double Yaw=ToActor.Size()<700?FMath::Clamp(FMath::Atan2(ToActor.Y,-ToActor.X),-1.28,1.28):-.35;
    if(LastGesture==TEXT("slope") && GestureTime<1.3) Yaw=-1.18;
    TorsoYaw=FMath::FInterpTo(TorsoYaw,float(.32*Yaw),Dt,4);
    HeadYaw=FMath::FInterpTo(HeadYaw,float(.68*Yaw),Dt,6);
    auto Fade=[&](float Duration){return FMath::Clamp(Duration-GestureTime,0.f,1.f);};
    double Laugh=(LastGesture==TEXT("laugh")||LastGesture==TEXT("chuckle"))?Fade(1.65f):0;
    double Cough=LastGesture==TEXT("cough")?Fade(1.35f):0;
    double Surprise=LastGesture==TEXT("surprise")?Fade(1.4f):0;
    double MotionOffset=.09*Laugh*FMath::Sin(T*24)+.07*Cough*FMath::Sin(T*17);
    Inhale=.045f+.011f*FMath::Sin(T*1.85f)+MotionOffset-.13*Surprise;
}
