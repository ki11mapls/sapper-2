#include "StationMode.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/World.h"

// Original bench pivots converted from Godot (+Z towards the player) to UE (-X).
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
    auto Turn=[](double Angle,double Pitch){
        return FQuat(FVector::UpVector,-Angle)*FQuat(FVector::RightVector,-Pitch);
    };
    FQuat Body=Turn(TorsoYaw,.22+.022*FMath::Sin(T*1.85)+MotionOffset-.18*Surprise);
    FQuat Head=Turn(HeadYaw,-.26-.12*(Laugh+Surprise)+MotionOffset);
    FVector Origin=Seat+FVector(0,0,12),Neck(-5.2,0,56.6);
    const FQuat Axes(FVector::UpVector,HALF_PI);
    Bench[0]->SetWorldLocationAndRotation(Seat,Axes);
    auto Set=[&](int N,FVector Point,FQuat Rotation){
        Bench[N]->SetWorldLocationAndRotation(Origin+Body.RotateVector(Point),Body*Rotation*Axes);
    };
    Set(1,FVector::ZeroVector,FQuat::Identity);
    Set(2,Neck,Head);
    float Gesture=Laugh+Cough+Surprise>0?0.f:FMath::SmoothStep(.55f,.93f,float(FMath::Sin(T*.9)));
    Inhale=FMath::FInterpTo(Inhale,Gesture,Dt,7);
    FVector Shoulder(0,21,38.8);
    FVector Wrist=FMath::Lerp(FVector(-38.6,13.7,2.3),Neck+Head.RotateVector(FVector(-18,4.3,-4.3)),Inhale);
    FVector Axis=(Wrist-Shoulder).GetSafeNormal();
    double D=(Wrist-Shoulder).Size(),Along=(D*D+28.1*28.1-31*31)/(2*D);
    FVector Bend=FVector::VectorPlaneProject(FVector(-.37,.52,-1),Axis).GetSafeNormal();
    FVector Pivot=Shoulder+Axis*Along+Bend*FMath::Sqrt(FMath::Max(0.,28.1*28.1-Along*Along));
    Set(3,(Pivot+Shoulder)*.5,FQuat::FindBetweenVectors(FVector::UpVector,Pivot-Shoulder));
    Set(4,Pivot,FQuat::FindBetweenVectors(-FVector::ForwardVector,Wrist-Pivot));
}
