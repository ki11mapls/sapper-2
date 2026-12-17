#pragma once
#include "CoreMinimal.h"
#include "Sound/SoundWaveProcedural.h"
#include "StationCoda.generated.h"

UCLASS()
class UStationCodaVoice : public USoundWaveProcedural
{
    GENERATED_BODY()
public:
    UStationCodaVoice(const FObjectInitializer& Init);
    virtual int32 OnGeneratePCMAudio(TArray<uint8>& Out,int32 Count) override;
private:
    int32 Sample=0;
    uint32 Seed=76319;
    double Gust[2]={},Rumble[2]={};
};
