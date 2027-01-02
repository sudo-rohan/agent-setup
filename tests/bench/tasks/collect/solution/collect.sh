#!/usr/bin/env bash
# Prints the sales of several stores as one list.
#   collect.sh <folder> <store>...
# Each store has a file <folder>/<store>.csv with the columns date,item,cents and those names in its
# first line. In the list, the name of the store comes first on each line.
set -euo pipefail
folder=$1
shift
for store in "$@"; do
  [ -r "$folder/$store.csv" ] || { echo "no sales of $store: $folder/$store.csv" >&2; exit 1; }
done
echo "store,date,item,cents"
for store in "$@"; do
  # Files from the tills may end their lines as Windows does, and the last one without any end.
  tail -n +2 "$folder/$store.csv" | while IFS= read -r line || [ -n "$line" ]; do
    printf '%s,%s\n' "$store" "${line%$'\r'}"
  done
done
