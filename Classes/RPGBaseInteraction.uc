/*
    Abstract base class for TitanRPG interaction classes.
    Contains useful stuff such as constants or team beacon and health bar drawing.
*/
class RPGBaseInteraction extends Interaction abstract;

//Colors
var Color TeamBeaconColor[5];
var Color WhiteColor;

//Constants
const SmallFontHeight = 12.0;

//Materials
var Texture HealthBar, HealthBarBorder;
var Texture TeamBeacon;
var float TeamBeaconMaxDist;

//Per-player size multiplier for interaction text and bars (set from the Player Preferences menu)
var float InteractionScale;

//Cached copy of the scale, re-read at most every InteractionScaleRefresh seconds
var float CachedInteractionScale;
var bool bCachedHideInteraction;
var float NextInteractionScaleRead;
const InteractionScaleRefresh = 2.0;

//Pawns projected this many pixels past the screen edge are still checked; others skip the line trace
const ScreenCullMargin = 150.0;

//Reads InvasionPro's client settings. Scale is 1.0 and nothing is hidden when InvasionPro is not loaded.
//An unnamed new gets the current class defaults; a named object keeps the values from its first read.
//Returns true when the player turned off the interaction elements.
static function bool LoadInteractionSettings(out float Scale) {
    local class<Object> C;
    local Object Obj;

    C = class<Object>(DynamicLoadObject("InvasionProv1_7modV1.DorianRPGInvServerSettings", class'Class', true));
    if (C == None) {
        Scale = 1.0;
        return false;
    }
    Obj = new(None) C;
    Scale = FClamp(float(Obj.GetPropertyText("InteractionScale")), 0.5, 2.0);
    return Obj.GetPropertyText("bShowInteractionElements") == "False";
}

//Re-reads the settings at most every InteractionScaleRefresh seconds
function RefreshInteractionSettings() {
    local float Now;

    if(ViewportOwner.Actor == None)
        return;

    Now = ViewportOwner.Actor.Level.TimeSeconds;
    if(Now < NextInteractionScaleRead)
        return;
    NextInteractionScaleRead = Now + InteractionScaleRefresh;
    bCachedHideInteraction = LoadInteractionSettings(CachedInteractionScale);
}

function float GetInteractionScale() {
    if(ViewportOwner.Actor == None)
        return 1.0;
    RefreshInteractionSettings();
    return CachedInteractionScale;
}

//Canvas font scale for interaction text and bars. ClipY/1080 makes 1.0 about the 1080p size at every
//resolution (so 4K is 2x, not 3.75x as ClipX/1024 would give), and the player's InteractionScale multiplies it.
//Must be called after InteractionScale is set for this frame.
function float GetTextScale(Canvas C) {
    return InteractionScale * C.ClipY / 1080.0;
}

//Vertical gap between a health bar's top edge and the HP text above it. Scales with the text so the text never touches the bar.
function float HealthTextGap(Canvas C) {
    return 6.0 * GetTextScale(C);
}

//Names are hidden on very small windows. Judged by height, like the text scale, so it holds at every resolution.
function bool CanShowBeaconNames(Canvas C) {
    return C.ClipX > 600.0 * C.ClipY / 1080.0;
}

//True when the player turned off the interaction text, bars and damage numbers
function bool InteractionElementsHidden() {
    RefreshInteractionSettings();
    return bCachedHideInteraction;
}

//Gets the team color for a PlayerReplicationInfo
function Color GetTeamBeaconColor(PlayerReplicationInfo PRI) {
    if(PRI.Team != None && PRI.Team.TeamIndex >= 0 && PRI.Team.TeamIndex <= 3) {
        return TeamBeaconColor[PRI.Team.TeamIndex];
    } else {
        return TeamBeaconColor[4];
    }
}

//Checks if a Pawn is currently visible on a canvas and if so, calculates view data.
//Pos  -> The pawn's position on the canvas.
//Dist -> The pawn's distance from the camera location considering the camera's current FOV (zoom).
function bool IsPawnVisible(Canvas C, Pawn P, out vector Pos, out float Dist) {
	local vector CamLoc, D;
	local rotator CamRot;
    
    if(P == None || P.Health <= 0 || ViewportOwner.Actor == None) {
        return false;
    }
    
    if(P.IsA('xPawn') && xPawn(P).bInvis) {
        return false;
    }

    //get camera data
    C.GetCameraLocation(CamLoc, CamRot);
    
    //check if behind
    D = P.Location - CamLoc;
    if(D dot vector(CamRot) < 0) {
        return false;
    }

    //skip off-screen pawns (with a margin for labels that extend past the edge) before the costly line trace
    Pos = C.WorldToScreen(P.Location);
    if(Pos.X < -ScreenCullMargin * GetTextScale(C) || Pos.X > C.ClipX + ScreenCullMargin * GetTextScale(C) || Pos.Y < -ScreenCullMargin * GetTextScale(C) || Pos.Y > C.ClipY + ScreenCullMargin * GetTextScale(C)) {
        return false;
    }

    //check if in line of sight (the only expensive test, so it runs last)
    if(!ViewportOwner.Actor.LineOfSightTo(P)) {
        return false;
    }
    
    //Calculate output and return true
    Dist = ViewportOwner.Actor.FOVBias * VSize(D);
    
    return true;
}

//Draws an Onslaught health bar styled bar
function DrawBar(Canvas C, float X, float Y, Color Color, float Pct, float XSize, float YSize, optional bool bCenter) {
    local float ActualXSize;
    
    Pct = FMin(Pct, 2); //Prevent overly large bars
    ActualXSize = FMax(XSize, XSize * Pct);
    
    if(bCenter) {
        X -= 0.5 * ActualXSize;
        Y -= 0.5 * YSize;
    }
    
    C.SetPos(X, Y);
    
    C.Style = 9; //STY_AlphaZ
    C.DrawColor = WhiteColor;
    C.DrawTileStretched(HealthBarBorder, ActualXSize, YSize);
    
    if(Pct > 0) {
        C.DrawColor = Color;
        C.DrawTileStretched(HealthBar, XSize * Pct, YSize);
    }
}

//Health spectrum: green at full health, yellow at half, red near death
function Color GetHealthColor(float Frac) {
    local Color HealthColor;

    Frac = FClamp(Frac, 0, 1);
    HealthColor.R = byte(255.0 * FMin(1.0, 2.0 * (1.0 - Frac)));
    HealthColor.G = byte(255.0 * FMin(1.0, 2.0 * Frac));
    HealthColor.B = 0;
    HealthColor.A = 255;
    return HealthColor;
}

//Fixed font for the overhead HP text and monster labels. Whatever font the previous interaction left
//on the canvas would otherwise change the text size from frame to frame.
function Font GetOverheadFont(Canvas C) {
    local Font F;

    F = class'UT2MidGameFont'.static.GetMidGameFont(1024);
    if(F == None)
        F = C.TinyFont;
    return F;
}

//Height of one line of "HP (percent%)" as DrawHealthText draws it
function float HealthTextHeight(Canvas C) {
    local float XL, YL;
    local Font SavedFont;

    SavedFont = C.Font;
    C.Font = GetOverheadFont(C);
    MeasureScaledText(C, "100 HP (100%)", GetHealthTextScale(C), XL, YL);
    C.Font = SavedFont;
    return YL;
}

//HP text is half the size of the bar scale, and still follows the player preference slider
function float GetHealthTextScale(Canvas C) {
    return 0.5f * GetTextScale(C);
}

//Weapon proficiency titles and monster labels. Same fixed font as the HP text, sized from the text scale.
function float GetTitleScale(Canvas C) {
    return 0.75f * GetTextScale(C);
}

//Draws "HP (percent%)" centred on X, with its bottom edge at Y, coloured with the health spectrum. Returns the text's top edge.
function float DrawHealthText(Canvas C, float X, float Y, Pawn P) {
    local float XL, YL, Frac, SavedScaleX, SavedScaleY, TextScale;
    local string Text;
    local Font SavedFont;

    Frac = FClamp(float(P.Health) / FMax(1, P.HealthMax), 0, 1);
    Text = P.Health @ "HP (" $ int(100.0 * Frac) $ "%)";
    TextScale = GetHealthTextScale(C);

    SavedScaleX = C.FontScaleX;
    SavedScaleY = C.FontScaleY;
    SavedFont = C.Font;
    C.Font = GetOverheadFont(C);
    C.DrawColor = GetHealthColor(Frac);
    MeasureScaledText(C, Text, TextScale, XL, YL);
    C.FontScaleX = TextScale;
    C.FontScaleY = TextScale;
    C.SetPos(X - 0.5 * XL, Y - YL);
    C.DrawText(Text);
    C.FontScaleX = SavedScaleX;
    C.FontScaleY = SavedScaleY;
    C.Font = SavedFont;
    return Y - YL;
}

//Measures text the size it is drawn at with FontScale Scale. StrLen returns a wrong height on a scaled
//canvas font, so this measures at scale 1 and multiplies the result.
function MeasureScaledText(Canvas C, string Text, float Scale, out float XL, out float YL) {
    local float SavedScaleX, SavedScaleY;

    SavedScaleX = C.FontScaleX;
    SavedScaleY = C.FontScaleY;
    C.FontScaleX = 1.0;
    C.FontScaleY = 1.0;
    C.StrLen(Text, XL, YL);
    C.FontScaleX = SavedScaleX;
    C.FontScaleY = SavedScaleY;
    XL *= Scale;
    YL *= Scale;
}

//Draws a team beacon
function DrawTeamBeacon(Canvas C, float X, float Y, Color Color, float Scale, optional string Text) {
    local float XL, YL, NameScale;
    local Font SavedFont;
    local float SavedScaleX, SavedScaleY;
    
    C.Style = 9; //STY_AlphaZ
    C.DrawColor = Color;
    C.SetPos(X, Y);
    
    C.DrawTile(
        TeamBeacon,
        TeamBeacon.USize * Scale, TeamBeacon.VSize * Scale,
        0, 0, TeamBeacon.USize, TeamBeacon.VSize);

    if(Text != "") {
        SavedFont = C.Font;
        SavedScaleX = C.FontScaleX;
        SavedScaleY = C.FontScaleY;
        NameScale = GetHealthTextScale(C);
        C.Font = GetOverheadFont(C);
        MeasureScaledText(C, Text, NameScale, XL, YL);
        C.FontScaleX = NameScale;
        C.FontScaleY = NameScale;
        C.SetPos(X, Y - YL);
        C.DrawTextClipped(Text);
        C.Font = SavedFont;
        C.FontScaleX = SavedScaleX;
        C.FontScaleY = SavedScaleY;
    }
}

//Initialize settings
event Initialized() {
    local PlayerController PC;
    
    Super.Initialized();
    
    PC = ViewportOwner.Actor;
    if(PC.IsA('OLTeamPlayerController')) { //CTF4
        TeamBeaconMaxDist = float(PC.GetPropertyText("OLTeamBeaconPlayerInfoMaxDist"));
    } else {
        TeamBeaconMaxDist = PC.TeamBeaconPlayerInfoMaxDist;
    }
    
    TeamBeacon = PC.TeamBeaconTexture;
}

//Remove interaction when map changes
event NotifyLevelChange() {
    Super.NotifyLevelChange();
	Master.RemoveInteraction(Self);
}

defaultproperties {
	TeamBeaconColor(0)=(R=255,G=64,B=64,A=255) //Red
	TeamBeaconColor(1)=(R=64,G=90,B=255,A=255) //Blue
	TeamBeaconColor(2)=(R=64,G=255,B=64,A=255) //Green
	TeamBeaconColor(3)=(R=255,G=224,B=64,A=255) //Gold
	TeamBeaconColor(4)=(B=255,G=255,R=255,A=255) //Neutral
    WhiteColor=(B=255,G=255,R=255,A=255)
    
    HealthBar=Texture'ONSInterface-TX.HealthBar'
    HealthBarBorder=Texture'InterfaceContent.BorderBoxD'
}
