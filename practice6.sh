# hello(){
#     echo "Hello World $1 $2"
# }

# hello zara ali

# number_one(){
#     echo "this is the first function calling.."
#     number_two
# }

# number_two(){
#     echo " this is now the second function calling.."
# }

# number_one

read -p "Enter the total memory available: " ms
read -p "Enter the block size:" bs

nob=$((ms/bs))
ef=$((ms-nob*bs))

read -p "Enter the number of processes:" n
declare -a mp

for(( i=0; i<n; i++))
do
    read -p "Enter memory required for the process $((i+1)):" mp[$i]
done

echo "No. of Blocks available in memory: $nob"

printf "%-10s %-18s %-12s %-22s\n" "PROCESS" "MEMORY REQUIRED" "ALLOCATED" "INTERNAL FRAGMENTATION"

tif=0
b=0

for ((i=0; i<n && b<nob; i++))
do
    if [ ${mp[$i]} -gt $bs ]
    then
      printf "%-10s %-18s %-12s %-22s\n" "$((i+1))" "${mp[$i]}" "NO" "---"
    else
     frag=$((bs - mp[$i]))
     printf "%-10s %-18s %-12s %-22s\n" "$((i+1))" "${mp[$i]}" "YES" "$frag"
     tif=$((tif+frag))
     b=$((b+1))
    fi
done

if [ $i -lt $n ]
then 
    echo "Memory is Full, Remaining Processes cannot be accommodated"
fi

echo "Total Internal Fragmentation is $tif"
echo "Total External Fragmentation is $ef"