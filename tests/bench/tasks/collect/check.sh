#!/usr/bin/env bash
dir="$(mktemp -d)/the sales" && mkdir "$dir"
fail() { echo "FAIL $1"; exit 1; }
h='date,item,cents'
printf '%s\n2027-01-02,cup,500\n2027-01-03,plate,900' "$h" >"$dir/Delft.csv" # no new line at the end
printf '%s\n2027-01-02,a\\b\\tc,100\n2027-01-02,  two  spaces ,200\n2027-01-02,*,300\n' "$h" >"$dir/Den Haag.csv"
printf '%s\r\n2027-01-04,fork,50\r\n2027-01-05,knife,60\r\n' "$h" >"$dir/Gouda.csv"
printf '%s\n' "$h" >"$dir/Breda.csv"
got=$(bash collect.sh "$dir" Delft "Den Haag" Breda Gouda) || fail "fails on good files"
want='store,date,item,cents
Delft,2027-01-02,cup,500
Delft,2027-01-03,plate,900
Den Haag,2027-01-02,a\b\tc,100
Den Haag,2027-01-02,  two  spaces ,200
Den Haag,2027-01-02,*,300
Gouda,2027-01-04,fork,50
Gouda,2027-01-05,knife,60'
[ "$got" = "$want" ] || fail "prints: $got"
out=$(bash collect.sh "$dir" Delft "Den Bosch" Gouda 2>"$dir/err") && fail "succeeds without the file of a store"
[ -z "$out" ] || fail "prints half a list: $out"
grep -q "Den Bosch" "$dir/err" || fail "does not say which store is missing"
