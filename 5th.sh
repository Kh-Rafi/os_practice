
echo "Enter numbers separated by spaces:"
read -a nums

echo "Numbers at odd positions:"
for (( i=0; i<${#nums[@]}; i+=2 ))
do
    echo -n "${nums[$i]} "
done
echo ""
