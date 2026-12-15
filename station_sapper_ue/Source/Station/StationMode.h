#pragma once
#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "GameFramework/Character.h"
#include "Blueprint/UserWidget.h"
#include "Story.h"
#include "StationMode.generated.h"

UCLASS()
class AStationMode : public AGameModeBase
{
    GENERATED_BODY()
public:
    AStationMode();
#if WITH_EDITOR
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
    class UTextBlock* Header=nullptr;
    class UTextBlock* Message=nullptr;
    class UTextBlock* Speaker=nullptr;
    class UTextBlock* Prompt=nullptr;
    class UTextBlock* Journal=nullptr;
    class UBorder* Transcript=nullptr;
    TArray<class UTextBlock*> Labels;
    virtual int32 NativePaint(const FPaintArgs&,const FGeometry&,const FSlateRect&,FSlateWindowElementList&,int32,const FWidgetStyle&,bool) const override;
};

UCLASS()
class AStationWalker : public ACharacter
{
    GENERATED_BODY()
public:
    AStationWalker();
    virtual void BeginPlay() override;
    virtual void Tick(float DeltaSeconds) override;
    virtual void SetupPlayerInputComponent(UInputComponent* Input) override;
    UPROPERTY(EditAnywhere) float WalkSpeed=179.52f;
    UPROPERTY(EditAnywhere) float SprintSpeed=430;
    UPROPERTY(EditAnywhere) float FollowRate=14;
    UPROPERTY(EditAnywhere) float Zoom=1.5;
    UPROPERTY(EditAnywhere) float ThrowRange=550;
    UPROPERTY(EditAnywhere) int PullCount=3;
    UPROPERTY(VisibleAnywhere) TObjectPtr<class UCameraComponent> View;
    UPROPERTY(VisibleAnywhere) TObjectPtr<class USpotLightComponent> Torch;
    UPROPERTY() TObjectPtr<UStationPanel> Panel;
    UPROPERTY() TObjectPtr<class UInputMappingContext> Mapping;
    UPROPERTY() TArray<TObjectPtr<class UAnimSequence>> Clips;
    UPROPERTY() TObjectPtr<class UAnimMontage> Motion;
    bool UseGraph=false;
    UPROPERTY() TArray<TObjectPtr<class UStaticMeshComponent>> Relics;
    UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Flags;
    UPROPERTY() TObjectPtr<UStaticMeshComponent> Hook;
    UPROPERTY() TObjectPtr<UStaticMeshComponent> Cable;
    UPROPERTY() TObjectPtr<UStaticMeshComponent> Probe;
    UPROPERTY() TObjectPtr<UStaticMeshComponent> Stem;
    UPROPERTY() TObjectPtr<class UHierarchicalInstancedStaticMeshComponent> Poles;
    UPROPERTY() TObjectPtr<APlayerController> PC;
    StationData::Object Scene,Config;
    FStationStory Story,SavedStory;
    TArray<FVector> Goals,Targets,MarkPos,SavedPos;
    TArray<FVector> Signs;
    TArray<int> MarkTypes,SavedTypes;
    TSet<int> Cleared,SavedCleared;
    FVector Spawn,Pointer,Landing,CameraPos;
    int Stage=0,Tool=4,Look=0,Clip=-1,Locked=-1,Pulls=0;
    float RunTime=0,Delay=0,Clock=0,Step=0,Beep=0,Strength=0,Distance=500;
    bool Failed=false,Paused=false,Map=false,Debug=false,Immune=false,Shapes=false,ShowSignal=false,Perspective=false,Settings=false,Inside=false;
    enum class EThrow { Ready, Charge, Flight, Pull, Return };
    EThrow Phase=EThrow::Ready;
    void Move(const struct FInputActionValue& Value,FVector Direction);
    void InputTick(float Dt);
    void CameraTick(float Dt);
    void Light(int Index);
    void EquipmentTick(float Dt);
    int TestInput=0;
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
    float RadioNoise=0,Creak=5;
    UPROPERTY() TObjectPtr<UStaticMeshComponent> OperatorBody;
    UPROPERTY() TObjectPtr<UStaticMeshComponent> Bike;
    UPROPERTY() TObjectPtr<UStaticMeshComponent> Boards;
    void Populate();
    void RouteTest();
    UStaticMeshComponent* Piece(const FString& Name);
    FVector Foot() const { return GetActorLocation()-FVector(0,0,90); }
    bool Active() const { return !(Paused||Failed||Map||Settings||Story.Locked()); }
};
