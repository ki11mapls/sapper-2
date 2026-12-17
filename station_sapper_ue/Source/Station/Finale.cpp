#include "Finale.h"
#include "StationCoda.h"
#include "Components/AudioComponent.h"
#include "Kismet/GameplayStatics.h"
#include "StationMode.h"
#include "Camera/CameraComponent.h"
#include "Components/BoxComponent.h"
#include "Components/PointLightComponent.h"
#include "Components/SpotLightComponent.h"
#include "Components/SceneCaptureComponent2D.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/TextureRenderTarget2D.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Sound/SoundWave.h"
#include "UnrealClient.h"

using namespace StationData;
namespace {
const TCHAR* Phases[]={TEXT("Approach"),TEXT("DoorInspection"),TEXT("LockInspection"),TEXT("MirrorInspection"),
    TEXT("ThreatDiscovered"),TEXT("ScriptedInteraction"),TEXT("ExternalEvent"),TEXT("EntranceUnlocked"),
    TEXT("InteriorInspection"),TEXT("MissionCompleted")};
float Ease(float V){return FMath::SmoothStep(0.f,1.f,V);}
// The strand is set dressing seen only by the mirror capture.
const FVector FibreStart(14,13,99),FibreEnd(27,174,1),MirrorEye(102,-27,34);
constexpr float MirrorFov=32.f;
double FrameScale(int X,int Y){return FMath::Min(X/1920.,Y/1080.);}
FVector2D FramePosition(FVector2D Pixels,int X,int Y){
    return (Pixels-FVector2D(X,Y)*.5)/FrameScale(X,Y)+FVector2D(960,540);
}
FStationShot Gameplay(AStationWalker* W){
    FStationShot S;
    S.Aim=W->GetActorLocation();
    const float Distance=W->Perspective?W->Distance*(W->Inside?.6f:1.f):5000.f;
    const bool Rear=W->Inside && S.Aim.X>10800 && S.Aim.Y<15078;
    S.Eye=S.Aim-(Rear?FRotator(-72,-8,0):W->Inside?FRotator(-61,-14,0):FRotator(-43,-21,0)).Vector()*Distance;
    S.Fov=W->Perspective?90.f:FMath::RadiansToDegrees(2.f*FMath::Atan((W->Inside?900:1500)/(W->Zoom*2*Distance)));
    return S;
}
}
bool FInspection::Complete(const TSet<FString>& Seen) const
{
    for(const auto& Key:Required) if(!Seen.Contains(Key)) return false;
    return true;
}
bool FStationFinale::Enabled() const
{
    return W && W->Story.Events.Contains(TEXT("station_incident_reported")) &&
        W->Story.Events.Contains(TEXT("door_learned")) && W->Story.Events.Contains(TEXT("yard_reached"));
}
void FStationFinale::Setup(AStationWalker* Owner)
{
    W=Owner;
    const auto Table=Read(TEXT("inspections.json"));
    for(auto Item:Table->GetArrayField(TEXT("views"))){
        auto D=Item->AsObject();
        auto& V=Views.Add(Str(D,TEXT("id")));
        V.Id=Str(D,TEXT("id")); V.Title=Str(D,TEXT("title")); V.Mode=Str(D,TEXT("mode"));
        V.Shot.Eye=Origin+Vector(D->TryGetField(TEXT("eye")));
        V.Shot.Aim=Origin+Vector(D->TryGetField(TEXT("aim")));
        V.Shot.Fov=D->GetNumberField(TEXT("fov")); V.Shot.Seconds=D->GetNumberField(TEXT("seconds"));
        V.Interior=D->HasField(TEXT("interior")) && D->GetBoolField(TEXT("interior"));
        if(V.Interior){
            V.Center=Origin+Vector(D->TryGetField(TEXT("center")));
            V.Reach=D->GetNumberField(TEXT("reach"));
        }
        if(D->HasField(TEXT("angles"))){
            auto& A=D->GetArrayField(TEXT("angles")); V.YawLimit=A[0]->AsNumber();V.PitchLimit=A[1]->AsNumber();
        }
        if(D->HasField(TEXT("zoom"))){
            auto& A=D->GetArrayField(TEXT("zoom")); V.MinFov=A[0]->AsNumber();V.MaxFov=A[1]->AsNumber();
        }
        if(D->HasField(TEXT("spots"))) for(auto P:D->GetArrayField(TEXT("spots"))) V.Spots.Add(P->AsObject());
        if(D->HasField(TEXT("required"))) for(auto K:D->GetArrayField(TEXT("required"))) V.Required.Add(K->AsString());
    }
    const auto Paths=Read(TEXT("finale_assets.json"));
    auto* World=W->GetWorld();
    for(TActorIterator<AActor> I(World);I;++I){
        if(I->ActorHasTag(TEXT("HallLayer"))) Exterior.Add(*I);
        if(I->ActorHasTag(TEXT("Cutaway"))) I->SetActorHiddenInGame(true);
        if(I->ActorHasTag(TEXT("Block_224")) || I->ActorHasTag(TEXT("Block_225"))) I->SetActorEnableCollision(false);
    }
    for(auto K:{TEXT("Inhale"),TEXT("Resonance"),TEXT("After"),TEXT("Snip")})
        W->Sounds.Add(K,LoadObject<USoundWave>(nullptr,*Str(Paths,K)));
    auto Part=[&](const TCHAR* Key,FVector At,bool Visible=true){
        auto* C=W->Piece(Str(Paths,Key));
        C->SetWorldLocationAndRotation(Origin+At,FRotator(0,90,0));
        C->SetVisibility(Visible);
        return C;
    };
    for(auto K:{TEXT("Leaf"),TEXT("Surround"),TEXT("Padlock"),TEXT("Mirror"),TEXT("Silver"),
        TEXT("Handset"),TEXT("SewingKit"),TEXT("SnipL"),TEXT("SnipR"),TEXT("InnerPull"),TEXT("HallSigns"),TEXT("Impressions")})
        Mesh.Add(K,Part(K,FVector::ZeroVector,false));
    // Reuse a single straight section instead of the bent, segmented LooseFibre mesh.
    auto* Fibre=Part(TEXT("Yarn"),FibreStart,false);
    Mesh.Add(TEXT("LooseFibre"),Fibre);
    Fibre->SetVisibleInSceneCaptureOnly(true);
    Fibre->SetCastShadow(false);
    Fibre->SetWorldRotation((FibreEnd-FibreStart).Rotation());
    Fibre->SetWorldScale3D(FVector((FibreEnd-FibreStart).Size()/1.04,.61,.61));
    if(auto* Cloth=Fibre->CreateDynamicMaterialInstance(0)){
        Cloth->SetVectorParameterValue(TEXT("Enamel"),FLinearColor(.44f,.415f,.37f));
        Cloth->SetScalarParameterValue(TEXT("Light"),0);
    }
    // Keep the existing frayed cloth on the inner pull in shadow.
    auto* Pull=Mesh[TEXT("InnerPull")];
    const int Trim=Pull->GetMaterialIndex(TEXT("Lime"));
    if(Trim!=INDEX_NONE){
        if(auto* Cloth=Pull->CreateDynamicMaterialInstance(Trim))
            Cloth->SetVectorParameterValue(TEXT("Enamel"),FLinearColor(.09f,.074f,.046f));
    }
    // Valley owns its brick exterior as a HallLayer actor.
    if(!W->NativeValley)Mesh.Add(TEXT("HallShell"),Part(TEXT("HallShell"),-Origin,false));
    Mesh[TEXT("Padlock")]->SetWorldLocation(Origin+Rest);
    for(auto Key:{TEXT("Mirror"),TEXT("Silver")}) Mesh[Key]->SetWorldLocation(Origin+FVector(-38,-18,12));
    for(auto Key:{TEXT("HallSigns"),TEXT("Impressions")}) Mesh[Key]->SetVisibility(true);
    for(int I=0;I<32;I++) Yarn.Add(Part(TEXT("Yarn"),FVector::ZeroVector,false));
    if(!W->NativeValley)for(int I=0;I<6;I++) Grass.Add(Part(TEXT("Rushes"),Box+FVector(75*FMath::Sin(I*1.95),I%2?54:-54,0)));
    auto Block=[&](FVector P,FVector Extent){
        auto* Actor=World->SpawnActor<AActor>();
        auto* C=NewObject<UBoxComponent>(Actor); Actor->SetRootComponent(C);
        C->SetCollisionProfileName(TEXT("BlockAll")); C->InitBoxExtent(Extent);
        C->SetWorldLocation(Origin+P); C->RegisterComponent();
        return C;
    };
    Barrier=Block(FVector(1,-23,120),FVector(5,57,117));
    Block(FVector(1,58,120),FVector(5,24,117));
    auto Lamp=[&](FVector P,float Radius,float Power,FLinearColor Color){
        auto* L=NewObject<UPointLightComponent>(W);
        L->SetWorldLocation(Origin+P); L->SetAttenuationRadius(Radius);
        L->SetCastShadows(false); L->SetLightColor(Color); L->SetIntensity(Power);
        L->SetSourceRadius(15); L->RegisterComponent(); return L;
    };
    Lamp(FVector(-88,-68,205),433,1420,FLinearColor(1,.8f,.58f));
    Lamp(FVector(335,149,287),540,1480,FLinearColor(.74f,.87f,1));
    Lamp(FVector(239,-406,244),375,1320,FLinearColor(1,.77f,.48f));
    Lamp(FVector(523,-379,258),330,842,FLinearColor(.74f,.86f,1));
    Fill=Lamp(FVector(-91,58,126),116,0,FLinearColor(1,.88f,.72f));
    Flash=Lamp(Box+FVector(0,0,66),670,0,FLinearColor(1,.65f,.31f));
    Beam=NewObject<USpotLightComponent>(W);
    Beam->SetInnerConeAngle(6);Beam->SetOuterConeAngle(18);Beam->SetAttenuationRadius(310);
    Beam->SetCastShadows(false); Beam->SetLightColor(FLinearColor(1,.85f,.66f)); Beam->SetVisibility(false); Beam->RegisterComponent();
    // Load dust materials with the rest of the set, not at the instant of the flash.
    for(int I=0;I<46;I++){
        auto* C=Part(I<16?TEXT("Puff"):TEXT("Flake"),Box,false);
        C->SetCastShadow(false);
        if(I<16)Silt.Add(C->CreateDynamicMaterialInstance(0));
        Particles.Add(C);
    }
    SyncDoor();
#if !UE_BUILD_SHIPPING
    Auto=FParse::Param(FCommandLine::Get(),TEXT("FinaleTest"));
    if(Auto)W->Playback.Test=TEXT("Coda");
#endif
}
void FStationFinale::SyncDoor()
{
    if(!W || Mesh.IsEmpty())return;
    ShowHall(!W->Inside);
    for(auto Key:{TEXT("Leaf"),TEXT("InnerPull"),TEXT("Surround"),TEXT("Padlock")})
        Mesh[Key]->SetVisibility(!W->Inside);
    const FRotator Rotation(0,99*Ease(Open),0);
    for(auto Key:{TEXT("Leaf"),TEXT("InnerPull")})
        Mesh[Key]->SetWorldLocationAndRotation(Origin+FVector(-6.9,-80,0),Rotation+FRotator(0,90,0));
    Barrier->SetWorldLocationAndRotation(Origin+FVector(-6.9,-80,0)+Rotation.RotateVector(FVector(7.9,57,120)),Rotation);
}
void FStationFinale::Apply()
{
    SyncDoor();
}
void FStationFinale::Stage(Phase Next)
{
    State=Next;
    UE_LOG(LogTemp,Display,TEXT("FINALE %s at %s"),Phases[int(State)],*W->Foot().ToString());
    Apply();
}
void FStationFinale::Say(const FString& Text)
{
    if(Text.IsEmpty()) return;
    Line=Text;LineTime=FMath::Max(2.7f,.6f+Text.Len()/14.f);
    W->Story.History.Add(TEXT("Андрей    ")+Line);
}
void FStationFinale::Enter(const FString& Id)
{
    // Only the three exterior views are reachable in this chapter.
    if(Coda>=0 || Returning || !Enabled() || W->Story.Done())return;
    if(Id==TEXT("Mirror")){
        if(!MirrorReady())return;
    }else if(Id==TEXT("Lock")){
        if(Current!=TEXT("Door") || !Seen.Contains(TEXT("Lock")))return;
    }else if(Id!=TEXT("Door") || Current==TEXT("Door"))return;
    const bool FromLock=Current==TEXT("Lock");
    FString NewId=Id;
    if(!Current.IsEmpty()) OnInspection.Broadcast(Current,false);
    Current=NewId;
    if(!FromLock && Id!=TEXT("Lock"))LineTime=0;
    W->PC->SetShowMouseCursor(true);
    if(Current==TEXT("Mirror")){
        W->Sound(TEXT("Inhale"),W->Foot());
        Steering=false;Refresh=0;
    }
    auto& V=Views[Current];
    From=To; if(Blend>=1)From.Fov=Fov; To=V.Shot; Blend=0; Age=0; Hold=0; Hover.Empty(); Returning=false;
    Pitch=Yaw=0;Fov=To.Fov;
    W->GetCharacterMovement()->StopMovementImmediately();
    W->ConsumeMovementInputVector();
    W->PC->GetMousePosition(Previous.X,Previous.Y);
    if(Current==TEXT("Door")) W->Sound(TEXT("gear0"),W->Foot());
    OnInspection.Broadcast(Current,true);
    if(Current==TEXT("Door"))Stage(Phase::DoorInspection);
    if(Current==TEXT("Lock")){Stage(Phase::LockInspection);W->Sound(TEXT("metal"),Origin+Rest);}
    if(Current==TEXT("Mirror"))Stage(Phase::MirrorInspection);
}
void FStationFinale::Exit()
{
    if(Current.IsEmpty())return;
    OnInspection.Broadcast(Current,false);Current.Empty();Hover.Empty();LineTime=0;
    From=To;From.Fov=Fov;To=Gameplay(W);Fov=To.Fov;Blend=0;Returning=true; Age=0; Hold=0;
}
int FStationFinale::Examined() const
{
    int Count=0;
    for(const auto& Pair:Views) if(Pair.Value.Interior && Pair.Value.Complete(Seen))Count++;
    return Count;
}
bool FStationFinale::AllExamined() const
{
    for(const auto& Pair:Views) if(Pair.Value.Interior && !Pair.Value.Complete(Seen))return false;
    return true;
}
int FStationFinale::DoorCount() const
{
    int Count=0;
    for(const FString& Key:Views[TEXT("Door")].Required)if(Seen.Contains(Key))++Count;
    return Count;
}
bool FStationFinale::DoorComplete() const
{
    const auto& Door=Views[TEXT("Door")];
    return Door.Required.Num()==3 && Door.Complete(Seen);
}
bool FStationFinale::MirrorReady() const
{
    const bool Inspecting=(Current==TEXT("Door") && State==Phase::DoorInspection) ||
                          (Current==TEXT("Lock") && State==Phase::LockInspection);
    return Inspecting && Blend>=1 && DoorComplete() && ProgressAge>=.65f;
}
FBox2D FStationFinale::MirrorAction() const
{
    const FVector2D Corner(Current==TEXT("Lock")?1470:797,782);
    return FBox2D(Corner,Corner+FVector2D(326,66));
}
bool FStationFinale::Project(const FVector& Point,FVector2D& At) const
{
    int X=0,Y=0;
    W->PC->GetViewportSize(X,Y);
    FVector2D Pixel;
    if(X<=0 || Y<=0 || !W->PC->ProjectWorldLocationToScreen(Point,Pixel))return false;
    At=FramePosition(Pixel,X,Y);
    return true;
}
bool FStationFinale::DoorPoint(const StationData::Object& Spot,FVector2D& At,double& Radius) const
{
    const FVector P=Origin+Vector(Spot->TryGetField(TEXT("pos")));
    FVector2D Edge;
    if(!Project(P,At) || !Project(P+FVector(0,0,Spot->GetNumberField(TEXT("r"))),Edge))return false;
    Radius=FMath::Max(40.,(At-Edge).Size());
    return true;
}
bool FStationFinale::ReflectionPoint(FVector2D& At) const
{
    if(!Steering || Current!=TEXT("Mirror") || Blend<1 || Coda>=0 || !DoorComplete())return false;
    // Map the photographed detail into the square capture, then onto the moving
    // silver disk (13.8 cm UV span). Reject the rim and anything behind the lens.
    const FRotator View=Capture?Capture->GetComponentRotation():Reflection();
    const FVector Local=View.UnrotateVector(FMath::Lerp(FibreStart,FibreEnd,.08)-MirrorEye);
    if(Local.X<=0)return false;
    const FVector2D UV=FVector2D(Local.Y,Local.Z)/(Local.X*FMath::Tan(FMath::DegreesToRadians(MirrorFov*.5)));
    if(UV.SizeSquared()>.72*.72)return false;
    const auto& Glass=Mesh[TEXT("Silver")]->GetComponentTransform();
    return Project(Glass.TransformPosition(FVector(6.9*UV.X,.195,6.9*UV.Y)),At);
}
void FStationFinale::Select(FString Id)
{
    if(Current.IsEmpty() || Blend<1 || Coda>=0 || Id.IsEmpty())return;
    const auto& V=Views[Current];
    for(const auto& Spot:V.Spots)if(Str(Spot,TEXT("id"))==Id){
        if(Current==TEXT("Door") && !DoorComplete() && V.Required.Contains(Id)){
            if(!Seen.Contains(Id)){
                Seen.Add(Id);
                ProgressAge=0;
                FString Comment=Str(Spot,TEXT("line"));
                if(DoorComplete())Comment+=TEXT(" Теперь посмотрю под дверь.");
                Say(Comment);
                W->Sound(TEXT("click0"),W->Foot());
                W->Spawn=W->GetActorLocation();
                W->Checkpoint();
            }
            if(Id==TEXT("Lock"))Enter(TEXT("Lock"));
        }else if(Current==TEXT("Lock") && !Seen.Contains(Id)){
            Seen.Add(Id);Say(Str(Spot,TEXT("line")));
        }else if(Id==TEXT("Find") && State==Phase::MirrorInspection && Hover==Id){
            FVector2D Point;
            if(!ReflectionPoint(Point))return;
            Seen.Add(Id);
            Say(Str(Spot,TEXT("line")));
            Stage(Phase::ThreatDiscovered);
            W->Sound(TEXT("Inhale"),W->Foot());
            Resolve(0);
        }
        return;
    }
}
void FStationFinale::Interact()
{
    if(State==Phase::InteriorInspection && AllExamined() && W->Inside){
        if(W->Story.Start(TEXT("hall_report"))){
            Reporting=true;W->Sound(TEXT("static0"),W->Foot());
        }
        return;
    }
    if(!Nearby.IsEmpty()){
        From=To=Gameplay(W);Fov=To.Fov;
        Enter(Nearby);
    }
}
void FStationFinale::InspectInput(float Dt)
{
    if(Current.IsEmpty() || Blend<1)return;
    const auto& V=Views[Current];
    auto Key=[&](FKey K){return W->PC->WasInputKeyJustPressed(K);};
    const bool Confirm=Key(W->Shell.Binding(E48Action::Interact)) || Key(EKeys::Enter);
    if(Key(EKeys::RightMouseButton) || (Confirm && Current==TEXT("Lock") && !MirrorReady())){
        if(Current==TEXT("Door"))Exit();
        else Enter(TEXT("Door"));
        return;
    }
    Hover.Reset();
    if(Confirm && MirrorReady()){Enter(TEXT("Mirror"));return;}
    int X=0,Y=0;W->PC->GetViewportSize(X,Y);
    FVector2D Mouse;
    if(X<=0 || Y<=0 || !W->PC->GetMousePosition(Mouse.X,Mouse.Y))return;
    const FVector2D Pointer=FramePosition(Mouse,X,Y);
    const bool Click=Key(EKeys::LeftMouseButton);
    const bool Drag=!Click && W->PC->IsInputKeyDown(EKeys::LeftMouseButton);
    FVector2D Delta=(Mouse-Previous)*W->Shell.Live.Sensitivity/FrameScale(X,Y);
    Previous=Mouse;
    if(W->Shell.Live.Invert)Delta.Y=-Delta.Y;
    if(!Drag && MirrorReady() && MirrorAction().IsInside(Pointer)){
        Hover=TEXT("Mirror");
        if(Click)Enter(TEXT("Mirror"));
        return;
    }
    if(Current==TEXT("Door")){
        if(DoorComplete())return;
        double Best=1;
        for(const auto& Spot:V.Spots){
            FVector2D At;double Radius;
            if(!DoorPoint(Spot,At,Radius))continue;
            const double Score=(Pointer-At).Size()/Radius;
            if(Score<Best){Hover=Str(Spot,TEXT("id"));Best=Score;}
        }
        if(Click)Select(Hover);
    }else if(Current==TEXT("Lock")){
        if(Drag){
            Yaw=FMath::Clamp(Yaw+float(Delta.X)*.46f,-V.YawLimit,V.YawLimit);
            Pitch=FMath::Clamp(Pitch-float(Delta.Y)*.34f,-V.PitchLimit,V.PitchLimit);
        }
        Fov=FMath::Clamp(Fov-W->PC->GetInputAnalogKeyState(EKeys::MouseWheelAxis)*3,V.MinFov,V.MaxFov);
        if(FMath::Cos(FMath::DegreesToRadians(Yaw))<-.76 && FMath::Abs(Pitch)<49){
            Hover=Str(V.Spots[0],TEXT("id"));if(Click)Select(Hover);
        }
    }else if(Current==TEXT("Mirror")){
        // Drag to aim, release to leave the view steady while pointing at a detail.
        if(Drag && !Delta.IsNearlyZero()){
            Steering=true;
            Yaw=FMath::Clamp(Yaw+float(Delta.X)*.055f,-V.YawLimit,V.YawLimit);
            Pitch=FMath::Clamp(Pitch-float(Delta.Y)*.048f,-6.f,V.PitchLimit);
        }
        FVector2D At;
        if(!Drag && ReflectionPoint(At) && (Pointer-At).Size()<=40){
            Hover=TEXT("Find");
            if(Click)Select(Hover);
        }
    }
}
void FStationFinale::Update(float Dt)
{
    if(!W)return;
#if !UE_BUILD_SHIPPING
    if(!Frames && !Began && !Auto && W->GetWorld()->GetTimeSeconds()<1.f){
        FString Target;
        if(FParse::Value(FCommandLine::Get(),TEXT("Finale="),Target)) Jump(Target);
    }
#endif
    if(!Enabled()||W->Failed ||W->Paused ||W->Settings||W->Map)return;
    if(!Began){
        Began=true; Stage(Phase::Approach);
        W->Spawn=W->GetActorLocation();W->Checkpoint();
    }
    if(W->Story.Done()){
        if(State!=Phase::MissionCompleted){Reporting=false;Stage(Phase::MissionCompleted);}
        return;
    }
    if(W->Story.Radio)return;
    Age+=Dt; LineTime-=Dt;ProgressAge+=Dt;
    Animate(Dt);
    if(Coda>=0){Resolve(Dt);return;}
    if(Reporting)return;
    if(Busy()){
        InspectInput(Dt);return;
    }
    Nearby.Empty();
    FVector Relative=W->Foot()-Origin;
    if(State==Phase::InteriorInspection && W->Inside){
        float Best=1.e6;
        for(const auto& P:Views){
            const auto& V=P.Value;
            if(!V.Interior || V.Complete(Seen))continue;
            double D=FVector::Dist2D(W->Foot(),V.Center);
            if(D<V.Reach && D<Best){ Best=D;Nearby=V.Id;}
        }
    }else if(Relative.X<0 && Relative.X>-240 && FMath::Abs(Relative.Y)<134){
        if(State==Phase::Approach || State==Phase::DoorInspection)Nearby=TEXT("Door");
        if(State==Phase::EntranceUnlocked)Nearby=TEXT("Open");
    }
    if(W->Active() && W->PC->WasInputKeyJustPressed(W->Shell.Binding(E48Action::Interact))) Interact();
}

void FStationFinale::Craft(float Dt)
{
    bool Show=Current==TEXT("Kit") && Blend>.4f;
    for(auto K:{TEXT("SewingKit"),TEXT("SnipL"),TEXT("SnipR")}) Mesh[K]->SetVisibility(Show);
    for(auto* C:Yarn)C->SetVisibility(Show);
    if(!Show)return;
    const FVector Base=Origin+FVector(-85,0,110);
    Mesh[TEXT("SewingKit")]->SetWorldLocation(Base);
    FVector2D Target=Tip;
    if(Auto) Target=Age>2?FVector2D(0,0):FVector2D(5,-3);
    else if(Blend>=1){
        FVector O,D;
        if(W->PC->DeprojectMousePositionToWorld(O,D) && D.X>.01){
            auto P=O+D*((Base.X-2-O.X)/D.X)-Base;
            Target=FVector2D(FMath::Clamp(P.Y,-17.,17.),FMath::Clamp(P.Z,-9.,10.));
        }
    }
    Tip=FMath::Vector2DInterpTo(Tip,Target,Dt,18);
    bool Down=Auto?Age>2.65:W->PC->IsInputKeyDown(EKeys::LeftMouseButton);
    const float PreviousClosing=Closing;
    Closing=FMath::FInterpConstantTo(Closing,Down?1.f:0.f,Dt,Down?6.5f:4.f);
    float Y=FMath::Clamp(float(Tip.X),-13.f,13.f);
    float Z=2.1f*FMath::Square(Y/16.f);
    bool Touch=FMath::Abs(Tip.Y-Z)<2.05 && FMath::Abs(Tip.X)<13;
    Deflect=FMath::FInterpTo(Deflect,Touch?float(Tip.Y-Z)+Closing*.68f:0.f,Dt,16);
    if(Severed<0 && Touch && Closing>.86f && PreviousClosing<=.86f){
        Severed=0;Hold=Y; W->Sound(TEXT("Snip"),Base);
    }
    if(Severed>=0){Severed+=Dt;Y=Hold;}
    float Drop=Severed<0?0:Ease(Severed/.54f);
    float Sway=Severed<0?0:FMath::Sin(Severed*15)*FMath::Exp(-3*Severed);
    for(int S:{-1,1}){
        auto* C=Mesh[S<0?TEXT("SnipL"):TEXT("SnipR")];
        C->SetWorldLocationAndRotation(Base+FVector(-2.44,Tip.X+Drop*5,Tip.Y-4-Drop*6),
            FRotator(0,0,-S*(1-Closing)*18).Quaternion()*FRotator(0,90,0).Quaternion());
        auto Point=[&](float T){
            float U=FMath::Lerp(16.f*S,Y,T);
            return Base+FVector(-.7-1.6*T,U+S*T*T*(Drop*5+Sway),
                2.1f*FMath::Square(U/16)+T*T*(Deflect*(1-Drop)-Drop*6.4f+Sway*2));
        };
        for(int I=0;I<16;I++){
            auto* Strand=Yarn[(S<0?0:16)+I];
            FVector A=Point(I/16.f),D=Point((I+1)/16.f)-A;
            Strand->SetWorldLocationAndRotation(A,D.Rotation());
            Strand->SetWorldScale3D(FVector(D.Size(),1,1));
        }
    }
    if(Severed>1.65f)Exit();
}
void FStationFinale::Mirror(float Dt)
{
    const float Withdraw=Ease((Coda-1.1f)/.92f);
    const bool Show=Current==TEXT("Mirror") && Blend>.45f && Withdraw<1;
    for(auto K:{TEXT("Mirror"),TEXT("Silver"),TEXT("LooseFibre")}) Mesh[K]->SetVisibility(Show);
    Beam->SetVisibility(Show);
    if(!Show||IsRunningDedicatedServer()||FParse::Param(FCommandLine::Get(),TEXT("nullrhi")))return;
    if(!Capture){
        auto* RT=NewObject<UTextureRenderTarget2D>(W);
        RT->InitAutoFormat(1024,1024);RT->ClearColor=FLinearColor::Black;RT->UpdateResourceImmediate(true);
        auto* MID=Mesh[TEXT("Silver")]->CreateDynamicMaterialInstance(0);
        MID->SetTextureParameterValue(TEXT("Reflection"),RT);
        Capture=NewObject<USceneCaptureComponent2D>(W);
        Capture->TextureTarget=RT;Capture->CaptureSource=SCS_SceneColorHDR;
        Capture->MaxViewDistanceOverride=345;
        Capture->FOVAngle=MirrorFov;Capture->bCaptureEveryFrame=false;Capture->bCaptureOnMovement=false;
        Capture->ShowFlags.SetMotionBlur(false);Capture->ShowFlags.SetFog(false);
        Capture->RegisterComponent();

    }
    const FVector Eye=Origin+MirrorEye;
    const FRotator Look=Reflection();
    Beam->SetWorldLocationAndRotation(Eye,Look);
    Beam->SetIntensity((8400+790*FMath::Sin(.86f*Age)+Pitch*50)*(1-Withdraw));
    const float Lift=Ease((Blend-.51f)/.49f)*(1-Withdraw);
    const float Breath=W->Shell.Live.Calm?0.f:.085f*FMath::Sin(Age*2.15f);
    const FVector Centre=Origin+FVector(-23,-17,11+Breath)+FVector(-18,65,4)*(1-Lift);
    const FQuat Tilt=FRotator(Pitch*.49f+Breath,6-Yaw*.36f,-12*(1-Lift)).Quaternion();
    for(auto K:{TEXT("Mirror"),TEXT("Silver")})
        Mesh[K]->SetWorldLocationAndRotation(Centre,Tilt*FRotator(0,90,0).Quaternion());
    if((Refresh-=Dt)<=0 || !Capture->GetComponentRotation().Equals(Look,.01f)){
        Capture->SetWorldLocationAndRotation(Eye,Look);
        Capture->CaptureScene();Refresh=1.f/30;
    }
}
FRotator FStationFinale::Reflection() const
{
    // Start low on the leaf. The edges of the scan stay on the unlit back of the door.
    const FVector Aim(13,28-Yaw*1.42,57+Pitch*2.25);
    return (Aim-MirrorEye).Rotation();
}

void FStationFinale::RestoreView()
{
    for(const auto& Part:ShotOccluders)W->PC->HiddenPrimitiveComponents.Remove(Part);
    ShotOccluders.Reset();
    W->PC->SetShowMouseCursor(true);
}

void FStationFinale::Resolve(float Dt)
{
    if(Coda<0){
        Coda=0;
        OnInspection.Broadcast(Current,false);
        W->PC->SetShowMouseCursor(false);
        // The wide lens passes through the near alder cards. Exclude their foreground
        // batches from this view only, leaving the level and collision untouched.
        for(TActorIterator<AActor> It(W->GetWorld());It;++It){
            TInlineComponentArray<UInstancedStaticMeshComponent*> Parts(*It);
            for(auto* M:Parts){
                if(!M->GetStaticMesh() || !M->GetStaticMesh()->GetName().StartsWith(TEXT("SM_BlackAlder_")))continue;
                if(!M->Bounds.GetBox().IsInsideOrOn(Origin) || W->PC->HiddenPrimitiveComponents.Contains(M))continue;
                W->PC->HiddenPrimitiveComponents.Add(M);
                ShotOccluders.Add(M);
            }
        }
        W->GetCharacterMovement()->StopMovementImmediately();
        if(W->GetWorld()->AllowAudioPlayback()){
            W->FinalScore=UGameplayStatics::CreateSound2D(W,NewObject<UStationCodaVoice>(W),1.f,1.f,0.f,nullptr,false,false);
            if(W->FinalScore){
                W->FinalScore->bIsUISound=false;
                W->FinalScore->SetVolumeMultiplier(W->Shell.Live.Volume[0]*W->Shell.Live.Volume[2]);
                W->FinalScore->Play();
            }
        }
        UE_LOG(LogTemp,Display,TEXT("FINALE reflection confirmed after %.2fs, music=%d"),Age,IsValid(W->FinalScore));
    }
    const float PreviousTime=Coda;
    Coda+=Dt;
    if(PreviousTime<1.6f && Coda>=1.6f)W->Sound(TEXT("gear0"),W->Foot());
    struct FBeat { float Start, End; const TCHAR* Words; };
    static const FBeat Beats[]={
        { 5.2f, 8.5f,TEXT("Думал, тут дел на пять минут.")},
        { 8.9f,12.0f,TEXT("Видимо, задержимся.")},
        {12.8f,16.5f,TEXT("Ну ничего. Разберёмся.")},
        {19.6f,22.9f,TEXT("Людям вода нужна.")},
        {25.2f,29.3f,TEXT("Вот ради этого и работаем.")},
        {32.7f,37.5f,TEXT("Хорошее дело делаем, мужики.")}
    };
    for(const FBeat& Beat:Beats)if(PreviousTime<Beat.Start && Coda>=Beat.Start){
        Say(Beat.Words);LineTime=Beat.End-Coda;
        UE_LOG(LogTemp,Display,TEXT("FINALE thought %.2f %s"),Coda,*Line);
    }
    if(Coda>=MenuAt){
        Current.Reset();LineTime=0;
        W->Story.Events.Add(TEXT("chapter_closed"));
        Stage(Phase::MissionCompleted);
        RestoreView();
        W->Shell.MainMenu();
    }
}

void FStationFinale::WideShot()
{
    auto* C=W->View.Get();
    const float Dolly=Ease((Coda-1.25f)/4.85f);
    const float Drift=FMath::SmoothStep(2.f,TitleAt+4.f,Coda);
    const FVector LookAt=Origin+FMath::Lerp(FVector(-55,18,53),FVector(74,76,151),Drift);
    const FRotator Angle(-26-1.5*Drift,-23-5*Drift,0);
    const FVector Wide=LookAt-Angle.Vector()*(1300+2370*Drift);
    FVector Eye=FMath::Lerp(To.Eye,Wide,Dolly);
    // Clear the actor to camera right before revealing him at the edge of frame.
    const float Arc=Ease(Dolly/.105f)*(1-Ease((Dolly-.105f)/.48f));
    Eye.Y+=90*Arc;
    Eye.Z=FMath::Lerp(To.Eye.Z,Wide.Z,Dolly*(.65f+.35f*Dolly));
    FVector Aim=FMath::Lerp(To.Aim,LookAt,Dolly);
    Aim.Y+=34*Arc;
    Aim.Z+=54*Ease(Dolly/.26f)*(1-Ease((Dolly-.26f)/.68f));
    C->SetProjectionMode(ECameraProjectionMode::Perspective);
    C->SetFieldOfView(FMath::Lerp(To.Fov,39.f,Dolly));
    C->SetWorldLocationAndRotation(Eye,(Aim-Eye).Rotation());
    W->GetMesh()->SetVisibility(Dolly>.066f,true);
}
void FStationFinale::ShowHall(bool Visible)
{
    if(auto** Shell=Mesh.Find(TEXT("HallShell")))(*Shell)->SetVisibility(Visible);
    for(auto& Part:Exterior)if(Part.IsValid() && Part->IsHidden()==Visible)
        Part->SetActorHiddenInGame(!Visible);
}
void FStationFinale::Camera(float Dt)
{
    if(!W || !Began)return;
    if(Coda>=0){WideShot();return;}
    if(W->Inside){
        const bool ShowWall=Current==TEXT("Desk") && Blend>.86;
        ShowHall(ShowWall);
    }
    auto* C=W->View.Get();
    if(Pulse>=0 && Pulse<2.6){
        float Weight=Ease(Pulse/.57f)*(1-Ease((Pulse-1.42f)/1.18f));
        FVector Drift=(Origin+Box+FVector(0,0,95)-W->GetActorLocation())*(.62*Weight);
        C->AddWorldOffset(Drift);
        if(!W->Perspective)C->SetOrthoWidth((1500.f-490*Weight)/W->Zoom);
    }
    if(!W->Shell.Live.Calm && Pulse>=0 && Pulse<1.6){
        const float Amp=(1-Ease(Pulse/1.6))*5;
        C->AddWorldOffset(FVector(0,Amp*FMath::Sin(Pulse*51),Amp*FMath::Cos(Pulse*66)));
        C->AddWorldRotation(FRotator(0,0,.09*Amp*FMath::Sin(Pulse*43)));
    }
    if(Current.IsEmpty() && !Returning)return;
    Blend=FMath::Min(1.f,Blend+Dt/FMath::Max(.1f,To.Seconds));
    const float A=Ease(Blend);
    FVector Aim=FMath::Lerp(From.Aim,To.Aim,A);
    FRotator R=FMath::Lerp((From.Aim-From.Eye).Rotation(),(To.Aim-To.Eye).Rotation(),A);
    double D1=FVector::Distance(From.Aim,From.Eye),D2=FVector::Distance(To.Aim,To.Eye);
    double Width=FMath::Lerp(D1*FMath::Tan(FMath::DegreesToRadians(.5*From.Fov)),
        D2*FMath::Tan(FMath::DegreesToRadians(.5*Fov)),A);
    float Angle=FMath::Lerp(From.Fov,Fov,A);
    FVector Eye=Aim-R.Vector()*Width/FMath::Tan(FMath::DegreesToRadians(.5*Angle));
    // Keep the outside camera below the lip of the canopy during the dolly.
    if(!W->Inside && Eye.X>Origin.X-270 && Eye.Z>Origin.Z+217){
        Eye.Z=Origin.Z+217; R=(Aim-Eye).Rotation();
    }
    C->SetProjectionMode(ECameraProjectionMode::Perspective); C->SetFieldOfView(Angle);
    C->SetWorldLocationAndRotation(Eye,R);
    bool Hero=Current==TEXT("Hands")||Current==TEXT("Face");
    W->GetMesh()->SetVisibility(Hero || (Returning?Blend>.61f:Blend<.22f && D1>400),true);
    if(Returning && Blend>=1){
        Returning=false; W->CameraPos=To.Eye;
        W->GetMesh()->SetVisibility(true,true);
    }
}
void FStationFinale::Pose()
{
    if(!W||Mesh.IsEmpty())return;
    auto* Phone=Mesh[TEXT("Handset")];
    Phone->SetVisibility(Hand>.32f);
    if(Hand>.32f){
        FVector P=W->GetMesh()->GetSocketLocation(TEXT("mixamorig_LeftHand"));
        Phone->SetWorldLocationAndRotation(P+FVector(9,1,-1),FRotator(-6,92,-8));
    }
}
void FStationFinale::Animate(float Dt)
{
    if(!Current.IsEmpty() && !W->Inside && Current!=TEXT("Kit")){
        FVector P=W->Foot()-Origin;
        const FVector Stand=FVector(-98,0,0)+FVector(-48,-9,0)*Ease((Coda-2.5f)/1.2f);
        if((Stand-P).Size2D()>5)
            W->AddMovementInput((Stand-P).GetSafeNormal2D(),FMath::Min(1.,(Stand-P).Size2D()*.04),true);
        W->SetActorRotation(FMath::RInterpTo(W->GetActorRotation(),FRotator::ZeroRotator,Dt,9));
    }
    LeanIn=FMath::FInterpTo(LeanIn,Current==TEXT("Mirror") && Coda<1.9f?1.f:0.f,Dt,3.8f);
    Hand=FMath::FInterpConstantTo(Hand,(Current==TEXT("Hands")||Current==TEXT("Face"))?1.f:0.f,Dt,2);
    auto* Lock=Mesh[TEXT("Padlock")];
    const bool Detail=Current==TEXT("Lock");
    const auto P=Detail?Origin+FVector(-47,34,101):Origin+Rest;
    Lock->SetWorldLocationAndRotation(FMath::VInterpTo(Lock->GetComponentLocation(),P,Dt,9),
        FMath::RInterpTo(Lock->GetComponentRotation(),Detail?FRotator(Pitch,Yaw+90,0):FRotator(0,90,0),Dt,18));
    Fill->SetIntensity(Detail?64:Current==TEXT("Kit")?36:Hand*62);
    Craft(Dt);Mirror(Dt);
    if(Pulse<0)return;
    Pulse+=Dt;
    Flash->SetIntensity((W->Shell.Live.Calm?2400:26800)*(1-Ease(Pulse/.24f)));
    for(int I=0;I<Particles.Num();I++){
        auto* C=Particles[I];
        float A=I*2.39f, T=Pulse;
        FVector Dir(FMath::Cos(A),FMath::Sin(A),0);
        if(I<16){
            float Pct=Ease(T/(1.8f+.1f*I));
            float Size=.28f+2.86f*FMath::Sqrt(Pct);
            C->SetWorldLocationAndRotation(Origin+Box+Dir*(10+105*Pct)+FVector(0,0,25+Pct*(104+I*6)),
                FRotator(-43,-21,0).Quaternion()*FRotator(0,90,0).Quaternion());
            C->SetWorldScale3D(FVector(Size));
            Silt[I]->SetScalarParameterValue(TEXT("Density"),3.1*(1-Pct));
            C->SetVisibility(Pct<1);
        }else{
            float Rise=15+(305+I%9*27)*T-490*T*T;
            C->SetVisibility(Rise>0);
            C->SetWorldLocationAndRotation(Origin+Box+Dir*T*(100+I%7*27)+FVector(0,0,Rise),FRotator(T*411,A,T*317));
        }
    }
    for(int I=0;I<Grass.Num();I++) Grass[I]->SetWorldRotation(FRotator(0,90,(I%2?34:-34)*FMath::Sin(Pulse*12)*(1-Ease(Pulse/1.6f))));
    if(Pulse>=2.6f && State==Phase::ExternalEvent){
        Stage(Phase::EntranceUnlocked);W->Sound(TEXT("static0"),W->Foot());
        Say(TEXT("Дозор на связи. Вход свободен. Продолжайте осмотр."));
        W->Spawn=W->GetActorLocation();W->Checkpoint();
    }
    if(Pulse>=4)Pulse=-1;
}

void FStationFinale::Draw(FString& Header,FString& Body) const
{
    Header=TEXT("Насосная     /     Осмотреть вход под козырьком");
    if(State==Phase::EntranceUnlocked)Header=TEXT("Насосная     /     Вернуться к двери");
    if(State==Phase::InteriorInspection){
        Header=FString::Printf(TEXT("Машинный зал     /     Осмотрено  %d"),Examined());
        if(AllExamined())Body=W->Inside?TEXT("E    Доложить по рации"):TEXT("Вернитесь в зал для доклада");
        else{
            Body=TEXT("Осмотреть");
            for(const auto& P:Views)if(P.Value.Interior && !P.Value.Complete(Seen))Body+=TEXT("   ·   ")+P.Value.Title;
        }
    }
    if(!Nearby.IsEmpty() && Current.IsEmpty()){
        Body=Nearby==TEXT("Open")?TEXT("E    Открыть дверь"):TEXT("E    Осмотреть    •    ")+Views[Nearby].Title;
    }
    if(Pulse>=0 && Pulse<2.6f)Body=TEXT("Дозор, приём…");
    if(!Current.IsEmpty()){
        Header=Views[Current].Title;
        Body.Reset(); // Inspection controls are projected by the HUD independently of speech.
    }
    if(Body.StartsWith(TEXT("E    ")))Body=W->Shell.KeyName(E48Action::Interact)+Body.Mid(1);
    Body.ReplaceInline(TEXT("Удерживайте E,"),*(TEXT("Удерживайте ")+W->Shell.KeyName(E48Action::Interact)+TEXT(",")));
    if(LineTime>0 && Current!=TEXT("Open"))Body=Line;
}
void FStationFinale::Retry()
{
    if(!W)return;
    if(IsValid(W->FinalScore))W->FinalScore->Stop();
    if(Coda>=0)RestoreView();
    LeanIn=0;Coda=-1;ProgressAge=1;Steering=false;
    Began=Enabled();
    if(!Began){State=Phase::Approach;Seen.Reset();Open=0;Severed=-1;}
    if(State==Phase::LockInspection || State==Phase::MirrorInspection || State==Phase::ThreatDiscovered || State==Phase::ScriptedInteraction){
        State=Phase::DoorInspection;
    }
    W->GetMesh()->SetVisibility(true,true);
    Current.Empty();Returning=Reporting=false;Hand=0;LineTime=0;Pulse=-1;
    Hold=Closing=Deflect=0;Hover.Empty();Nearby.Empty();
    Beam->SetVisibility(false);
    Fill->SetIntensity(0);
    for(auto Key:{TEXT("Mirror"),TEXT("Silver"),TEXT("LooseFibre"),TEXT("Handset"),TEXT("SewingKit"),TEXT("SnipL"),TEXT("SnipR")})
        Mesh[Key]->SetVisibility(false);
    for(auto* C:Yarn)C->SetVisibility(false);
    Mesh[TEXT("Padlock")]->SetWorldLocationAndRotation(Origin+Rest,FRotator(0,90,0));
    Flash->SetIntensity(0);
    for(auto* C:Particles)C->SetVisibility(false);
    Apply();
}
void AStationWalker::Finale(FString Name)
{
#if !UE_BUILD_SHIPPING
    Ending.Jump(Name);
#endif
}
void FStationFinale::Jump(FString Name)
{
#if !UE_BUILD_SHIPPING
    int I=0;
    for(;I<UE_ARRAY_COUNT(Phases);I++)if(Name.Equals(Phases[I],ESearchCase::IgnoreCase))break;
    if(I>int(Phase::DoorInspection))return;
    W->Story=FStationStory();W->Story.Script=Read(TEXT("station.json"));
    for(auto K:{TEXT("mission_received"),TEXT("passage_resolved"),TEXT("yard_reached"),TEXT("door_learned"),TEXT("station_incident_reported")})W->Story.Events.Add(K);
    W->Story.Seen.Add(TEXT("operator")); W->Story.Seen.Add(TEXT("hello"));
    W->Failed=W->Settings=W->Map=W->Paused=false;
    W->Tool=1;W->Stage=6;
    W->Spawn=Origin+(I==0?FVector(-224,20,96):FVector(-98,0,96));
    W->SetActorLocation(W->Spawn);W->SetActorRotation(FRotator::ZeroRotator);
    W->GetCharacterMovement()->StopMovementImmediately();
    Seen.Reset();Open=0;Severed=-1;Retry();Stage(Phase(I));
    W->CameraTick(0);From=To=Gameplay(W);Fov=To.Fov;
    if(I==1)Enter(TEXT("Door"));
    W->Checkpoint();
#endif
}
