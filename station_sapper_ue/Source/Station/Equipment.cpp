#include "StationMode.h"
#include "Components/AudioComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Components/SkeletalMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "GameFramework/CharacterMovementComponent.h"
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
    if(Playback.Test==TEXT("SignalDemo"))return;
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
    auto Key=[this](FKey K){return PC->WasInputKeyJustPressed(K);};
    auto Held=[this](FKey K){return PC->IsInputKeyDown(K);};
    const bool PreviousScan=Scan;
    const bool Stow=(Shell.Live.ToggleRun?Shell.Running:Held(Shell.Binding(E48Action::Run))||Held(EKeys::RightShift)) && GetVelocity().Size2D()>1;
    Scan=Active() && !Stow && (Tool==1||Held(EKeys::SpaceBar)||Held(EKeys::RightMouseButton));

    FVector P=Foot(),Hand=P+FVector(0,0,105)+GetActorForwardVector()*31+GetActorRightVector()*26;
    const FVector Palm=GetMesh()->GetSocketLocation(TEXT("mixamorig_RightHand"));
    if(Palm.Z>P.Z+45 && Palm.Z<P.Z+165 && FVector::Dist2D(P,Palm)<110)
        Hand=Palm-FVector(0,0,6.5);
    if(!Active()) return;

    FCollisionQueryParams Params(SCENE_QUERY_STAT(StationCursor),false,this);
    FVector Aim=(Pointer-P).GetSafeNormal2D();
    if(!HasPointer || FVector::Dist2D(Pointer,P)<10) Aim=GetActorForwardVector();
    if(Scan){
        float Radius=FMath::Clamp(float(FVector::Dist2D(Pointer,P)),118.f,167.f);
        SweepDistance=PreviousScan?FMath::FInterpConstantTo(SweepDistance,Radius,Dt,165):Radius;
        Sweep=PreviousScan?FMath::RInterpConstantTo(Sweep.Rotation(),Aim.Rotation(),Dt,298).Vector():Aim;
        Aim=Sweep.RotateAngleAxis(4.87*FMath::Sin(GetWorld()->TimeSeconds*2.35),FVector::UpVector);

    }
    const FVector LookAt=HasPointer?Aim:GetVelocity().GetSafeNormal2D();
    if(!LookAt.IsNearlyZero())SetActorRotation(FMath::RInterpTo(GetActorRotation(),LookAt.Rotation(),Dt,12));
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
        Strength=Survey.Strength;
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
            if(Tool==3 && Survey.GuideLeft>0){
                Survey.GuideMarked=true;
                Survey.GuideLeft=FMath::Min(Survey.GuideLeft,4.f);
            }
            PlaceTime=0;
            Sound(TEXT("flag0"),Tip);
        }
    }
}
void AStationWalker::Checkpoint()
{
    SavedStory=Story;
    SavedPos=MarkPos;
    SavedTypes=MarkTypes;
    Saved48.Tool=Tool;Saved48.Stage=Stage;Saved48.Examined=Ending.Seen;Saved48.Phase=Ending.State;
    Saved48.Door=Ending.Open;Saved48.Cut=Ending.Severed;Saved48.Ready=true;
    Save48();
}
void AStationWalker::Hit()
{
    if(Immune || Failed || Shell.Consumes() || !Saved48.Ready)return;
    Failed=true;Recovery=0;PopPending=true;
    Scan=Sprinting=Shell.Running=false;
    ConsumeMovementInputVector();
    GetCharacterMovement()->StopMovementImmediately();
    Shell.AwaitDeparture=false;Shell.TitleAge=5.56f;
    if(IsValid(TitleAudio))TitleAudio->FadeOut(.06f,0.f);
    UE_LOG(LogTemp,Display,TEXT("Valley reset stage=%d contact=%s pos=%s"),Stage,*Field.Contact.ToString(),*Foot().ToString());
}
void AStationWalker::Recover(float Dt)
{
    const float Previous=Recovery;
    Recovery+=Dt;
    if(Previous<.66f && Recovery>=.66f){
        // Keep dialogue/choice progress made while walking since the last landmark.
        const FStationStory Before=Story;
        const int StageBefore=Stage;
        Retry();
        if(StageBefore==Stage && !Before.Locked() && !Ending.Began)Story=Before;
        Failed=true;
    }
    ConsumeMovementInputVector();
    Mix(Dt,0);
    if(Recovery>=1.94f){
        Failed=false;RunTime=0;
        PC->FlushPressedKeys();
        HUDTick();
        UE_LOG(LogTemp,Display,TEXT("Valley restored stage=%d seconds=%.2f tool=%d pos=%s"),Stage,Recovery,Tool,*Foot().ToString());
    }
}
void AStationWalker::Retry()
{
    if(!Saved48.Ready)return;
    Story=SavedStory;Stage=Saved48.Stage;
    Ending.State=Saved48.Phase;Ending.Seen=Saved48.Examined;Ending.Open=Saved48.Door;Ending.Severed=Saved48.Cut;
    for(auto C:Flags) C->DestroyComponent();
    Flags.Reset();MarkPos.Reset();MarkTypes.Reset();
    for(int I=0;I<SavedPos.Num();I++)Mark(SavedPos[I],SavedTypes[I]);
    PlaceTime=1;Scan=false;ScanWeight=0;OpenLast=false;
    Story.Radio=false;Failed=Map=Settings=Shell.Running=false;
    Tool=Saved48.Tool;HasPointer=false;Inside=false;
    Field.Mix={};Field.Previous.Reset();Field.Contact=NAME_None;Strength=Step=RunTime=0;
    ConsumeMovementInputVector();
    GetCharacterMovement()->StopMovementImmediately();
    SetActorLocation(Spawn,false,nullptr,ETeleportType::TeleportPhysics);
    Panel->Feed=F48Feed{};
    Ending.Retry();Survey.Reset();StopTone();CameraTick(0);HUDTick();
}
void AStationWalker::MissionTick(float Dt)
{
    const FVector P=Foot();
    const bool Yard=Stage==6 && Survey.Cleared() && P.Y>=13100 && P.Y<=17100 && P.X>=8865 && P.X<=12335;
    // Remember the entrance once. Walking across the yard must not change the conversation.
    if(Yard && !Story.Events.Contains(TEXT("yard_reached")) &&
       FVector::DistSquared2D(P,Survey.ServiceGate)<FVector::DistSquared2D(P,Survey.MainGate))
        Story.Events.Add(TEXT("service"));
    // Continue evaluating triggers. Start the reading clock only after the location card.
    const bool Title=Shell.TitleAge>=0 && Shell.TitleAge<5.24f && Story.Mode==TEXT("hud");
    Story.Update(Title?0.f:Dt,P,Stage,Yard,Survey.Cleared());
    if(Stage==0 && Story.Events.Contains(TEXT("mission_received")) && !SavedStory.Events.Contains(TEXT("mission_received"))){
        Tool=1;Checkpoint();
    }
    Survey.Tick(Dt);
}
