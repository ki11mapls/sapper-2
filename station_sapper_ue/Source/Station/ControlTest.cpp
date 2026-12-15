#include "StationMode.h"
#include "Camera/CameraComponent.h"
#include "Animation/AnimInstance.h"
#include "Animation/AnimMontage.h"
#include "Engine/World.h"
#include "InputKeyEventArgs.h"
#include "UnrealClient.h"

void AStationWalker::ControlTest()
{
#if !UE_BUILD_SHIPPING
    if(GetWorld()->GetTimeSeconds()<4) return;
    int N=++TestFrame;
    auto Key=[&](FKey K,bool Down){
        PC->InputKey(FInputKeyEventArgs(nullptr,INPUTDEVICEID_NONE,K,Down?IE_Pressed:IE_Released,FPlatformTime::Cycles64()));
    };
    if(N==1){
        for(int I=0;I<80 && Story.Line;I++){
            Story.Radio=Story.Mode==TEXT("radio");
            Story.Bands[0]=0; Story.Bands[1]=3; Story.Bands[2]=-2;
            Story.Advance(Story.Line->HasField(TEXT("choices"))?0:-1);
        }
        Immune=true; Zoom=3; CameraTick(0);
    }
    if(N==60) Key(EKeys::W,true);
    if(N==90) Key(EKeys::LeftShift,true);
    if(N==135){Key(EKeys::W,false); Key(EKeys::LeftShift,false);}
    if(N==145){SetActorLocation(Spawn); CameraTick(0);}
    if(N==150) Key(EKeys::One,true);
    if(N==152) Key(EKeys::One,false);
    if(N==181){Key(EKeys::RightShift,true); Key(EKeys::W,true);}
    if(N==195){Key(EKeys::RightShift,false); Key(EKeys::W,false);}
    if(N==198) Key(EKeys::Two,true);
    if(N==200) Key(EKeys::Two,false);
    if(N==205) Key(EKeys::F,true);
    if(N==207) Key(EKeys::F,false);
    if(N==240) Key(EKeys::Four,true);
    if(N==242) Key(EKeys::Four,false);
    if(N==250) Key(EKeys::LeftMouseButton,true);
    if(N==280) Key(EKeys::LeftMouseButton,false);
    if(N==330) Key(EKeys::R,true);
    if(N==332) Key(EKeys::R,false);
    if(N==350) Key(EKeys::Tab,true);
    if(N==352) Key(EKeys::Tab,false);
    if(N==370) Key(EKeys::Tab,true);
    if(N==372) Key(EKeys::Tab,false);
    if(N==400) FPlatformMisc::RequestExit(false);
    for(int I:{48,82,113,130,180,193,218,272,286,345,365,388}) if(N==I){
        auto* Instance=GetMesh()->GetAnimInstance();
        UE_LOG(LogTemp,Display,TEXT("CONTROL frame=%d speed=%.1f yaw=%.1f aim=%.1f clip=%d position=%.3f tool=%d scan=%.2f flags=%d phase=%d body=%s palm=%s stem=%s page=%d"),
            N,GetVelocity().Size2D(),GetActorRotation().Yaw,(Pointer-Foot()).Rotation().Yaw,Clip,
            Instance && Motion?Instance->Montage_GetPosition(Motion):0,Tool,ScanWeight,Flags.Num(),int(Phase),*GetMesh()->GetClass()->GetName(),
            *(GetMesh()->GetSocketLocation(TEXT("mixamorig_RightHand"))-Foot()).ToString(),*(Stem->GetComponentLocation()-Foot()).ToString(),Page);
        FScreenshotRequest::RequestScreenshot(FString::Printf(TEXT("Control%d.png"),N),true,false);
    }
#endif
}
