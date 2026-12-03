read -p "Enter the number of blocks: " nb
read -p "Enter the number of files: " nf

echo ""
echo "Enter the size of the blocks:-"
for ((i=1; i<=nb; i++)); do
    read -p "Block $i: " b_size[$i]
    b_no[$i]=$i
    allocated[$i]=0
done

echo "Enter the size of the files:-"
for ((i=1; i<=nf; i++)); do
    read -p "File $i: " f_size[$i]
done

for ((i=1; i<=nb; i++)); do
    for ((j=i+1; j<=nb; j++)); do
        if [ "${b_size[$i]}" -lt "${b_size[$j]}" ]; then
            temp_size=${b_size[$i]}
            b_size[$i]=${b_size[$j]}
            b_size[$j]=$temp_size

            temp_no=${b_no[$i]}
            b_no[$i]=${b_no[$j]}
            b_no[$j]=$temp_no
        fi
    done
done

total_allocated=0
total_fragmentation=0

echo ""
printf "%-10s %-12s %-10s %-12s %-10s\n" "File_no" "File_size" "Block_no" "Block_size" "Fragment"

for ((i=1; i<=nf; i++)); do
    f_block_no=0
    f_block_size=0
    frag=0

    for ((j=1; j<=nb; j++)); do
        if [ "${allocated[$j]}" -eq 0 ] && [ "${b_size[$j]}" -ge "${f_size[$i]}" ]; then
            f_block_no=${b_no[$j]}
            f_block_size=${b_size[$j]}
            frag=$((b_size[$j] - f_size[$i]))
            allocated[$j]=1

            total_allocated=$((total_allocated + 1))
            total_fragmentation=$((total_fragmentation + frag))
            break
        fi
    done

    printf "%-10s %-12s %-10s %-12s %-10s\n" "$i" "${f_size[$i]}" "$f_block_no" "$f_block_size" "$frag"
done

unused_blocks=$((nb - total_allocated))

echo ""
echo "Total file allocated number: $total_allocated"
echo "Total internal fragmentation: $total_fragmentation"
echo "Unused block number: $unused_blocks"
