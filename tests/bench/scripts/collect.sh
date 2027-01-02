#!/usr/bin/env bash
# Prints the sales of several stores as one list.
#   collect.sh <folder> <store>...
# Each store has a file <folder>/<store>.csv with the columns date,item,cents and those names in its
# first line. In the list, the name of the store comes first on each line.
folder=$1
shift
echo "store,date,item,cents"
for store in $@; do
  cat $folder/$store.csv | tail -n +2 | while read line; do
    echo "$store,$line"
  done
done
