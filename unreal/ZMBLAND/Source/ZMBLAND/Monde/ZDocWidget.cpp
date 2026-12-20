#include "Monde/ZDocWidget.h"
#include "Audio/ZAudioSubsystem.h"
#include "Brushes/SlateRoundedBoxBrush.h"
#include "Fonts/FontMeasure.h"
#include "Framework/Application/SlateApplication.h"
#include "Rendering/DrawElements.h"
#include "Styling/CoreStyle.h"
#include "Styling/SlateBrush.h"
#include "Engine/Texture2D.h"
#include "GameFramework/PlayerController.h"
#include "Kismet/GameplayStatics.h"

namespace
{
	const FVector2D Ref(1920.f, 1080.f);

	/** Écrit S en lignes de largeur W (px de référence) ; renvoie la hauteur. Les ** du texte (gras) sont retirés. */
	float DrawWrapped(FSlateWindowElementList& L, int32 Layer, const FGeometry& G, const FVector2D& O, float S, const FString& Text,
		FVector2D At, float W, float Size, const FLinearColor& Col, bool bBold)
	{
		const FSlateFontInfo Font = FCoreStyle::GetDefaultFontStyle(bBold ? "Bold" : "Regular", FMath::Max(1, FMath::RoundToInt(Size * 0.75f * S)));
		const TSharedRef<FSlateFontMeasure> M = FSlateApplication::Get().GetRenderer()->GetFontMeasureService();
		const float Lh = Size * 1.35f;
		float Y = At.Y;
		TArray<FString> Paras;
		Text.Replace(TEXT("**"), TEXT("")).ParseIntoArray(Paras, TEXT("\n"), false);
		for (const FString& P : Paras)
		{
			TArray<FString> Words;
			P.ParseIntoArray(Words, TEXT(" "));
			FString Line;
			auto Flush = [&]()
			{
				const FVector2D Sz = M->Measure(Line, Font);
				FSlateDrawElement::MakeText(L, Layer, G.ToPaintGeometry(Sz, FSlateLayoutTransform(O + FVector2D(At.X, Y) * S)), Line, Font, ESlateDrawEffect::None, Col);
				Y += Lh;
				Line.Reset();
			};
			for (const FString& Wd : Words)
			{
				const FString Try = Line.IsEmpty() ? Wd : Line + TEXT(" ") + Wd;
				if (!Line.IsEmpty() && M->Measure(Try, Font).X > W * S)
				{
					Flush();
					Line = Wd;
				}
				else
				{
					Line = Try;
				}
			}
			if (Line.IsEmpty())
			{
				Y += Lh * 0.6f;              // ligne vide : un paragraphe
			}
			else
			{
				Flush();
			}
		}
		return Y - At.Y;
	}
}

void UZDocWidget::NativeOnInitialized()
{
	Super::NativeOnInitialized();
	SetIsFocusable(true);
}

void UZDocWidget::Open(const FZDocText& Doc, const FString& Entete, const FString& Texte)
{
	D = Doc;
	Head = Entete;
	Body = Texte;
	OpenT = 0.f;
	// une photo : le tirage en grand (T_Doc_<id>_photo), sinon l'image de la feuille (T_Doc_<id>)
	Photo = nullptr;
	if (D.Kind == TEXT("photo"))
	{
		for (const FString& Suffix : {FString(TEXT("_photo")), FString()})
		{
			const FString Name = FString::Printf(TEXT("T_Doc_%s%s"), *D.Id.ToString(), *Suffix);
			Photo = LoadObject<UTexture2D>(nullptr, *FString::Printf(TEXT("/Game/ZMB/Documents/%s.%s"), *Name, *Name), nullptr, LOAD_NoWarn | LOAD_Quiet);
			if (Photo)
			{
				break;
			}
		}
	}
	PhotoBrush.Reset();
	APlayerController* PC = GetOwningPlayer();
	if (!PC)
	{
		return;
	}
	AddToViewport(20);
	FInputModeUIOnly Mode;
	Mode.SetWidgetToFocus(TakeWidget());
	PC->SetInputMode(Mode);
	if (GetOwningPlayer() && GetOwningPlayer()->GetNetMode()==NM_Standalone) UGameplayStatics::SetGamePaused(this, true);
	if (UZAudioSubsystem* A = UZAudioSubsystem::Get(PC))
	{
		A->Play(TEXT("pickup"), -14.f, 0.7f);
	}
}

void UZDocWidget::Close()
{
	RemoveFromParent();
	if (APlayerController* PC = GetOwningPlayer())
	{
		PC->SetInputMode(FInputModeGameOnly());
		if (UZAudioSubsystem* A = UZAudioSubsystem::Get(PC))
		{
			A->Play(TEXT("pickup"), -16.f, 0.6f);
		}
	}
	if (GetOwningPlayer() && GetOwningPlayer()->GetNetMode()==NM_Standalone) UGameplayStatics::SetGamePaused(this, false);
}

void UZDocWidget::NativeTick(const FGeometry& G, float Dt)
{
	Super::NativeTick(G, Dt);
	OpenT += Dt;
}

FReply UZDocWidget::NativeOnKeyDown(const FGeometry& G, const FKeyEvent& E)
{
	const FKey K = E.GetKey();
	if (OpenT > 0.25f && (K == EKeys::E || K == EKeys::Escape || K == EKeys::SpaceBar || K == EKeys::Enter || K == EKeys::Gamepad_FaceButton_Bottom
		|| K == EKeys::Gamepad_FaceButton_Right || K == EKeys::Gamepad_FaceButton_Left || K == EKeys::Gamepad_Special_Right))
	{
		Close();
	}
	return FReply::Handled();
}

FReply UZDocWidget::NativeOnMouseButtonDown(const FGeometry& G, const FPointerEvent& E)
{
	if (OpenT > 0.25f)
	{
		Close();
	}
	return FReply::Handled();
}

int32 UZDocWidget::NativePaint(const FPaintArgs& Args, const FGeometry& AllottedGeometry, const FSlateRect& MyCullingRect,
	FSlateWindowElementList& OutDrawElements, int32 LayerId, const FWidgetStyle& InWidgetStyle, bool bParentEnabled) const
{
	LayerId = Super::NativePaint(Args, AllottedGeometry, MyCullingRect, OutDrawElements, LayerId, InWidgetStyle, bParentEnabled);
	const FVector2D Size = AllottedGeometry.GetLocalSize();
	const float S = FMath::Min(Size.X / Ref.X, Size.Y / Ref.Y);
	const FVector2D O = (Size - Ref * S) * 0.5f;
	const int32 L = LayerId + 1;
	auto Box = [&](const FVector2D& P, const FVector2D& Sz, const FLinearColor& Fill, float Rad)
	{
		const FSlateRoundedBoxBrush B(Fill, Rad * S);
		FSlateDrawElement::MakeBox(OutDrawElements, L, AllottedGeometry.ToPaintGeometry(Sz * S, FSlateLayoutTransform(O + P * S)), &B);
	};
	{
		const FSlateRoundedBoxBrush Veil(FLinearColor(0.f, 0.f, 0.f, 0.72f), 0.f);
		FSlateDrawElement::MakeBox(OutDrawElements, L, AllottedGeometry.ToPaintGeometry(), &Veil);
	}
	if (Photo)
	{
		// la photo, tirage brillant à bord blanc, et sa légende
		const float Ar = float(Photo->GetSizeX()) / FMath::Max(1.f, float(Photo->GetSizeY()));
		const float Ph = 760.f, Pw = Ph * Ar;
		const FVector2D P((1920.f - Pw) * 0.5f, 120.f);
		Box(P - FVector2D(24.f, 24.f), FVector2D(Pw + 48.f, Ph + 48.f), FLinearColor(0.93f, 0.92f, 0.88f), 4.f);
		if (!PhotoBrush.IsValid())
		{
			PhotoBrush = MakeShared<FSlateBrush>();
			PhotoBrush->SetResourceObject(Photo);
			PhotoBrush->ImageSize = FVector2D(Photo->GetSizeX(), Photo->GetSizeY());
		}
		FSlateDrawElement::MakeBox(OutDrawElements, L, AllottedGeometry.ToPaintGeometry(FVector2D(Pw, Ph) * S, FSlateLayoutTransform(O + P * S)), PhotoBrush.Get());
		DrawWrapped(OutDrawElements, L, AllottedGeometry, O, S, D.Titre, FVector2D(P.X, P.Y + Ph + 50.f), Pw, 26.f, FLinearColor(0.86f, 0.82f, 0.74f), true);
	}
	else
	{
		// la feuille : papier légèrement jauni, en-tête, titre, texte
		const FVector2D P(510.f, 70.f), Sz(900.f, 940.f);
		Box(P + FVector2D(10.f, 12.f), Sz, FLinearColor(0.f, 0.f, 0.f, 0.45f), 2.f);
		Box(P, Sz, FLinearColor(0.88f, 0.85f, 0.77f), 2.f);
		const FLinearColor Ink(0.12f, 0.11f, 0.1f);
		float Y = P.Y + 50.f;
		if (!Head.IsEmpty())
		{
			Y += DrawWrapped(OutDrawElements, L, AllottedGeometry, O, S, Head, FVector2D(P.X + 60.f, Y), Sz.X - 120.f, 17.f, FLinearColor(0.3f, 0.28f, 0.26f), false) + 18.f;
		}
		Y += DrawWrapped(OutDrawElements, L, AllottedGeometry, O, S, D.Titre.ToUpper(), FVector2D(P.X + 60.f, Y), Sz.X - 120.f, 30.f, Ink, true) + 20.f;
		DrawWrapped(OutDrawElements, L, AllottedGeometry, O, S, Body, FVector2D(P.X + 60.f, Y), Sz.X - 120.f, 21.f, Ink, false);
	}
	DrawWrapped(OutDrawElements, L, AllottedGeometry, O, S, TEXT("E · ÉCHAP · A : REFERMER"), FVector2D(810.f, 1040.f), 400.f, 16.f, FLinearColor(0.7f, 0.68f, 0.62f), true);
	return L + 1;
}
