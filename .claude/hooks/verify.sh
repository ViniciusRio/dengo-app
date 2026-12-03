#!/usr/bin/env bash
# Checagem rápida do hook Stop, deste repositório (o kit não sobrescreve este arquivo).
# stdin: arquivos alterados. Sai 0 (ok), 3 (nada a checar) ou outro código (falha).
# Backend e lab só compilam aqui: os testes deles usam Testcontainers e ficam para o handoff e o CI.
set -o pipefail
files=$(cat)
status=3
run() { status=0; "$@" 2>&1 | tail -40 || exit 1; }
grep -qE '^(app/|gradle/|build\.gradle\.kts|settings\.gradle\.kts|gradle\.properties)' <<<"$files" && run ./gradlew -q :app:testDebugUnitTest
grep -qE '^backend/' <<<"$files" && run ./gradlew -q -p backend testClasses
grep -qE '^labs/backend/' <<<"$files" && run ./gradlew -q -p labs/backend testClasses
exit $status
