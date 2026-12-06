class RPGInteraction extends Interaction;

struct Vec2
{
	var float X, Y;
};

struct Rect
{
	var float X, Y, W, H;
};

//Copied values of a live RPGDamageText, so no Actor or Pawn reference is held across frames
struct DamageSnapshot
{
	var int Amount;
	var vector Spot;
	var float SpawnTime;
	var float ScatterX, ScatterY;
};

//Copied text and colour of one owned monster, so no FriendlyPawnReplicationInfo is held across frames
struct OwnedMonsterRow
{
	var string TierText;
	var string MonsterName;
	var Color TierColor;
};

var RPGPlayerReplicationInfo RPRI;
var float NextRPRITry;
var bool bWarnedNoRPRI;
var float NextDamageScan;
var array<DamageSnapshot> DamageSnaps;

//Player toggle for interaction text, bars and damage numbers (InvasionPro client setting), re-read every 2 seconds
var bool bHideInteractionElements;
var float NextInteractionSettingsRead;

var RPGSettings Settings;
var RPGCharSettings CharSettings;

var float TimeSeconds;

//Owned monster rows are copied values refreshed on a timer; no object references are kept across frames
var float NextOwnedMonsterScan;
var array<OwnedMonsterRow> OwnedMonsterRows;

var bool bMenuEnabled; //false as long as server settings were not yet received

var bool bUpdateCanvas;

var bool bDefaultBindings, bDefaultArtifactBindings; //use default keybinds because user didn't set any
var float LastLevelMessageTime;
var Color EXPBarColor, DisabledOverlay, RedColor, WhiteColor, WhiteTrans;
var Color HUDColorTeam[4];
var localized string LevelText;

var Material ArtifactBorderMaterial;
var Rect ArtifactBorderMaterialRect;
var float ArtifactBorderSize;
var float ArtifactHighlightIndention;
var float ArtifactIconInnerScale;

var string LastWeaponExtra;

//Holding an artifact key keeps cycling; the alias itself only fires on press
var EInputKey HeldArtifactKey;
var int HeldArtifactDir; //+1 next, -1 previous, 0 when no artifact key is held
var float HeldArtifactNextTime;
var float ArtifactRepeatDelay, ArtifactRepeatInterval;

var class<RPGArtifact> LastSelectedArtifact;
var string LastSelItemName, LastSelExtra;
var float ArtifactDrawTimer;
var Color ArtifactDrawColor;
var float DamageSpectrumMax; // damage at or above this draws fully red (300)
var Color DamageSpectrumStop[5]; // white, blue, green, yellow, red

var float ExpGain, ExpGainTimer, ExpGainDurationForever;

var array<string> Hint;
var float HintTimer;
var float HintDuration;
var Color HintColor;

var localized string ArtifactTutorialText;

//Artifact selection options
var RPGArtifact SelectionArtifact;
var int SelectionPage; //0-based page of SelectionArtifact's options, 9 per page

const SelectionPageSize = 9;

//Weapon loadout menu, opened by the RPRI on spawn when the player owns several weapon packs
var bool bLoadoutOpen;
var array<string> LoadoutNames;
var int LoadoutPage;

//Status icon
var Material StatusIconBorderMaterial;
var Rect StatusIconBorderMaterialRect;
var Vec2 StatusIconSize;
var float StatusIconInnerScale;
var Color StatusIconOverlay;

//Pre-calculated values for PostRender - updated if the canvas size or settings changed
var Vec2 CanvasSize, FontScale, ArtifactIconPos, StatusIconPos;
var Rect ExpBarRect;
var Font TextFont;
var float ArtifactIconSize;

event Initialized()
{
	CheckBindings();
	TextFont = Font(DynamicLoadObject("UT2003Fonts.jFontSmall", class'Font'));
	
	//Load client settings
	Settings = new(None, "TitanRPG") class'RPGSettings';
	
	FindRPRI();
	CharSettings = new(None, RPRI.PRI.PlayerName) class'RPGCharSettings';
}

function CheckBindings()
{
	local EInputKey Key;
	local string KeyName, KeyBinding;
	
	bDefaultBindings = true;
	bDefaultArtifactBindings = true;
	
	//detect if user made custom binds for our aliases
	for(Key = IK_None; Key < IK_OEMClear; Key = EInputKey(Key + 1))
	{
		KeyName = ViewportOwner.Actor.ConsoleCommand("KEYNAME" @ Key);
		KeyBinding = ViewportOwner.Actor.ConsoleCommand("KEYBINDING" @ KeyName);
		
		if(KeyBinding ~= "RPGStatsMenu")
			bDefaultBindings = false;
		else if (KeyBinding ~= "ActivateItem" || KeyBinding ~= "NextItem" || KeyBinding ~= "PrevItem")
			bDefaultArtifactBindings = false;

		if(!bDefaultBindings && !bDefaultArtifactBindings)
			break;
	}
}

exec function RPGStatsMenu()
{
	if(bMenuEnabled)
	{
		if(RPRI == None)
			FindRPRI();

		if(RPRI != None)
		{
			ViewportOwner.GUIController.OpenMenu(class'MutTitanRPG'.default.PackageName $ ".RPGMenu");
			RPGMenu(GUIController(ViewportOwner.GUIController).TopPage()).InitFor(RPRI);
		}
	}
}

exec function RPGSwitch(string NewName) {
    if(RPRI == None)
        FindRPRI();

    if(RPRI != None) {
        RPRI.ServerSwitchBuild(NewName);
    }
}

//Detect pressing of a key bound to one of our aliases
//KeyType() would be more appropriate for what's done here, but Key doesn't seem to work/be set correctly for that function
//which prevents ConsoleCommand() from working on it
function bool KeyEvent(EInputKey Key, EInputAction Action, float Delta)
{
	local int n;

	if(Key == HeldArtifactKey && Action == IST_Release)
	{
		HeldArtifactDir = 0;
		return false;
	}

	if(Action != IST_Press)
		return false;

	if(bLoadoutOpen && RPRI != None && ViewportOwner.Actor.Pawn != None)
	{
		if(Key == IK_Escape)
		{
			RPRI.ServerCloseLoadout();
			CloseLoadout();
			return true;
		}
		else if(Key == IK_0)
		{
			if(GetLoadoutPageCount() > 1)
			{
				LoadoutPage = (LoadoutPage + 1) % GetLoadoutPageCount();
				RPRI.ServerSetLoadoutPage(LoadoutPage);
			}
			return true;
		}
		else if(Key >= IK_1 && Key <= IK_9)
		{
			n = LoadoutPage * SelectionPageSize + (Key - IK_1);
			if(n < LoadoutNames.Length)
			{
				RPRI.ServerSelectLoadout(n);
				CloseLoadout();
			}
			return true;
		}
	}
	
	if(SelectionArtifact != None)
	{
		if(Key == IK_Escape)
		{
			SelectionArtifact.ServerCloseSelection();
			SelectionArtifact = None;
			return true;
		}
		else if(Key == IK_0)
		{
			if(GetSelectionPageCount() > 1)
			{
				SelectionPage = (SelectionPage + 1) % GetSelectionPageCount();
				if(SelectionArtifact.IsA('Artifact_SummonMonster'))
					RPRI.ServerSetSummonPage(SelectionPage);
			}
			return true;
		}
		else if(Key >= IK_1 && Key <= IK_9)
		{
			n = SelectionPage * SelectionPageSize + (Key - IK_1);
			
			if(n < SelectionArtifact.GetNumOptions())
			{
				SelectionArtifact.ServerSelectOption(n);
				SelectionArtifact = None;
			}
			
			return true;
		}
	}
	
	if(bDefaultBindings && Key == IK_L)
	{
		RPGStatsMenu();
		return true;
	}
	else if(bDefaultArtifactBindings && ViewportOwner.Actor.Pawn != None)
	{
		if(Key == IK_U)
		{
			ViewportOwner.Actor.ActivateItem();
			return true;
		}
		else if(Key == IK_LeftBracket)
		{
			StartArtifactHold(Key, -1);
			CycleArtifact(-1);
			return true;
		}
		else if(Key == IK_RightBracket)
		{
			StartArtifactHold(Key, 1);
			CycleArtifact(1);
			return true;
		}
	}

	//Custom binds to NextItem/PrevItem are run by the engine after this returns false
	if(ViewportOwner.Actor.Pawn != None)
		StartArtifactHoldForBinding(Key);

	//Don't care about this event, pass it on for further processing
	return false;
}

//Called every tick from RPGPlayerReplicationInfo, since interaction Tick is not reliably delivered. IST_Hold is not either
function ArtifactHoldTick()
{
	if(HeldArtifactDir != 0 && ViewportOwner.Actor.Level.TimeSeconds >= HeldArtifactNextTime)
	{
		CycleArtifact(HeldArtifactDir);
		HeldArtifactNextTime = ViewportOwner.Actor.Level.TimeSeconds + ArtifactRepeatInterval;
	}
}

function StartArtifactHold(EInputKey Key, int Dir)
{
	HeldArtifactKey = Key;
	HeldArtifactDir = Dir;
	HeldArtifactNextTime = ViewportOwner.Actor.Level.TimeSeconds + ArtifactRepeatDelay;
}

//Starts a hold for a key the user bound to NextItem or PrevItem
function StartArtifactHoldForBinding(EInputKey Key)
{
	local string KeyName, KeyBinding;

	KeyName = ViewportOwner.Actor.ConsoleCommand("KEYNAME" @ int(Key));
	KeyBinding = ViewportOwner.Actor.ConsoleCommand("KEYBINDING" @ KeyName);

	if(KeyBinding ~= "NextItem")
		StartArtifactHold(Key, 1);
	else if(KeyBinding ~= "PrevItem")
		StartArtifactHold(Key, -1);
}

//Called by the Server Binds keys for Next/Previous Artifact on press. KeyNum is the pressed key so release is matched like the bracket keys
exec function RPGArtifactHoldStart(int Dir, optional int KeyNum)
{
	if(ViewportOwner.Actor.Pawn == None)
		return;

	StartArtifactHold(EInputKey(KeyNum), Dir);
	CycleArtifact(Dir);
}

exec function RPGArtifactHoldStop()
{
	HeldArtifactDir = 0;
}

//Same calls the bound aliases make on the player and pawn
function CycleArtifact(int Dir)
{
	if(ViewportOwner.Actor.Pawn == None)
		return;

	if(Dir > 0)
		ViewportOwner.Actor.Pawn.NextItem();
	else
		ViewportOwner.Actor.PrevItem();
}

function FindRPRI()
{
	local int i;
	
	if(RPRI != None)
		return;

	RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(ViewportOwner.Actor);
	if(RPRI == None)
	{
		if(!bWarnedNoRPRI)
		{
			bWarnedNoRPRI = true;
			Warn("RPGInteraction: Could not find RPRI!");
		}
		return;
	}

	RPRI.Interaction = Self;
	RPRI.ServerReopenLoadout();
	
	if(RPRI.bImposter)
		return;

	for(i = 0; i < Settings.MyBuilds.Length; i++)
	{
		if(Settings.MyBuilds[i] ~= RPRI.RPGName)
			return;
	}
	
	Log("Adding" @ RPRI.RPGName @ "to MyBuilds", 'TitanRPG');
	Settings.MyBuilds[Settings.MyBuilds.Length] = RPRI.RPGName;
	Settings.SaveConfig();
}

function ShowSelection(RPGArtifact A, optional int Page)
{
	if(SelectionArtifact != None)
		SelectionArtifact.ServerCloseSelection();

	SelectionArtifact = A;
	SelectionPage = 0;
	if(A.IsA('Artifact_SummonMonster'))
		SelectionPage = Page;
}

function CloseSelection()
{
	SelectionArtifact = None;
	SelectionPage = 0;
}

function BeginLoadout(int Page)
{
	LoadoutNames.Length = 0;
	LoadoutPage = Page;
	bLoadoutOpen = true;
}

function AddLoadoutOption(string OptionName)
{
	LoadoutNames.Length = LoadoutNames.Length + 1;
	LoadoutNames[LoadoutNames.Length - 1] = OptionName;
}

function CloseLoadout()
{
	bLoadoutOpen = false;
	LoadoutNames.Length = 0;
	LoadoutPage = 0;
}

function int GetLoadoutPageCount()
{
	return Max(1, (LoadoutNames.Length + SelectionPageSize - 1) / SelectionPageSize);
}

function int GetSelectionPageCount()
{
	return Max(1, (SelectionArtifact.GetNumOptions() + SelectionPageSize - 1) / SelectionPageSize);
}

function int GetHUDTeamIndex(HudCDeathmatch HUD)
{
	if(HUD.IsA('HudOLTeamDeathmatch')) //OLTeamGames support
		return int(HUD.GetPropertyText("OLTeamIndex"));
	else
		return HUD.TeamIndex;
}

function Color GetHUDTeamColor(HudCDeathmatch HUD)
{
	local int TeamIndex;
	TeamIndex = GetHUDTeamIndex(HUD);

	if(HUD.bUsingCustomHUDColor)
		return HUD.CustomHUDColor;
	if(TeamIndex >= 0 && TeamIndex <= 3)
		return HUDColorTeam[TeamIndex];
	else
		return HUDColorTeam[1];
}

function Color GetHUDTeamTint(HudCDeathmatch HUD)
{
	local Color Color;
	
	Color = GetHUDTeamColor(HUD);
	Color.R /= 2;
	Color.G /= 2;
	Color.B /= 2;
	Color.A = 100;
	
	return Color;
}

function DrawArtifactBox(class<RPGArtifact> AClass, RPGArtifact A, Canvas Canvas, HudCDeathmatch HUD, float X, float Y, float Size, optional bool bSelected)
{
	local int Time;
	local float XL, YL;
	local Color HUDColor;

	Canvas.Style = 5;
	HUDColor = GetHUDTeamColor(HUD);
	
	if(A != None && A.class == AClass && bSelected)
		Canvas.DrawColor = HUD.HudColorHighlight;
	else
		Canvas.DrawColor = HUDColor;
	
	Canvas.SetPos(X, Y);
	Canvas.DrawTile(
		ArtifactBorderMaterial, 
		Size, Size, 
		ArtifactBorderMaterialRect.X,
		ArtifactBorderMaterialRect.Y,
		ArtifactBorderMaterialRect.W,
		ArtifactBorderMaterialRect.H);
	
	if(AClass.default.IconMaterial != None)
	{
		if(A != None && A.class == AClass && (A.bActive || A == SelectionArtifact))
			Canvas.DrawColor = HUDColor;
		else if(A == None || A.class != AClass || TimeSeconds < A.NextUseTime)
			Canvas.DrawColor = DisabledOverlay;
		else
			Canvas.DrawColor = WhiteColor;
		
		Canvas.SetPos(X + Size * 0.5 * (1.0 - ArtifactIconInnerScale), Y + Size * 0.5 * (1.0 - ArtifactIconInnerScale));
		Canvas.DrawTile(AClass.default.IconMaterial, Size * ArtifactIconInnerScale, Size * ArtifactIconInnerScale, 0, 0, AClass.default.IconMaterial.MaterialUSize(), AClass.default.IconMaterial.MaterialVSize());
	}
	
	if(A != None && TimeSeconds < A.NextUseTime)
	{
		Time = int(A.NextUseTime - TimeSeconds) + 1;
		
		Canvas.DrawColor = WhiteColor;
		Canvas.TextSize(string(Time), XL, YL);
		Canvas.SetPos(X + (Size - XL) * 0.5, Y + (Size - YL) * 0.5);
		Canvas.DrawText(string(Time));
	}
}

function DrawStatusIcon(Canvas Canvas, RPGStatusIcon StatusIcon, float X, float Y, float SizeX, float SizeY)
{
	local string Text;
	local float XL, YL;
	local float IconSize;

	Canvas.Style = 5;

	Canvas.SetPos(X, Y);
	Canvas.DrawColor = WhiteColor;
	Canvas.DrawTile(
		StatusIconBorderMaterial,
		SizeX, SizeY,
		StatusIconBorderMaterialRect.X, StatusIconBorderMaterialRect.Y,
		StatusIconBorderMaterialRect.W, StatusIconBorderMaterialRect.H
	);
	
	if(StatusIcon.IconMaterial != None)
	{
		IconSize = FMin(SizeX, SizeY) * StatusIconInnerScale;
		
		Canvas.SetPos(X + (SizeX - IconSize) * 0.5, Y + (SizeY - IconSize) * 0.5);
		Canvas.DrawColor = StatusIconOverlay;
		Canvas.DrawTile(
			StatusIcon.IconMaterial,
			IconSize, IconSize, 0, 0,
			StatusIcon.IconMaterial.MaterialUSize(),
			StatusIcon.IconMaterial.MaterialVSize());
	}

	Text = StatusIcon.GetText();
	if(Text != "")
	{
		Canvas.TextSize(Text, XL, YL);
		Canvas.SetPos(X + (SizeX - XL) * 0.5, Y + (SizeY - YL) * 0.5 + 1);
		Canvas.DrawColor = WhiteColor;
		Canvas.DrawText(Text);
	}
}

//Fills the tier word and name for one of the player's living monsters; false if it should not be listed
function bool GetOwnedMonsterRow(FriendlyPawnReplicationInfo FPRI, out string TierText, out string MonsterName)
{
	if(!FPRI.bMonster || FPRI.Pawn == None || FPRI.Pawn.Health <= 0 || FPRI.Master != ViewportOwner.Actor.PlayerReplicationInfo)
		return false;

	TierText = FPRI.MonsterTierTitle;
	MonsterName = FPRI.MonsterDisplayName;
	if(MonsterName == "")
		MonsterName = string(FPRI.Pawn.Class.Name);
	return MonsterName != "";
}

//Names share one column; tier words are right-aligned in front of it so the column lines up
function DrawOwnedMonsterList(Canvas C, float Right, float Top)
{
	local FriendlyPawnReplicationInfo FPRI;
	local string TierText, MonsterName;
	local float TierXL, NameXL, SpaceXL, MaxTierXL, MaxNameXL, YL, ColX, Y;
	local int i;

	if(ViewportOwner.Actor == None || ViewportOwner.Actor.PlayerReplicationInfo == None)
		return;

	C.Font = C.SmallFont;
	C.FontScaleX = FontScale.X * 0.75f;
	C.FontScaleY = FontScale.Y * 0.75f;
	C.Style = 5; //STY_Alpha

	C.TextSize(" ", SpaceXL, YL);

	if(TimeSeconds >= NextOwnedMonsterScan)
	{
		NextOwnedMonsterScan = TimeSeconds + 0.5;
		OwnedMonsterRows.Length = 0;
		foreach ViewportOwner.Actor.DynamicActors(class'FriendlyPawnReplicationInfo', FPRI)
		{
			if(GetOwnedMonsterRow(FPRI, TierText, MonsterName))
			{
				OwnedMonsterRows.Length = OwnedMonsterRows.Length + 1;
				OwnedMonsterRows[OwnedMonsterRows.Length - 1].TierText = TierText;
				OwnedMonsterRows[OwnedMonsterRows.Length - 1].MonsterName = MonsterName;
				OwnedMonsterRows[OwnedMonsterRows.Length - 1].TierColor = class'Ability_WeaponProficiency'.static.GetTierColor(FPRI.MonsterTier);
			}
		}
	}

	for(i = 0; i < OwnedMonsterRows.Length; i++)
	{
		C.TextSize(OwnedMonsterRows[i].TierText, TierXL, YL);
		C.TextSize(OwnedMonsterRows[i].MonsterName, NameXL, YL);
		MaxTierXL = FMax(MaxTierXL, TierXL);
		MaxNameXL = FMax(MaxNameXL, NameXL);
	}

	if(MaxNameXL > 0)
	{
		ColX = Right - (MaxTierXL + SpaceXL + MaxNameXL);
		Y = Top;

		for(i = 0; i < OwnedMonsterRows.Length; i++)
		{
			C.TextSize(OwnedMonsterRows[i].TierText, TierXL, YL);

			C.DrawColor = OwnedMonsterRows[i].TierColor;
			C.SetPos(ColX + MaxTierXL - TierXL, Y);
			C.DrawText(OwnedMonsterRows[i].TierText);
			C.DrawColor = WhiteColor;
			C.SetPos(ColX + MaxTierXL + SpaceXL, Y);
			C.DrawText(OwnedMonsterRows[i].MonsterName);
			Y += YL + 1;
		}
	}

	C.FontScaleX = FontScale.X;
	C.FontScaleY = FontScale.Y;
}

function UpdateCanvas(Canvas Canvas)
{
	local float XL, YL;

	CanvasSize.X = Canvas.ClipX;
	CanvasSize.Y = Canvas.ClipY;
	
	FontScale.X = Canvas.ClipX / 1024.0f;
	FontScale.Y = Canvas.ClipY / 768.0f;
	
	Canvas.FontScaleX = FontScale.X;
	Canvas.FontScaleY = FontScale.Y;
	
	Canvas.TextSize(LevelText @ "000", XL, YL);
	
	ExpBarRect.X = Canvas.ClipX * Settings.ExpBarX;
	ExpBarRect.Y = Canvas.ClipY * Settings.ExpBarY;
	ExpBarRect.W = FMax(XL + 9.0f * FontScale.X, 135.0f * FontScale.X);
	ExpBarRect.H = Canvas.ClipY / 48.0f;

	StatusIconSize.X = default.StatusIconSize.X * Canvas.ClipX / 640.0f;
	StatusIconSize.Y = default.StatusIconSize.Y * Canvas.ClipY / 480.0f;
	
	StatusIconPos.X = Canvas.ClipX - StatusIconSize.X;
	StatusIconPos.Y = Canvas.ClipY * 0.07f;
	
	ArtifactIconPos.X = Canvas.ClipX * Settings.IconsX;
	
	if(Settings.bClassicArtifactSelection)
		ArtifactIconPos.Y = Canvas.ClipY * Settings.IconClassicY;
	else
		ArtifactIconPos.Y = Canvas.ClipY * Settings.IconsY;
	
	ArtifactIconSize = ArtifactBorderSize * Settings.IconScale * (Canvas.ClipY / 768.0f);
}

// Maps damage to a white-blue-green-yellow-red spectrum over 0..DamageSpectrumMax.
function Color DamageSpectrumColor(int Amount)
{
	local Color C, A, B;
	local float F, Frac;
	local int Seg;

	F = FClamp(float(Amount) / DamageSpectrumMax, 0.0, 1.0) * 4.0;
	Seg = int(F);
	if(Seg > 3)
		Seg = 3;
	Frac = F - float(Seg);

	A = DamageSpectrumStop[Seg];
	B = DamageSpectrumStop[Seg + 1];
	C.R = byte(int(float(A.R) + (float(B.R) - float(A.R)) * Frac));
	C.G = byte(int(float(A.G) + (float(B.G) - float(A.G)) * Frac));
	C.B = byte(int(float(A.B) + (float(B.B) - float(A.B)) * Frac));
	C.A = 255;
	return C;
}

function DrawDamageNumbers(Canvas Canvas)
{
	local RPGDamageText R;
	local DamageSnapshot T;
	local HudBase H;
	local vector Cam, Dir, Base, Screen, ToBase;
	local rotator CamRot;
	local float Age, Alpha, XL, YL, Scale;
	local string S;
	local Font OldFont;
	local int OldStyle, i;
	local float OldFontScaleX, OldFontScaleY;
	local Color NumColor;

	Canvas.GetCameraLocation(Cam, CamRot);
	Dir = vector(CamRot);
	Scale = Canvas.ClipY / 768.0;
	OldFont = Canvas.Font;
	OldStyle = Canvas.Style;
	OldFontScaleX = Canvas.FontScaleX;
	OldFontScaleY = Canvas.FontScaleY;

	H = HudBase(ViewportOwner.Actor.myHUD);
	if(H != None)
		Canvas.Font = H.GetMediumFontFor(Canvas);
	Canvas.Style = 5; //STY_Alpha
	Canvas.FontScaleX = OldFontScaleX * 0.75;
	Canvas.FontScaleY = OldFontScaleY * 0.75;

	//The DynamicActors walk is the costly part, so it runs about 20 times a second and the frame draws from copied values
	if(TimeSeconds >= NextDamageScan)
	{
		NextDamageScan = TimeSeconds + 0.05;
		DamageSnaps.Length = 0;
		foreach ViewportOwner.Actor.DynamicActors(class'RPGDamageText', R)
		{
			if(R.Amount <= 0 || TimeSeconds - R.SpawnTime > 2.2)
				continue;

			i = DamageSnaps.Length;
			DamageSnaps.Length = i + 1;
			DamageSnaps[i].Amount = R.Amount;
			DamageSnaps[i].Spot = R.Spot;
			if(R.Victim != None)
				DamageSnaps[i].Spot = R.Victim.Location + vect(0,0,1) * R.Victim.CollisionHeight;
			DamageSnaps[i].SpawnTime = R.SpawnTime;
			DamageSnaps[i].ScatterX = R.ScatterX;
			DamageSnaps[i].ScatterY = R.ScatterY;
		}
	}

	for(i = 0; i < DamageSnaps.Length; i++)
	{
		T = DamageSnaps[i];
		Age = TimeSeconds - T.SpawnTime;
		if(Age < 0 || Age > 2.2 || T.Amount <= 0)
			continue;

		Base = T.Spot;

		// Skip points behind the view plane. Off-screen points to the side are removed by the screen bounds test below.
		ToBase = Base - Cam;
		if(VSize(ToBase) <= 0 || (Dir dot ToBase) <= 0)
			continue;

		Screen = Canvas.WorldToScreen(Base + vect(0,0,1) * Age * 48);
		Screen.X = Screen.X + T.ScatterX * Scale;
		Screen.Y = Screen.Y + T.ScatterY * Scale;
		if(Screen.X < 0 || Screen.X > Canvas.ClipX || Screen.Y < 0 || Screen.Y > Canvas.ClipY)
			continue;

		Alpha = FClamp((2.2 - Age) / 1.0, 0.0, 1.0);
		S = string(T.Amount);
		Canvas.TextSize(S, XL, YL);

		Canvas.SetDrawColor(0, 0, 0, byte(255.0 * Alpha));
		Canvas.SetPos(Screen.X - XL * 0.5 + 2, Screen.Y - YL * 0.5 + 2);
		Canvas.DrawText(S);
		Canvas.SetPos(Screen.X - XL * 0.5 - 2, Screen.Y - YL * 0.5 - 2);
		Canvas.DrawText(S);

		NumColor = DamageSpectrumColor(T.Amount);
		Canvas.SetDrawColor(NumColor.R, NumColor.G, NumColor.B, byte(255.0 * Alpha));
		Canvas.SetPos(Screen.X - XL * 0.5, Screen.Y - YL * 0.5);
		Canvas.DrawText(S);
	}

	Canvas.Font = OldFont;
	Canvas.Style = OldStyle;
	Canvas.FontScaleX = OldFontScaleX;
	Canvas.FontScaleY = OldFontScaleY;
}

//Weapon loadout menu: numbered pack names in the same box style as the artifact selection
function DrawLoadoutMenu(Canvas Canvas)
{
	local int Pages, Start, n, i, Rows;
	local float XL, YL, SizeX, Size, X, Y;
	local string Text;
	local HudCDeathmatch HUD;

	HUD = HudCDeathmatch(ViewportOwner.Actor.myHUD);
	if(HUD == None)
		return;

	Pages = GetLoadoutPageCount();
	LoadoutPage = Min(LoadoutPage, Pages - 1);
	Start = LoadoutPage * SelectionPageSize;
	n = Min(SelectionPageSize, LoadoutNames.Length - Start);
	Rows = n + 2;
	if(Pages > 1)
		Rows++;

	Canvas.Font = HUD.GetMediumFontFor(Canvas);
	Canvas.FontScaleX = 0.5f;
	Canvas.FontScaleY = 0.5f;
	Canvas.DrawColor = WhiteColor;

	Text = "Pick a weapon loadout:";
	Canvas.TextSize(Text, XL, YL);

	SizeX = FMax(300, XL + YL);
	Size = YL * float(Rows) + 3;
	X = (Canvas.ClipX - SizeX) * 0.5f;
	Y = (Canvas.ClipY - Size) * 0.5f;

	Canvas.SetPos(X, Y);
	Canvas.DrawTileStretched(Texture'InterfaceContent.Menu.BorderBoxD', SizeX, Size);

	X += YL * 0.5f;
	Y += YL * 0.5f;

	Canvas.SetPos(X - 2, Y - 3);
	Canvas.DrawTileStretched(Texture'InterfaceContent.Menu.SquareBoxA', SizeX - YL, YL + 4);

	Canvas.SetPos(X, Y);
	Canvas.DrawTextClipped(Text);
	Y += YL + 3;

	for(i = 0; i < n; i++)
	{
		Canvas.DrawColor = WhiteColor;
		Canvas.SetPos(X, Y);
		Canvas.DrawTextClipped(string(i + 1) @ "-" @ LoadoutNames[Start + i]);
		Y += YL;
	}

	if(Pages > 1)
	{
		Canvas.DrawColor = WhiteColor;
		Canvas.SetPos(X, Y);
		Canvas.DrawTextClipped("0 - Next page (" $ (LoadoutPage + 1) $ "/" $ Pages $ ")");
	}
}

function PostRender(Canvas Canvas)
{
	local float XL, YL, X, Y, CurrentX, CurrentY, Size, SizeX, Fade, MaxWidth;
	local float MonsterIconRight, MonsterIconBottom;
	local bool bMonsterIcon;
	local int i, n, Row, Cost, Start, Pages, Rows;
	local string Text;
	
	local array<class<RPGArtifact> > Artifacts;
	local class<RPGArtifact> AClass;
	local RPGArtifact A;
	local RPGWeaponModifier WM;
	local Pawn P;
	
	local HudCDeathmatch HUD;
	local float UnusedScale;
	
	if(ViewportOwner == None || ViewportOwner.Actor == None)
		return;
	
	TimeSeconds = ViewportOwner.Actor.Level.TimeSeconds;

	if(TimeSeconds >= NextInteractionSettingsRead)
	{
		NextInteractionSettingsRead = TimeSeconds + 2.0;
		bHideInteractionElements = class'RPGBaseInteraction'.static.LoadInteractionSettings(UnusedScale);
	}

	if(!bHideInteractionElements)
		DrawDamageNumbers(Canvas);

	P = ViewportOwner.Actor.Pawn;
	if(P == None || P.Health <= 0)
	{
		LastSelectedArtifact = None;
		LastSelItemName = "";
		LastSelExtra = "";
		return;
	}
	
	if(RedeemerWarhead(P) != None)
		return;
		
	if(RPRI == None && TimeSeconds >= NextRPRITry)
	{
		NextRPRITry = TimeSeconds + 0.5;
		FindRPRI();
	}
	
	HUD = HudCDeathmatch(ViewportOwner.Actor.myHUD);
	if(HUD == None || HUD.bHideHUD || HUD.bShowScoreboard || HUD.bShowLocalStats)
		return;

	if(HUD.IsA('HUD_Assault') && !HUD_Assault(HUD).ShouldShowObjectiveBoard())
		DrawAdrenaline(Canvas, HUD);

	if(TextFont != None)
		Canvas.Font = TextFont;
	
	if(bUpdateCanvas || CanvasSize.X != Canvas.ClipX || CanvasSize.Y != Canvas.ClipY)
		UpdateCanvas(Canvas);
	
	Canvas.FontScaleX = FontScale.X;
	Canvas.FontScaleY = FontScale.Y;

	Canvas.TextSize(LevelText @ RPRI.RPGLevel, XL, YL);
	
	Canvas.Style = 5; //STY_Alpha
	
	//Draw exp bar
	if(!Settings.bHideExpBar)
	{
		//Progress
		Canvas.DrawColor = EXPBarColor;
		Canvas.SetPos(ExpBarRect.X, ExpBarRect.Y);
		
        if(RPRI.NeededExp > 0) {
            XL = RPRI.Experience / RPRI.NeededExp;
            Canvas.DrawTile(
                Material'InterfaceContent.Hud.SkinA',
                ExpBarRect.W * XL,
                15.0f * Canvas.FontScaleY,
                836, 454, -386 * XL, 36);
        }
		
		//Tint
		Canvas.DrawColor = GetHUDTeamTint(HUD);
		Canvas.SetPos(ExpBarRect.X, ExpBarRect.Y);
		Canvas.DrawTile(Material'InterfaceContent.Hud.SkinA', ExpBarRect.W, ExpBarRect.H * 0.9375f, 836, 454, -386, 36);
		
		//Border
		Canvas.DrawColor = WhiteColor;
		Canvas.SetPos(ExpBarRect.X, ExpBarRect.Y);
		Canvas.DrawTile(Material'InterfaceContent.Hud.SkinA', ExpBarRect.W, ExpBarRect.H, 836, 415, -386, 38);

		//Level Text
		Text = LevelText @ RPRI.RPGLevel;
		Canvas.TextSize(Text, XL, YL);
		Canvas.SetPos(ExpBarRect.X + 0.5 * (ExpBarRect.W - XL), ExpBarRect.Y - YL);
		Canvas.DrawText(Text);
		
		//Experience Text
		Canvas.FontScaleX *= 0.75;
		Canvas.FontScaleY *= 0.75;
		
        if(RPRI.NeededExp > 0) {
            Text = int(RPRI.Experience) $ "/" $ RPRI.NeededExp;
        } else {
            Text = string(int(RPRI.Experience));
        }
        
		Canvas.TextSize(Text, XL, YL);
		Canvas.SetPos(ExpBarRect.X + 0.5 * (ExpBarRect.W - XL), ExpBarRect.Y + 0.5 * (ExpBarRect.H - YL) + 1);
		Canvas.DrawText(Text);
		
		//Experience Gain
		if(!Settings.bHideExpGain && Settings.ExpGainDuration > 0 &&
			(Settings.ExpGainDuration >= ExpGainDurationForever || ExpGainTimer > TimeSeconds))
		{
			if(ExpGain >= 0)
			{
				Text = "+" $ class'Util'.static.FormatFloat(ExpGain);
				Canvas.DrawColor = WhiteColor;
			}
			else
			{
				Text = class'Util'.static.FormatFloat(ExpGain);
				Canvas.DrawColor = RedColor;
			}
			
			if(Settings.ExpGainDuration < ExpGainDurationForever)
			{
				Fade = ExpGainTimer - TimeSeconds;
				if(Fade <= 1.0f)
					Canvas.DrawColor.A = 255 * Fade;
			}

			Canvas.TextSize(Text, XL, YL);
			Canvas.SetPos(ExpBarRect.X + 0.5 * (ExpBarRect.W - XL), ExpBarRect.Y + ExpBarRect.H + 1);
			Canvas.DrawText(Text);
		}
		
		//Reset
		Canvas.FontScaleX = FontScale.X;
		Canvas.FontScaleY = FontScale.Y;
	}

	//Draw hints
	if(Hint.Length > 0 && HintTimer > TimeSeconds && (!HUD.IsA('HUD_Assault') || !HUD_Assault(HUD).ShouldShowObjectiveBoard()))
	{
		Canvas.DrawColor = HintColor;
		
		Fade = HintTimer - TimeSeconds;
		if(Fade <= 1.0f)
			Canvas.DrawColor.A = 255 * Fade;
		
		Y = Canvas.ClipY * 0.1f;
		for(i = 0; i < Hint.Length; i++)
		{
			Canvas.TextSize(Hint[i], XL, YL);
			Canvas.SetPos(Canvas.ClipX - XL - 1, Y);
			Canvas.DrawText(Hint[i]);
			
			Y += YL;
		}
	}

	//From here on, only if there's still a game going on... should reduce the crashes
	if(!RPRI.bGameEnded) 
	{
		//Draw status icons
		if(
			!Settings.bHideStatusIcon &&
			(!HUD.IsA('HUD_Assault') || !HUD_Assault(HUD).ShouldShowObjectiveBoard())
		)
		{
			Canvas.FontScaleX *= 0.75f;
			Canvas.FontScaleY *= 0.75f;

			X = StatusIconPos.X;
			Y = StatusIconPos.Y;
			bMonsterIcon = false;

			for(i = 0; i < RPRI.Status.Length; i++)
			{
				if(RPRI.Status[i] != None && RPRI.Status[i].IsVisible())
				{
					if(RPRI.Status[i].IsA('StatusIcon_Monsters'))
					{
						bMonsterIcon = true;
						MonsterIconRight = X + StatusIconSize.X;
						MonsterIconBottom = Y + StatusIconSize.Y;
					}
					DrawStatusIcon(Canvas, RPRI.Status[i], X, Y, StatusIconSize.X, StatusIconSize.Y);
					X -= StatusIconSize.X;
				}
			}
			
			//Reset
			Canvas.FontScaleX = FontScale.X;
			Canvas.FontScaleY = FontScale.Y;

			if(bMonsterIcon)
			{
				DrawOwnedMonsterList(Canvas, MonsterIconRight, MonsterIconBottom + 2);
			}
		}
	
		//Draw artifacts
		if(Settings.bClassicArtifactSelection)
		{
			//Classic Selection
			A = RPGArtifact(P.SelectedItem);
			if(A != None)
			{
				//Name
				Canvas.TextSize(A.ItemName, XL, YL);
				
				if(Settings.IconsX > 0.85f)
					X = ArtifactIconPos.X + ArtifactIconSize - XL;
				else if(Settings.IconsX < 0.15f)
					X = ArtifactIconPos.X;
				else
					X = ArtifactIconPos.X + ArtifactIconSize - XL * 0.5f;
					
				if(Settings.IconClassicY < 0.25f)
					Y = ArtifactIconPos.Y + ArtifactIconSize + 1;
				else
					Y = ArtifactIconPos.Y - YL - 1;
				
				Canvas.DrawColor = WhiteColor;
				Canvas.SetPos(X, Y);
				Canvas.DrawText(A.ItemName);
				
				//Icon
				DrawArtifactBox(
					A.class, A, Canvas, HUD, ArtifactIconPos.X, ArtifactIconPos.Y, ArtifactIconSize);
			}
		}
		else
		{
			Size = ArtifactIconSize;

			i = Min(Settings.IconsPerRow, Artifacts.Length);
			if(i > 10)
				Size /= float(i) / 10.f;

			CurrentX = ArtifactIconPos.X;
			CurrentY = ArtifactIconPos.Y;

			for(i = 0; i < RPRI.ArtifactOrder.Length; i++)
			{
				AClass = RPRI.ArtifactOrder[i].ArtifactClass;
				A = None;
				if(AClass != None)
					A = RPGArtifact(P.FindInventoryType(AClass));
				
				if(AClass != None && !RPRI.ArtifactOrder[i].bNeverShow && ((A != None && A.class == AClass) || RPRI.ArtifactOrder[i].bShowAlways))
				{
					if(++Row > Settings.IconsPerRow)
					{
						Row = 1;
						
						CurrentX += (1.f + ArtifactHighlightIndention) * Size;
						CurrentY = ArtifactIconPos.Y;
					}
				
					X = CurrentX;
					Y = CurrentY;
					
					if(A != None && A.class == AClass && A == P.SelectedItem)
					{
						if(Settings.IconsPerRow > 1)
						{
							if(Settings.IconsX > 0.85)
								X -= ArtifactHighlightIndention * Size;
							else if(Settings.IconsX < 0.15)
								X += ArtifactHighlightIndention * Size;
						}
						else
						{
							if(Settings.IconsY > 0.75)
								Y -= ArtifactHighlightIndention * Size;
							else if(Settings.IconsY < 0.25)
								Y += ArtifactHighlightIndention * Size;
						}
					}
					
					DrawArtifactBox(AClass, A, Canvas, HUD, X, Y, Size, A != None && A.class == AClass && A == P.SelectedItem);
					CurrentY += Size;
				}
			}
		}
		
		//Solve Weapon extra / Artiface name conflict
		if(!Settings.bHideArtifactName && !HUD.bHideWeaponName &&
			HUD.WeaponDrawTimer > TimeSeconds &&
			ArtifactDrawTimer > TimeSeconds)
		{
			if(ArtifactDrawTimer > HUD.WeaponDrawTimer)
				HUD.WeaponDrawTimer = 0;
			else
				ArtifactDrawTimer = 0;
		}

		//Draw artifact name
		if(!Settings.bHideArtifactName && LastSelectedArtifact != None && ArtifactDrawTimer > TimeSeconds)
		{
			Canvas.Font = HUD.GetMediumFontFor(Canvas);
			Canvas.FontScaleX = Canvas.default.FontScaleX;
			Canvas.FontScaleY = Canvas.default.FontScaleY;
			
			Fade = ArtifactDrawTimer - TimeSeconds;
			
			Canvas.DrawColor = ArtifactDrawColor;
			if(Fade <= 1.0f)
				Canvas.DrawColor.A = 255.0f * Fade;
	
			Canvas.TextSize(LastSelItemName, XL, YL);
			
			Canvas.SetPos((Canvas.ClipX - XL) * 0.5f, Canvas.ClipY * 0.8f - YL);
			Canvas.DrawText(LastSelItemName);
			
			//Artifact extra
			if(!Settings.bHideWeaponExtra)
			{
				if(LastSelExtra != "")
				{
					Canvas.FontScaleX = Canvas.default.FontScaleX * 0.6f;
					Canvas.FontScaleY = Canvas.default.FontScaleY * 0.6f;
				
					Canvas.TextSize(LastSelExtra, XL, YL);
					Canvas.SetPos((Canvas.ClipX - XL) * 0.5f, Canvas.ClipY * 0.8f);
					Canvas.DrawText(LastSelExtra);
				}
			}
		}
		else
		{
			if(!Settings.bHideWeaponExtra && !HUD.bHideWeaponName)
			{
				//Draw weapon extra
				if(LastWeaponExtra != "" && HUD.WeaponDrawTimer > TimeSeconds)
				{
					Canvas.Font = HUD.GetMediumFontFor(Canvas);
					Canvas.FontScaleX = Canvas.default.FontScaleX * 0.6;
					Canvas.FontScaleY = Canvas.default.FontScaleY * 0.6;
					
					Fade = HUD.WeaponDrawTimer - TimeSeconds;

					Canvas.DrawColor = HUD.WeaponDrawColor;
					if(Fade <= 1.0f)
						Canvas.DrawColor.A = 255.0f * Fade;

					Canvas.TextSize(LastWeaponExtra, XL, YL);
					
					Canvas.SetPos((Canvas.ClipX - XL) * 0.5f, Canvas.ClipY * 0.8f);
					Canvas.DrawText(LastWeaponExtra);
				}
				
				//Get new description
				if(P.PendingWeapon != None)
				{
                    WM = class'RPGWeaponModifier'.static.GetFor(P.PendingWeapon);
                    if(WM != None)
                        LastWeaponExtra = WM.GetDescription();
                    else
                        LastWeaponExtra = "";
				}
			}
		}

		//Get newest artifact
		if(!Settings.bHideArtifactName &&
			RPGArtifact(P.SelectedItem) != None &&
			P.SelectedItem.class != LastSelectedArtifact)
		{
			ArtifactDrawTimer = TimeSeconds + 1.5;
			LastSelectedArtifact = RPGArtifact(P.SelectedItem).class;
			LastSelItemName = RPGArtifact(P.SelectedItem).ItemName;
			LastSelExtra = class<RPGArtifact>(P.SelectedItem.class).static.GetArtifactNameExtra();
			ArtifactDrawColor = RPGArtifact(P.SelectedItem).HudColor;
			
			HUD.WeaponDrawTimer = 0; //do not display weapon name anymore
		}
		else if(RPGArtifact(P.SelectedItem) == None)
		{
			LastSelectedArtifact = None;
			LastSelItemName = "";
			LastSelExtra = "";
		}
		
		//Weapon Modifier
		WM = class'RPGWeaponModifier'.static.GetFor(P.Weapon);
		if(WM != None)
			WM.PostRender(Canvas);
	}
	
	//Draw Artifact Selection
	if(bLoadoutOpen && ViewportOwner.Actor.Pawn != None)
		DrawLoadoutMenu(Canvas);

	//Draw Artifact Selection
	if(SelectionArtifact != None)
	{
		Pages = GetSelectionPageCount();
		SelectionPage = Min(SelectionPage, Pages - 1);
		Start = SelectionPage * SelectionPageSize;
		n = Min(SelectionPageSize, SelectionArtifact.GetNumOptions() - Start);
		Rows = n + 2;
		if(Pages > 1)
			Rows++;
	
		Canvas.Font = HUD.GetMediumFontFor(Canvas);
		Canvas.FontScaleX = 0.5f;
		Canvas.FontScaleY = 0.5f;
		Canvas.DrawColor = WhiteColor;
		
		Text = SelectionArtifact.GetSelectionTitle();
		Canvas.TextSize(Text, XL, YL);

		SizeX = FMax(300, XL + YL);
		Size = YL * float(Rows) + 3;
		X = (Canvas.ClipX - SizeX) * 0.5f;
		Y = (Canvas.ClipY - Size) * 0.5f;
		
		Canvas.SetPos(X, Y);
		Canvas.DrawTileStretched(Texture'InterfaceContent.Menu.BorderBoxD', SizeX, Size);
		
		if(SelectionArtifact.IconMaterial != None)
		{
			Canvas.SetPos(X + SizeX - YL * 3.5f, Y + Size - YL * 3.5);
			Canvas.DrawColor = WhiteTrans;
			Canvas.DrawTile(
				SelectionArtifact.IconMaterial,
				YL * 3.0f, YL * 3.0f,
				0, 0,
				SelectionArtifact.IconMaterial.MaterialUSize(),
				SelectionArtifact.IconMaterial.MaterialVSize());
			
			Canvas.DrawColor = WhiteColor;
		}
		
		X += YL * 0.5f;
		Y += YL * 0.5f;
		
		Canvas.SetPos(X - 2, Y - 3);
		Canvas.DrawTileStretched(Texture'InterfaceContent.Menu.SquareBoxA', SizeX - YL, YL + 4);
		
		Canvas.SetPos(X, Y);
		Canvas.DrawTextClipped(Text);
		Y += YL + 3;
		
        //Draw option strings
        MaxWidth = 0;
		for(i = 0; i < n; i++) {
			Text = string(i + 1) @ "-" @ SelectionArtifact.GetOption(Start + i);
            
            Canvas.TextSize(Text, CurrentX, CurrentY);
            MaxWidth = FMax(MaxWidth, CurrentX);
			
            Cost = SelectionArtifact.GetOptionCost(Start + i);
            if(Cost > 0 && ViewportOwner.Actor.Adrenaline < Cost) {
                Canvas.DrawColor = DisabledOverlay;
            } else {
                Canvas.DrawColor = WhiteColor;
            }
            
			Canvas.SetPos(X, Y);
			Canvas.DrawTextClipped(Text);

			Y += YL;
		}
        
        //Draw option costs
        Y -= n * YL;
        for(i = 0; i < n; i++) {
            Cost = SelectionArtifact.GetOptionCost(Start + i);
            if(Cost > 0) {
                Canvas.DrawColor = WhiteColor;
                
                Canvas.SetPos(X + MaxWidth + YL, Y);
                Canvas.DrawTileClipped(
                    Material'HUDContent.Generic.HUD',
                    YL, YL,
                    113, 38, 52, 68);
                
                if(ViewportOwner.Actor.Adrenaline < Cost) {
                    Canvas.DrawColor = RedColor;
                }
                
                Canvas.SetPos(X + MaxWidth + 2 * YL, Y);
                Canvas.DrawTextClipped(SelectionArtifact.GetOptionCostText(i));
            }
            
            Y += YL;
        }
	}
    
	if(SelectionArtifact != None && Pages > 1)
	{
		Canvas.DrawColor = WhiteColor;
		Canvas.SetPos(X, Y);
		Canvas.DrawTextClipped("0 - Next page (" $ (SelectionPage + 1) $ "/" $ Pages $ ")");
	}
    
    //Disco mode
    if(RPRI.bDiscoMode) {
		Canvas.SetPos(0, 0);
        Canvas.DrawColor = WhiteColor;
		Canvas.DrawPattern(FinalBlend'TitanRPG_DorianV1.Disco.DiscoModeOverlay', Canvas.ClipX, Canvas.ClipY, 0.25);
    }

	//Reset
	Canvas.DrawColor = Canvas.default.DrawColor;
	Canvas.Font = Canvas.default.Font;
	Canvas.FontScaleX = Canvas.default.FontScaleX;
	Canvas.FontScaleY = Canvas.default.FontScaleY;
}

//draw adrenaline (for assault hud)
function DrawAdrenaline(Canvas C, HudCDeathMatch HUD)
{
	if(!HUD.PlayerOwner.bAdrenalineEnabled)
		return;

	HUD.DrawSpriteWidget(C, HUD.AdrenalineBackground);
	HUD.DrawSpriteWidget(C, HUD.AdrenalineBackgroundDisc);

	if(HUD.CurEnergy == HUD.MaxEnergy)
	{
		HUD.DrawSpriteWidget(C, HUD.AdrenalineAlert);
		HUD.AdrenalineAlert.Tints[HUD.TeamIndex] = HUD.HudColorHighLight;
	}

	HUD.DrawSpriteWidget(C, HUD.AdrenalineIcon);
	HUD.DrawNumericWidget( C, HUD.AdrenalineCount, HUD.DigitsBig);

	if(HUD.CurEnergy > HUD.LastEnergy)
		HUD.LastAdrenalineTime = HUD.Level.TimeSeconds;

	HUD.LastEnergy = HUD.CurEnergy;
	HUD.DrawHUDAnimWidget(HUD.AdrenalineIcon, HUD.default.AdrenalineIcon.TextureScale, HUD.LastAdrenalineTime, 0.6, 0.6);
	HUD.AdrenalineBackground.Tints[HUD.TeamIndex] = HUD.HudColorBlack;
	HUD.AdrenalineBackground.Tints[HUD.TeamIndex].A = 150;
}

function NotifyExpGain(float Amount)
{
	if(Settings.ExpGainDuration >= ExpGainDurationForever || ExpGainTimer > ViewportOwner.Actor.Level.TimeSeconds)
		ExpGain += Amount;
	else
		ExpGain = Amount;

	ExpGainTimer = ViewportOwner.Actor.Level.TimeSeconds + Settings.ExpGainDuration;
}

function ShowHint(string Text)
{
	Split(Text, "|", Hint);
	HintTimer = ViewportOwner.Actor.Level.TimeSeconds + HintDuration;
}

//New function to select a specific artifact!
exec function GetArtifact(string ArtifactID)
{
	if(RPRI != None)
		RPRI.ServerGetArtifact(ArtifactID);
}

//Compability for ONS RPG
exec function RPGGetArtifact(string ArtifactID)
{
	if(RPRI != None)
		RPRI.ServerGetArtifact(ArtifactID);
}

//Directly activate an artifact without having to select it
exec function RPGActivateArtifact(string ArtifactID)
{
	if(RPRI != None)
		RPRI.ServerActivateArtifact(ArtifactID);
}

//Ends the adrenaline combo that is currently running, keeping the unused adrenaline
exec function RPGCancelCombo()
{
	if(RPRI != None)
		RPRI.ServerCancelCombo();
}

exec function RPGChangeLoadout()
{
	if(ViewportOwner.Actor.Pawn == None)
		return;

	if(RPRI == None)
		RPRI = class'RPGPlayerReplicationInfo'.static.GetFor(ViewportOwner.Actor);
	if(RPRI != None)
	{
		RPRI.Interaction = Self; //the menu can only open on a client whose interaction is linked
		RPRI.ServerBeginLoadoutChange();
	}
}

exec function KillMonsters()
{
	if(RPRI != None)
		RPRI.ServerKillMonsters();
}

exec function KillTurrets()
{
	if(RPRI != None)
		RPRI.ServerDestroyTurrets();
}

exec function KillTotems()
{
	if(RPRI != None)
		RPRI.ServerDestroyTotems();
}

exec function RPGFavoriteWeapon()
{
	Log("RPGFavoriteWeapon", 'TitanRPG');
	if(RPRI != None)
		RPRI.ServerFavoriteWeapon();
}

event NotifyLevelChange()
{
	FindRPRI();
	
	if(RPRI != None && RPRI.Level.Game != None)
	{
		if(class'MutTitanRPG'.static.Instance(RPRI.Level) != None)
			class'MutTitanRPG'.static.Instance(RPRI.Level).SaveData();
	}

	Remove();
}

function Remove()
{
	if(RPRI.Menu != None)
		GUIController(ViewportOwner.GUIController).RemoveMenu(RPRI.Menu);

	SelectionArtifact = None;
	RPRI = None;
	Settings = None;
	CharSettings = None;

	Master.RemoveInteraction(Self);
}

exec function ListChannels()
{
	local int n;
	local Actor A;
	
	foreach ViewportOwner.Actor.DynamicActors(class'Actor', A)
	{
		if(A.RemoteRole == ROLE_Authority)
		{
			Log(A, 'Channels');
			n++;
		}
	}
	Log("Total:" @ n, 'Channels');
}

defaultproperties
{
	ExpGainDurationForever=21.0 //this or higher means forever
	HintDuration=5.000000
	HintColor=(R=255,G=128,B=0,A=255)
	bDefaultBindings=True
	bDefaultArtifactBindings=True
	ArtifactRepeatDelay=0.35
	ArtifactRepeatInterval=0.12
	EXPBarColor=(B=128,G=255,R=128,A=255)
	RedColor=(R=255,G=64,B=64,A=255)
	WhiteColor=(B=255,G=255,R=255,A=255)
	WhiteTrans=(B=255,G=255,R=255,A=128)
	//Team colors (taken from HudOLTeamDeathmatch)
	HUDColorTeam(0)=(R=200,G=0,B=0,A=255)
	HUDColorTeam(1)=(R=50,G=64,B=200,A=255)
	HUDColorTeam(2)=(R=0,G=200,B=0,A=255)
	HUDColorTeam(3)=(R=200,G=200,B=0,A=255)
	//StatusIcon stuff
	StatusIconBorderMaterial=Texture'HudContent.Generic.HUD'
	StatusIconBorderMaterialRect=(X=119,Y=257,W=55,H=55)
	StatusIconSize=(X=29,Y=29)
	StatusIconInnerScale=0.75
	StatusIconOverlay=(R=255,G=255,B=255,A=128)
	//
	DisabledOverlay=(R=0,G=0,B=0,A=150)
	DamageSpectrumMax=300.0
	DamageSpectrumStop(0)=(R=255,G=255,B=255,A=255)
	DamageSpectrumStop(1)=(R=80,G=160,B=255,A=255)
	DamageSpectrumStop(2)=(R=80,G=255,B=80,A=255)
	DamageSpectrumStop(3)=(R=255,G=255,B=0,A=255)
	DamageSpectrumStop(4)=(R=255,G=40,B=40,A=255)
	LevelText="Level:"
	bVisible=True
	ArtifactTutorialText="You have collected a magic artifact!|Press $1 to use it or press $2 and $3 to browse|if you have multiple artifacts."
	ArtifactBorderMaterial=Texture'HudContent.Generic.HUD'
	ArtifactBorderSize=48
	ArtifactBorderMaterialRect=(X=0,Y=39,W=95,H=54)
	ArtifactIconInnerScale=0.67
	ArtifactHighlightIndention=0.15
}
