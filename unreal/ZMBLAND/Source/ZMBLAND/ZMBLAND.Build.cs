using UnrealBuildTool;

public class ZMBLAND : ModuleRules
{
	public ZMBLAND(ReadOnlyTargetRules Target) : base(Target)
	{
		// Les sources ont des utilitaires locaux homonymes (ex. ThePlayer).
		bUseUnity = false;
		PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;

		// Les dossiers du module sont visibles depuis tous les fichiers : #include "Core/ZCoord.h", etc.
		PublicIncludePaths.Add(ModuleDirectory);

		PublicDependencyModuleNames.AddRange(new string[]
		{
			"Core", "CoreUObject", "Engine", "InputCore", "EnhancedInput",
			"Json", "JsonUtilities",
			"UMG", "Slate", "SlateCore",
			"AIModule", "NavigationSystem", "GameplayTasks",
			"Niagara", "PhysicsCore", "AssetRegistry", "RHI"
		});

		// Outils de l'éditeur (UZEditorOutils : volume de navigation de la carte) : seulement dans l'éditeur.
		if (Target.bBuildEditor)
		{
			PrivateDependencyModuleNames.AddRange(new string[] { "UnrealEd", "RenderCore" });
		}
	}
}
