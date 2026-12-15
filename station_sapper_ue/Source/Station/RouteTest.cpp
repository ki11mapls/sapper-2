#include "StationMode.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/World.h"
#include "GameFramework/CharacterMovementComponent.h"

// Follow the same waypoints as verify_free.gd, driving the throw state machine.
void AStationWalker::RouteTest()
{
#if !UE_BUILD_SHIPPING
    static TArray<FVector> Waypoints;
    static int Current=0,Idle=0,Frame=0;
    static int Variant=FParse::Param(FCommandLine::Get(),TEXT("Alternate"))?1:0;
    if(++Frame==1){
        for(auto S:Config->GetArrayField(TEXT("stages"))){
            auto& Routes=S->AsObject()->GetArrayField(TEXT("paths"));
            for(auto V:Routes[FMath::Min(Variant,Routes.Num()-1)]->AsArray()){
                auto& XY=V->AsArray();
                Waypoints.Add(FVector(XY[1]->AsNumber()*100,XY[0]->AsNumber()*100,0));
            }
        }
        Mark(Foot(),2);
        Hit();
        Retry();
        UE_LOG(LogTemp,Display,TEXT("ROUTE reset=%d"),!Failed && Flags.IsEmpty());
    }
    if(Failed || Foot().Z < -100 || Idle>120 || Frame>32000 || Story.Done()){
        UE_LOG(LogTemp,Display,TEXT("ROUTE done=%d stage=%d step=%d failed=%d position=%s dialogue=%s"),Story.Done(),Stage,Current,Failed,*Foot().ToString(),*Story.Id);
        FPlatformMisc::RequestExit(false);
        return;
    }
    if(Story.Line){
        Story.Radio=Story.Mode==TEXT("radio");
        Story.Bands[0]=0; Story.Bands[1]=3; Story.Bands[2]=-2;
        Story.Advance(Story.Line->HasField(TEXT("choices"))?Variant:-1);
        return;
    }
    if(Current==Waypoints.Num()){
        if(Story.Events.Contains(TEXT("yard_reached"))) Story.Start(TEXT("operator"));
        Idle++;
        return;
    }
    FVector Offset=Waypoints[Current]-Foot();
    if(Offset.Size2D()<12){
        UE_LOG(LogTemp,Display,TEXT("ROUTE point=%d stage=%d"),Current,Stage);
        Current++;
        Idle=0;
        return;
    }
    for(int I:{1,4,6}) if(!Cleared.Contains(I) && FVector::Dist(Foot(),Relics[I]->GetComponentLocation())<300){
        Pointer=Relics[I]->GetComponentLocation();
        TestInput=1;
        EquipmentTick(.01f);
        TestInput=2;
        EquipmentTick(1.35f*(FVector::Dist2D(Foot(),Pointer)-65)/(ThrowRange-65));
        TestInput=3;
        EquipmentTick(.56f);
        TestInput=1;
        for(int J=0;J<PullCount;J++) EquipmentTick(.18f);
        TestInput=3;
        EquipmentTick(.56f);
        TestInput=0;
        UE_LOG(LogTemp,Display,TEXT("ROUTE throw=%d cleared=%d"),I,Cleared.Contains(I));
        if(!Cleared.Contains(I)){ FPlatformMisc::RequestExit(false); return; }
    }
    Idle=GetVelocity().Size2D()<1?Idle+1:0;
    AddMovementInput(Offset.GetSafeNormal2D());
#endif
}
