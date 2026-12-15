#include "StationMode.h"
#include "Components/StaticMeshComponent.h"
#include "Components/SkeletalMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "DrawDebugHelpers.h"
#include "Kismet/GameplayStatics.h"
using namespace StationData;

UStaticMeshComponent* AStationWalker::Piece(const FString& Name)
{
    auto* C=NewObject<UStaticMeshComponent>(this);
    C->SetStaticMesh(LoadObject<UStaticMesh>(nullptr,*(Name.StartsWith(TEXT("/"))?Name:Path(Name))));
    C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
    C->RegisterComponent();
    return C;
}
void AStationWalker::Mark(FVector Point,int Kind)
{
    auto* Flag=Piece(FString::Printf(TEXT("Kit%s%d"),Kind==3?TEXT("red"):TEXT("cloth"),Flags.Num()%2));
    Flag->SetWorldLocation(Point);
    Flags.Add(Flag);
    MarkPos.Add(Point);
    MarkTypes.Add(Kind);
}
void AStationWalker::ReadCursor()
{
    FVector O,D;
    bool Projected=false;
#if !UE_BUILD_SHIPPING
    if(TestFrame){
        int X,Y; PC->GetViewportSize(X,Y);
        Projected=PC->DeprojectScreenPositionToWorld(X*(TestFrame<60?.25:.75),Y*.5,O,D);
    }else
#endif
    Projected=PC->DeprojectMousePositionToWorld(O,D);
    if(!Projected || D.Z>=-.001) return;
    const FVector P=Foot();
    if(!Perspective) O+=D*((P.Z+400-O.Z)/D.Z);
    const double Reach=FMath::Clamp((P.Z-O.Z)/D.Z,0.,4000.);
    FHitResult H;
    Pointer=GetWorld()->LineTraceSingleByChannel(H,O,O+D*FMath::Max(2000.,Reach+500),ECC_Visibility,
        FCollisionQueryParams(SCENE_QUERY_STAT(StationCursor),false,this)) ? H.ImpactPoint : O+D*Reach;
    HasPointer=true;
}
void AStationWalker::EquipmentTick(float Dt)
{
    auto Key=[this](FKey K){return (TestInput==1 && K==EKeys::LeftMouseButton)||PC->WasInputKeyJustPressed(K);};
    auto Held=[this](FKey K){return PC->IsInputKeyDown(K);};
    const bool PreviousScan=Scan;
    const bool Stow=(Held(EKeys::LeftShift)||Held(EKeys::RightShift)) && GetVelocity().Size2D()>1;
    Scan=Active() && !Stow && (Tool==1||Held(EKeys::SpaceBar)||Held(EKeys::RightMouseButton));

    Hook->SetVisibility(Active() && Tool==4 && !Scan);
    Cable->SetVisibility(false);
    FVector P=Foot(),Hand=P+FVector(0,0,105)+GetActorForwardVector()*31+GetActorRightVector()*26;
    const FVector Palm=GetMesh()->GetSocketLocation(TEXT("mixamorig_RightHand"));
    if(Palm.Z>P.Z+45 && Palm.Z<P.Z+165 && FVector::Dist2D(P,Palm)<110)
        Hand=Palm-FVector(0,0,6.5);
    Hook->SetWorldLocation(Hand);
    if(!Active()) return;

    FCollisionQueryParams Params(SCENE_QUERY_STAT(StationCursor),false,this);
    FVector Aim=(Pointer-P).GetSafeNormal2D();
    if((!HasPointer && !TestInput) || FVector::Dist2D(Pointer,P)<10) Aim=GetActorForwardVector();
    if(Scan){
        float Radius=FMath::Clamp(float(FVector::Dist2D(Pointer,P)),118.f,167.f);
        SweepDistance=PreviousScan?FMath::FInterpConstantTo(SweepDistance,Radius,Dt,165):Radius;
        Sweep=PreviousScan?FMath::RInterpConstantTo(Sweep.Rotation(),Aim.Rotation(),Dt,298).Vector():Aim;
        Aim=Sweep.RotateAngleAxis(4.87*FMath::Sin(GetWorld()->TimeSeconds*2.35),FVector::UpVector);

    }
    if(!TestInput && (Phase==EThrow::Ready || Phase==EThrow::Charge)){
        FVector LookAt=HasPointer?Aim:GetVelocity().GetSafeNormal2D();
        if(!LookAt.IsNearlyZero()) SetActorRotation(FMath::RInterpTo(GetActorRotation(),LookAt.Rotation(),Dt,12));
    }
    auto Ground=[&](FVector Point)->FVector{
        FHitResult H;
        if(GetWorld()->LineTraceSingleByChannel(H,Point+FVector(0,0,190),Point-FVector(0,0,350),ECC_Visibility,Params)) return H.ImpactPoint;
        return Point;
    };
    FVector Tip=Ground(P+Aim*(Scan?SweepDistance:FMath::Clamp(FVector::Dist2D(Pointer,P),65.,138.)));
    const bool Reachable=FMath::Abs(Tip.Z-P.Z)<65 &&
        !GetWorld()->LineTraceTestByChannel(P+FVector(0,0,65),Tip+FVector(0,0,18),ECC_Visibility,Params);
    Strength=0;
    if(Scan && !Reachable){
        // Keep the tool carried in front of the body instead of targeting the top of a wall.
        TipPoint=P+Aim*118;
        SweepDistance=118;
    }
    if(Scan && Reachable){
        TipPoint=Tip;
        for(auto V:Scene->GetArrayField(TEXT("targets")))
            Strength=FMath::Max(Strength,float(1-FVector::Dist(Tip,Vector(V->AsArray()[0]))/165));
        Beep-=Dt;
        if(Strength>.03f && Beep<=0){
            Sound(TEXT("detector"),Tip);
            Beep=.75f-.65f*Strength;
        }
    }
    if(Key(EKeys::X)){
        for(int I=Flags.Num()-1;I>=0;--I) if(FVector::Dist(MarkPos[I],Tip)<100){
            if(I==Flags.Num()-1) PlaceTime=1;
            Flags[I]->DestroyComponent();
            Flags.RemoveAt(I); MarkPos.RemoveAt(I); MarkTypes.RemoveAt(I); break;
        }
    }
    if(Reachable && (Tool==2||Tool==3) && (Key(EKeys::LeftMouseButton)||Key(EKeys::F))){
        if(!GetWorld()->LineTraceTestByChannel(Hand,Tip+FVector(0,0,15),ECC_Visibility,Params)){
            if(!Flags.IsEmpty() && PlaceTime<1){
                Flags.Last()->SetVisibility(true);
                Flags.Last()->SetWorldLocation(MarkPos.Last());
            }
            Mark(Tip,Tool);
            PlaceTime=0;
            Sound(TEXT("flag0"),Tip);
        }
    }
    if(Scan || Tool!=4){ Phase=EThrow::Ready; return; }
    Clock+=Dt;
    auto Next=[this](EThrow State){ Phase=State; Clock=0; };
    if(Phase==EThrow::Ready && Key(EKeys::LeftMouseButton)){
        Next(EThrow::Charge);
        Sound(TEXT("swing0"),P);
        Pulls=0;
        Locked=-1;
    }
    FVector End=Hand;
    if(Phase==EThrow::Charge){
        Landing=Ground(P+Aim*FMath::Lerp(65.f,ThrowRange,FMath::Min(1.f,Clock/1.35f)))+FVector(0,0,18);
        if(TestInput==2 || PC->WasInputKeyJustReleased(EKeys::LeftMouseButton)){
            double Best=72;
            for(int I=0;I<Relics.Num();I++) if(!Cleared.Contains(I)){
                double D=FVector::Dist(Landing,Relics[I]->GetComponentLocation()+FVector(0,0,18));
                if(D<Best){Locked=I; Best=D;}
            }
            FVector Prev=Hand;
            bool Blocked=GetWorld()->LineTraceTestByChannel(Hand,Landing,ECC_Visibility,Params);
            for(int I=1;I<=10 && !Blocked;I++){
                float T=I*.1f;
                FVector B=FMath::Lerp(Hand,Landing,T)+FVector(0,0,90*FMath::Sin(PI*T));
                Blocked=GetWorld()->LineTraceTestByChannel(Prev,B,ECC_Visibility,Params);
                Prev=B;
            }
            if(Blocked) Next(EThrow::Ready);
            else { Next(EThrow::Flight); Sound(TEXT("throw0"),Hand); }
        }
    }
    if(Phase==EThrow::Flight){
        float T=FMath::Min(Clock/.55f,1.f);
        End=FMath::Lerp(Hand,Landing,T)+FVector(0,0,90*FMath::Sin(PI*T));
        if(T>=1){ Next(Locked>=0?EThrow::Pull:EThrow::Return); Sound(TEXT("land0"),End); }
    }else if(Phase==EThrow::Pull){
        End=Landing;
        if(Key(EKeys::LeftMouseButton)||Key(EKeys::MouseScrollDown)){ Pulls++; Effort=1; Sound(TEXT("tug0"),End); }
        if(Pulls>=PullCount || Clock>=3.2f){Next(EThrow::Return);Sound(TEXT("rope0"),End);}
    }else if(Phase==EThrow::Return){
        End=FMath::Lerp(Landing,Hand,FMath::SmoothStep(0.f,.55f,Clock));
        if(Clock>=.55f){
            if(Pulls>=PullCount && Locked>=0){
                Relics[Locked]->SetVisibility(false);
                Cleared.Add(Locked);
                Sound(TEXT("hook_blast"),Landing);
            }
            Next(EThrow::Ready);
        }
    }
    Hook->SetWorldLocation(End);
    if(FVector::Dist(Hand,End)>2){ Cable->SetVisibility(true); Cable->SetWorldLocation((Hand+End)*.5); Cable->SetWorldRotation(FRotationMatrix::MakeFromZ(End-Hand).Rotator()); Cable->SetWorldScale3D(FVector(.032,.032,FVector::Dist(Hand,End)/100)); }
}
void AStationWalker::Checkpoint()
{
    SavedStory=Story;
    SavedCleared=Cleared;
    SavedPos=MarkPos;
    SavedTypes=MarkTypes;
}
void AStationWalker::Hit()
{
    if(Immune||Failed) return;
    Failed=true;
    if(PC && PC->PlayerCameraManager)
        PC->PlayerCameraManager->StartCameraFade(.82f,0.f,.55f,FLinearColor(.51f,.35f,.2f),false,false);
    Phase=EThrow::Ready;
    Delay=Config->GetNumberField(TEXT("retry_delay"));
    Sound(TEXT("blast"),Foot());
}
void AStationWalker::Retry()
{
    Story=SavedStory;
    Cleared=SavedCleared;
    for(int I=0;I<Relics.Num();I++) Relics[I]->SetVisibility(!Cleared.Contains(I));
    for(auto C:Flags) C->DestroyComponent();
    Flags.Reset(); MarkPos.Reset(); MarkTypes.Reset();
    for(int I=0;I<SavedPos.Num();I++) Mark(SavedPos[I],SavedTypes[I]);
    PlaceTime=1; Scan=false; ScanWeight=0;
    Failed=false; Tool=4; Phase=EThrow::Ready;
    SetActorLocation(Spawn);
    CameraTick(0);
}
void AStationWalker::MissionTick(float Dt)
{
    FVector P=Foot();
    bool East=Cleared.Contains(0)||Cleared.Contains(1)||Cleared.Contains(2);
    bool Front=Cleared.Contains(3)||Cleared.Contains(4)||Cleared.Contains(5);
    bool Service=Cleared.Contains(6);
    bool Yard=(Front||Service)&&P.Y>=13100&&P.Y<=17100&&P.X>=8865&&P.X<=12335;
    if(Yard && Service && (!Front || P.X>10600)) Story.Events.Add(TEXT("service"));
    Story.Update(Dt,P,Stage,Yard,East);
    if(Stage==0 && Story.Events.Contains(TEXT("mission_received")) && !SavedStory.Events.Contains(TEXT("mission_received"))) Checkpoint();
    if(!Active()) return;
    for(auto T:Targets){
        if(Shapes) DrawDebugSphere(GetWorld(),T,53,10,FColor::Red);
        if(FVector::Dist(P,T)<65) Hit();
    }
    for(int I=0;I<Relics.Num();I++) if(!Cleared.Contains(I) && FVector::Dist(P,Relics[I]->GetComponentLocation())<70) Hit();
    if(Failed || Phase!=EThrow::Ready || Immune) return;
    for(int I=Goals.Num()-2;I>=Stage;--I) if(FVector::Dist(P,Goals[I])<100*Config->GetNumberField(TEXT("arrival"))){
        Spawn=Goals[I]+FVector(0,0,96);
        Stage=I+1;
        Checkpoint();
        break;
    }
}
