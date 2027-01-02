#!/usr/bin/env bash
dir=$(mktemp -d)
printf 'date,item,cents\n2027-01-02,cup,500\n' >"$dir/Delft.csv"
got=$(bash collect.sh "$dir" Delft)
want='store,date,item,cents
Delft,2027-01-02,cup,500'
[ "$got" = "$want" ] || { echo "wrong: $got"; exit 1; }
echo ok
