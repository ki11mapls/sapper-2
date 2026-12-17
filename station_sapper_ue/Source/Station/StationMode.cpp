#include "StationMode.h"
#include "Camera/CameraComponent.h"
#include "Materials/MaterialInterface.h"
#include "Components/CapsuleComponent.h"
#include "Components/SpotLightComponent.h"
#include "Components/HierarchicalInstancedStaticMeshComponent.h"
#include "Misc/ConfigCacheIni.h"
#include "Components/SkeletalMeshComponent.h"
#include "Animation/AnimSequence.h"
#include "Animation/AnimInstance.h"
#include "Animation/AnimMontage.h"
#include "Engine/SkeletalMesh.h"
#include "Engine/LocalPlayer.h"
#include "ContentStreaming.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/GameUserSettings.h"
#include "EnhancedInputComponent.h"
#include "EnhancedInputSubsystems.h"
#include "InputMappingContext.h"
#include "InputAction.h"
#include "Kismet/GameplayStatics.h"
#include "EngineUtils.h"
#include "UnrealClient.h"
#include "InputKeyEventArgs.h"
#include "Components/ExponentialHeightFogComponent.h"
#if WITH_EDITOR
#include "AssetCompilingManager.h"
#include "ShaderCompiler.h"
#endif

using namespace StationData;
AStationMode::AStationMode(){ DefaultPawnClass=AStationWalker::StaticClass(); }
void AStationMode::InitGame(const FString& MapName,const FString& Options,FString& Error)
{
    Super::InitGame(MapName,Options,Error);
    if(auto* BP=LoadClass<AStationWalker>(nullptr,TEXT("/Game/Station/BP_Walker.BP_Walker_C"))) DefaultPawnClass=BP;
}
AStationWalker::AStationWalker(const FObjectInitializer& Init)
    : Super(Init.SetDefaultSubobjectClass<UStationBody>(ACharacter::MeshComponentName))
{
    PrimaryActorTick.bCanEverTick=true;
    GetCapsuleComponent()->InitCapsuleSize(32,90);
    bUseControllerRotationYaw=false;
    GetCharacterMovement()->bOrientRotationToMovement=false;
    GetCharacterMovement()->RotationRate=FRotator(0,600,0);
    GetCharacterMovement()->MaxStepHeight=46;
    GetMesh()->SetRelativeLocation(FVector(0,0,-90));
    View=CreateDefaultSubobject<UCameraComponent>(TEXT("StationCamera"));
    View->SetupAttachment(RootComponent);
    View->SetAbsolute(true,true,true);
    View->SetRelativeRotation(FRotator(-43,-21,0));
    View->bConstrainAspectRatio=false;
    Torch=CreateDefaultSubobject<USpotLightComponent>(TEXT("Torch"));
    Torch->SetupAttachment(RootComponent);
    Torch->SetRelativeLocation(FVector(38,20,32));
    Torch->SetRelativeRotation(FRotator(-16,0,0));
    Torch->SetIntensity(6000);
    Torch->SetVisibility(false);
}
void AStationWalker::SetupPlayerInputComponent(UInputComponent* Input)
{
    Super::SetupPlayerInputComponent(Input);
    PC=CastChecked<APlayerController>(Controller);
    PC->SetShowMouseCursor(true);
    PC->SetInputMode(FInputModeGameAndUI().SetHideCursorDuringCapture(false));
    Mapping=NewObject<UInputMappingContext>(this);
    Directions.Reset();
    auto Bind=[&](FKey Key,FVector Direction){
        UInputAction* Action=NewObject<UInputAction>(Mapping);
        Directions.Add(Action);
        Mapping->MapKey(Action,Key);
        CastChecked<UEnhancedInputComponent>(Input)->BindAction(Action,ETriggerEvent::Triggered,this,&AStationWalker::Move,Direction);
    };
    FVector F=FRotator(0,-21,0).Vector(),R=FRotator(0,69,0).Vector();
    Bind(EKeys::W,F); Bind(EKeys::S,-F); Bind(EKeys::A,-R); Bind(EKeys::D,R);
    ULocalPlayer::GetSubsystem<UEnhancedInputLocalPlayerSubsystem>(PC->GetLocalPlayer())->AddMappingContext(Mapping,0);
}
void AStationWalker::Move(const FInputActionValue&,FVector Direction)
{
    if(Active()) AddMovementInput(Direction);
}
void AStationWalker::BeginPlay()
{
    Super::BeginPlay();
    Scene=Read(TEXT("world.json"));
    FString SignText;
    FFileHelper::LoadFileToString(SignText,*(FPaths::ProjectContentDir()/TEXT("Data/signs.json")));
    TArray<Value> SignList;
    if(FJsonSerializer::Deserialize(TJsonReaderFactory<>::Create(SignText),SignList))
        for(auto Point:SignList) Signs.Add(Vector(Point));
    GConfig->GetBool(TEXT("StationCamera"),TEXT("Perspective"),Perspective,GGameUserSettingsIni);
    GConfig->GetFloat(TEXT("StationCamera"),TEXT("Distance"),Distance,GGameUserSettingsIni);
    GConfig->GetFloat(TEXT("StationCamera"),TEXT("Zoom"),Zoom,GGameUserSettingsIni);
    Config=Read(TEXT("free.json"));
    Story.Script=Read(TEXT("station.json"));
    // The title camera owns the level until the player starts or resumes.
    // Interchange preserves the authored glTF forward axis (-Y in mesh space).
    GetMesh()->SetRelativeRotation(FRotator(0,90,0));
    InitCast();
    Populate();
    FFileHelper::LoadFileToArray(Surfaces,*(FPaths::ProjectContentDir()/TEXT("Data/steps.bin")));
    PlaceCast();
    DirectOperator(0);
    if(!NativeValley) for(auto* Item:{&Bike,&Boards}){
        *Item=Piece(Item==&Bike?TEXT("Roadster"):TEXT("Boards"));
        (*Item)->SetWorldRotation(FRotator(0,90,0));
    }
    for(auto V:Scene->GetArrayField(TEXT("goals"))) Goals.Add(Anchor(FName(*FString::Printf(TEXT("Goal_%02d"),Goals.Num())),Vector(V)));
    Probe=Piece(TEXT("/Game/Station/Field48/Works/Coil48/Coil48/StaticMeshes/Coil48.Coil48"));
    Stem=Piece(TEXT("/Game/Station/Field48/Works/Shaft48/Shaft48/StaticMeshes/Shaft48.Shaft48"));
    Grip=Piece(TEXT("/Game/Station/Field48/Works/Scanner48/Scanner48/StaticMeshes/Scanner48.Scanner48"));
    GetCharacterMovement()->bOrientRotationToMovement=false;
    GetCharacterMovement()->MaxWalkSpeed=WalkSpeed;
    GetMesh()->VisibilityBasedAnimTickOption=EVisibilityBasedAnimTickOption::AlwaysTickPoseAndRefreshBones;
    GetMesh()->AddTickPrerequisiteActor(this);
    Ending.Setup(this);
    Spawn=GetActorLocation();
    Survey.Init(this);
    Field.Init(*this);
    if(auto* Clarity=LoadObject<UMaterialInterface>(nullptr,TEXT("/Game/Environment/ValleyArt/Finishes/M_ClearView.M_ClearView"))){
        View->PostProcessSettings.AddBlendable(Clarity,1.f);
    }
    CameraTick(0);
    Panel=CreateWidget<UStationPanel>(GetWorld(),UStationPanel::StaticClass());
    Panel->AddToViewport();
    Panel->SetVisibility(ESlateVisibility::HitTestInvisible);
#if WITH_EDITOR
    // OpenLevel may resolve the map before its landscape, static meshes and material shaders.
    if(!GIsEditor && !FParse::Param(FCommandLine::Get(),TEXT("nullrhi"))){
        FAssetCompilingManager::Get().FinishAllCompilation();
        if(GShaderCompilingManager)GShaderCompilingManager->FinishAllCompilation();
    }
#endif
    if(PC)Shell.Setup(this);
    Light(0);
    UE_LOG(LogTemp,Display,TEXT("STATION_READY %s"),*Spawn.ToString());
}
void AStationWalker::CameraTick(float Dt)
{
    FVector P=Foot();
    bool Indoor=P.Y>14685 && P.Y<15915 && P.X>10402 && P.X<11210;
    if(Indoor!=Inside){
        Inside=Indoor;
        Ending.SyncDoor();
        for(TActorIterator<AActor> I(GetWorld());I;++I) if(I->ActorHasTag(TEXT("Cutaway"))) I->SetActorHiddenInGame(true);
    }
    float Frame=(Indoor?900.f:1500.f)-(Story.Mode==TEXT("talk")?180:0);
    float Alpha=Dt<=0?1:1-FMath::Exp(-FollowRate*Dt);
    FVector Focus=GetActorLocation(), Forward=FRotator(-43,-21,0).Vector();
    // See past the overhead supply line from the entrance and the first pump.
    if(Indoor) Forward=(P.X>10800 && P.Y<15078?FRotator(-72,-8,0):FRotator(-61,-14,0)).Vector();
    float Range=Perspective?Distance*Frame/1500:5000;
    for(auto Post:LinePosts) if(Post->IsHidden()!=(Story.Id==TEXT("van"))) Post->SetActorHiddenInGame(Story.Id==TEXT("van"));
    if(Poles) Poles->SetVisibility(Story.Id!=TEXT("van"));
    if(Story.Id==TEXT("van")){
        Focus=FVector(1765,2655,186); Forward=Focus-FVector(1450,2980,354);
        Frame=510*Zoom; Range=Perspective?450:1100;
    }else if(Story.Id==TEXT("operator")){
        Focus=FMath::Lerp(Anchor(TEXT("operator"),FVector(9593,14414,3057)),P,.4)+FVector(0,0,32);
        Forward=FVector(345,-250,-148); Frame=450*Zoom; Range=Perspective?500:960;
        if(Story.Line && Str(Story.Line,TEXT("animation"))==TEXT("road") && GestureTime<3.6f){
            Focus=FVector(12600,14100,2900); Forward=FVector(1100,-500,-900);
            Frame=1200*Zoom; Range=Perspective?684:2400;
        }
    }else if(Story.Done() && !Ending.Began){
        Focus=FVector(10500,15300,3200); Forward=Focus-FVector(9300,14500,3500);
        Frame=1000*Zoom; Range=2400;
    }
    View->SetWorldRotation(FMath::Lerp(View->GetComponentRotation(),Forward.Rotation(),Alpha));
    FVector Target=Focus-Forward.GetSafeNormal()*Range;
    CameraPos=FMath::Lerp(CameraPos,Target,Alpha);
    if(Indoor && Story.Id!=TEXT("operator"))CameraPos=Focus-View->GetForwardVector()*Range;
    View->SetWorldLocation(CameraPos);
    View->SetAutoCalculateOrthoPlanes(false);
    View->SetUpdateOrthoPlanes(false);
    View->SetOrthoNearClipPlane(2);
    View->SetOrthoFarClipPlane(18000);
    View->SetProjectionMode(Perspective?ECameraProjectionMode::Perspective:ECameraProjectionMode::Orthographic);
    View->SetOrthoWidth(FMath::Lerp(View->OrthoWidth,Frame/Zoom,Alpha));
    View->SetFieldOfView(90);
    Ending.Camera(Dt);
    Survey.Camera(Dt);
    UpdateMist(false);
}
void AStationWalker::InputTick(float Dt)
{
    auto Key=[this](FKey K){return PC->WasInputKeyJustPressed(K);};
    if(Key(EKeys::Escape)){
        if(Map){Map=false;return;}
        Shell.ScreenTo(E48Page::Pause);return;
    }
#if !UE_BUILD_SHIPPING
    if(Key(EKeys::F10)) Debug=!Debug;
    if(Debug){
        if(Key(EKeys::F1)) Immune=!Immune;
        if(Key(EKeys::F2)) Shapes=!Shapes;
        if(Key(EKeys::F3)) Retry();
        if(Key(EKeys::F4)) Shell.StartTravel(TEXT("new"));
        if(Key(EKeys::F5)){Survey.Trigger(true);return;}
        if(Key(EKeys::F6)) Ending.Jump(TEXT("DoorInspection"));
    }
#endif
    if(Story.Done()||Failed||Ending.Busy()||Survey.Busy())return;
    if(Key(EKeys::K)){Shell.ScreenTo(E48Page::Pause);Shell.Perform(TEXT("options"));return;}
    if(Story.Puzzle){
        if(Key(Shell.Binding(E48Action::Radio)))Story.Radio=!Story.Radio;
        if(!Story.Radio && (Key(EKeys::Enter)||Key(EKeys::SpaceBar)||Key(EKeys::LeftMouseButton)))Story.Radio=true;
        RadioInput(Dt);
        return;
    }
    if(Story.FullDialogue()){
        Panel->Feed.Dialogue.Input(*this);
        return;
    }
    // Consume the closing gesture until the panel has faded back to gameplay.
    if(Panel->Feed.Dialogue.Fade>0)return;
    if(Key(Shell.Binding(E48Action::Radio)) && !Map)Story.Radio=!Story.Radio;
    bool InRadio=Story.Radio;
    RadioInput(Dt);
    if(InRadio){ OpenLast=Story.Radio; return; }
    int Choice=Key(EKeys::Two)?1:Key(EKeys::Three)?2:-1;
    if(Key(Shell.Binding(E48Action::Map))||Key(EKeys::Tab)){
        Map=!Map;Survey.UsedMap=true;Shell.Running=false;
    }
    if(!Active())return;
    if(Key(EKeys::H))ShowSignal=!ShowSignal;
    float Z=PC->GetInputAnalogKeyState(EKeys::MouseWheelAxis);
    if(!FMath::IsNearlyZero(Z)){
        if(Perspective)Distance=FMath::Clamp(Distance-Z*55,320.f,1200.f);
        else Zoom=FMath::Clamp(Zoom+Z*.13f,.85f,2.4f);
    }
    if(Key(Shell.Binding(E48Action::Lamp))) Torch->ToggleVisibility();
    if(Shell.Live.ToggleRun && Key(Shell.Binding(E48Action::Run)))Shell.Running=!Shell.Running;
    if(Key(Shell.Binding(E48Action::Scanner)))Tool=1;
    else if(Choice==1||Choice==2)Tool=Choice+1;
    if(Key(Shell.Binding(E48Action::Interact)) && !Ending.Began && Story.Events.Contains(TEXT("yard_reached")) && FVector::Dist(Foot(),Anchor(TEXT("operator"),FVector(9593,14414,3057)))<330){
        if(Story.Id==TEXT("hello"))Story.Advance();
        Story.Start(TEXT("operator"));
    }
}
void AStationWalker::Tick(float Dt)
{
    Super::Tick(Dt);
    if(!PC || !Panel) return;
    if(!Shell.W)Shell.Setup(this);
    if(Panel->Starting){
        // Feed streaming from the actual first view after travel before exposing the new world.
        const int32 Frame=Panel->Starting++;
        if(Frame==5){
            IStreamingManager::Get().StreamAllResources(3.f);
        }
#if WITH_EDITOR
        if(Frame==13){
            FAssetCompilingManager::Get().FinishAllCompilation();
            if(GShaderCompilingManager)GShaderCompilingManager->FinishAllCompilation();
        }
        if(Frame<55)return;
#else
        if(Frame<10)return;
#endif
        Panel->Starting=0;
        PC->FlushPressedKeys();
    }
#if !UE_BUILD_SHIPPING
    // Same camera poses as the handoff captures. Only for a standalone review process.
    if(!GIsEditor && FParse::Param(FCommandLine::Get(),TEXT("P48Audit"))){
        if(FParse::Param(FCommandLine::Get(),TEXT("CastViews"))){
            const int32 T=Playback.Frame++, Group=T/64, Within=T%64;
            if(Group>=3+Clips.Num()){FPlatformMisc::RequestExit(false);return;}
            if(T==0){
                Panel->SetVisibility(ESlateVisibility::Collapsed);
                View->SetProjectionMode(ECameraProjectionMode::Perspective);
                View->SetFieldOfView(65);
            }
            if(Within==0){
                const FVector Pivot=Foot()+FVector(0,0,94);
                FVector Aim=Group==0?FVector(1690,2470,190):Group<3?Watchman->GetComponentLocation()+FVector(0,0,32):Pivot;
                FVector Eye=Group==0?FVector(1300,3060,307):Group==1?Aim+FVector(-264,71,41):Group==2?Aim+FVector(-133,-238,4):Aim+FVector(278,159,9);
                View->SetWorldLocationAndRotation(Eye,(Aim-Eye).Rotation());
                if(Group>=3){
                    GetMesh()->SetVisibility(true,true);
                    SetActorRotation(FRotator(0,-29,0));
                    Clip=Group-3;
                    if(auto* Anim=GetMesh()->GetAnimInstance()){
                        Motion=Anim->PlaySlotAnimationAsDynamicMontage(Clips[Clip],TEXT("DefaultSlot"),.14f,.15f,1.f,10000);
                    }
                }
            }
            if(Within==23 || Within==37 || Within==55){
                FString Key=Group==0?TEXT("Van"):Group<3?FString::Printf(TEXT("Seat%d"),Group):Clips[Clip]->GetName();
                UE_LOG(LogTemp,Display,TEXT("CAST view %s frame=%d L=%s R=%s"),*Key,Within,*(GetMesh()->GetSocketLocation(TEXT("mixamorig_LeftToeBase"))-Foot()).ToString(),*(GetMesh()->GetSocketLocation(TEXT("mixamorig_RightToeBase"))-Foot()).ToString());
                FScreenshotRequest::RequestScreenshot(FString::Printf(TEXT("Cast_%s_%02d.png"),*Key,Within),false,false);
            }
            return;
        }
        struct FPhoto {const TCHAR* Id; FVector Eye; float Pitch,Yaw;};
        static const FPhoto Tour[]={
            {TEXT("overview"),{7000,10000,20500},-90,90},
            {TEXT("entry"),{8400,13700,3210},-2,32},
            {TEXT("yard"),{8460,15750,3550},-12,-12},
            {TEXT("verge"),{3000,4610,582},-9,21},
            {TEXT("track"),{4950,8180,1000},-8,83},
            {TEXT("station"),{9300,15690,3390},-11,-19},
            {TEXT("soil"),{5050,9190,1018},-32,37},
            {TEXT("edge"),{5950,8560,1370},-10,62},
            {TEXT("start"),{1110,2860,430},-14,-13},
            {TEXT("field"),{4920,9130,1120},-10,26},
            {TEXT("slope"),{4440,7900,2500},-19,15}
        };
        static const FPhoto Detail[]={
            {TEXT("Start_Front"),{1290,3250,395},-14,-49},
            {TEXT("Start_Road"),{2560,3890,499},-10,32},
            {TEXT("Route_Fence"),{5050,9190,1130},-12,-26},
            {TEXT("Route_Wall"),{4950,9720,1192},-13,-15},
            {TEXT("Station_Gate"),{8390,13970,3550},-6,29},
            {TEXT("Station_Hall"),{9000,15850,3570},-9,-22},
            {TEXT("Station_Tanks"),{9290,17120,3890},-16,-29},
            {TEXT("Station_Roof"),{9350,13860,4270},-23,41},
            {TEXT("Start_Lane"),{2270,1950,385},-14,138},
            {TEXT("Start_Van"),{2325,3140,315},-9,-131},
            {TEXT("Road_Crossing"),{3850,4120,850},-11,49}
        };
        bool More=FParse::Param(FCommandLine::Get(),TEXT("HeroViews"));
        int32 TickNumber=Playback.Frame++;
        int32 Index=TickNumber/85;
        if(Index>=(More?UE_ARRAY_COUNT(Detail):UE_ARRAY_COUNT(Tour))){FPlatformMisc::RequestExit(false);return;}
        if(TickNumber==0){
            Panel->SetVisibility(ESlateVisibility::Collapsed);
#if WITH_EDITOR
            FAssetCompilingManager::Get().FinishAllCompilation();
#endif
        }
        const auto& Item=More?Detail[Index]:Tour[Index];
        if(TickNumber%85==0){
            View->SetWorldLocationAndRotation(Item.Eye,FRotator(Item.Pitch,Item.Yaw,0));
            View->SetProjectionMode(ECameraProjectionMode::Perspective);
            View->SetFieldOfView(75);
            if(ValleyMist.IsValid())ValleyMist->SetVisibility(More || Index!=0);
        }
        if(TickNumber%85==80){
            UE_LOG(LogTemp,Display,TEXT("P48 frame %s"),Item.Id);
            FScreenshotRequest::RequestScreenshot(FString(Item.Id)+TEXT(".png"),false,false);
        }
        return;
    }
    if(!Playback.Test.IsEmpty())Playback.Run(this,Dt);
#endif
    Shell.Update(Dt);
    if(Shell.Consumes())return;
    if(Story.Done() && !Shell.PlayTest){
        HUDTick();
        if(Panel->Feed.Dialogue.Fade>0)Panel->Feed.Update(*this,Dt);
        return;
    }
    if(Failed){Recover(Dt);return;}
    InputTick(Dt);
    if(Shell.Consumes())return;
    Ending.Update(Dt);
    if(Shell.Consumes())return;
    CameraTick(Dt);
    // Reveal only the player's own obscured silhouette during traversal.
    GetMesh()->SetRenderCustomDepth(!Ending.Busy() && !Survey.Busy() && !Story.Locked() && !Story.Done());
    if(Active()) ReadCursor();
    else Scan=false;
    if(!Paused && !Settings && !Map && !Failed){
        EquipmentTick(Dt);
        MissionTick(Dt);
    }
    if(Story.FullDialogue() && Panel->Feed.Dialogue.Fade<=0){
        ConsumeMovementInputVector();
        GetCharacterMovement()->StopMovementImmediately();
    }
    float Speed=GetVelocity().Size2D();
    const bool Shift=Shell.Live.ToggleRun?Shell.Running:(PC->IsInputKeyDown(Shell.Binding(E48Action::Run))||PC->IsInputKeyDown(EKeys::RightShift));
    Sprinting=Active() && Shift && !Scan;
    RunTime=Sprinting && Speed>1?RunTime+Dt:0;
    GetCharacterMovement()->MaxWalkSpeed=Sprinting?FMath::Lerp(314.6f,SprintSpeed,FMath::SmoothStep(.45f,.9f,RunTime)):WalkSpeed;
    UpdatePose(Dt,Speed);
    StepAnimation(Dt,Speed);
    if(Story.Id==TEXT("van")) SetActorRotation(FRotator(0,-135,0));
    if(Story.Id==TEXT("operator")){
        auto Offset=Anchor(TEXT("operator"),FVector(9593,14414,3057))-Foot();
        SetActorRotation(FMath::RInterpTo(GetActorRotation(),Offset.GetSafeNormal2D().Rotation(),Dt,6));
    }
    DirectOperator(Dt);
    Mix(Dt,Speed);
    HUDTick();
    if(!Failed)Shell.Departure(Dt,Speed);
#if !UE_BUILD_SHIPPING
    if(Ending.Auto && Playback.Test.IsEmpty()) Ending.Test(Dt);
    if(FParse::Param(FCommandLine::Get(),TEXT("StationControls"))) ControlTest();
    if(FParse::Param(FCommandLine::Get(),TEXT("StationRoute"))) RouteTest();
    if(FParse::Param(FCommandLine::Get(),TEXT("StationReview")))
    {
        static int Frame=0;
        static double Start=0;
        if(GetWorld()->GetTimeSeconds()<18) return;
        ++Frame;
        if(Frame==90) Start=FPlatformTime::Seconds();
        if(Frame==150 || Frame==270 || Frame==390 || Frame==510)
        {
            UE_LOG(LogTemp,Display,TEXT("REVIEW frame=%d position=%s look=%d"),Frame,*Foot().ToString(),Look);
            UE_LOG(LogTemp,Display,TEXT("REVIEW graph=%d clip=%d toe=%s hand=%s"),UseGraph,Clip,
                *(GetMesh()->GetSocketLocation(TEXT("mixamorig_LeftToeBase"))-Foot()).ToString(),
                *(GetMesh()->GetSocketLocation(TEXT("mixamorig_RightHand"))-Foot()).ToString());
            FScreenshotRequest::RequestScreenshot(FString::Printf(TEXT("View%d.png"),Frame),true,false);
        }
        if(Frame==175) Light(1);
        if(Frame==295) Light(2);
        if(Frame==420){
            UE_LOG(LogTemp,Display,TEXT("REVIEW FPS %.2f"),330/(FPlatformTime::Seconds()-Start));
            Light(0);
            for(int I=0;I<70 && Story.Line;I++){
                Story.Radio=Story.Mode==TEXT("radio");
                Story.Bands[0]=0; Story.Bands[1]=3; Story.Bands[2]=-2;
                Story.Advance(Story.Line->HasField(TEXT("choices"))?0:-1);
            }
            UE_LOG(LogTemp,Display,TEXT("REVIEW mission=%d"),Story.Events.Contains(TEXT("mission_received")));
        }
        if(Frame>445 && Frame<505) AddMovementInput(FVector(1,0,0));
        if(Frame==540) FPlatformMisc::RequestExit(false);
    }
    if(FParse::Param(FCommandLine::Get(),TEXT("StationWidgets"))){
        static int Frame=0;
        if(GetWorld()->GetTimeSeconds()<4) return;
        ++Frame;
        if(Frame==1){
            for(int I=0;I<60 && Story.Id==TEXT("van");I++)
                Story.Advance(Story.Line->HasField(TEXT("choices"))?0:-1);
            if(!Story.Puzzle) Story.Advance();
            Story.Radio=true;
        }
        if(Frame>=140 && Frame<=145){
            TestFrame=Frame;
            PC->InputKey(FInputKeyEventArgs(nullptr,INPUTDEVICEID_NONE,EKeys::LeftMouseButton,
                Frame%2?IE_Released:IE_Pressed,FPlatformTime::Cycles64()));
        }
        if(Frame==152){
            UE_LOG(LogTemp,Display,TEXT("RADIO fit=%.2f"),Story.Score());
            TestFrame=0;
        }
        if(Frame==160 || Frame==161) PC->InputKey(FInputKeyEventArgs(nullptr,INPUTDEVICEID_NONE,EKeys::Enter,
            Frame==160?IE_Pressed:IE_Released,FPlatformTime::Cycles64()));
        if(Frame==180) UE_LOG(LogTemp,Display,TEXT("RADIO accepted=%d"),Story.Events.Contains(TEXT("signal_restored")));
        if(Frame==320){Story.Radio=false; Map=true;}
        if(Frame%160==130) FScreenshotRequest::RequestScreenshot(FString::Printf(TEXT("Widget%d.png"),Frame/160),true,false);
        if(Frame==480) FPlatformMisc::RequestExit(false);
    }
    if(FParse::Param(FCommandLine::Get(),TEXT("StationTour"))){
        static int Frame=0;
        if(GetWorld()->GetTimeSeconds()<5) return;
        ++Frame;
        if(Frame==1){
            for(int I=0;I<70 && Story.Line;I++){
                Story.Radio=Story.Mode==TEXT("radio");
                Story.Bands[0]=0; Story.Bands[1]=3; Story.Bands[2]=-2;
                Story.Advance(Story.Line->HasField(TEXT("choices"))?0:-1);
            }
            Immune=true;
        }
        if(Frame%240==1){
            int Stop=Frame/240;
            if(Stop==6){ FPlatformMisc::RequestExit(false); return; }
            Stage=Stop==0?1:Stop==1?4:6;
            Story.Id.Empty(); Story.Mode.Empty(); Story.Caption.Empty(); Story.Line.Reset();
            if(Stop<5) SetActorLocation(Goals[Stop==0?0:Stop==1?3:Stop==2?5:6]+FVector(0,0,96));
            if(Stop==4){Story.Events.Add(TEXT("yard_reached")); Story.Start(TEXT("operator"));}
            if(Stop==5) SetActorLocation(Vector(Scene->GetObjectField(TEXT("markers"))->Values[TEXT("MARKER_PUMP_HALL")])+FVector(0,0,96));
            CameraTick(0);
        }
        if(Frame/240==4 && Frame%240==85){
            for(int I=0;I<40 && Story.Id==TEXT("operator") && Story.Line;I++){
                if(Str(Story.Line,TEXT("animation"))==TEXT("surprise")) break;
                Story.Advance(Story.Line->HasField(TEXT("choices"))?0:-1);
            }
        }
        if(Frame/240==4 && Frame%240==112)
            FScreenshotRequest::RequestScreenshot(TEXT("Reaction.png"),true,false);
        if(Frame%240==220)
            FScreenshotRequest::RequestScreenshot(FString::Printf(TEXT("Tour%d.png"),Frame/240),true,false);
    }
#endif
}
