#include "StationMode.h"
#if WITH_EDITOR
#include "Editor.h"
#include "EngineUtils.h"
#include "Engine/Selection.h"
#include "Engine/StaticMeshActor.h"
#include "Engine/StaticMesh.h"
#include "Sound/SoundWave.h"
#include "Engine/TargetPoint.h"
#include "Components/BoxComponent.h"
#include "Components/CapsuleComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Landscape.h"
#include "LandscapeEditLayer.h"
#include "LandscapeInfo.h"
#include "LandscapeLayerInfoObject.h"
#include "LandscapeSplineControlPoint.h"
#include "LandscapeSplineSegment.h"
#include "LandscapeSplinesComponent.h"
#include "LandscapeEdit.h"
#include "LandscapeComponent.h"
#include "Materials/MaterialInterface.h"
#include "PhysicalMaterials/PhysicalMaterial.h"
#include "FoliageType_InstancedStaticMesh.h"
#include "InstancedFoliageActor.h"
#include "AssetRegistry/AssetRegistryModule.h"
#include "ScopedTransaction.h"
#include "UObject/SavePackage.h"

namespace ValleyEditor {
using namespace StationData;
const TCHAR* Names[]={TEXT("Grass"),TEXT("Dirt"),TEXT("Mud"),TEXT("Gravel"),TEXT("Moss"),TEXT("Concrete")};
constexpr int NX=883, NY=1261;
template<class T> T* Asset(const FString& Key,TFunction<void(T*)> Setup)
{
    FString Package=TEXT("/Game/Environment/")+Key;
    FString Name=FPaths::GetCleanFilename(Key);
    if(FPackageName::DoesPackageExist(Package)) return LoadObject<T>(nullptr,*(Package+TEXT(".")+Name));
    UPackage* Outer=CreatePackage(*Package);
    T* Obj=NewObject<T>(Outer,FName(*Name),RF_Public|RF_Standalone|RF_Transactional);
    Setup(Obj);
    Obj->PostEditChange();
    FAssetRegistryModule::AssetCreated(Obj);
    Obj->MarkPackageDirty();
    FSavePackageArgs Args;
    Args.TopLevelFlags=RF_Public|RF_Standalone;
    FString File=FPackageName::LongPackageNameToFilename(Package,FPackageName::GetAssetPackageExtension());
    return UPackage::SavePackage(Outer,Obj,*File,Args)?Obj:nullptr;
}
void Label(AActor* A,FString Name,FName Folder){
    A->SetActorLabel(Name);
    A->SetFolderPath(Folder);
    A->Tags.AddUnique(FName(*Name));
    A->MarkPackageDirty();
}
FTransform Transform(Value V){
    const auto& T=V->AsArray();
    return FTransform(FMatrix(Vector(T[1]),Vector(T[2]),Vector(T[3]),Vector(T[0])));
}
void Roads(ALandscape* Land,const Object& Data){
    Land->CreateSplineComponent();
    auto* S=Land->GetSplinesComponent();
    for(auto& Pair:Data->Values){
        const auto& Route=Pair.Value->AsArray();
        TArray<ULandscapeSplineControlPoint*> Nodes;
        for(auto V:Route){
            auto* P=NewObject<ULandscapeSplineControlPoint>(S,NAME_None,RF_Transactional);
            S->GetControlPoints().Add(P);
            const auto& A=V->AsArray();
            P->Location=S->GetComponentTransform().InverseTransformPosition(Vector(V));
            P->Width=A[3]->AsNumber();
            P->SideFalloff=65;
            P->EndFalloff=80;
            P->LayerName=TEXT("Dirt");
            P->bRaiseTerrain=P->bLowerTerrain=true;
            Nodes.Add(P);
        }
        for(int I=0;I<Nodes.Num();I++){
            auto* P=Nodes[I];
            P->Rotation=(Nodes[FMath::Min(I+1,Nodes.Num()-1)]->Location-Nodes[FMath::Max(0,I-1)]->Location).Rotation();
            if(!I) continue;
            auto* Q=Nodes[I-1];
            auto* Edge=NewObject<ULandscapeSplineSegment>(S,NAME_None,RF_Transactional);
            S->GetSegments().Add(Edge);
            Edge->LayerName=TEXT("Dirt");
            Edge->bRaiseTerrain=Edge->bLowerTerrain=true;
            Edge->Connections[0].ControlPoint=Q;
            Edge->Connections[1].ControlPoint=P;
            Edge->Connections[0].TangentLen=(P->Location-Q->Location).Size();
            Edge->Connections[1].TangentLen=-Edge->Connections[0].TangentLen;
            Q->ConnectedSegments.Add(FLandscapeSplineConnection(Edge,0));
            P->ConnectedSegments.Add(FLandscapeSplineConnection(Edge,1));
        }
    }
    S->RegisterComponent();
    S->RebuildAllSplines();
    Land->RequestSplineLayerUpdate();
}
void Decor(UWorld* W,const Object& Scene){
    auto* IFA=AInstancedFoliageActor::GetInstancedFoliageActorForLevel(W->PersistentLevel,true);
    IFA->SetFolderPath(TEXT("Environment/Foliage"));
    int Total=0;
    for(auto& Pair:Scene->GetObjectField(TEXT("instances"))->Values){
        FString Key=FString(Pair.Key);
        int N=FCString::Atoi(*Key.Mid(5));
        if(N>=0 && N<4) continue; // Retired tall shale, including the vertical spires.
        auto* Mesh=LoadObject<UStaticMesh>(nullptr,*Path(Key));
        TArray<FTransform> Instances;
        for(auto& V:Pair.Value->AsArray()){
            const FTransform T=FTransform(FRotator(0,90,0))*Transform(V);
            if(N==4 && T.GetScale3D().GetAbsMax()>1.5) continue;
            Instances.Add(T);
        }
        if(N==14 || N==15 || N==18){
            int J=0;
            for(auto& T:Instances){
                auto* A=W->SpawnActor<AStaticMeshActor>();
                A->GetStaticMeshComponent()->SetStaticMesh(Mesh);
                A->SetActorTransform(T);
                A->SetActorEnableCollision(false);
                Label(A,Key+FString::FromInt(J++),N==18?TEXT("Environment/Roads"):TEXT("Environment/Props"));
                if(N==18) A->Tags.Add(TEXT("Pole"));
            }
            continue;
        }
        if(N==16){
            for(auto& KV:Scene->GetObjectField(TEXT("nodes"))->Values)
                if(FString(KV.Key).StartsWith(TEXT("Environment/Vegetation/Fir")))
                    Instances.Add(FTransform(FRotator(0,90,0))*Transform(KV.Value->AsArray()[1]));
        }
        const TCHAR* Kind=N==16?TEXT("Fir"):N==17?TEXT("Meadow"):N==4?TEXT("Pebble"):N==5?TEXT("Stump"):TEXT("Scrub");
        auto Make=[&](FString Id,float Density,float Size){
            return Asset<UFoliageType_InstancedStaticMesh>(TEXT("Foliage/FT_")+Id,[&](auto* Type){
                Type->SetStaticMesh(Mesh);
                Type->Density=Density;
                Type->Radius=N==16?130:N==17?14:38;
                Type->GroundSlopeAngle=FFloatInterval(0,N<5?58:38);
                Type->ScaleX=FFloatInterval(Size*.78,Size*1.22);
                Type->RandomYaw=true;
                Type->AlignToNormal=N!=16;
                Type->CullDistance=FInt32Interval(6500,9000);
                Type->BodyInstance.SetCollisionProfileName(TEXT("NoCollision"));
            });
        };
        auto* Type=Make(FString(Kind)+TEXT("_")+FString::FromInt(N),N==16?4:N==17?230:N<4?6:34,1);
        FFoliageInfo* Info=nullptr;
        IFA->AddFoliageType(Type,&Info);
        TArray<FFoliageInstance> All;
        All.Reserve(Instances.Num());
        TArray<const FFoliageInstance*> Ptrs;
        for(auto& T:Instances){
            auto& Inst=All.AddDefaulted_GetRef();
            Inst.Location=T.GetLocation();
            Inst.Rotation=T.Rotator();
            Inst.DrawScale3D=FVector3f(T.GetScale3D());
            FHitResult Hit;
            if(W->LineTraceSingleByChannel(Hit,Inst.Location+FVector(0,0,180),Inst.Location-FVector(0,0,300),ECC_Visibility))
                Inst.BaseComponent=Hit.GetComponent();
            Ptrs.Add(&Inst);
        }
        Info->AddInstances(Type,Ptrs);
        Total+=Ptrs.Num();
        if(N==17){
            IFA->AddFoliageType(Make(TEXT("ShortGrass"),420,.53f));
            IFA->AddFoliageType(Make(TEXT("TallGrass"),135,1.52f));
        }
    }
    IFA->MarkPackageDirty();
    UE_LOG(LogTemp,Display,TEXT("VALLEY foliage=%d"),Total);
    int K=0;
    for(auto V:Scene->GetArrayField(TEXT("boxes"))){
        auto& A=V->AsArray();
        auto T=Transform(A[0]);
        auto Size=Vector(A[1])*50;
        auto* Block=W->SpawnActor<AActor>();
        UShapeComponent* Shape;
        if(A[2]->AsBool()){
            auto* C=NewObject<UCapsuleComponent>(Block,NAME_None,RF_Transactional);
            C->InitCapsuleSize(Size.X,Size.Z);
            Shape=C;
        }else{
            auto* C=NewObject<UBoxComponent>(Block,NAME_None,RF_Transactional);
            C->InitBoxExtent(Size);
            Shape=C;
        }
        Block->SetRootComponent(Shape);
        Block->AddInstanceComponent(Shape);
        Shape->SetMobility(EComponentMobility::Static);
        Shape->SetCollisionProfileName(TEXT("BlockAll"));
        Shape->SetWorldTransform(T);
        Shape->SetVisibility(false);
        Shape->RegisterComponent();
        Label(Block,FString::Printf(TEXT("Block_%03d"),K++),TEXT("Gameplay/Collision"));
    }
}
}
bool AStationMode::BuildValley(){
    using namespace ValleyEditor;
    UWorld* W=GEditor->GetEditorWorldContext().World();
    if(!W || TActorIterator<ALandscape>(W)) return false;
    const FString Root=FPaths::ProjectDir()/TEXT("TerrainSource");
    TArray<uint8> Raw;
    if(!FFileHelper::LoadFileToArray(Raw,*(Root/TEXT("Valley.r16"))) || Raw.Num()!=NX*NY*2) return false;
    TMap<FGuid,TArray<uint16>> Heights;
    auto& H=Heights.Add(FGuid());
    H.SetNumUninitialized(NX*NY);
    FMemory::Memcpy(H.GetData(),Raw.GetData(),Raw.Num());
    TMap<FGuid,TArray<FLandscapeImportLayerInfo>> Weights;
    auto& Layers=Weights.Add(FGuid());
    for(FString Id:Names){
        auto* PM=Asset<UPhysicalMaterial>(TEXT("Surfaces/PM_")+Id,[](auto*){});
        auto& Entry=Layers.AddDefaulted_GetRef();
        Entry.LayerName=FName(*Id);
        Entry.LayerInfo=Asset<ULandscapeLayerInfoObject>(TEXT("Layers/LI_")+Id,[&](auto* LI){
            LI->SetLayerName(FName(*Id),false);
            LI->SetPhysicalMaterial(PM,false);
            LI->SetBlendMethod(ELandscapeTargetLayerBlendMethod::PremultipliedAlphaBlending,false);
        });
        if(!Entry.LayerInfo || !FFileHelper::LoadFileToArray(Entry.LayerData,*(Root/(Id+TEXT(".r8")))) || Entry.LayerData.Num()!=NX*NY) return false;
    }
    FString JSON;
    Object Routes;
    if(!FFileHelper::LoadFileToString(JSON,*(Root/TEXT("routes.json"))) || !FJsonSerializer::Deserialize(TJsonReaderFactory<>::Create(JSON),Routes)) return false;
    auto* Mat=LoadObject<UMaterialInterface>(nullptr,TEXT("/Game/Environment/MI_Valley_Landscape.MI_Valley_Landscape"));
    if(!Mat) return false;
    auto* Land=W->SpawnActor<ALandscape>(FVector(0,0,1600),FRotator::ZeroRotator);
    Land->LandscapeMaterial=Mat;
    Land->SetActorRelativeScale3D(FVector(14000./(NX-1),20000./(NY-1),8));
    Land->Import(FGuid::NewGuid(),0,0,NX-1,NY-1,2,63,Heights,TEXT(""),Weights,ELandscapeImportAlphamapType::Additive,TArrayView<const FLandscapeLayer>());
    Label(Land,TEXT("Valley Landscape"),TEXT("Environment/Landscape"));
    Land->Tags.Add(TEXT("NativeValley"));
    auto* Info=Land->GetLandscapeInfo();
    Info->UpdateLayerInfoMap(Land);
    for(auto& E:Layers) if(!Land->HasTargetLayer(E.LayerName)) Land->AddTargetLayer(E.LayerName,FLandscapeTargetLayerSettings(E.LayerInfo));
    auto* Base=Land->GetEditLayer(0);
    if(!Base) return false;
    Base->SetLayerName(TEXT("Base_Terrain"),true);
    Base->SetLocked(true,true);
    Land->CreateLayer(TEXT("Sculpt_Details"));
    Land->CreateLayer(TEXT("Roads_Splines"),ULandscapeEditLayerSplines::StaticClass());
    Land->CreateLayer(TEXT("Swamp_Details"));
    Land->CreateLayer(TEXT("Paint_Details"));
    Roads(Land,Routes);
    Land->RequestLayersContentUpdateForceAll();
    Land->ForceUpdateLayersContent();
    Decor(W,Read(TEXT("world.json")));
    Land->MarkPackageDirty();
    return true;
}
int32 AStationMode::RetireValleyRocks(bool bApply){
    UWorld* World=GEditor->GetEditorWorldContext().World();
    if(!World || World->GetOutermost()->GetName()!=TEXT("/Game/Station/Valley") || GEditor->PlayWorld) return -1;
    auto* IFA=AInstancedFoliageActor::GetInstancedFoliageActorForLevel(World->PersistentLevel,false);
    if(!IFA) return -1;
    TArray<UFoliageType*> Types;
    int32 Count=0;
    for(auto& KV:IFA->GetFoliageInfos()){
        UFoliageType* Type=KV.Key;
        if(!Type) continue;
        for(int I=0;I<4;I++){
            if(Type->GetPathName()!=FString::Printf(TEXT("/Game/Environment/Foliage/FT_Rock_%d.FT_Rock_%d"),I,I)) continue;
            Types.Add(Type);
            Count+=KV.Value.Get().Instances.Num();
        }
    }
    UE_LOG(LogTemp,Display,TEXT("P48 shale types=%d instances=%d apply=%d"),Types.Num(),Count,int(bApply));
    if(bApply && Types.Num()){
        if(Types.Num()!=4 || Count!=679) return -1;
        IFA->Modify();
        IFA->RemoveFoliageType(Types.GetData(),Types.Num());
        IFA->MarkPackageDirty();
    }
    // The old pebble type also contains greatly stretched instances, up to 13x on Z.
    for(auto& KV:IFA->GetFoliageInfos()){
        if(!KV.Key || KV.Key->GetPathName()!=TEXT("/Game/Environment/Foliage/FT_Pebble_4.FT_Pebble_4"))continue;
        auto& Info=KV.Value.Get();
        TArray<int32> Elongated;
        for(int32 I=0;I<Info.Instances.Num();I++)
            if(Info.Instances[I].DrawScale3D.GetAbsMax()>1.5f)Elongated.Add(I);
        UE_LOG(LogTemp,Display,TEXT("P48 elongated=%d of %d"),Elongated.Num(),Info.Instances.Num());
        if(bApply && Elongated.Num()){
            IFA->Modify();
            IFA->FindInfo(KV.Key)->RemoveInstances(Elongated,true);
            IFA->MarkPackageDirty();
        }
    }
    return Count;
}

bool AStationMode::CheckValley(bool bExercise){
    auto* W=GEditor->GetEditorWorldContext().World();
    for(TActorIterator<ALandscape> It(W);It;++It){
        auto* L=*It;
        auto* S=L->GetSplinesComponent();
        UE_LOG(LogTemp,Display,TEXT("VALLEY components=%d layers=%d targets=%d roads=%d"),L->LandscapeComponents.Num(),L->GetEditLayers().Num(),L->GetTargetLayers().Num(),S?S->GetSegments().Num():0);
        for(auto* Layer:L->GetEditLayers()) UE_LOG(LogTemp,Display,TEXT("VALLEY layer=%s type=%s lock=%d"),*Layer->GetLayerName().ToString(),*Layer->GetClass()->GetName(),Layer->IsLocked());
        using namespace ValleyEditor;
        if(!S || S->GetSegments().Num()!=215 || L->GetEditLayers().Num()!=5 || L->GetTargetLayers().Num()<6 || !L->GetEditLayer(0)->IsLocked()) return false;
        for(auto& KV:L->GetTargetLayers()) UE_LOG(LogTemp,Display,TEXT("VALLEY target=%s"),*KV.Key.ToString());
        L->ForceUpdateLayersContent();
        auto* Info=L->GetLandscapeInfo();
        auto* IFA=AInstancedFoliageActor::GetInstancedFoliageActorForLevel(W->PersistentLevel,false);
        if(!IFA) return false;
        int Total=0,Based=0;
        for(auto& KV:IFA->GetFoliageInfos()){
            for(auto& Inst:KV.Value.Get().Instances){
                Total++;
                if(Inst.BaseId!=INDEX_NONE) Based++;
            }
        }
        UE_LOG(LogTemp,Display,TEXT("VALLEY instances=%d based=%d types=%d"),Total,Based,IFA->GetFoliageInfos().Num());
        if(Total<14000) return false;
        TArray<uint16> Surface;
        Surface.SetNumZeroed(NX*NY);
        {
            FLandscapeEditDataInterface Readback(Info,FGuid());
            Readback.GetHeightDataFast(0,0,NX-1,NY-1,Surface.GetData(),NX);
            FFileHelper::SaveArrayToFile(TArrayView<const uint8>((const uint8*)Surface.GetData(),Surface.Num()*2),*(FPaths::ProjectSavedDir()/TEXT("merged.r16")));
            for(FString Name:Names){
                auto* LI=L->GetTargetLayers().FindChecked(FName(*Name)).LayerInfoObj.Get();
                if(!LI || !LI->GetPhysicalMaterial()) return false;
                TArray<uint8> Samples;
                Samples.SetNumZeroed(NX*NY);
                Readback.GetWeightDataFast(LI,0,0,NX-1,NY-1,Samples.GetData(),NX);
                int Used=0;
                for(uint8 V:Samples) if(V>10) Used++;
                UE_LOG(LogTemp,Display,TEXT("VALLEY paint=%s used=%d"),*Name,Used);
                if(!Used) return false;
            }
        }
        for(auto Point:{FVector(1900,2700,100),FVector(7900,7900,1761),FVector(10900,15600,3028)}){
            FHitResult Hit;
            FCollisionQueryParams Query;
            Query.bReturnPhysicalMaterial=true;
            W->LineTraceSingleByChannel(Hit,Point+FVector(0,0,120),Point-FVector(0,0,200),ECC_Visibility,Query);
            UE_LOG(LogTemp,Display,TEXT("VALLEY z=%.2f trace=%.2f pm=%s"),L->GetHeightAtLocation(Point).Get(-9999),Hit.Location.Z,*GetNameSafe(Hit.PhysMaterial.Get()));
        }
        if(!bExercise) return true;
        FCollisionQueryParams Steps;
        Steps.bReturnPhysicalMaterial=true;
        TMap<FName,int32> Footfalls;
        for(int X=50;X<14000;X+=100) for(int Y=50;Y<20000;Y+=100){
            FHitResult Hit;
            if(W->LineTraceSingleByChannel(Hit,FVector(X,Y,4500),FVector(X,Y,-500),ECC_Visibility,Steps) && Hit.GetActor()==L)
                Footfalls.FindOrAdd(Hit.PhysMaterial.IsValid()?Hit.PhysMaterial->GetFName():NAME_None)++;
        }
        for(auto& K:Footfalls)
            UE_LOG(LogTemp,Display,TEXT("VALLEY surface=%s hits=%d"),*K.Key.ToString(),K.Value);
        if(!Footfalls.Contains(TEXT("PM_Grass")) || !Footfalls.Contains(TEXT("PM_Dirt"))) return false;
        for(FString Group:{TEXT("grass"),TEXT("dirt"),TEXT("mud"),TEXT("concrete"),TEXT("gravel"),TEXT("water")}){
            for(int I=0;I<5;I++){
                FString Id=TEXT("Audio/")+Group+FString::FromInt(I);
                auto* Wave=LoadObject<USoundWave>(nullptr,*StationData::Path(Id,TEXT("SoundWave")));
                if(!Wave || Wave->GetDuration()<=0) return false;
            }
        }
        UE_LOG(LogTemp,Display,TEXT("VALLEY 30 footstep sounds OK"));
        // Never allow these destructive checks on the actual Valley map.
        if(!W->GetPackage()->GetName().StartsWith(TEXT("/Game/ValleyChecks/"))) return false;
#if STATION_BRUSH_TEST
        extern bool TestValleyBrushes(ALandscape*,AInstancedFoliageActor*);
        if(!TestValleyBrushes(L,IFA)) return false;
#endif
        auto* Type=LoadObject<UFoliageType>(nullptr,TEXT("/Game/Environment/Foliage/FT_Meadow_17.FT_Meadow_17"));
        auto* Plants=IFA->FindInfo(Type);
        if(!Plants || !Plants->Instances.Num()) return false;
        int Last=Plants->Instances.Num();
        FFoliageInstance Copy=Plants->Instances[0];
        Copy.Location.X+=30;
        Plants->AddInstance(Type,Copy);
        if(Plants->Instances.Num()!=Last+1) return false;
        Plants->RemoveInstances(MakeArrayView(&Last,1),true);
        if(Plants->Instances.Num()!=Last) return false;
        UE_LOG(LogTemp,Display,TEXT("VALLEY add/remove OK"));
        auto* Control=S->GetControlPoints()[5].Get();
        Control->Modify();
        Control->Location.Y+=55;
        Control->Location.Z+=45;
        Control->Width+=20;
        Control->UpdateSplinePoints();
        L->RequestSplineLayerUpdate();
        L->ForceUpdateLayersContent();
        TArray<uint16> NewData;
        NewData.SetNumZeroed(NX*NY);
        {FLandscapeEditDataInterface D(Info,FGuid()); D.GetHeightDataFast(0,0,NX-1,NY-1,NewData.GetData(),NX);}
        int Modified=0;
        for(int I=0;I<Surface.Num();I++) if(FMath::Abs(int(NewData[I])-int(Surface[I]))>8) Modified++;
        UE_LOG(LogTemp,Display,TEXT("VALLEY spline modified=%d"),Modified);
        if(!Modified) return false;
        for(int I=0;I<6;I++){
            auto* LI=L->GetTargetLayers().FindChecked(Names[I]).LayerInfoObj.Get();
            int X=40+I*18;
            uint8 Pixels[81]={};
            FMemory::Memset(Pixels,230,sizeof(Pixels));
            auto Guid=L->GetEditLayer(TEXT("Paint_Details"))->GetGuid();
            {FLandscapeEditDataInterface Edit(Info,Guid); Edit.SetAlphaData(LI,X,40,X+8,48,Pixels,9);}
            FMemory::Memzero(Pixels);
            {FLandscapeEditDataInterface Edit(Info,Guid); Edit.GetWeightDataFast(LI,X,40,X+8,48,Pixels,9);}
            UE_LOG(LogTemp,Display,TEXT("VALLEY test paint=%s value=%d"),Names[I],Pixels[40]);
            if(!Pixels[40]) return false;
        }
        auto Guid=L->GetEditLayer(TEXT("Sculpt_Details"))->GetGuid();
        uint16 Patch[81]={};
        for(int Y=0;Y<9;Y++) for(int X=0;X<9;X++)
            Patch[Y*9+X]=32768+FMath::Max(0,16-(X-4)*(X-4)-(Y-4)*(Y-4))*50;
        for(int Pass=0;Pass<3;Pass++){
            if(Pass==1) Patch[40]=(Patch[31]+Patch[39]+Patch[41]+Patch[49])/4;
            if(Pass==2) for(auto& H:Patch) H=33000;
            const int Expected=Patch[40];
            {FLandscapeEditDataInterface Edit(Info,Guid); Edit.SetHeightData(52,68,60,76,Patch,9,false);}
            FMemory::Memzero(Patch);
            {FLandscapeEditDataInterface Edit(Info,Guid); Edit.GetHeightDataFast(52,68,60,76,Patch,9);}
            UE_LOG(LogTemp,Display,TEXT("VALLEY test height pass=%d value=%d"),Pass,Patch[40]);
            if(Expected!=Patch[40]) return false;
        }
        L->ForceUpdateLayersContent();
        return true;
    }
    return false;
}
int32 AStationMode::SnapSelection(){
    auto* W=GEditor->GetEditorWorldContext().World();
    FScopedTransaction Tx(NSLOCTEXT("Station","Snap","Snap Selected Actors to Landscape"));
    int Count=0;
    for(TActorIterator<ALandscape> L(W);L;++L){
        for(FSelectionIterator I(*GEditor->GetSelectedActors());I;++I){
            auto* A=Cast<AActor>(*I);
            if(!A || A->IsA<ALandscapeProxy>() || A->IsA<AInstancedFoliageActor>() || !A->GetRootComponent()) continue;
            FVector P=A->GetActorLocation();
            FBox Box=A->IsA<ATargetPoint>()?FBox(ForceInit):A->GetComponentsBoundingBox(true);
            FVector Center=Box.IsValid?Box.GetCenter():P;
            auto Z=L->GetHeightAtLocation(Center);
            if(!Z.IsSet()) continue;
            A->Modify(); A->GetRootComponent()->Modify();
            P.Z+=Z.GetValue()-(Box.IsValid?Box.Min.Z:P.Z);
            A->SetActorLocation(P);
            A->PostEditMove(true); ++Count;
        }
        break;
    }
    return Count;
}
#endif
