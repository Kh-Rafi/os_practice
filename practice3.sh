sum=0

for (( i=50; i<=100; i++ ))
do  
    if [ $((i % 3)) -eq 0 ] && [ $((i % 5)) -ne 0 ]
    then
        sum=$((sum+i))
    fi
done

echo "The sum is: $sum"