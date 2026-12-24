class_name ServingStreak
extends RefCounted
## O combo do garçom: cada prato servido depressa (o grupo ainda com
## FAST_PATIENCE da paciência ou mais) soma um, e a gorjeta dos seguintes
## cresce BONUS_STEP por prato, até MAX_BONUS. Um prato demorado ou um grupo
## que vai embora bravo zera.

const FAST_PATIENCE := 0.6
const BONUS_STEP := 0.1
const MAX_BONUS := 0.5

var count := 0
## O maior combo do turno.
var best := 0


## Serviu um prato com o grupo a esta paciência (0 a 1). Devolve se foi rápido.
func serve(patience: float) -> bool:
	if patience < FAST_PATIENCE:
		count = 0
		return false
	count += 1
	best = maxi(best, count)
	return true


## Perdeu o combo. Devolve se havia um para perder.
func lose() -> bool:
	var had := count > 1
	count = 0
	return had


## Quanto a gorjeta cresce agora: 0 no primeiro prato, 0,1 no segundo...
func bonus() -> float:
	return minf(BONUS_STEP * float(maxi(count - 1, 0)), MAX_BONUS)


func reset() -> void:
	count = 0
	best = 0
