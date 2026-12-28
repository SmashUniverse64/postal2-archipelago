// One depth-tested, camera-facing quad. DT_Sprite in this engine requires a
// texture, so a material modifier on the token itself would hide it abruptly.
class APPreviewFade extends Emitter;

function SetOpacity(Texture T, byte Opacity)
{
	Emitters[0].Texture = T;
	Emitters[0].ColorScale[0].Color.A = Opacity;
	Emitters[0].ColorScale[1].Color.A = Opacity;
	bHidden = (Opacity == 0);
}

defaultproperties
{
	Begin Object Class=SpriteEmitter Name=LogoQuad
		MaxParticles=1
		CoordinateSystem=PTCS_Relative
		UseColorScale=true
		ColorScale(0)=(Color=(R=255,G=255,B=255,A=255))
		ColorScale(1)=(RelativeTime=1.0,Color=(R=255,G=255,B=255,A=255))
		StartSizeRange=(X=(Min=12.8,Max=12.8),Y=(Min=12.8,Max=12.8),Z=(Min=12.8,Max=12.8))
		UniformSize=true
		DrawStyle=PTDS_AlphaBlend
		AutomaticInitialSpawning=false
		InitialParticlesPerSecond=1000
		LifetimeRange=(Min=60,Max=60)
		Texture=Texture'Archipelago.APLogo'
		AlphaTest=false
		ZWrite=false
		ZTest=true
	End Object
	Emitters(0)=SpriteEmitter'LogoQuad'
	bHidden=true
	bNoDelete=false
	bStatic=false
	bMovable=true
	RemoteRole=ROLE_None
	DisableFogging=true
	bCollideActors=false
	bCollideWorld=false
	bAcceptsProjectors=false
	bProjTarget=false
}
