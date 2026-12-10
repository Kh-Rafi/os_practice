pageFaultCount=0

pageHitCount=0

read -p "Enter number of pages: " numberOfPages

echo "Enter the pages:"

read -a pages

read -p "Enter number of frames: " numberOfFrames

for ((i=0; i<numberOfFrames; i++))

do

memory[$i]=-1

lastUsed[$i]=-1

done

echo

echo "The Page Replacement Process is --->"

for ((i=0; i<numberOfPages; i++))

do

found=0

for ((j=0; j<numberOfFrames; j++))

do

if [ "${memory[$j]}" -eq "${pages[$i]}" ]

then

found=1

lastUsed[$j]=$i

break

fi

done

if [ $found -eq 1 ]

then

((pageHitCount++))

else

replaceIndex=0

minTime=${lastUsed[0]}

for ((j=1; j<numberOfFrames; j++))

do

if [ "${lastUsed[$j]}" -lt "$minTime" ]

then

minTime=${lastUsed[$j]}

replaceIndex=$j

fi

done

memory[$replaceIndex]=${pages[$i]}

lastUsed[$replaceIndex]=$i

((pageFaultCount++))

fi

for ((k=0; k<numberOfFrames; k++))

do

printf "%-8s" "${memory[$k]}"

done

if [ $found -eq 1 ]

then

echo "Page Hit No: $pageHitCount"

else

echo "Page Fault No: $pageFaultCount"

fi

done

echo

echo "The number of Page Faults using LRU is: $pageFaultCount"

echo "The number of Page Hits using LRU is: $pageHitCount"
 