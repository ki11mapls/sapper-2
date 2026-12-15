#pragma once
#include "CoreMinimal.h"
#include "Dom/JsonObject.h"
#include "Serialization/JsonSerializer.h"

namespace StationData {
using Object = TSharedPtr<FJsonObject>;
using Value = TSharedPtr<FJsonValue>;
inline Object Read(const TCHAR* Name)
{
    FString Text;
    Object Result;
    if (!FFileHelper::LoadFileToString(Text, *(FPaths::ProjectContentDir()/TEXT("Data")/Name))
        || !FJsonSerializer::Deserialize(TJsonReaderFactory<>::Create(Text), Result))
        UE_LOG(LogTemp,Fatal,TEXT("Invalid station data %s"), Name);
    return Result;
}
inline FVector Vector(Value V)
{
    const auto& A = V->AsArray();
    return FVector(A[0]->AsNumber(),A[1]->AsNumber(),A[2]->AsNumber());
}
inline FString Str(Object O,const TCHAR* Key)
{
    FString S;
    O->TryGetStringField(Key,S);
    return S;
}
inline FString Path(const FString& Key,const TCHAR* Kind=TEXT("StaticMesh"),int Index=0)
{
    static Object Files=Read(TEXT("assets.json"));
    if (!Files->HasField(Key)) return {};
    return Files->GetObjectField(Key)->GetArrayField(Kind)[Index]->AsString();
}
}
