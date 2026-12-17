#pragma once
#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "GameFramework/Character.h"
#include "Blueprint/UserWidget.h"
#include "Story.h"
#include "Finale.h"
#include "Parallel48.h"
#include "Components/SkeletalMeshComponent.h"
#include "ValleySignal.h"
#include "StationMode.generated.h"

UCLASS()
class UStationBody : public USkeletalMeshComponent
{
    GENERATED_BODY()
public:
    virtual void FinalizeBoneTransform() override;
private:
    float HipAdjust=0,HeightAdjust[2]={0,0},SwingWeight=0;
};

UCLASS()
class AStationMode : public AGameModeBase
{
    GENERATED_BODY()
public:
    AStationMode();
#if WITH_EDITOR
    UFUNCTION(BlueprintCallable,Category="Import")
    static bool BuildValley();
    UFUNCTION(BlueprintCallable,Category="Import")
    static bool FinishValley();
    UFUNCTION(BlueprintCallable,Category="Import")
    static bool CheckValley(bool bExercise);
    UFUNCTION(BlueprintCallable,Category="Import")
    static int32 RetireValleyRocks(bool bApply);
    UFUNCTION(BlueprintCallable,Category="Import")
    static int32 SnapSelection();
    UFUNCTION(BlueprintCallable,Category="Import")
    static bool SetupLocomotion(class UAnimBlueprint* Blueprint);
#endif
    virtual void InitGame(const FString& MapName,const FString& Options,FString& Error) override;
};

UCLASS()
class UStationPanel : public UUserWidget
{
    GENERATED_BODY()
public:
    virtual void NativeOnInitialized() override;
    virtual FReply NativeOnKeyDown(const FGeometry&,const FKeyEvent&) override;
    virtual FReply NativeOnMouseButtonDown(const FGeometry&,const FPointerEvent&) override;
    virtual FReply NativeOnMouseButtonUp(const FGeometry&,const FPointerEvent&) override;
    virtual FReply NativeOnMouseMove(const FGeometry&,const FPointerEvent&) override;
    virtual FReply NativeOnMouseWheel(const FGeometry&,const FPointerEvent&) override;
    bool Pointer(const FGeometry&,const FPointerEvent&,bool,bool);
    int32 Starting=0;
    FString Top,Body,Who;
    F48Feed Feed;
    UPROPERTY() TArray<TObjectPtr<class UTexture2D>> Equipment;
    virtual int32 NativePaint(const FPaintArgs&,const FGeometry&,const FSlateRect&,FSlateWindowElementList&,int32,const FWidgetStyle&,bool) const override;
};

UCLASS()
class AStationWalker : public ACharacter
{
    GENERATED_BODY()
public:
    AStationWalker(const FObjectInitializer& Init);
    virtual void BeginPlay() override;
    virtual void EndPlay(const EEndPlayReason::Type EndPlayReason) override;
    virtual void Tick(float DeltaSeconds) override;
    virtual void SetupPlayerInputComponent(UInputComponent* Input) override;
    UPROPERTY(EditDefaultsOnly,Category="Interface|Dialogue",meta=(ClampMin="320",ClampMax="480")) float BubbleWidth=418.f;
    UPROPERTY(EditDefaultsOnly,Category="Interface|Dialogue",meta=(ClampMin="19",ClampMax="24")) float DialoguePixels=22.f;
    UPROPERTY(EditDefaultsOnly,Category="Interface|Dialogue",meta=(ClampMin="0.15",ClampMax="0.25")) float ScrollSeconds=.21f;
    UPROPERTY(EditDefaultsOnly,Category="Interface") FLinearColor PanelInk=FLinearColor::FromSRGBColor(FColor(30,28,25,210));
    UPROPERTY(EditDefaultsOnly,Category="Interface") FLinearColor PanelAccent=FLinearColor::FromSRGBColor(FColor(235,178,112));
    UPROPERTY(EditAnywhere) float WalkSpeed=179.52f;
    UPROPERTY(EditAnywhere) float SprintSpeed=430;
    UPROPERTY(EditAnywhere) float FollowRate=14;
    UPROPERTY(EditAnywhere) float Zoom=1.5;
    UPROPERTY(VisibleAnywhere) TObjectPtr<class UCameraComponent> View;
    UPROPERTY(VisibleAnywhere) TObjectPtr<class USpotLightComponent> Torch;
    UPROPERTY() TObjectPtr<UStationPanel> Panel;
    UPROPERTY() TObjectPtr<class UTexture2D> Poster;
    UPROPERTY() TObjectPtr<class UAudioComponent> TitleAudio;
    UPROPERTY() TObjectPtr<class UInputMappingContext> Mapping;
    UPROPERTY() TArray<TObjectPtr<class UInputAction>> Directions;
    UPROPERTY() TObjectPtr<class UAudioComponent> Tone;
    UPROPERTY() TObjectPtr<UValleyVoice> Voice;
    FValleyField Field;
    float ReleaseTime=0,Recovery=0;
    bool PopPending=false;
    void Recover(float Dt);
    UPROPERTY() TObjectPtr<class UAudioComponent> FrontAudio;
    UPROPERTY() TObjectPtr<class UAudioComponent> FinalScore;
    void Remap();
    F48Shell Shell;
    F48Survey Survey;
    F48Snapshot Saved48;
    F48Test Playback;
    void Save48();
    bool Load48(bool Apply);
    FString Slot48() const;
    void StopTone();
    UPROPERTY() TArray<TObjectPtr<class UAnimSequence>> Clips;
    UPROPERTY() TObjectPtr<class UAnimMontage> Motion;
    bool UseGraph=false;
    bool Scan=false,HasPointer=false,Sprinting=false;
    FVector Sweep=FVector::ForwardVector,TipPoint=FVector::ZeroVector;
    float LegYaw=0;
    float SweepDistance=145,ScanWeight=0,PlaceTime=1,RestTime=0;
    void UpdatePose(float Dt,float Speed);
    void PoseEquipment();
    void ReadCursor();
    void ControlTest();
    int TestFrame=0;
    UPROPERTY() TObjectPtr<UStaticMeshComponent> Grip;
    int Page=0,Scroll=0,Drag=-1;
    bool OpenLast=false,PuzzleLast=false;
    void RadioInput(float Dt);
    UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Flags;
    UPROPERTY() TObjectPtr<UStaticMeshComponent> Probe;
    UPROPERTY() TObjectPtr<UStaticMeshComponent> Stem;
    UPROPERTY() TObjectPtr<class UHierarchicalInstancedStaticMeshComponent> Poles;
    UPROPERTY() TObjectPtr<APlayerController> PC;
    StationData::Object Scene,Config;
    FStationStory Story,SavedStory;
    TArray<FVector> Goals,MarkPos,SavedPos;
    TArray<FVector> Signs;
    TArray<int> MarkTypes,SavedTypes;
    FVector Spawn,Pointer,CameraPos;
    int Stage=0,Tool=1,Look=0,Clip=-1;
    float RunTime=0,Delay=0,Step=0,Beep=0,Strength=0,Distance=500;
    bool Failed=false,Paused=false,Map=false,Debug=false,Immune=false,Shapes=false,ShowSignal=false,Perspective=false,Settings=false,Inside=false;
    void Move(const struct FInputActionValue& Value,FVector Direction);
    void InputTick(float Dt);
    void CameraTick(float Dt);
    void Light(int Index);
    TWeakObjectPtr<class UExponentialHeightFogComponent> ValleyMist;
    void UpdateMist(bool Vista);
    void EquipmentTick(float Dt);
    void MissionTick(float Dt);
    void HUDTick();
    void Checkpoint();
    void Retry();
    void Hit();
    void Mark(FVector Point,int Kind);
    void Sound(const FString& Key,FVector At);
    void Mix(float Dt,float Speed);
    UPROPERTY() TArray<TObjectPtr<class UAudioComponent>> Beds;
    UPROPERTY() TMap<FString,TObjectPtr<class USoundWave>> Sounds;
    TArray<uint8> Surfaces;
    TMap<FString,int> LastVariant;
    FString LastLine;
    bool WasRadio=false;
    float Creak=5;
    UPROPERTY() TObjectPtr<UStationBody> Watchman;
    UPROPERTY() TObjectPtr<UStationBody> Medic;
    UPROPERTY() TObjectPtr<UStationBody> Bato;
    void InitCast();
    void PlaceCast();
    void StepAnimation(float Dt,float Speed);
    void DirectOperator(float Dt);
    float TorsoYaw=0,HeadYaw=0,GestureTime=0,Inhale=0;
    FString LastGesture;
    int GestureLine=-1;
    UPROPERTY() TObjectPtr<UStaticMeshComponent> Bike;
    UPROPERTY() TObjectPtr<UStaticMeshComponent> Boards;
    bool NativeValley=false;
    UPROPERTY() TArray<TObjectPtr<AActor>> LinePosts;
    TMap<FName,FVector> Anchors;
    FVector Anchor(FName Key,FVector Default) const {const auto* P=Anchors.Find(Key); return P?*P:Default;}
    void Populate();
    void RouteTest();
    FStationFinale Ending;
    UFUNCTION(Exec) void Finale(FString Name);
    UStaticMeshComponent* Piece(const FString& Name);
    FVector Foot() const { return GetActorLocation()-FVector(0,0,90); }
    bool Active() const { return !(Shell.Consumes()||Survey.Busy()||Paused||Failed||Map||Settings||Story.Locked()||(Panel && Panel->Feed.Dialogue.Fade>0)||Ending.Busy()); }
};
