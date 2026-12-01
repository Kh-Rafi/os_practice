#!/bin/bash

read -p "Enter the number of Blocks- " nb

declare -a bs
for ((i=0; i<nb; i++))
do
    read -p "Block $((i+1)) size: " bs[$i]
done

read -p "Enter the number of processes - " np

declare -a mp
for ((i=0; i<np; i++))
do
    read -p "Enter memory required for process $((i+1)) - " mp[$i]
done

echo ""
printf "%-12s %-16s %-10s %-14s %-12s %-10s\n" "Processes" "Processes size" "Blocks" "Blocks size" "Allocated" "Int. Frag."

b=0
for ((i=0; i<np && b<nb; i++))
do
    if [ ${mp[$i]} -le ${bs[$b]} ]; then
        frag=$((bs[$b] - mp[$i]))
        printf "%-12s %-16s %-10s %-14s %-12s %-10s\n" "$((i+1))" "${mp[$i]}" "$((i+1))" "${bs[$b]}" "YES" "$frag"
        b=$((b + 1))
    else
        printf "%-12s %-16s %-10s %-14s %-12s %-10s\n" "$((i+1))" "${mp[$i]}" "$((i+1))" "${bs[$b]}" "NO" "-"
    fi
done
