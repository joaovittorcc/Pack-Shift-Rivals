class_name CardData
extends Resource

## Dados de uma carta de habilidade consumível (M1–M3).
## Valores numéricos de duração/multiplicador são [PROPOSTA] sujeitos a balanceamento.

enum EffectType {
	TURBO,
	MISSILE,
	FREEZE,
	SHIELD,
	RECOVERY,
}

enum TargetMode {
	SELF,
	OPPONENT,
}

@export var id: String = ""
@export var display_name: String = ""
@export var description: String = ""
@export var card_class: String = "B"
@export var rarity: String = "comum"

@export var effect_type: EffectType = EffectType.TURBO
@export var target_mode: TargetMode = TargetMode.SELF

## Multiplicador aplicado à velocidade-alvo durante o efeito (>1 acelera, <1 reduz, 1.0 neutro).
@export_range(0.1, 2.5, 0.05) var speed_multiplier: float = 1.35
@export_range(0.5, 15.0, 0.1) var duration_seconds: float = 3.0
@export_range(1, 5, 1) var max_uses_per_race: int = 1
@export_range(0.0, 20.0, 0.5) var cooldown_seconds: float = 4.0

@export var accent_color: Color = Color(1.0, 0.65, 0.15, 1.0)
