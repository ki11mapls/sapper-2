#pragma once
#include "Data.h"

class AStationWalker;
class UStaticMeshComponent;
class UPointLightComponent;
class USceneCaptureComponent2D;
class UBoxComponent;

enum class EStationPhase : uint8 {
    Approach, DoorInspection, LockInspection, MirrorInspection, ThreatDiscovered,
    ScriptedInteraction, ExternalEvent, EntranceUnlocked, InteriorInspection, MissionCompleted
};

// All meshes/lights belong to registered actors. Camera presets and points are local to the threshold.
struct FStationShot
{
    FVector Eye=FVector::ZeroVector, Aim=FVector::ForwardVector;
    float Fov=65,Seconds=.85f;
};
struct FInspection
{
    FString Id,Mode,Title,Line;
    FStationShot Shot;
    FVector Center;
    float Reach=0,MinFov=25,MaxFov=80,YawLimit=180,PitchLimit=65;
    TArray<StationData::Object> Spots;
    TArray<FString> Required;
    bool Interior=false;
    bool Complete(const TSet<FString>& Seen) const;
};
DECLARE_MULTICAST_DELEGATE_TwoParams(FStationInspectionEvent,const FString&,bool);
struct FStationFinale
{
    using Phase=EStationPhase;
    AStationWalker* W=nullptr;
    Phase State=Phase::Approach;
    TMap<FString,FInspection> Views;
    FStationInspectionEvent OnInspection;
    TMap<FString,UStaticMeshComponent*> Mesh;
    TArray<TWeakObjectPtr<AActor>> Exterior;
    void ShowHall(bool Visible);
    TArray<UStaticMeshComponent*> Particles,Grass,Yarn;
    FVector2D Tip=FVector2D(7,-3);
    float Closing=0,Severed=-1,Deflect=0;
    void Craft(float Dt);
    TArray<class UMaterialInstanceDynamic*> Silt;
    UBoxComponent* Barrier=nullptr;
    USceneCaptureComponent2D* Capture=nullptr;
    class USpotLightComponent* Beam=nullptr;
    UPointLightComponent *Flash=nullptr,*Fill=nullptr;
    TSet<FString> Seen;
    FString Current,Nearby,Hover,Line;
    float Age=0,Blend=0,LineTime=0,Wait=0,Open=0,Pulse=-1,Hold=0,Pitch=0,Yaw=0,Fov=60,Refresh=0;
    float Hand=0,LeanIn=0;
    static constexpr float TitleAt=39.5f, MenuAt=48.6f;
    float Coda=-1;
    float ProgressAge=1;
    bool Steering=false;
    int DoorCount() const;
    bool DoorComplete() const;
    bool MirrorReady() const;
    FBox2D MirrorAction() const;
    bool DoorPoint(const StationData::Object& Spot,FVector2D& At,double& Radius) const;
    bool ReflectionPoint(FVector2D& At) const;
    bool Project(const FVector& Point,FVector2D& At) const;
    void Resolve(float Dt);
    void WideShot();
    TArray<TWeakObjectPtr<class UPrimitiveComponent>> ShotOccluders;
    void RestoreView();
    FRotator Reflection() const;
    bool Began=false,Returning=false,Reporting=false,Auto=false;
    int Step=0,Frames=0;
    float TestTime=0;
    FVector2D Previous=FVector2D::ZeroVector;
    FStationShot From,To;
    FVector Origin=FVector(10400,15300,3030);
    FVector Box=FVector(-445,256,-25);
    FVector Rest=FVector(-13,37,97.5);
    bool Busy() const { return !Current.IsEmpty() || Returning || Reporting || (Pulse>=0 && Pulse<2.6f); }
    bool Enabled() const;
    void Setup(AStationWalker* Owner);
    void Update(float Dt);
    void Draw(FString& Header,FString& Body) const;
    void Camera(float Dt);
    void Pose();
    void Jump(FString Name);
    void Retry();
    void Test(float Dt);
    void Select(FString Id);
    void Enter(const FString& Id);
    void Exit();
    void Apply();
    void Say(const FString& Text);
    void Mirror(float Dt);
    void Animate(float Dt);
    void Stage(Phase Next);
    void InspectInput(float Dt);
    void Interact();
    void SyncDoor();
    int Examined() const;
    bool AllExamined() const;
};
