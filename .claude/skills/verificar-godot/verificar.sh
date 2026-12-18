#!/usr/bin/env bash
# Verifica o projeto Godot sem abrir o editor. Rode a partir da raiz do projeto.
set -u

GODOT_BIN="${GODOT:-godot}"
if ! command -v "$GODOT_BIN" >/dev/null 2>&1 && [ ! -x "$GODOT_BIN" ]; then
	echo "Godot não encontrado. Defina GODOT com o caminho do executável." >&2
	exit 2
fi
if [ ! -f project.godot ]; then
	echo "Rode da raiz do projeto (onde está project.godot)." >&2
	exit 2
fi

echo "== Godot: $("$GODOT_BIN" --version 2>/dev/null | head -n 1)"
falhas=0

echo "== 1/3 Importando o projeto"
if ! "$GODOT_BIN" --headless --path . --import >/tmp/godot-import.log 2>&1; then
	echo "Falha ao importar. Veja /tmp/godot-import.log" >&2
	falhas=$((falhas + 1))
fi

echo "== 2/3 Checando scripts"
while IFS= read -r arquivo; do
	saida=$("$GODOT_BIN" --headless --path . --check-only --script "res://${arquivo#./}" 2>&1)
	if [ $? -ne 0 ] || grep -q "SCRIPT ERROR" <<<"$saida"; then
		echo "-- ERRO em ${arquivo#./}"
		grep -E "SCRIPT ERROR|ERROR:|at: " <<<"$saida" | head -n 6
		falhas=$((falhas + 1))
	fi
done < <(find . -name "*.gd" -not -path "./.godot/*" | sort)

echo "== 3/3 Rodando a cena principal por alguns segundos"
saida=$("$GODOT_BIN" --headless --path . --quit-after 180 2>&1)
erros=$(grep -E "SCRIPT ERROR|^ERROR:" <<<"$saida" | head -n 10)
if [ -n "$erros" ]; then
	echo "$erros"
	falhas=$((falhas + 1))
fi

if [ "$falhas" -eq 0 ]; then
	echo "== OK: nenhum erro encontrado"
	exit 0
fi
echo "== $falhas problema(s) encontrado(s)" >&2
exit 1
