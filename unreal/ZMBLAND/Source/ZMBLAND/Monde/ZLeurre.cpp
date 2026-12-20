#include "Monde/ZLeurre.h"
#include "Monde/ZMondeOutils.h"
#include "Zombies/ZPopulationSubsystem.h"
#include "Zombies/ZZombie.h"
#include "Audio/ZAudioSubsystem.h"
#include "Engine/World.h"
#include "Kismet/GameplayStatics.h"

AZLeurre::AZLeurre()
{
	PrimaryActorTick.bCanEverTick=true;
	SetRootComponent(CreateDefaultSubobject<USceneComponent>(TEXT("Centre")));
	InitialLifeSpan=6.f;
}

void AZLeurre::Lancer(bool Verre,FVector Direction)
{
	using namespace ZMonde;
	Fragile=Verre;
	Vitesse=Direction*(Verre ? 1450.0 : 1150.0)+FVector(0,0,205);
	if(Verre)
	{
		auto* M=Solid(this,FLinearColor(.07f,.23f,.14f),.2f);
		Piece(this,GetRootComponent(),"Corps",{.075,.075,.19},{0,0,0},M,false)->SetStaticMesh(Cylinder());
		Piece(this,GetRootComponent(),"Col",{.034,.034,.08},{0,0,.135},M,false)->SetStaticMesh(Cylinder());
	}
	else Piece(this,GetRootComponent(),"Terre",{.19,.095,.055},{0,0,0},Solid(this,FLinearColor(.4f,.13f,.06f)),false);
}

void AZLeurre::Tick(float Dt)
{
	Super::Tick(Dt);
	const FVector O=GetActorLocation();
	const FVector G(0,0,GetWorld()->GetGravityZ());
	const FVector Fin=O+Vitesse*Dt+G*(.5*Dt*Dt);
	FCollisionQueryParams Q(SCENE_QUERY_STAT(Leurre),false,this);
	Q.AddIgnoredActor(GetOwner());
	FHitResult H;
	if (!GetWorld()->SweepSingleByChannel(H,O,Fin,FQuat::Identity,ECC_Visibility,FCollisionShape::MakeSphere(4.f),Q))
	{
		Vitesse+=G*Dt;
		SetActorLocation(Fin);
		AddActorLocalRotation(FRotator(490.f*Dt,120.f*Dt,0));
		return;
	}
	if (auto* Pop=UZPopulationSubsystem::Get(this)) Pop->Noise(H.Location,Fragile?26.f:16.f,"leurre");
	if (auto* Audio=UZAudioSubsystem::Get(this)) Audio->PlayAt(Fragile?FName("shell"):FName("clunk"),H.Location,-3.f);
	if (auto* Z=Cast<AZZombie>(H.GetActor()))
		UGameplayStatics::ApplyPointDamage(Z,Fragile?8.f:40.f,Vitesse.GetSafeNormal(),H,GetInstigatorController(),this,nullptr);
	Destroy();
}
