using UnrealBuildTool;
using System.Collections.Generic;

public class ZMBLANDEditorTarget : TargetRules
{
	public ZMBLANDEditorTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Editor;
		DefaultBuildSettings = BuildSettingsVersion.Latest;
		IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
		ExtraModuleNames.Add("ZMBLAND");
	}
}
