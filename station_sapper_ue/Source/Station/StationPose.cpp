#include "StationMode.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/SkeletalMesh.h"
#include "Engine/World.h"

void AStationWalker::UpdatePose(float Dt,float Speed)
{
    auto Blend=[Dt](float& Weight,bool On,float Rate){
        Weight=FMath::FInterpConstantTo(Weight,On?1.f:0.f,Dt,Rate);
    };
    Blend(ScanWeight,Scan && Active(),4.5f);
    Blend(RopeWeight,Tool==4 && Active() && Speed<250 && !Scan,6);
    float Travel=Speed>12?FRotator::NormalizeAxis(GetVelocity().Rotation().Yaw-GetActorRotation().Yaw):0;
    LegYaw=FMath::FInterpTo(LegYaw,FMath::Clamp(Travel,-85.f,85.f),Dt,10);
    Blend(Windup,Phase==EThrow::Charge,Phase==EThrow::Flight?6.5f:3.8f);
    Blend(PullWeight,Phase==EThrow::Pull,6);
    if(Phase==EThrow::Flight) ReleaseWeight=FMath::SmoothStep(.015f,.18f,Clock)*(1-FMath::SmoothStep(.24f,.51f,Clock));
    else Blend(ReleaseWeight,false,6);
    Effort=FMath::Max(0.f,Effort-4*Dt);
    PlaceTime+=Dt;
    RestTime=Speed<12 && Active() && Phase==EThrow::Ready?RestTime+Dt:0;
}

// Apply the procedural layer to the fresh component-space pose before the buffer swap.
void UStationBody::FinalizeBoneTransform()
{
    auto* W=Cast<AStationWalker>(GetOwner());
    const bool Apply=bNeedToFlipSpaceBaseBuffers && W && W->Panel && GetSkeletalMeshAsset() && IsInGameThread();
    if(Apply){
        auto& Bones=GetEditableComponentSpaceTransforms();
        const auto& Ref=GetSkeletalMeshAsset()->GetRefSkeleton();
        const FQuat Basis=GetRelativeRotation().Quaternion();
        auto Index=[this](const TCHAR* Id){return GetBoneIndex(FName(*(FString(TEXT("mixamorig_"))+Id)));};
        auto Point=[&](int I){return Basis.RotateVector(Bones[I].GetLocation());};
        auto Rotate=[&](int I,FQuat Q){
            if(!Bones.IsValidIndex(I)) return;
            Q=Basis.Inverse()*Q*Basis;
            const FVector Pivot=Bones[I].GetLocation();
            for(int J=I;J<Bones.Num();J++){
                if(J!=I && !Ref.BoneIsChildOf(J,I)) continue;
                Bones[J].SetLocation(Pivot+Q.RotateVector(Bones[J].GetLocation()-Pivot));
                Bones[J].SetRotation((Q*Bones[J].GetRotation()).GetNormalized());
            }
        };
        auto Reach=[&](bool Right,FVector Target,double Weight){
            if(Weight<.001) return;
            int A=Index(Right?TEXT("RightArm"):TEXT("LeftArm"));
            int B=Index(Right?TEXT("RightForeArm"):TEXT("LeftForeArm"));
            int C=Index(Right?TEXT("RightHand"):TEXT("LeftHand"));
            if(!Bones.IsValidIndex(A)||!Bones.IsValidIndex(B)||!Bones.IsValidIndex(C)) return;
            FVector Root=Point(A),Line=FMath::Lerp(Point(C),Target,Weight)-Root;
            double Upper=(Point(B)-Root).Size(),Lower=(Point(C)-Point(B)).Size();
            if(Line.Size()<.1 || Upper<1 || Lower<1) return;
            FVector Axis=Line.GetSafeNormal();
            double D=FMath::Clamp(Line.Size(),FMath::Abs(Upper-Lower)+.4,Upper+Lower-.2);
            double Along=(Upper*Upper-Lower*Lower+D*D)/(2*D);
            FVector Pole=FVector::VectorPlaneProject(FVector(-.85,Right?.65:-.65,-1),Axis).GetSafeNormal();
            FVector Elbow=Axis*Along+Pole*FMath::Sqrt(FMath::Max(0.,Upper*Upper-Along*Along));
            auto Delta=FQuat::FindBetweenVectors(Point(B)-Root,Elbow);
            Rotate(A,FQuat::Slerp(FQuat::Identity,Delta,FMath::SmoothStep(0.,.35,Weight)));
            Rotate(B,FQuat::FindBetweenVectors(Point(C)-Point(B),Root+Axis*D-Point(B)));
        };
        const double Time=GetWorld()->GetTimeSeconds(), Scan=W->ScanWeight;
        const double Cast=W->Windup,Launch=W->ReleaseWeight,Pull=W->PullWeight,Kick=FMath::Sin(PI*W->Effort);
        const double Place=FMath::SmoothStep(0.f,.19f,W->PlaceTime)*(1-FMath::SmoothStep(.53f,.9f,W->PlaceTime));
        const double Down=FMath::SmoothStep(.08f,.51f,W->PlaceTime);
        const double Idle=FMath::SmoothStep(0.f,.4f,W->RestTime);
        const double Glance=Idle*.37*FMath::Sin(Time*.47)*FMath::Pow(FMath::Max(0.,FMath::Sin(W->RestTime*.78-3.8)),4.);
        const double Twist=-.52*Cast+.43*Launch;
        const double Lean=(W->Clip==2?.09:.035)+.016*Idle*FMath::Sin(Time*1.72)+Scan*FMath::Lerp(.035,.41,(W->SweepDistance-118.)/49.)+.31*Down*Place-.11*Cast-.17*Kick+.27*Launch;
        // Keep the stride aligned to travel while the upper body tracks the pointer.
        const FQuat Stride(FVector::UpVector,FMath::DegreesToRadians(W->LegYaw));
        Rotate(Index(TEXT("LeftUpLeg")),Stride);
        Rotate(Index(TEXT("RightUpLeg")),Stride);
        Rotate(Index(TEXT("Spine")),FQuat(FVector::RightVector,Lean));
        Rotate(Index(TEXT("Spine2")),FQuat(FVector::UpVector,Twist+.24*Glance-.18*Place));
        Rotate(Index(TEXT("Head")),FQuat(FVector::UpVector,Glance-.65*Twist)*FQuat(FVector::RightVector,.15*Place+.21*Scan+.025*Idle));
        if(W->RopeWeight>.001){
            auto R=FMath::Lerp(FVector(27,34,122+1.2*FMath::Sin(Time*1.9)),FVector(-19,44,169),Cast);
            R=FMath::Lerp(R,FVector(52,21,146),Launch);
            R=FMath::Lerp(R,FVector(46-22*Kick,12,121),Pull);
            auto L=FMath::Lerp(FVector(31,-21,130),FVector(50,-18,138),Cast);
            L=FMath::Lerp(L,FVector(-4,-37,109),Launch);
            L=FMath::Lerp(L,FVector(41-18*Kick,-5,116),Pull);
            Reach(true,R,W->RopeWeight); Reach(false,L,W->RopeWeight);
        }
        if(Scan>0){
            FVector Coil=W->GetActorQuat().UnrotateVector(W->TipPoint-W->Foot());
            FVector Forward=Coil.GetSafeNormal2D(),Right=FVector::CrossProduct(FVector::UpVector,Forward);
            FVector Center=Coil+FVector(0,0,28.6)-Forward*5.7;
            double Rise=FMath::Clamp(FMath::Lerp(134.,109.5,(W->SweepDistance-118.)/49.)-Center.Z,38.,124.);
            FVector Grip=Center+Right*15.5+FVector(0,0,Rise)-Forward*FMath::Sqrt(139*139-Rise*Rise-15.5*15.5);
            Grip.Z+=6.5;
            const int RightArm=Index(TEXT("RightArm")),LeftArm=Index(TEXT("LeftArm"));
            if(Bones.IsValidIndex(RightArm) && Bones.IsValidIndex(LeftArm)){
                const FVector Shoulder=Point(RightArm),Other=Point(LeftArm)+Right*28.5;
                Center.Z+=6.5;
                for(int I=0;I<4;I++){
                    Grip=Shoulder+(Grip-Shoulder).GetClampedToMaxSize(43);
                    Grip=Other+(Grip-Other).GetClampedToMaxSize(43);
                    Grip=Center+(Grip-Center).GetSafeNormal()*139;
                }
            }
            Reach(true,Grip,Scan); Reach(false,Grip-Right*28.5,Scan);
        }
        Reach(false,FMath::Lerp(FVector(29,-32,126),FVector(51,-19,84),Down),Place);
    }
    Super::FinalizeBoneTransform();
    if(Apply) W->PoseEquipment();
}

void AStationWalker::PoseEquipment()
{
    FVector R=GetMesh()->GetSocketLocation(TEXT("mixamorig_RightHand"))-FVector(0,0,6.5);
    FVector L=GetMesh()->GetSocketLocation(TEXT("mixamorig_LeftHand"))-FVector(0,0,6.5);
    if(Phase==EThrow::Ready || Phase==EThrow::Charge) Hook->SetWorldLocation(R);
    if(Cable->IsVisible()){
        FVector End=Hook->GetComponentLocation();
        Cable->SetWorldLocationAndRotation((R+End)*.5,FRotationMatrix::MakeFromZ(End-R).Rotator());
        Cable->SetWorldScale3D(FVector(.022,.022,(End-R).Size()/100));
    }
    if(!Flags.IsEmpty() && PlaceTime<1){
        Flags.Last()->SetVisibility(PlaceTime>.11);
        Flags.Last()->SetWorldLocation(FMath::Lerp(L-FVector(0,0,74),MarkPos.Last(),FMath::SmoothStep(.28f,.53f,PlaceTime)));
    }
    for(auto* Part:{Probe.Get(),Stem.Get(),Grip.Get(),Crossbar.Get(),Support.Get()}) Part->SetVisibility(ScanWeight>.01);
    if(ScanWeight<=.01) return;
    FVector F=(TipPoint-Foot()).GetSafeNormal2D(),Side=FVector::CrossProduct(FVector::UpVector,F);
    FRotator Yaw=F.Rotation()+FRotator(0,90,0);
    Grip->SetWorldLocationAndRotation(R,Yaw);
    FVector A=R+F*5.7-FVector(0,0,7.6);
    FVector B=A+FMath::Lerp(F-FVector(0,0,.18),(TipPoint+FVector(0,0,21)-A).GetSafeNormal(),ScanWeight).GetSafeNormal()*139;
    // The exported shaft runs along local -Y, with the coil at its negative end.
    Stem->SetWorldLocationAndRotation((A+B)*.5,FRotationMatrix::MakeFromYZ(A-B,FVector::UpVector).Rotator());
    Stem->SetWorldScale3D(FVector(1,1.39,1));
    Probe->SetWorldLocationAndRotation(B-FVector(0,0,4),Yaw);
    FVector Handle=R-Side*28.5;
    Support->SetWorldLocation(Handle);
    Support->SetWorldScale3D(FVector(.046,.046,.17));
    FVector End=Handle-FVector(0,0,7.6);
    Crossbar->SetWorldLocationAndRotation((A+End)*.5,FRotationMatrix::MakeFromZ(A-End).Rotator());
    Crossbar->SetWorldScale3D(FVector(.028,.028,(A-End).Size()/100));
}
