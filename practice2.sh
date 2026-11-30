echo "Enter number of Sets:"
read -a numbers

smallest=${numbers[0]}

for num in "${numbers[@]}"
do
    if [ $num -lt $smallest ]
    then
        smallest=$num
    fi
done

echo "Smallest number is: $smallest"