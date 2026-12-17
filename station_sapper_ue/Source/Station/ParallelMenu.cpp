#include "StationMode.h"
#include "Camera/CameraComponent.h"
#include "Components/AudioComponent.h"
#include "Components/SpotLightComponent.h"
#include "Engine/Engine.h"
#include "Engine/GameViewportClient.h"
#include "Engine/LocalPlayer.h"
#include "Engine/World.h"
#include "EnhancedInputSubsystems.h"
#include "InputMappingContext.h"
#include "InputAction.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/GameUserSettings.h"
#include "Kismet/GameplayStatics.h"
#include "Kismet/KismetSystemLibrary.h"
#include "Misc/ConfigCacheIni.h"
#include "Sound/SoundWave.h"
#include "Widgets/SWindow.h"

#include "Engine/Texture2D.h"
namespace ParallelMenu {
const TCHAR* const Section=TEXT("Parallel48.Preferences.2");
const TCHAR* const Actions[]={TEXT("Вперёд"),TEXT("Назад"),TEXT("Влево"),TEXT("Вправо"),TEXT("Взаимодействие"),TEXT("Рация"),TEXT("Карта"),TEXT("Детектор"),TEXT("Фонарь"),TEXT("Бег")};
constexpr int KeysCount=int(E48Action::Count);
static_assert(UE_ARRAY_COUNT(Actions)==KeysCount);
FString BindingKey(int I){
    // Leave the retired Binding8 unused so existing lamp and run bindings keep their slots.
    return TEXT("Binding")+FString::FromInt(I<int(E48Action::Lamp)?I:I+1);
}
const TCHAR* const Tabs[]={TEXT("Графика"),TEXT("Звук"),TEXT("Управление"),TEXT("Интерфейс и доступность")};
const TCHAR* const Presets[]={TEXT("Низкое"),TEXT("Среднее"),TEXT("Высокое"),TEXT("Ультра")};
const TCHAR* const AudioNames[]={TEXT("Общая громкость"),TEXT("Эффекты и шаги"),TEXT("Окружение"),TEXT("Радиосвязь"),TEXT("Детектор"),TEXT("Интерфейс")};
const TCHAR* const WindowModes[]={TEXT("Во весь экран"),TEXT("Без рамки"),TEXT("В окне")};
const int Caps[]={0,30,45,60,75,90,120,144,165,240};
bool FreeKey(FKey K){
    if(!K.IsValid()||K.IsGamepadKey()||K.IsMouseButton()||K.IsAxis1D()||K.IsAxis2D())return false;
    const FString S=K.ToString();
    return (S.Len()==1 && FChar::IsAlpha(S[0]) && !FString(TEXT("UIOGHMKFXV")).Contains(S)) ||
        K==EKeys::LeftShift||K==EKeys::LeftControl||K==EKeys::RightControl||K==EKeys::LeftAlt||
        K==EKeys::Up||K==EKeys::Down||K==EKeys::Left||K==EKeys::Right||K==EKeys::One||K==EKeys::Four;
}
FString Describe(FKey K){
    if(K==EKeys::One)return TEXT("1");
    if(K==EKeys::Four)return TEXT("4");
    if(K==EKeys::LeftShift)return TEXT("Shift");
    if(K==EKeys::LeftControl)return TEXT("Ctrl");
    if(K==EKeys::RightControl)return TEXT("Правый Ctrl");
    if(K==EKeys::LeftAlt)return TEXT("Alt");
    return K.GetDisplayName(false).ToString();
}
FString Yes(bool B){return B?TEXT("Вкл."):TEXT("Выкл.");}
FString Percent(float V){return FString::Printf(TEXT("%d %%"),FMath::RoundToInt(V*100));}
FString Quality(int V){return V>=0&&V<4?Presets[V]:TEXT("Свои параметры");}
TArray<FIntPoint> Sizes(FIntPoint Current){
    TArray<FIntPoint> A;
    UKismetSystemLibrary::GetSupportedFullscreenResolutions(A);
    A.RemoveAll([](FIntPoint V){return V.X<1280||V.Y<720||V.X>7680||V.Y>4320;});
    for(FIntPoint V : {FIntPoint(1280,720),FIntPoint(1600,900),FIntPoint(1920,1080),FIntPoint(2560,1440)}){
        auto D=UGameUserSettings::GetGameUserSettings()->GetDesktopResolution();
        if(V.X<=D.X && V.Y<=D.Y)A.AddUnique(V);
    }
    A.AddUnique(Current);
    A.Sort([](const FIntPoint& X,const FIntPoint& Y){return X.X==Y.X ? X.Y<Y.Y : X.X<Y.X;});
    return A;
}
}

F48Preferences::F48Preferences()
{
    const FKey Defaults[]={EKeys::W,EKeys::S,EKeys::A,EKeys::D,EKeys::E,EKeys::R,EKeys::M,EKeys::One,EKeys::L,EKeys::LeftShift};
    static_assert(UE_ARRAY_COUNT(Defaults)==ParallelMenu::KeysCount);
    for(int I=0;I<ParallelMenu::KeysCount;++I)Keys[I]=Defaults[I];
}
void F48Preferences::Load()
{
    using namespace ParallelMenu;
    auto ReadFloat=[](const FString& Id,float& D,float Min,float Max){
        float V=0;
        if(GConfig->GetFloat(Section,*Id,V,GGameUserSettingsIni)&&FMath::IsFinite(V))D=FMath::Clamp(V,Min,Max);
    };
    for(int I=0;I<6;I++)ReadFloat(TEXT("Volume")+FString::FromInt(I),Volume[I],0,1);
    ReadFloat(TEXT("Sensitivity"),Sensitivity,.4f,2);
    ReadFloat(TEXT("TextScale"),TextScale,.9f,1.35f);
    auto Flag=[](const TCHAR* Id,bool& D){bool V=false;if(GConfig->GetBool(Section,Id,V,GGameUserSettingsIni))D=V;};
    Flag(TEXT("Invert"),Invert);Flag(TEXT("Subtitles"),Subtitles);Flag(TEXT("Solid"),Solid);
    Flag(TEXT("Signal"),Signal);Flag(TEXT("Calm"),Calm);Flag(TEXT("ToggleRun"),ToggleRun);Flag(TEXT("ShowKeys"),ShowKeys);
    TSet<FKey> Used;
    for(int I=0;I<KeysCount;I++){
        FString S;
        if(GConfig->GetString(Section,*BindingKey(I),S,GGameUserSettingsIni)){
            FKey K{FName(*S)};if(FreeKey(K))Keys[I]=K;
        }
        Used.Add(Keys[I]);
    }
    if(Used.Num()!=KeysCount){const F48Preferences Base;for(int I=0;I<KeysCount;I++)Keys[I]=Base.Keys[I];}
    if(auto* G=UGameUserSettings::GetGameUserSettings()){
        Resolution=G->GetScreenResolution();
        if(Resolution.X<=0||Resolution.Y<=0)Resolution=G->GetDesktopResolution();
        Window=int(G->GetFullscreenMode());Limit=FMath::RoundToInt(G->GetFrameRateLimit());
        VSync=G->IsVSyncEnabled(); Quality=G->GetOverallScalabilityLevel();
        Shadows=G->GetShadowQuality(); Textures=G->GetTextureQuality(); Effects=G->GetVisualEffectQuality();
        float Zero=0,Min=0,Max=0;G->GetResolutionScaleInformationEx(Zero,Scale,Min,Max);
        // Zero is UE's "use default" sentinel, not a renderable resolution.
        if(Scale<=0)Scale=100;
    }
}
void F48Preferences::Store()const
{
    using namespace ParallelMenu;
    for(int I=0;I<6;I++)GConfig->SetFloat(Section,*(TEXT("Volume")+FString::FromInt(I)),Volume[I],GGameUserSettingsIni);
    GConfig->SetFloat(Section,TEXT("Sensitivity"),Sensitivity,GGameUserSettingsIni);
    GConfig->SetFloat(Section,TEXT("TextScale"),TextScale,GGameUserSettingsIni);
    auto Flag=[](const TCHAR* Id,bool D){GConfig->SetBool(Section,Id,D,GGameUserSettingsIni);};
    Flag(TEXT("Invert"),Invert);Flag(TEXT("Subtitles"),Subtitles);Flag(TEXT("Solid"),Solid);
    Flag(TEXT("Signal"),Signal);Flag(TEXT("Calm"),Calm);Flag(TEXT("ToggleRun"),ToggleRun);Flag(TEXT("ShowKeys"),ShowKeys);
    for(int I=0;I<KeysCount;I++)GConfig->SetString(Section,*BindingKey(I),*Keys[I].ToString(),GGameUserSettingsIni);
    GConfig->Flush(false,GGameUserSettingsIni);
}
void F48Preferences::ApplyGraphics(bool ResolutionChanged)const
{
    auto* G=UGameUserSettings::GetGameUserSettings();
    if(!G)return;
    if(ResolutionChanged){
        G->SetScreenResolution(Resolution);
        G->SetFullscreenMode(EWindowMode::Type(Window));
        G->ApplyResolutionSettings(false);
    }
    if(Quality>=0&&Quality<=3)G->SetOverallScalabilityLevel(Quality);
    G->SetShadowQuality(Shadows);G->SetTextureQuality(Textures);G->SetVisualEffectQuality(Effects);
    G->SetResolutionScaleValueEx(Scale);G->SetVSyncEnabled(VSync);G->SetFrameRateLimit(Limit);
    G->ApplyNonResolutionSettings();
}
void AStationWalker::Remap()
{
    if(!Mapping || Directions.Num()!=4 || !PC || !PC->GetLocalPlayer())return;
    Mapping->UnmapAll();
    for(int I=0;I<4;I++)Mapping->MapKey(Directions[I],Shell.Live.Keys[I]);
    if(auto* Sub=ULocalPlayer::GetSubsystem<UEnhancedInputLocalPlayerSubsystem>(PC->GetLocalPlayer()))
        Sub->RequestRebuildControlMappings();
}
void AStationWalker::EndPlay(const EEndPlayReason::Type Why)
{
    if(PC && PC->GetLocalPlayer() && Mapping){
        if(auto* Sub=ULocalPlayer::GetSubsystem<UEnhancedInputLocalPlayerSubsystem>(PC->GetLocalPlayer()))
            Sub->RemoveMappingContext(Mapping);
        PC->ClearAudioListenerOverride();
    }
    if(Panel)Panel->RemoveFromParent();
    for(auto* Source : {Tone.Get(),FrontAudio.Get(),FinalScore.Get()})if(IsValid(Source))Source->Stop();
    for(auto& Bed:Beds)if(IsValid(Bed))Bed->Stop();
    Super::EndPlay(Why);
}
FString F48Shell::KeyName(E48Action K)const{return ParallelMenu::Describe(Binding(K));}
FString F48Shell::Legend()const{
    return KeyName(E48Action::Forward)+TEXT("  ")+KeyName(E48Action::Left)+TEXT("  ")+KeyName(E48Action::Backward)+TEXT("  ")+KeyName(E48Action::Right);
}
void F48Shell::Message(FString Value){Status=MoveTemp(Value);MessageEnd=FPlatformTime::Seconds()+3.6;}
void F48Shell::Setup(AStationWalker* Owner)
{
    W=Owner;Live.Load();Pending=Live;W->Remap();W->ShowSignal=Live.Signal;
    W->SetTickableWhenPaused(true);
    W->Panel->SetIsFocusable(true);
    W->PC->bShowMouseCursor=true;
    if(!GIsEditor && GEngine && GEngine->GameViewport){
        if(TSharedPtr<SWindow> Window=GEngine->GameViewport->GetWindow())Window->SetTitle(NSLOCTEXT("Parallel48","Title","48 параллель"));
    }
    FString Mode;
    if(auto* Game=W->GetWorld()->GetAuthGameMode())Mode=UGameplayStatics::ParseOption(Game->OptionsString,TEXT("Parallel48"));
#if !UE_BUILD_SHIPPING
    const TCHAR* Args=FCommandLine::Get();
    FParse::Value(Args,TEXT("ParallelTest="),W->Playback.Test);
    for(const TCHAR* T:{TEXT("StationRoute"),TEXT("StationReview"),TEXT("StationTour"),TEXT("StationWidgets"),TEXT("StationControls"),TEXT("FinaleTest")})
        if(FParse::Param(Args,T))PlayTest=true;
    PlayTest|=FCString::Strifind(Args,TEXT("Finale="))!=nullptr;
    if(PlayTest && Mode.IsEmpty())Mode=TEXT("test");
#endif
    W->Poster=LoadObject<UTexture2D>(nullptr,TEXT("/Game/Environment/ValleyArt/Hero/Interface/01_key_art.01_key_art"));
    W->Sounds.Add(TEXT("Steam"),LoadObject<USoundWave>(nullptr,TEXT("/Game/Environment/ValleyArt/Hero/Interface/Steam.Steam")));
    auto Path=[](const FString& Name){return TEXT("/Game/Station/UI48/")+Name+TEXT(".")+Name;};
    W->Panel->Equipment.Reset();
    for(auto Item:{TEXT("Coil"),TEXT("Flag"),TEXT("Ochre"),TEXT("Receiver"),TEXT("Torch"),TEXT("Glass")})
        W->Panel->Equipment.Add(LoadObject<UTexture2D>(nullptr,*Path(FString(TEXT("View_"))+Item)));
    for(auto Sound:{TEXT("Receive0"),TEXT("Receive1"),TEXT("Receive2"),TEXT("Receive3"),TEXT("Select"),TEXT("Confirm")})
        W->Sounds.Add(Sound,LoadObject<USoundWave>(nullptr,*Path(Sound)));
    HasSave=W->Load48(false);
    InFront=Mode.IsEmpty();
    if(Mode==TEXT("resume") && (!HasSave || !W->Load48(true))){
        InFront=true;HasSave=false;Message(TEXT("Не удалось прочитать контрольную точку."));
    }
    if(InFront){
        MainMenu();
    }else{
        if(Mode!=TEXT("resume")){
            AwaitDeparture=Mode==TEXT("new");
            W->Story.Start(TEXT("van"));
            W->Checkpoint();
        }
        ScreenTo(Page::Play);W->CameraTick(0);W->HUDTick();
        if(!PlayTest && !FParse::Param(FCommandLine::Get(),TEXT("nullrhi")))W->Panel->Starting=1;
    }
    UE_LOG(LogTemp,Display,TEXT("P48 ready front=%d resume=%d stage=%d test=%s"),InFront,HasSave,W->Stage,*W->Playback.Test);
}
void F48Shell::MainMenu()
{
    InFront=true;AwaitDeparture=false;TitleAge=-1;
    for(auto& Bed:W->Beds)if(IsValid(Bed))Bed->Stop();
    if(IsValid(W->FinalScore))W->FinalScore->Stop();
    W->GetCharacterMovement()->StopMovementImmediately();
    W->GetMesh()->SetVisibility(false,true);
    for(auto* Part:{W->Probe.Get(),W->Stem.Get(),W->Grip.Get()})if(Part)Part->SetVisibility(false);
    Frame(0);ScreenTo(Page::Main);
    if(W->GetWorld()->AllowAudioPlayback()){
        auto* Wind=LoadObject<USoundWave>(nullptr,*StationData::Path(TEXT("Audio/wind"),TEXT("SoundWave")));
        if(Wind)W->FrontAudio=UGameplayStatics::SpawnSound2D(W,Wind,.21f*Live.Volume[0]*Live.Volume[2]);
    }
}
void F48Shell::ScreenTo(Page Next,int Select)
{
    Screen=Next;Born=FPlatformTime::Seconds();Focus=Select;HoldRow=-1;Rebind=-1;
    Build();
    const bool Game=Next==Page::Play;
    const bool Freeze=!Game && !InFront && Next!=Page::Finish && Next!=Page::Loading;
    W->Paused=Freeze;
    if(IsValid(W->TitleAudio))W->TitleAudio->SetPaused(Freeze);
    if(UGameplayStatics::IsGamePaused(W)!=Freeze)UGameplayStatics::SetGamePaused(W,Freeze);
    W->Panel->SetVisibility(Game?ESlateVisibility::HitTestInvisible:ESlateVisibility::Visible);
    W->PC->SetShowMouseCursor(!Game || W->Ending.Coda<0);
    if(Game){
        W->PC->SetInputMode(FInputModeGameAndUI().SetHideCursorDuringCapture(false).SetLockMouseToViewportBehavior(EMouseLockMode::DoNotLock));
        W->PC->FlushPressedKeys();
        float X=0,Y=0;if(W->PC->GetMousePosition(X,Y))W->Ending.Previous=FVector2D(X,Y);
    }else{
        W->PC->SetInputMode(FInputModeUIOnly().SetWidgetToFocus(W->Panel->TakeWidget()).SetLockMouseToViewportBehavior(EMouseLockMode::DoNotLock));
        W->Panel->SetKeyboardFocus();Running=false;
    }
    UE_LOG(LogTemp,Display,TEXT("P48 page=%d paused=%d rows=%d"),int(Screen),UGameplayStatics::IsGamePaused(W),Rows.Num());
}
void F48Shell::Ask(const FString& What,const FString& Line)
{
    BeforeConfirm=Screen;Decision=What;Question=Line;ScreenTo(Page::Confirm,1);
}
void F48Shell::Build()
{
    using namespace ParallelMenu;
    Rows.Reset();
    auto Add=[&](FString Id,FString Label,float X,float Y,float Width,float Height,FString Value=FString(),int N=-1,bool Adjust=false){
        Rows.Emplace(MoveTemp(Id),MoveTemp(Label),MoveTemp(Value),X,Y,Width,Height,N,Adjust);
    };
    float Y=390;
    const bool Front=Screen==Page::Main;
    bool Low=false;
#if !UE_BUILD_SHIPPING
    if(FParse::Param(FCommandLine::Get(),TEXT("HeroAcross")))Low=Front;
#endif
    const int FrontCount=HasSave?4:3;
    const float Cell=HasSave?296.f:352.f;
    float X=(1920.f-FrontCount*Cell)*.5f;
    if(Front)Y=Low?928:504-FrontCount*33;
    auto Item=[&](const TCHAR* Id,const TCHAR* Label){
        if(Low){Add(Id,Label,X,Y,Cell-8,80);X+=Cell;}
        else if(Front){Add(Id,Label,101,Y,404,64);Y+=66;}
        else {Add(Id,Label,136,Y,610,65);Y+=74;}
    };
    if(Screen==Page::Main){
        if(HasSave)Item(TEXT("resume"),TEXT("Продолжить"));
        Item(TEXT("new"),TEXT("Новая игра"));Item(TEXT("options"),TEXT("Настройки"));
        Item(TEXT("quit"),TEXT("Выход"));
    }else if(Screen==Page::Pause){
        Y=330;Item(TEXT("play"),TEXT("Продолжить"));Item(TEXT("options"),TEXT("Настройки"));Item(TEXT("controls"),TEXT("Управление"));
        if(W->Saved48.Ready)Item(TEXT("retry"),TEXT("С контрольной точки"));
        Item(TEXT("new"),TEXT("Начать заново"));Item(TEXT("main"),TEXT("В главное меню"));
    }else if(Screen==Page::Finish || Screen==Page::Failure){
        Y=665;
        if(Screen==Page::Failure)Item(TEXT("restore"),TEXT("С контрольной точки"));
        else Item(TEXT("replay"),TEXT("Пройти заново"));
        Item(TEXT("menu"),TEXT("В главное меню"));
    }else if(Screen==Page::Confirm || Screen==Page::Video){
        Add(TEXT("yes"),Screen==Page::Video?TEXT("Сохранить"):TEXT("Подтвердить"),530,609,408,68);
        Add(TEXT("no"),Screen==Page::Video?TEXT("Вернуть"):TEXT("Отмена"),980,609,408,68);
    }else if(Screen==Page::Controls || Screen==Page::About){
        Add(TEXT("back"),TEXT("Назад"),160,918,354,65);
        if(Screen==Page::Controls)Add(TEXT("bindings"),TEXT("Изменить клавиши"),1130,918,604,65);
    }else if(Screen==Page::Options){
        for(int I=0;I<4;I++)Add(TEXT("tab"),Tabs[I],158+I*404,199,390,64,FString(),I);
        auto Row=[&](int I,FString Label,FString Value){
            int Count=Tab==2?7:Tab==0?5:6;
            Add(TEXT("adjust"),MoveTemp(Label),158+(I/Count)*814,302+(I%Count)*74,778,64,MoveTemp(Value),I,true);
        };
        auto& S=Pending;
        if(Tab==0){
            Row(0,TEXT("Режим экрана"),WindowModes[FMath::Clamp(S.Window,0,2)]);
            if(S.Window!=1)Row(1,TEXT("Разрешение"),FString::Printf(TEXT("%d × %d"),S.Resolution.X,S.Resolution.Y));
            Row(2,TEXT("Вертикальная синхронизация"),Yes(S.VSync));
            Row(3,TEXT("Частота кадров"),S.Limit?FString::FromInt(S.Limit):TEXT("Без лимита"));
            Row(4,TEXT("Масштаб рендера"),Percent(S.Scale*.01f));
            Row(5,TEXT("Качество"),Quality(S.Quality));
            Row(6,TEXT("Тени"),Quality(S.Shadows));
            Row(7,TEXT("Текстуры"),Quality(S.Textures));
            Row(8,TEXT("Эффекты и туман"),Quality(S.Effects));
        }else if(Tab==1){
            for(int I=0;I<6;I++)Row(I,AudioNames[I],Percent(S.Volume[I]));
        }else if(Tab==2){
            for(int I=0;I<KeysCount;I++)Row(I,Actions[I],I==Rebind?TEXT("Нажмите клавишу"):Describe(S.Keys[I]));
            Row(KeysCount,TEXT("Чувствительность осмотра"),Percent(S.Sensitivity));
            Row(KeysCount+1,TEXT("Инверсия по вертикали"),Yes(S.Invert));
            Row(KeysCount+2,TEXT("Бег"),S.ToggleRun?TEXT("Переключать"):TEXT("Удерживать"));
        }else{
            Row(0,TEXT("Субтитры в пути"),Yes(S.Subtitles));
            Row(1,TEXT("Размер субтитров"),Percent(S.TextScale));
            Row(2,TEXT("Плотная подложка"),Yes(S.Solid));
            Row(3,TEXT("Индикатор сигнала"),Yes(S.Signal));
            Row(4,TEXT("Снизить тряску и вспышки"),Yes(S.Calm));
            Row(5,TEXT("Легенда управления"),Yes(S.ShowKeys));
        }
        Add(TEXT("apply"),TEXT("Применить"),158,918,370,66);
        Add(TEXT("cancel"),TEXT("Отмена"),561,918,365,66);
        Add(TEXT("defaults"),TEXT("По умолчанию"),1378,918,370,66);
    }
    Focus=FMath::Clamp(Focus,0,FMath::Max(0,Rows.Num()-1));
}
void F48Shell::Adjust(int D)
{
    using namespace ParallelMenu;
    if(!Rows.IsValidIndex(Focus))return;
    const auto Entry=Rows[Focus];int N=Entry.Index;
    auto& S=Pending;
    if(Entry.Id==TEXT("tab")){Tab=(Entry.Index+D+4)%4;Focus=Tab;Build();return;}
    if(!Entry.Adjustable)return;
    if(Tab==0){
        auto Change=[D](int& V){V=(V+D+4)%4;};
        switch(N){
        case 0:S.Window=(S.Window+3+D)%3;break;
        case 1:{auto A=Sizes(S.Resolution);int I=A.IndexOfByKey(S.Resolution); S.Resolution=A[(I+D+A.Num())%A.Num()];break;}
        case 2:S.VSync=!S.VSync;break;
        case 3:{int I=0;for(int J=0;J<UE_ARRAY_COUNT(Caps);J++)if(Caps[J]==S.Limit)I=J;
            S.Limit=Caps[(I+D+int(UE_ARRAY_COUNT(Caps)))%int(UE_ARRAY_COUNT(Caps))];break;}
        case 4:S.Scale=FMath::Clamp(S.Scale+D*5,50.f,100.f);break;
        case 5:if(S.Quality<0||S.Quality>3)S.Quality=2;else Change(S.Quality);
            S.Shadows=S.Textures=S.Effects=S.Quality;break;
        case 6:Change(S.Shadows);break;
        case 7:Change(S.Textures);break;
        case 8:Change(S.Effects);break;
        }
    }else if(Tab==1){
        S.Volume[N]=FMath::Clamp(S.Volume[N]+D*.05f,0.f,1.f);
        if(W->FrontAudio)W->FrontAudio->SetVolumeMultiplier(.21f*S.Volume[0]*S.Volume[2]);
    }else if(Tab==2){
        if(N<KeysCount){Rebind=N;Message(TEXT("Назначьте свободную клавишу. Esc отменяет назначение."));}
        if(N==KeysCount)S.Sensitivity=FMath::Clamp(S.Sensitivity+D*.1f,.4f,2.f);
        if(N==KeysCount+1)S.Invert=!S.Invert;
        if(N==KeysCount+2)S.ToggleRun=!S.ToggleRun;
    }else{
        if(N==0)S.Subtitles=!S.Subtitles;
        if(N==1)S.TextScale=FMath::Clamp(S.TextScale+D*.05f,.9f,1.35f);
        if(N==2)S.Solid=!S.Solid;
        if(N==3)S.Signal=!S.Signal;
        if(N==4)S.Calm=!S.Calm;
        if(N==5)S.ShowKeys=!S.ShowKeys;
    }
    Build();
    for(int I=0;I<Rows.Num();I++)if(Rows[I].Id==Entry.Id && Rows[I].Index==N)Focus=I;
}
void F48Shell::AcceptSettings()
{
    auto* G=UGameUserSettings::GetGameUserSettings();
    if(G){G->ConfirmVideoMode();G->SaveSettings();}
    Live=Pending;Live.Store();W->Remap();
    if(W->FrontAudio)W->FrontAudio->SetVolumeMultiplier(.21f*Live.Volume[0]*Live.Volume[2]);
    W->ShowSignal=Live.Signal;Running=false;
    ScreenTo(Parent);Message(TEXT("Настройки сохранены"));
}
void F48Shell::RevertVideo()
{
    if(auto* G=UGameUserSettings::GetGameUserSettings())G->RevertVideoMode();
    Live.ApplyGraphics(true);Pending=Live;
    if(W->FrontAudio)W->FrontAudio->SetVolumeMultiplier(.21f*Live.Volume[0]*Live.Volume[2]);
    ScreenTo(Page::Options,4);Message(TEXT("Восстановлены прежние настройки"));
}
void F48Shell::StartTravel(const FString& Mode)
{
    if(InTransit)return;
    Travel=Mode;InTransit=true;TravelDelay=.34f;
    if(W->FrontAudio)W->FrontAudio->FadeOut(.3f,0);
    ScreenTo(Page::Loading);
}
void F48Shell::Perform(const FString& Id)
{
    Cue(TEXT("Confirm"));
    if(Id==TEXT("play")){ScreenTo(Page::Play);return;}
    if(Id==TEXT("back")){ScreenTo(Parent);return;}
    if(Id==TEXT("new")){
        if(!InFront || HasSave)Ask(TEXT("replay"),TEXT("Начать заново и заменить контрольную точку?"));
        else StartTravel(TEXT("new"));
    }else if(Id==TEXT("resume"))StartTravel(TEXT("resume"));
    else if(Id==TEXT("replay"))StartTravel(TEXT("new"));
    else if(Id==TEXT("main"))Ask(TEXT("menu"),TEXT("Вернуться в главное меню?\nПрогресс после контрольной точки будет потерян."));
    else if(Id==TEXT("menu"))StartTravel(TEXT("menu"));
    else if(Id==TEXT("retry"))Ask(TEXT("restore"),TEXT("Вернуться к последней контрольной точке?"));
    else if(Id==TEXT("restore")){W->Retry();ScreenTo(Page::Play);}
    else if(Id==TEXT("quit"))Ask(TEXT("exit"),TEXT("Выйти из игры?"));
    else if(Id==TEXT("exit")){
        if(W->GetWorld()->WorldType==EWorldType::PIE){
            ScreenTo(Page::Main);Message(TEXT("Чтобы завершить проверку, остановите игру в редакторе."));return;
        }
        UKismetSystemLibrary::QuitGame(W,W->PC,EQuitPreference::Quit,false);
    }else if(Id==TEXT("yes")){
        if(Screen==Page::Video)AcceptSettings();
        else {const FString Next=Decision;Perform(Next);}
    }else if(Id==TEXT("no")){
        if(Screen==Page::Video)RevertVideo();else ScreenTo(BeforeConfirm);
    }else if(Id==TEXT("controls") || Id==TEXT("about")){
        Parent=Screen;ScreenTo(Id==TEXT("controls")?Page::Controls:Page::About);
    }else if(Id==TEXT("options") || Id==TEXT("bindings")){
        if(Screen!=Page::Controls)Parent=Screen;
        Live.Load();Pending=Live;Tab=Id==TEXT("bindings")?2:0;ScreenTo(Page::Options,Tab);
    }else if(Id==TEXT("tab")){
        Tab=Rows[Focus].Index;Focus=Tab;Build();
    }else if(Id==TEXT("defaults")){
        Pending=F48Preferences();Pending.Resolution=Live.Resolution;
        Build();Message(TEXT("Значения по умолчанию. Выберите «Применить», чтобы сохранить."));
    }else if(Id==TEXT("cancel")){
        Pending=Live;if(W->FrontAudio)W->FrontAudio->SetVolumeMultiplier(.21f*Live.Volume[0]*Live.Volume[2]);
        ScreenTo(Parent);
    }else if(Id==TEXT("apply")){
        bool Changed=Live.Window!=Pending.Window || Live.Resolution!=Pending.Resolution;
        if(Changed && W->GetWorld()->WorldType==EWorldType::PIE){
            Pending.Window=Live.Window;Pending.Resolution=Live.Resolution;Changed=false;
            Message(TEXT("Смена окна доступна в самостоятельной игре."));
        }
        Pending.ApplyGraphics(Changed);
        if(Changed){Deadline=FPlatformTime::Seconds()+15;ScreenTo(Page::Video);}
        else AcceptSettings();
    }else if(Id==TEXT("adjust"))Adjust(1);
}
bool F48Shell::Key(FKey K)
{
    if(!Open())return false;
    if(InTransit)return true;
    if(Rebind>=0){
        if(K==EKeys::Escape){Rebind=-1;Status.Empty();Build();return true;}
        if(!ParallelMenu::FreeKey(K)){Message(TEXT("Клавиша зарезервирована. Выберите другую."));return true;}
        for(int I=0;I<ParallelMenu::KeysCount;I++)if(I!=Rebind && Pending.Keys[I]==K){
            Message(FString(TEXT("Клавиша занята. Действие «"))+ParallelMenu::Actions[I]+TEXT("»."));return true;
        }
        Pending.Keys[Rebind]=K;Rebind=-1;Status.Empty();Build();return true;
    }
    if(K==EKeys::Escape||K==EKeys::RightMouseButton){
        if(Screen==Page::Main)Perform(TEXT("quit"));
        else if(Screen==Page::Pause)Perform(TEXT("play"));
        else if(Screen==Page::Options)Perform(TEXT("cancel"));
        else if(Screen==Page::Confirm||Screen==Page::Video)Perform(TEXT("no"));
        else if(Screen==Page::Finish || Screen==Page::Failure)Perform(TEXT("menu"));
        else Perform(TEXT("back"));
        return true;
    }
    if(!Rows.IsValidIndex(Focus))return true;
    if(K==EKeys::Enter || K==EKeys::SpaceBar){
        FString Command=Rows[Focus].Id;Perform(Command);return true;
    }
    if(K==EKeys::Tab&&Screen==Page::Options){Tab=(Tab+1)%4;Focus=Tab;Build();return true;}
    int Sign=K==EKeys::Left||K==EKeys::Up?-1:1;
    if(K==EKeys::Left || K==EKeys::Right){
        if(Rows[Focus].Adjustable || Rows[Focus].Id==TEXT("tab"))Adjust(Sign);
        else Focus=(Focus+Sign+Rows.Num())%Rows.Num();
    }else if(K==EKeys::Up||K==EKeys::Down||K==EKeys::Tab){
        Focus=(Focus+Sign+Rows.Num())%Rows.Num();
    }
    return true;
}
bool F48Shell::Mouse(FVector2D At,bool Press,bool Release)
{
    if(!Open())return false;
    if(InTransit||Rebind>=0)return true;
    if(!Press&&!Release && (At-LastMouse).SizeSquared()<.1)return true;
    LastMouse=At;int Index=-1;
    for(int I=0;I<Rows.Num();++I){
        const auto& R=Rows[I];
        if(At.X>=R.X&&At.Y>=R.Y&&At.X<=R.X+R.W&&At.Y<=R.Y+R.H){Index=I;break;}
    }
    if(Index>=0)Focus=Index;
    if(Press)HoldRow=Index;
    if(Release){
        bool Ok=Index>=0 && Index==HoldRow;HoldRow=-1;
        if(Ok){
            auto R=Rows[Index];
            if(R.Adjustable){
                if(Tab==1 && At.X>=R.X+400 && At.X<=R.X+676){
                    Pending.Volume[R.Index]=FMath::Clamp(FMath::RoundToFloat((At.X-R.X-400)/13.8)*.05f,0.f,1.f);
                    if(W->FrontAudio)W->FrontAudio->SetVolumeMultiplier(.21f*Pending.Volume[0]*Pending.Volume[2]);
                    Build();
                }else Adjust(At.X-R.X<R.W*.6?-1:1);
            }else Perform(R.Id);
        }
    }
    return true;
}
void F48Shell::Frame(float Dt)
{
    auto* Camera=W->View.Get();
    const float T=InFront ? Elapsed : FMath::Max(0.f,FinishAge-1.6f);
    const float A=InFront ? FMath::Sin(T*.083f) : FMath::SmoothStep(0.f,9.f,T);
    FVector Eye=InFront?FVector(8900+32*A,14410+61*A,3217+4*A):FVector(8900-A*440,14220-250*A,3350+A*200);
    FVector Aim=InFront?FVector(10530,14850+12*A,3180):Eye+FRotator(-7.f-3.f*A,17.f+3.f*A,0).Vector()*2300;
    Camera->SetProjectionMode(ECameraProjectionMode::Perspective);
    Camera->SetFieldOfView(InFront?65:72);
    Camera->SetWorldLocationAndRotation(Eye,(Aim-Eye).Rotation());
    W->UpdateMist(true);
}
void F48Shell::Update(float Dt)
{
    if(PreviousFocus!=Focus){
        if(Open() && PreviousFocus>=0 && FPlatformTime::Seconds()-FocusAt>.065)Cue(TEXT("Select"));
        PreviousFocus=Focus;FocusAt=FPlatformTime::Seconds();
    }
    if(Screen==Page::Video && FPlatformTime::Seconds()>=Deadline)RevertVideo();
    if(InTransit){
        TravelDelay-=FMath::Min(Dt,.055f);
        if(TravelDelay<=0){
            TravelDelay=60;
            FString Opt=Travel==TEXT("menu")?FString():TEXT("Parallel48=")+Travel;
            UGameplayStatics::OpenLevel(W,TEXT("/Game/Station/Valley"),true,Opt);
        }
        return;
    }
    if(W->Paused)return;
    Elapsed+=Dt;
    if(InFront){Frame(Dt);return;}
    if(W->Story.Done() && !PlayTest){
        FinishAge+=Dt;
        if(FinishAge>1.45f){
            W->Ending.ShowHall(true);
            for(auto K:{TEXT("Leaf"),TEXT("Surround"),TEXT("Padlock")})W->Ending.Mesh[K]->SetVisibility(true);
            Frame(Dt);
        }
        if(FinishAge>7.5f && Screen==Page::Play)ScreenTo(Page::Finish);
    }
}
