#include "StationCoda.h"
#include "Finale.h"

UStationCodaVoice::UStationCodaVoice(const FObjectInitializer& Init):Super(Init)
{
    NumChannels=2;
    SetSampleRate(48000);
    Duration=INDEFINITELY_LOOPING_DURATION;
    bLooping=false;
    VirtualizationMode=EVirtualizationMode::PlayWhenSilent;
    Priority=8.f;
}

int32 UStationCodaVoice::OnGeneratePCMAudio(TArray<uint8>& Out,int32 Count)
{
    // One score in D. The two sides of each sustained voice drift slightly out of tune.
    struct FChord { double At,Root,Third,Fifth; };
    static constexpr FChord Pads[]={
        {0,73.416,155.56,220},{6,73.416,164.81,220},{12.7,58.27,146.83,220},
        {19.4,55,130.81,196},{25.2,65.406,164.81,196},{31.4,73.416,146.83,220}
    };
    struct FNote { double At,Hz,Level; };
    static constexpr FNote Notes[]={
        {5.4,293.66,.08},{8.9,220,.065},{12.8,146.83,.08},{14.1,220,.05},
        {15.9,329.63,.068},{19.8,196,.08},{22.6,261.63,.06},{23.9,293.66,.084},
        {26.4,164.81,.06},{27.8,196,.07},{29.1,293.66,.075},{30.8,329.63,.08},
        {32.7,146.83,.102},{32.9,220,.074},{33.7,369.99,.062},{35.5,293.66,.094}
    };
    Out.SetNumUninitialized(Count*sizeof(int16));
    auto* PCM=reinterpret_cast<int16*>(Out.GetData());
    for(int32 I=0;I<Count;++I){
        const int Channel=Sample&1;
        const int Side=Channel?1:-1;
        const double T=(Sample++/2)/48000.;
        auto Wave=[](double Time,double Hz,double Phase=0.){return FMath::Sin(UE_DOUBLE_TWO_PI*Time*Hz+Phase);};
        const double Rise=FMath::SmoothStep(18.,36.,T);
        const double Quiet=1.-FMath::SmoothStep(36.,38.5,T);
        double Mix=0;
        if(Quiet>0){
            for(const auto& Pad:Pads){
                const double U=T-Pad.At;
                if(U<=0 || U>=9.6)continue;
                const double A=FMath::SmoothStep(0.,2.8,U)*(1.-FMath::SmoothStep(5.7,9.6,U));
                const double Flutter=.33*Wave(T,.17,.5*Side);
                Mix+=A*(.078*Wave(U,Pad.Root)+.029*Wave(U,2*Pad.Root+.12*Side,Flutter)
                    +(.024+.016*Rise)*Wave(U,Pad.Third+.19*Side,Flutter)
                    +.022*Wave(U,Pad.Fifth-.23*Side)+.013*Rise*Wave(U,2*Pad.Fifth+.25*Side,Flutter));
            }
            // Narrow the noise to a soft, slowly changing band of air around the pumps.
            Seed=Seed*1664525u+1013904223u;
            const double Noise=double(Seed>>8)/8388608.-1.;
            Gust[Channel]+=(Noise-Gust[Channel])*(.123+.029*Wave(T,.145,Side*.4));
            Rumble[Channel]+=(Gust[Channel]-Rumble[Channel])*.018;
            const double Wind=.044+.014*Wave(T,.11)+.011*Wave(T,.28,Side*.4);
            Mix+=Wind*(Gust[Channel]-Rumble[Channel])*FMath::SmoothStep(0.,1.2,T);
            // Long, inharmonic metallic tails over the wind.
            const double Bow=FMath::SmoothStep(0.,1.4,T)*(1.-FMath::SmoothStep(12.,29.,T));
            Mix+=Bow*(.036*Wave(T,48.91,.37*Wave(T,.71))+.019*Wave(T,98.3+.17*Side)
                +.009*Wave(T,318.2+.22*Side,1.3*Wave(T,.42))+.004*Wave(T,592.45-.41*Side));
            for(const auto& N:Notes){
                const double U=T-N.At-Side*.003;
                if(U<=0 || U>=8)continue;
                const double Tail=FMath::Exp(-U*.88);
                Mix+=N.Level*FMath::SmoothStep(0.,.042,U)*Tail*(Wave(U,N.Hz)
                    +.31*Wave(U,N.Hz*1.001+.16*Side)+Tail*(.29*Wave(U,2.003*N.Hz)+.12*Wave(U,3.015*N.Hz)));
            }
            Mix*=Quiet;
        }
        const double U=T-FStationFinale::TitleAt;
        if(U>0){
            const double Bell=FMath::SmoothStep(0.,.023,U)*FMath::Exp(-.64*U);
            Mix+=Bell*(.21*Wave(U,55.,-3.1*FMath::Exp(-8.*U))+.101*Wave(U,110)
                +.064*Wave(U,146.83+.18*Side)+.047*Wave(U,220-.28*Side)
                +.026*Wave(U,441.6+.4*Side)+.013*Wave(U,888.1+.77*Side)*Bell);
        }
        PCM[I]=int16(FMath::Clamp(Mix*30600.,-32767.,32767.));
    }
    return Count;
}
