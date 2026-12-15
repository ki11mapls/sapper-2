#include "StationMode.h"
#include "Camera/CameraComponent.h"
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
    auto Bind=[&](FKey Key,FVector Direction){
        UInputAction* Action=NewObject<UInputAction>(Mapping);
        Mapping->MapKey(Action,Key);
        CastChecked<UEnhancedInputComponent>(Input)->BindAction(Action,ETriggerEvent::Triggered,this,&AStationWalker::Move,Direction);
    };
    FVector F=FRotator(0,-21,0).Vector(),R=FRotator(0,69,0).Vector();
    Bind(EKeys::W,F); Bind(EKeys::S,-F); Bind(EKeys::A,-R); Bind(EKeys::D,R);
    ULocalPlayer::GetSubsystem<UEnhancedInputLocalPlayerSubsystem>(PC->GetLocalPlayer())->AddMappingContext(Mapping,0);
}
void AStationWalker::Move(const FInputActionValue&,FVector Direction)
{
    if(Active() && Phase==EThrow::Ready) AddMovementInput(Direction);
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
    Story.Start(TEXT("van"));
    // Interchange preserves the authored glTF forward axis (-Y in mesh space).
    GetMesh()->SetRelativeRotation(FRotator(0,90,0));
    GetMesh()->SetSkeletalMeshAsset(LoadObject<USkeletalMesh>(nullptr,*Path(TEXT("Sapper"),TEXT("SkeletalMesh"))));
    if(auto* Graph=LoadClass<UAnimInstance>(nullptr,TEXT("/Game/Station/ABP_Sapper.ABP_Sapper_C"))){
        GetMesh()->SetAnimInstanceClass(Graph);
        UseGraph=true;
    }
    for(int I=0;I<3;I++) Clips.Add(LoadObject<UAnimSequence>(nullptr,*Path(TEXT("Sapper"),TEXT("AnimSequence"),I)));
    UE_LOG(LogTemp,Display,TEXT("Sapper bounds %s"),*GetMesh()->Bounds.BoxExtent.ToString());
    Populate();
    FFileHelper::LoadFileToArray(Surfaces,*(FPaths::ProjectContentDir()/TEXT("Data/steps.bin")));
    for(const TCHAR* Part:{TEXT("BenchLegs"),TEXT("BenchCoat"),TEXT("BenchHead"),TEXT("BenchSleeve"),TEXT("BenchArm")})
        Bench.Add(Piece(Part));
    DirectOperator(0);
    if(!NativeValley) for(auto* Item:{&Bike,&Boards}){
        *Item=Piece(Item==&Bike?TEXT("Roadster"):TEXT("Boards"));
        (*Item)->SetWorldRotation(FRotator(0,90,0));
    }
    for(auto V:Scene->GetArrayField(TEXT("goals"))) Goals.Add(Anchor(FName(*FString::Printf(TEXT("Goal_%02d"),Goals.Num())),Vector(V)));
    int TargetIndex=0;
    for(auto V:Scene->GetArrayField(TEXT("targets"))){
        FVector Point=Anchor(FName(*FString::Printf(TEXT("Site_%02d"),TargetIndex++)),Vector(V->AsArray()[0]));
        if(V->AsArray()[1]->AsNumber()>0) Targets.Add(Point);
        SurveyPoints.Add(Point);
    }
    for(auto V:Scene->GetArrayField(TEXT("props"))){
        auto* Prop=Piece(FString::Printf(TEXT("KitRelic%d"),Relics.Num()<3?0:Relics.Num()<6?1:2));
        Prop->SetWorldLocation(Anchor(FName(*FString::Printf(TEXT("Object_%02d"),Relics.Num())),Vector(V)));
        Prop->SetWorldScale3D(FVector(.7));
        Relics.Add(Prop);
    }
    Hook=Piece(TEXT("KitGrapple"));
    Cable=Piece(TEXT("/Engine/BasicShapes/Cylinder.Cylinder"));
    Probe=Piece(TEXT("KitCoil"));
    Stem=Piece(TEXT("KitStem"));
    Grip=Piece(TEXT("KitGrip"));
    Crossbar=Piece(TEXT("/Engine/BasicShapes/Cylinder.Cylinder"));
    Support=Piece(TEXT("/Engine/BasicShapes/Cylinder.Cylinder"));
    for(auto* Handle:{Crossbar.Get(),Support.Get()}){
        Handle->SetMaterial(0,Grip->GetMaterial(0));
        Handle->SetVisibility(false);
    }
    GetCharacterMovement()->bOrientRotationToMovement=false;
    GetCharacterMovement()->MaxWalkSpeed=WalkSpeed;
    GetMesh()->VisibilityBasedAnimTickOption=EVisibilityBasedAnimTickOption::AlwaysTickPoseAndRefreshBones;
    GetMesh()->AddTickPrerequisiteActor(this);
    Spawn=GetActorLocation();
    Checkpoint();
    CameraTick(0);
    Panel=CreateWidget<UStationPanel>(GetWorld(),UStationPanel::StaticClass());
    Panel->AddToViewport();
    Panel->SetVisibility(ESlateVisibility::HitTestInvisible);
    Light(0);
    UE_LOG(LogTemp,Display,TEXT("STATION_READY %s"),*Spawn.ToString());
}
void AStationWalker::CameraTick(float Dt)
{
    FVector P=Foot();
    bool Indoor=P.Y>14685 && P.Y<15915 && P.X>10240 && P.X<11210;
    if(Indoor!=Inside){
        Inside=Indoor;
        for(TActorIterator<AActor> I(GetWorld());I;++I) if(I->ActorHasTag(TEXT("Cutaway"))) I->SetActorHiddenInGame(Inside);
    }
    float Frame=(Indoor?900.f:1500.f)-(Story.Mode==TEXT("talk")?180:0);
    float Alpha=Dt<=0?1:1-FMath::Exp(-FollowRate*Dt);
    FVector Focus=GetActorLocation(), Forward=FRotator(-43,-21,0).Vector();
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
    }else if(Story.Done()){
        Focus=FVector(10500,15300,3200); Forward=Focus-FVector(9300,14500,3500);
        Frame=1000*Zoom; Range=2400;
    }
    View->SetWorldRotation(FMath::Lerp(View->GetComponentRotation(),Forward.Rotation(),Alpha));
    FVector Target=Focus-Forward.GetSafeNormal()*Range;
    CameraPos=FMath::Lerp(CameraPos,Target,Alpha);
    View->SetWorldLocation(CameraPos);
    View->SetAutoCalculateOrthoPlanes(false);
    View->SetUpdateOrthoPlanes(false);
    View->SetOrthoNearClipPlane(2);
    View->SetOrthoFarClipPlane(18000);
    View->SetProjectionMode(Perspective?ECameraProjectionMode::Perspective:ECameraProjectionMode::Orthographic);
    View->SetOrthoWidth(FMath::Lerp(View->OrthoWidth,Frame/Zoom,Alpha));
    View->SetFieldOfView(90);
}
void AStationWalker::InputTick(float Dt)
{
    auto Key=[this](FKey K){return PC->WasInputKeyJustPressed(K);};
    if(Key(EKeys::V)) Light(Look+1);
    if(Key(EKeys::F10)) Debug=!Debug;
    if(Debug){
        if(Key(EKeys::F1)) Immune=!Immune;
        if(Key(EKeys::F2)) Shapes=!Shapes;
        if(Key(EKeys::F3)) Retry();
        if(Key(EKeys::F4)) UGameplayStatics::OpenLevel(this,TEXT("Valley"));
    }
    if(Key(EKeys::F6)||Key(EKeys::F7)||Key(EKeys::F8)){
        auto* G=UGameUserSettings::GetGameUserSettings();
        G->SetOverallScalabilityLevel(Key(EKeys::F6)?0:Key(EKeys::F7)?1:2);
        G->ApplyNonResolutionSettings();
    }
    if(Story.Done()){ if(Key(EKeys::Enter)) UGameplayStatics::OpenLevel(this,TEXT("Valley")); return; }
    if(Failed){ Delay-=Dt; if(Delay<=0 && (Key(EKeys::R)||Key(EKeys::Enter))) Retry(); return; }
    if(Settings){
        if(Key(EKeys::K)||Key(EKeys::Enter)){
            Settings=false;
            GConfig->SetBool(TEXT("StationCamera"),TEXT("Perspective"),Perspective,GGameUserSettingsIni);
            GConfig->SetFloat(TEXT("StationCamera"),TEXT("Distance"),Distance,GGameUserSettingsIni);
            GConfig->SetFloat(TEXT("StationCamera"),TEXT("Zoom"),Zoom,GGameUserSettingsIni);
            GConfig->Flush(false,GGameUserSettingsIni);
        }
        if(Key(EKeys::Escape)){
            Settings=false; Perspective=false; Distance=500; Zoom=1.5;
            GConfig->GetBool(TEXT("StationCamera"),TEXT("Perspective"),Perspective,GGameUserSettingsIni);
            GConfig->GetFloat(TEXT("StationCamera"),TEXT("Distance"),Distance,GGameUserSettingsIni);
            GConfig->GetFloat(TEXT("StationCamera"),TEXT("Zoom"),Zoom,GGameUserSettingsIni);
        }
        if(Key(EKeys::One)){Perspective=false;Zoom=1.5;}
        if(Key(EKeys::Two)){Perspective=true;Distance=500;}
        float Wheel=PC->GetInputAnalogKeyState(EKeys::MouseWheelAxis);
        if(Perspective) Distance=FMath::Clamp(Distance-Wheel*40,220.f,1600.f);
        else Zoom=FMath::Clamp(Zoom+Wheel*.1f,.5f,3.f);
        return;
    }
    if(Key(EKeys::R) && !Paused && !Map && Story.Mode!=TEXT("talk")){
        Story.Radio=!Story.Radio;
        if(Story.Radio && Story.Id==TEXT("call") && Story.Index==0) Story.Advance();
    }
    bool InRadio=Story.Radio;
    RadioInput(Dt);
    if(InRadio){ OpenLast=Story.Radio; return; }
    if(Story.Mode==TEXT("hud") && Story.Line && Story.Line->HasField(TEXT("choices"))){
        int Option=Key(EKeys::U)?0:Key(EKeys::I)?1:Key(EKeys::O)?2:-1;
        if(Option>=0){ Story.Advance(Option); return; }
    }
    int Choice=Key(EKeys::One)?0:Key(EKeys::Two)?1:Key(EKeys::Three)?2:Key(EKeys::Four)?3:-1;
    if(Story.Locked()){
        if(Story.Mode!=TEXT("radio") && (Key(EKeys::SpaceBar)||Key(EKeys::Enter)||Choice>=0||Key(EKeys::LeftMouseButton))){
            Story.Advance(Choice); Sound(TEXT("click0"),Foot());
        }
        return;
    }
    if(Key(EKeys::Escape)){if(Map) Map=false; else Paused=!Paused;}
    if(Key(EKeys::K)) Settings=true;
    if(!Paused && (Key(EKeys::M)||Key(EKeys::Tab))) Map=!Map;
    if(!Active()){ Phase=EThrow::Ready; return; }
    if(Key(EKeys::H)) ShowSignal=!ShowSignal;
    if(Key(EKeys::L)) Torch->ToggleVisibility();
    if(Choice>=0){Tool=Choice+1;Phase=EThrow::Ready;}
    if(Key(EKeys::E) && Story.Events.Contains(TEXT("yard_reached")) && FVector::Dist(Foot(),Anchor(TEXT("operator"),FVector(9593,14414,3057)))<330){
        if(Story.Id==TEXT("hello")) Story.Advance();
        Story.Start(TEXT("operator"));
    }
}
void AStationWalker::Tick(float Dt)
{
    Super::Tick(Dt);
    if(!PC || !Panel) return;
    InputTick(Dt);
    CameraTick(Dt);
    if(Active()) ReadCursor();
    else Scan=false;
    if(!Paused && !Settings && !Map && !Failed){
        EquipmentTick(Dt);
        MissionTick(Dt);
    }
    float Speed=GetVelocity().Size2D();
    const bool Shift=PC->IsInputKeyDown(EKeys::LeftShift)||PC->IsInputKeyDown(EKeys::RightShift);
    Sprinting=Active() && Shift && Phase==EThrow::Ready && !Scan;
    RunTime=Sprinting && Speed>1?RunTime+Dt:0;
    GetCharacterMovement()->MaxWalkSpeed=Sprinting?FMath::Lerp(314.6f,SprintSpeed,FMath::SmoothStep(.45f,.9f,RunTime)):WalkSpeed;
    int Next=Speed<12?0:Speed<250?2:1;
    float Rate=FMath::Clamp(Next==0?1.f:Next==2?Speed/140:Speed*.7f/263.4f,.08f,1.8f);
    UpdatePose(Dt,Speed);
    auto* Anim=GetMesh()->GetAnimInstance();
    if(Next!=Clip || (UseGraph && Anim && Motion && !Anim->Montage_IsActive(Motion))){
        float Cycle=0;
        if(Clip>0 && Next>0 && Anim && Motion)
            Cycle=FMath::Fmod(Anim->Montage_GetPosition(Motion)/Clips[Clip]->GetPlayLength(),1.f);
        if(UseGraph && Anim){
            Motion=Anim->PlaySlotAnimationAsDynamicMontage(Clips[Next],TEXT("DefaultSlot"),Clip<0?0.f:.16f,.16f,Rate,10000,-1.f,Cycle*Clips[Next]->GetPlayLength());
            if(!Motion) UseGraph=false;
        }
        if(!UseGraph) GetMesh()->PlayAnimation(Clips[Next],true);
        Clip=Next;
    }
    if(UseGraph && Anim && Motion) Anim->Montage_SetPlayRate(Motion,Rate);
    else GetMesh()->SetPlayRate(Rate);
    if(Story.Id==TEXT("van")) SetActorRotation(FRotator(0,-135,0));
    if(Story.Id==TEXT("operator")){
        auto Offset=Anchor(TEXT("operator"),FVector(9593,14414,3057))-Foot();
        SetActorRotation(FMath::RInterpTo(GetActorRotation(),Offset.GetSafeNormal2D().Rotation(),Dt,6));
    }
    DirectOperator(Dt);
    Mix(Dt,Speed);
    HUDTick();
#if !UE_BUILD_SHIPPING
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
