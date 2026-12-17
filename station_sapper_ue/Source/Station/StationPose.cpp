#include "StationMode.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/SkeletalMesh.h"
#include "Engine/World.h"
#include "GameFramework/CharacterMovementComponent.h"

void AStationWalker::UpdatePose(float Dt,float Speed)
{
    auto Blend=[Dt](float& Weight,bool On,float Rate){
        Weight=FMath::FInterpConstantTo(Weight,On?1.f:0.f,Dt,Rate);
    };
    Blend(ScanWeight,Scan && Active(),4.5f);
    PlaceTime+=Dt;
    RestTime=Speed<12 && Active()?RestTime+Dt:0;
}

// Apply the procedural layer to the fresh component-space pose before the buffer swap.
void UStationBody::FinalizeBoneTransform()
{
    auto* W=Cast<AStationWalker>(GetOwner());
    if(bNeedToFlipSpaceBaseBuffers && W && this!=W->GetMesh() && IsInGameThread() && GetSkeletalMeshAsset()){
        // Rotate around the actual spine and neck of the seated performance. The hips and legs stay on the bench.
        if(this==W->Watchman){
            auto& Buffer=GetEditableComponentSpaceTransforms();
            const auto& Rig=GetSkeletalMeshAsset()->GetRefSkeleton();
            auto Turn=[&](const TCHAR* Id,float Yaw,float Pitch){
                const int Index=GetBoneIndex(Id);
                if(!Buffer.IsValidIndex(Index))return;
                const FVector Pivot=Buffer[Index].GetLocation();
                FQuat Q=FQuat(FVector::UpVector,-Yaw)*FQuat(FVector::ForwardVector,Pitch);
                for(int J=Index;J<Buffer.Num();++J){
                    if(J!=Index && !Rig.BoneIsChildOf(J,Index))continue;
                    Buffer[J].SetLocation(Pivot+Q.RotateVector(Buffer[J].GetLocation()-Pivot));
                    Buffer[J].SetRotation((Q*Buffer[J].GetRotation()).GetNormalized());
                }
            };
            const float Beat=W->Inhale;
            Turn(TEXT("mixamorig_Spine"),W->TorsoYaw,Beat);
            Turn(TEXT("mixamorig_Neck"),W->HeadYaw,-Beat*.75f);
        }
        Super::FinalizeBoneTransform();
        return;
    }
    const bool Apply=bNeedToFlipSpaceBaseBuffers && W && this==W->GetMesh() && W->Panel && GetSkeletalMeshAsset() && IsInGameThread();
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
        const double Place=FMath::SmoothStep(0.f,.19f,W->PlaceTime)*(1-FMath::SmoothStep(.53f,.9f,W->PlaceTime));
        const double Down=FMath::SmoothStep(.08f,.51f,W->PlaceTime);
        const double Idle=FMath::SmoothStep(0.f,.4f,W->RestTime);
        const double Glance=Idle*.37*FMath::Sin(Time*.47)*FMath::Pow(FMath::Max(0.,FMath::Sin(W->RestTime*.78-3.8)),4.);
        const double Lean=(W->Clip==2?.09:.035)+.016*Idle*FMath::Sin(Time*1.72)+Scan*FMath::Lerp(.035,.41,(W->SweepDistance-118.)/49.)+.31*Down*Place;
        // Keep the stride aligned to travel while the upper body tracks the pointer.
        const FQuat Stride(FVector::UpVector,FMath::DegreesToRadians(W->LegYaw));
        Rotate(Index(TEXT("LeftUpLeg")),Stride);
        Rotate(Index(TEXT("RightUpLeg")),Stride);
        // Adapt the baked gait to the two contact planes, leaving the movement capsule untouched.
        if(W->Survey.Down<.05f && W->GetCharacterMovement()->IsMovingOnGround() && IsVisible()){
            struct FContact { int Hip, Knee, Ankle, Toe; FVector Goal, Normal; double Support; };
            FContact Contact[2]={
                {Index(TEXT("LeftUpLeg")),Index(TEXT("LeftLeg")),Index(TEXT("LeftFoot")),Index(TEXT("LeftToeBase")),{}, {},0},
                {Index(TEXT("RightUpLeg")),Index(TEXT("RightLeg")),Index(TEXT("RightFoot")),Index(TEXT("RightToeBase")),{}, {},0}};
            const FVector Up=FVector::UpVector;
            const FQuat WorldQ=W->GetActorQuat();
            const auto Ground=W->Foot();
            const float Dt=GetWorld()->GetDeltaSeconds();
            FCollisionQueryParams Trace(SCENE_QUERY_STAT(StationStep),false,W);
            double Pelvis=0;
            for(int N=0;N<2;++N){
                auto& C=Contact[N];
                if(!Bones.IsValidIndex(C.Ankle) || !Bones.IsValidIndex(C.Toe))continue;
                const auto Ankle=Point(C.Ankle),Toe=Point(C.Toe);
                const FVector Centre=Ground+WorldQ.RotateVector(FVector(.62*Ankle.X+.38*Toe.X,.62*Ankle.Y+.38*Toe.Y,0));
                FHitResult Hit;
                const bool HasPlane=GetWorld()->LineTraceSingleByChannel(Hit,Centre+Up*29.,Centre-Up*31.,ECC_Visibility,Trace)
                                && Hit.ImpactNormal.Z>.66 && FMath::Abs(Hit.ImpactPoint.Z-Ground.Z)<23;
                const double Sole=FMath::Min(Ankle.Z-11.55,Toe.Z-1.26);
                C.Support=1-FMath::SmoothStep(3.,14.,Sole);
                C.Normal=HasPlane?WorldQ.UnrotateVector(Hit.ImpactNormal):Up;
                const double Bias=HasPlane?FMath::Clamp(Hit.ImpactPoint.Z-Ground.Z,-14.,16.):0.;
                HeightAdjust[N]=FMath::FInterpTo(HeightAdjust[N],float(Bias),Dt,24.f);
                const double ToeLift=.38*FVector::DotProduct(C.Normal,FVector(Toe.X-Ankle.X,Toe.Y-Ankle.Y,0));
                double Lift=HeightAdjust[N]+ToeLift+FMath::Clamp(-Sole,0.,2.2);
                Lift*=C.Support;
                C.Goal=Ankle+Up*Lift;
                Pelvis=FMath::Min(Pelvis,Lift);
            }
            HipAdjust=FMath::FInterpTo(HipAdjust,float(FMath::Clamp(Pelvis,-10.,0.)),Dt,20.f);
            if(FMath::Abs(HipAdjust)>.01){
                const FVector Shift=Basis.UnrotateVector(Up*HipAdjust);
                const int H=Index(TEXT("Hips"));
                if(Bones.IsValidIndex(H))for(int J=H;J<Bones.Num();++J)
                    if(J==H || Ref.BoneIsChildOf(J,H))Bones[J].AddToTranslation(Shift);
            }
            for(const auto& C:Contact){
                if(C.Support<.01 || !Bones.IsValidIndex(C.Hip) || !Bones.IsValidIndex(C.Knee))continue;
                const auto Root=Point(C.Hip),Knee=Point(C.Knee),Ankle=Point(C.Ankle);
                FVector Target=C.Goal+Up*(HipAdjust*(1-C.Support));
                FVector Direction=Target-Root;
                const double A=(Knee-Root).Size(), B=(Ankle-Knee).Size();
                if(A<1 || B<1 || Direction.IsNearlyZero())continue;
                double Span=FMath::Clamp(Direction.Size(),FMath::Abs(A-B)+.02,A+B-.02);
                const auto Axis=Direction.GetSafeNormal();
                FVector Pole=FVector::VectorPlaneProject(Knee-Root,(Ankle-Root).GetSafeNormal());
                if(Pole.Size()<.5)Pole=Stride.RotateVector(FVector::ForwardVector);
                Pole=FVector::VectorPlaneProject(Pole,Axis).GetSafeNormal();
                const double Along=(A*A-B*B+Span*Span)/(2*Span);
                const auto Joint=Axis*Along+Pole*FMath::Sqrt(FMath::Max(0.,A*A-Along*Along));
                const auto FootOrientation=Bones[C.Ankle].GetRotation();
                Rotate(C.Hip,FQuat::FindBetweenVectors(Knee-Root,Joint));
                Rotate(C.Knee,FQuat::FindBetweenVectors(Point(C.Ankle)-Point(C.Knee),Axis*Span-Joint));
                const auto Tilt=FQuat::Slerp(FQuat::Identity,FQuat::FindBetweenNormals(Up,C.Normal),C.Support*.80);
                Rotate(C.Ankle,Tilt*Basis*FootOrientation*Bones[C.Ankle].GetRotation().Inverse()*Basis.Inverse());
            }
        }else{
            HipAdjust=HeightAdjust[0]=HeightAdjust[1]=0;
        }
        Rotate(Index(TEXT("Spine")),FQuat(FVector::RightVector,Lean));
        Rotate(Index(TEXT("Spine2")),FQuat(FVector::UpVector,.24*Glance-.18*Place));
        Rotate(Index(TEXT("Head")),FQuat(FVector::UpVector,Glance)*FQuat(FVector::RightVector,.15*Place+.21*Scan+.025*Idle));
        // Shoulder width and rest pose differ from the legacy run cycle. Swing opposite to the advancing leg.
        const bool Sprint=W->Clip==1 && Scan<.1 && W->Ending.Hand<.1;
        SwingWeight=FMath::FInterpConstantTo(SwingWeight,Sprint?1.f:0.f,GetWorld()->GetDeltaSeconds(),7.f);
        if(SwingWeight>0){
            const int L=Index(TEXT("LeftFoot")),R=Index(TEXT("RightFoot"));
            if(Bones.IsValidIndex(L) && Bones.IsValidIndex(R)){
                const auto Delta=Stride.UnrotateVector(Point(L)-Point(R));
                const double Push=FMath::Clamp(Delta.X/72.,-1.,1.);
                for(int N=0;N<2;++N){
                    double PhaseAngle=N?Push:-Push;
                    FVector Palm(24.+21.*PhaseAngle,(N?1.:-1.)*(25.-3.*PhaseAngle),109.+14.*PhaseAngle);
                    Reach(N!=0,Palm,SwingWeight);
                }
            }
        }
        if(Scan>0){
            const auto Axis=W->GetActorQuat().UnrotateVector(W->TipPoint-W->Foot()).GetSafeNormal2D();
            const auto Side=FVector::CrossProduct(FVector::UpVector,Axis);
            const double Extend=FMath::Clamp((W->SweepDistance-118.)/49.,0.,1.);
            const FVector Center=Axis*(31.+11.*Extend)+FVector(0,0,110.-6.*Extend);
            // Align each palm to its vertical grip after the arm solve. Only the detector uses this pose.
            auto Grasp=[&](bool IsRight){
                const auto Out=Side*(IsRight?1.:-1.);
                Reach(IsRight,Center+Out*17.,Scan);
                const FString Prefix=IsRight?TEXT("RightHand"):TEXT("LeftHand");
                auto Joint=[&](const TCHAR* Name){return Index(*(Prefix+Name));};
                const int Palm=Joint(TEXT("")),Mid=Joint(TEXT("Middle1"));
                const int First=Joint(TEXT("Index1")),Last=Joint(TEXT("Pinky1"));
                if(!Bones.IsValidIndex(Palm)||!Bones.IsValidIndex(Mid)||!Bones.IsValidIndex(First)||!Bones.IsValidIndex(Last))return;
                const auto HandFrame=FRotationMatrix::MakeFromXZ(Point(Mid)-Point(Palm),Point(First)-Point(Last)).ToQuat();
                const auto TargetFrame=FRotationMatrix::MakeFromXZ(Axis,FVector::UpVector).ToQuat();
                Rotate(Palm,FQuat::Slerp(FQuat::Identity,TargetFrame*HandFrame.Inverse(),Scan));
                const FVector Curl[]={Axis*.31-Out,-Axis*.65-Out,-Axis+Out*.25};
                for(auto Digit:{TEXT("Index"),TEXT("Middle"),TEXT("Ring"),TEXT("Pinky")}){
                    int Prev=Joint(*(FString(Digit)+TEXT("1")));
                    for(int J=0;J<3;J++){
                        int Next=Joint(*(FString(Digit)+FString::FromInt(J+2)));
                        if(!Bones.IsValidIndex(Prev)||!Bones.IsValidIndex(Next))break;
                        const auto Delta=FQuat::FindBetweenVectors(Point(Next)-Point(Prev),Curl[J]);
                        Rotate(Prev,FQuat::Slerp(FQuat::Identity,Delta,Scan));
                        Prev=Next;
                    }
                }
            };
            Grasp(true);Grasp(false);
        }
        Reach(false,FMath::Lerp(FVector(29,-32,126),FVector(51,-19,84),Down),Place);
        const float Kneel=W->Survey.Down;
        if(Kneel>.0001f){
            // Preserve knee and ankle lengths while settling into an asymmetric kneel.
            const int Hips=Index(TEXT("Hips"));
            if(Bones.IsValidIndex(Hips)){
                const FVector Shift=Basis.UnrotateVector(FVector(-6,0,-48)*Kneel);
                for(int J=Hips;J<Bones.Num();J++)if(J==Hips||Ref.BoneIsChildOf(J,Hips))Bones[J].AddToTranslation(Shift);
            }
            Rotate(Index(TEXT("RightUpLeg")),FQuat(FVector::RightVector,-.22*Kneel));
            Rotate(Index(TEXT("RightLeg")),FQuat(FVector::RightVector,1.76*Kneel));
            Rotate(Index(TEXT("RightFoot")),FQuat(FVector::RightVector,-.32*Kneel));
            Rotate(Index(TEXT("LeftUpLeg")),FQuat(FVector::RightVector,-1.34*Kneel));
            Rotate(Index(TEXT("LeftLeg")),FQuat(FVector::RightVector,1.47*Kneel));
            Rotate(Index(TEXT("LeftFoot")),FQuat(FVector::RightVector,-.14*Kneel));
            Rotate(Index(TEXT("Spine")),FQuat(FVector::RightVector,.55*Kneel));
            Rotate(Index(TEXT("Head")),FQuat(FVector::RightVector,.27*Kneel));
            Reach(false,FVector(37,-19,54),Kneel);
            Reach(true,FVector(51,16,30),Kneel);
        }
        if(const float Weight=W->Ending.LeanIn;Weight>0){
            Rotate(Index(TEXT("Spine")),FQuat(FVector::RightVector,.48*Weight));
            Rotate(Index(TEXT("Spine2")),FQuat(FVector::RightVector,.24*Weight));
            Rotate(Index(TEXT("Head")),FQuat(FVector::RightVector,.21*Weight));
            Reach(true,FVector(58,14,43),Weight);
            Reach(false,FVector(24,-19,62),Weight);
        }
        if(W->Ending.Hand>0){
            float Raise=W->Ending.Current==TEXT("Face")?1.f:FMath::SmoothStep(1.45f,3.2f,W->Ending.Age);
            Reach(true,FVector(35,21,111+4*FMath::Sin(Time*2)),W->Ending.Hand);
            Reach(false,FMath::Lerp(FVector(37,-22,118),FVector(22,-18,152),Raise),W->Ending.Hand);
            Rotate(Index(TEXT("Head")),FQuat(FVector::RightVector,.27*W->Ending.Hand*(1-Raise)));
        }
    }
    Super::FinalizeBoneTransform();
    if(Apply) W->PoseEquipment();
}

void AStationWalker::PoseEquipment()
{
    Ending.Pose();
    FVector R=GetMesh()->GetSocketLocation(TEXT("mixamorig_RightHand"))-FVector(0,0,6.5);
    FVector L=GetMesh()->GetSocketLocation(TEXT("mixamorig_LeftHand"))-FVector(0,0,6.5);
    if(!Flags.IsEmpty() && PlaceTime<1){
        Flags.Last()->SetVisibility(PlaceTime>.11);
        Flags.Last()->SetWorldLocation(FMath::Lerp(L-FVector(0,0,74),MarkPos.Last(),FMath::SmoothStep(.28f,.53f,PlaceTime)));
    }
    for(auto* Part:{Probe.Get(),Stem.Get(),Grip.Get()}){
        Part->SetVisibility(ScanWeight>.01);
        // Keep the obscured-player highlight behind the instrument when the arms overlap it.
        Part->SetRenderCustomDepth(GetMesh()->bRenderCustomDepth && ScanWeight>.01);
    }
    if(ScanWeight<=.01) return;
    const FVector F=(TipPoint-Foot()).GetSafeNormal2D();
    const auto Side=FVector::CrossProduct(FVector::UpVector,F);
    const auto Yaw=F.Rotation()+FRotator(0,90,0);
    // Scanner48 has two grips 28.5 cm apart. The socket is at the wrist, behind the palm.
    const FVector Handle=(R+L)*.5+FVector(0,0,6.5)+F*7.5+Side*14.25;
    Grip->SetWorldLocationAndRotation(Handle,Yaw);
    const FVector A=Handle+F*5.7-FVector(0,0,7.6);
    const FVector B=FMath::Lerp(A+F*104.-FVector(0,0,38),TipPoint+FVector(0,0,13),ScanWeight);
    Stem->SetWorldLocationAndRotation((A+B)*.5,FRotationMatrix::MakeFromYZ(A-B,FVector::UpVector).Rotator());
    Stem->SetWorldScale3D(FVector(1,(A-B).Size()/100.,1));
    Probe->SetWorldLocationAndRotation(B-FVector(0,0,4),Yaw);
}
