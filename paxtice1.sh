echo "Enter the set of numbers:"

read -a numbers

even_sum=0
odd_sum=0

for num in "${numbers[@]}"
do 
    if [ $(( num % 2)) -eq 0 ]
    then
       even_sum=$((even_sum + num))
    else
       odd_sum=$((odd_sum + num))
    fi
done 

echo "Sum of the even numbers: $even_sum"
echo "Sum of the odd numbers: $odd_sum"