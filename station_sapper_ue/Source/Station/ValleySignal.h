#pragma once
#include "CoreMinimal.h"
#include "Engine/DeveloperSettings.h"
#include "Sound/SoundWaveProcedural.h"
#include <atomic>
#include "ValleySignal.generated.h"

UCLASS(Config=Game,DefaultConfig,meta=(DisplayName="48 Parallel • Valley signals"))
class UValleySignalSettings : public UDeveloperSettings
{
    GENERATED_BODY()
public:
    UPROPERTY(Config, EditAnywhere, Category="Points", meta=(ClampMin="24",ClampMax="65")) float ContactRadius=45;
    UPROPERTY(Config, EditAnywhere, Category="Points", meta=(ClampMin="220",ClampMax="400")) float PointReach=266;
    UPROPERTY(Config, EditAnywhere, Category="Sound", meta=(ClampMin="0.5",ClampMax="1.5")) float PulseSpeed=1.f;
    UPROPERTY(Config, EditAnywhere, Category="Sources", meta=(ClampMin="90",ClampMax="420")) float ScrapReach=208;
    UPROPERTY(Config, EditAnywhere, Category="Sources", meta=(ClampMin="100",ClampMax="500")) float StructureReach=296;
    UPROPERTY(Config, EditAnywhere, Category="Sound", meta=(ClampMin="0",ClampMax="0.1")) float Idle=.018f;
    UPROPERTY(Config, EditAnywhere, Category="Sound", meta=(ClampMin="0",ClampMax="0.4")) float Scrap=.20f;
    UPROPERTY(Config, EditAnywhere, Category="Sound", meta=(ClampMin="0",ClampMax="0.35")) float Structure=.17f;
    UPROPERTY(Config, EditAnywhere, Category="Sound", meta=(ClampMin="0.15",ClampMax="0.7")) float PointLevel=.41f;
    UPROPERTY(Config, EditAnywhere, Category="Sound", meta=(ClampMin="0.7",ClampMax="1.5")) float Pitch=1.f;
    UPROPERTY(Config, EditAnywhere, Category="Sound", meta=(ClampMin="0",ClampMax="1")) float Drive=.53f;
};

struct FValleyLayers
{
    float Scrap=0,Structure=0,Point=0;
    float Peak()const{return FMath::Max3(Scrap,Structure,Point);}
};

// A single non-spatial voice. Only atomic control values cross into the mixer.
UCLASS()
class UValleyVoice : public USoundWaveProcedural
{
    GENERATED_BODY()
public:
    UValleyVoice(const FObjectInitializer& Init);
    void SetLayers(const FValleyLayers& Layers,float Volume,bool Pop,float Effects);
private:
    virtual int32 OnGeneratePCMAudio(TArray<uint8>& Out,int32 Count) override;
    std::atomic<float> Goals[4]{};
    std::atomic<float> Accent{0};
    float Envelope[4]{},Phase[11]{},ToneLevel[4]{},Pitch=1,Drive=0,PulseSpeed=1,Transient=0,Body=0;
    uint32 Random=4861;
    float GrainHigh=0,GrainLow=0;
};

struct FValleyField
{
    struct FSource {FVector2D A,B;float Reach,Gain;bool Large;FName Site;};
    TArray<FSource> Sources;
    TMap<FIntPoint,TArray<int32>> Grid;
    struct FPlacedSite {FName Tag,Actor;FVector2D Position;float Gain;};
    TArray<FPlacedSite> PlacedSites;
    TOptional<FVector2D> Previous;
    FValleyLayers Mix;
    FName Contact;
    int32 PointCount=0;
    void Init(class AStationWalker& W);
    bool CanSave(FVector2D At)const;
    void Sample(const AStationWalker& W);
    void Index(AActor* Actor);
    void Add(FVector2D A,FVector2D B,bool Large,float Gain=1.f,FName Site=NAME_None);
};
