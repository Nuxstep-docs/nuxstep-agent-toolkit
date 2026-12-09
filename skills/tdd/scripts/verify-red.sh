#!/usr/bin/env bash
# Prova o RED do TDD: em cada commit `test...` do intervalo <base>..HEAD, roda só os
# arquivos de teste que ele tocou e exige falha.
# Uso: verify-red.sh --base origin/main --cmd "yarn vitest run" [--pattern REGEX]
#   --cmd      comando do runner; os arquivos de teste do commit são anexados ao final
#   --pattern  regex (ERE) que reconhece arquivo de teste, se o padrão não servir
# Veredito por commit:
#   RED        falhou executando o teste (asserção)
#   RED-CARGA  falhou antes de executar (import/compilação): o teste não chegou a rodar
#   VERDE      passou sem a implementação: não prova nada
#   SEM-TESTE  o commit `test` não tocou arquivo de teste
# Código de saída: 0 se todos forem RED; 1 caso contrário (ou sem commit de teste).
# Também lista testes alterados DEPOIS do commit de RED (para o revisor conferir).
# Exige working tree limpo: faz checkout destacado de cada commit e volta ao final.
set -euo pipefail

BASE="" CMD=""
PATTERN='[._-](test|spec)\.[A-Za-z]+$|(^|/)(tests?|__tests__|spec)/|_test\.[A-Za-z]+$|Tests?\.(java|kt|cs)$'
LOAD_RE='Cannot find module|Failed to resolve import|ERR_MODULE_NOT_FOUND|SyntaxError|ModuleNotFoundError|ImportError|error TS[0-9]+|cannot find symbol|COMPILATION ERROR|No test files found|No tests found|no tests ran'

while [ $# -gt 0 ]; do
  case "$1" in
    --base) BASE="$2"; shift 2 ;;
    --cmd) CMD="$2"; shift 2 ;;
    --pattern) PATTERN="$2"; shift 2 ;;
    *) echo "Argumento desconhecido: $1" >&2; exit 2 ;;
  esac
done
[ -n "$BASE" ] && [ -n "$CMD" ] || { echo 'Uso: verify-red.sh --base <ref> --cmd "<runner>" [--pattern REGEX]' >&2; exit 2; }

if ! git diff --quiet || ! git diff --cached --quiet; then
  echo "Working tree com alterações: faça commit ou stash antes." >&2
  exit 2
fi

ORIGIN=$(git symbolic-ref -q --short HEAD || git rev-parse HEAD)
HEAD_SHA=$(git rev-parse HEAD)
OUT=$(mktemp)
trap 'git checkout -q "$ORIGIN" 2>/dev/null || true; rm -f "$OUT"' EXIT

commits=$(git log --reverse --format='%H %s' "$BASE..$HEAD_SHA" | grep -E '^[0-9a-f]+ test(\(|:|!)' || true)
if [ -z "$commits" ]; then
  echo "Nenhum commit 'test:' em $BASE..HEAD — não há RED para provar."
  exit 1
fi

fail=0
all_tests=""
while IFS=' ' read -r sha subject; do
  short=${sha:0:8}
  touched=$(git diff-tree --no-commit-id --name-only -r --diff-filter=AM "$sha")
  tests=$(printf '%s\n' "$touched" | grep -E "$PATTERN" || true)
  others=$(printf '%s\n' "$touched" | grep -Ev "$PATTERN" || true)
  if [ -z "$tests" ]; then
    echo "SEM-TESTE  $short  $subject"
    fail=1
    continue
  fi
  all_tests=$(printf '%s\n%s' "$all_tests" "$tests")
  git checkout -q --detach "$sha"
  set +e
  # shellcheck disable=SC2086
  bash -c "$CMD \"\$@\"" _ $tests >"$OUT" 2>&1
  rc=$?
  set -e
  if [ "$rc" -eq 0 ]; then
    verdict="VERDE"; fail=1
  elif grep -Eq "$LOAD_RE" "$OUT"; then
    verdict="RED-CARGA"; fail=1
  else
    verdict="RED"
  fi
  echo "$verdict  $short  $subject"
  printf '%s\n' "$tests" | sed 's/^/    teste: /'
  [ -n "$others" ] && printf '%s\n' "$others" | sed 's/^/    também tocou (esqueleto?): /'
  tail -n 12 "$OUT" | sed 's/^/    | /'
done <<< "$commits"

git checkout -q "$ORIGIN"

changed_after=""
while IFS= read -r file; do
  [ -z "$file" ] && continue
  first=$(git log --reverse --format=%H "$BASE..$HEAD_SHA" -- "$file" | head -1)
  later=$(git log --format=%h "$first..$HEAD_SHA" -- "$file" | tr '\n' ' ')
  [ -n "$later" ] && changed_after="${changed_after}    ${file} (${later% })"$'\n'
done <<< "$(printf '%s\n' "$all_tests" | sort -u)"
if [ -n "$changed_after" ]; then
  echo "Testes alterados depois do RED (confira se a asserção foi afrouxada):"
  printf '%s' "$changed_after"
fi

[ "$fail" -eq 0 ] && echo "RED provado em todos os commits de teste." || echo "RED NÃO provado."
exit "$fail"
