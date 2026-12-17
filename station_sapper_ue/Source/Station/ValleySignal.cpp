#include "ValleySignal.h"
#include "StationMode.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInterface.h"

namespace ValleyField
{
FIntPoint Cell(FVector2D P){return {int32(FMath::FloorToInt(P.X/480)),int32(FMath::FloorToInt(P.Y/480))};}
float Distance(FVector2D P,FVector2D A,FVector2D B)
{
    const FVector2D V=B-A;
    const double T=FMath::Clamp(((P-A)|V)/FMath::Max(1.,V.SizeSquared()),0.,1.);
    return (P-A-T*V).Size();
}
bool Matches(const FString& Name,std::initializer_list<const TCHAR*> Tokens)
{
    for(const TCHAR* T:Tokens)if(Name.Contains(T))return true;
    return false;
}
}

void FValleyField::Add(FVector2D A,FVector2D B,bool Large,float Gain,FName Site)
{
    const auto* Settings=GetDefault<UValleySignalSettings>();
    const float Radius=!Site.IsNone()?Settings->PointReach:Large?Settings->StructureReach:Settings->ScrapReach;
    const int Id=Sources.Add(FSource{A,B,Radius,Gain,Large,Site});
    FIntPoint Lo=ValleyField::Cell(A.ComponentMin(B)-FVector2D(Radius,Radius));
    FIntPoint Hi=ValleyField::Cell(A.ComponentMax(B)+FVector2D(Radius,Radius));
    for(int X=Lo.X;X<=Hi.X;X++)for(int Y=Lo.Y;Y<=Hi.Y;Y++)Grid.FindOrAdd(FIntPoint(X,Y)).Add(Id);
}

void FValleyField::Index(AActor* Actor)
{
    using ValleyField::Matches;
    const bool Off=Actor->ActorHasTag(TEXT("Signal.Off"));
    const bool Fine=Actor->ActorHasTag(TEXT("Signal.Scrap"));
    const bool Broad=Actor->ActorHasTag(TEXT("Signal.Structure"));
    float Gain=1;
    for(FName Tag:Actor->Tags){
        FString S=Tag.ToString();
        if(S.RemoveFromStart(TEXT("SignalGain=")))Gain=FMath::Clamp(FCString::Atof(*S),0.f,2.f);
    }
    if(Actor->ActorHasTag(TEXT("StationPoint"))){
        // Duplicating a TargetPoint in Valley copies its tags, not its object name.
        for(FName Tag:Actor->Tags)if(Tag.ToString().StartsWith(TEXT("Site_"))){
            if(!Off && !Fine && !Broad && Gain>0)
                PlacedSites.Add({Tag,Actor->GetFName(),FVector2D(Actor->GetActorLocation()),Gain});
            break;
        }
    }
    if(Off)return;
    TInlineComponentArray<UStaticMeshComponent*> Meshes(Actor);
    if(Meshes.IsEmpty() && (Fine||Broad)){
        FVector2D Point(Actor->GetActorLocation());
        Add(Point,Point,Broad,Gain);
    }
    if(Actor->IsHidden())return;
    for(auto* M:Meshes){
        UStaticMesh* Asset=M->GetStaticMesh();
        if(!Asset || !M->IsVisible() || M->bHiddenInGame)continue;
        const FString Id=Asset->GetName();
        // The entire yard is a single merged mesh. Keep its silhouette out of the index.
        if(Id==TEXT("Station")){
            auto Yard=[&](int X,int Y,int U,int V){Add({double(X),double(Y)},{double(U),double(V)},!Fine,Gain);};
            Yard(8850,13100,12350,13100);Yard(8850,17100,12350,17100);
            Yard(8850,13100,8850,14100);Yard(8850,14600,8850,17100);
            Yard(12350,13100,12350,13800);Yard(12350,14400,12350,17100);
            Yard(9600,13600,10200,13600);Yard(10700,14000,11800,14000);
            Yard(11800,14000,11800,16500);Yard(10700,16500,11800,16500);
            continue;
        }
        bool Small=Matches(Id,{TEXT("Bucket"),TEXT("Shovel"),TEXT("Oil_Can"),TEXT("Fasteners"),TEXT("Tire_with_disk"),
            TEXT("Scrap"),TEXT("Rebar"),TEXT("Wire"),TEXT("Stepladder"),TEXT("Hatches"),TEXT("BlindFlange"),TEXT("Wheelbarrow")});
        bool Large=Actor->ActorHasTag(TEXT("Pole"))||Matches(Id,{TEXT("Pipes"),TEXT("Electrical"),TEXT("Valves"),TEXT("Barrel"),
            TEXT("Filter"),TEXT("Truss"),TEXT("Roadster"),TEXT("Bukhanka"),TEXT("Guardrail"),TEXT("FloorGrating"),TEXT("Door48")});
        if(!Small && !Large && !Fine && !Broad && Asset->GetBounds().BoxExtent.GetMax()<490){
            for(auto* Mat:M->GetMaterials())if(Mat && Matches(Mat->GetName(),{TEXT("Steel"),TEXT("Metal"),TEXT("Iron"),TEXT("Zinc")})){
                Small=Asset->GetBounds().BoxExtent.GetMax()<70;Large=!Small;break;
            }
        }
        if(!(Fine||Broad||Small||Large))continue;
        const bool Big=Broad||(!Fine && !Small && Large);
        auto Register=[&](const FBoxSphereBounds& Bounds){
            const auto& E=Bounds.BoxExtent;
            FVector2D Axis=E.X>E.Y?FVector2D(E.X,0):FVector2D(0,E.Y);
            if(Axis.Size()<86)Axis=FVector2D::ZeroVector;
            const FVector2D Center(Bounds.Origin);
            Add(Center-Axis,Center+Axis,Big,Gain);
        };
        if(auto* Group=Cast<UInstancedStaticMeshComponent>(M)){
            FTransform T;
            for(int I=0;I<Group->GetInstanceCount();I++)if(Group->GetInstanceTransform(I,T,true))Register(Asset->GetBounds().TransformBy(T));
        }else Register(M->Bounds);
    }
}

void FValleyField::Init(AStationWalker& W)
{
    // Retain the protected opening by the van without excluding the entire west side of Valley.
    FVector2D StartCorner(W.Foot());
    for(const FVector& Sign:W.Signs)StartCorner=StartCorner.ComponentMax(FVector2D(Sign));
    TSet<FName> Used;
    auto Register=[&](const FPlacedSite& Site){
        const auto& P=Site.Position;
        if(!W.Signs.IsEmpty() && P.X<=StartCorner.X && P.Y<=StartCorner.Y)return;
        const FName Id=Used.Contains(Site.Tag)?Site.Actor:Site.Tag;
        Used.Add(Id);
        Add(P,P,false,Site.Gain,Id);
        ++PointCount;
    };
    if(W.NativeValley || !PlacedSites.IsEmpty()){
        for(const auto& Site:PlacedSites)Register(Site);
    }else{
        // Only legacy worlds without a marker layer need the original list.
        int Id=0;
        for(const auto& V:W.Scene->GetArrayField(TEXT("targets"))){
            const FName Key(*FString::Printf(TEXT("Site_%02d"),Id++));
            const auto& Data=V->AsArray();
            if(Data[1]->AsNumber()>0)Register({Key,Key,FVector2D(StationData::Vector(Data[0])),1.f});
        }
    }
    UE_LOG(LogTemp,Display,TEXT("Valley sites authored=%d active=%d identities=%d"),PlacedSites.Num(),PointCount,Used.Num());
    PlacedSites.Reset();
    int Large=0;
    for(const auto& S:Sources)Large+=S.Large;
    UE_LOG(LogTemp,Display,TEXT("Valley field points=%d scrap=%d structure=%d cells=%d"),
        PointCount,Sources.Num()-PointCount-Large,Large,Grid.Num());
}

bool FValleyField::CanSave(FVector2D At)const
{
    if(const auto* Nearby=Grid.Find(ValleyField::Cell(At))){
        for(int I:*Nearby){
            const auto& S=Sources[I];
            if(!S.Site.IsNone() && (S.A-At).SizeSquared()<FMath::Square(155.))return false;
        }
    }
    return true;
}

void FValleyField::Sample(const AStationWalker& W)
{
    Mix={};Contact=NAME_None;
    const FVector2D Foot(W.Foot()),Cursor(W.TipPoint);
    // Test the short step between frames, never a path across a teleport.
    const FVector2D From=Previous.IsSet() && (Previous.GetValue()-Foot).SizeSquared()<=FMath::Square(140.)?
        Previous.GetValue():Foot;
    Previous=Foot;
    const float Radius=GetDefault<UValleySignalSettings>()->ContactRadius;
    if(const auto* Nearby=Grid.Find(ValleyField::Cell(Foot))){
        for(int I:*Nearby){
            const auto& S=Sources[I];
            if(S.Site.IsNone())continue;
            if(ValleyField::Distance(S.A,From,Foot)<=Radius)Contact=S.Site;
            if(W.Scan){
                const float D=(Foot-S.A).Size();
                Mix.Point=FMath::Max(Mix.Point,S.Gain*(1-FMath::SmoothStep(Radius,S.Reach*.77f,D)));
            }
        }
    }
    if(!W.Scan)return;
    if(const auto* Nearby=Grid.Find(ValleyField::Cell(Cursor))){
        for(int I:*Nearby){
            const auto& S=Sources[I];
            const float D=ValleyField::Distance(Cursor,S.A,S.B);
            const float Weight=S.Gain*(1-FMath::SmoothStep(.13f*S.Reach,S.Reach,D));
            float& Channel=!S.Site.IsNone()?Mix.Point:S.Large?Mix.Structure:Mix.Scrap;
            Channel=FMath::Clamp(FMath::Max(Channel,Weight),0.f,1.f);
        }
    }
    Mix.Point=FMath::Min(1.f,Mix.Point);
}
