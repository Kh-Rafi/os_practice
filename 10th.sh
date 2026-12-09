pageFaultCount=0
pageHitCount=0
memoryIndex=0
 
echo "Enter number of pages:"
read numberOfPages
 
echo "Enter the pages:"
read -a pages
 
echo "Enter number of frames:"
read numberOfFrames
 
for ((i=0; i<numberOfFrames; i++))
do
    memory[$i]=-1
done
 
echo ""
echo "The Page Replacement Process is --->"
 
for ((i=0; i<numberOfPages; i++))
do
    found=0
 
    for ((j=0; j<numberOfFrames; j++))
    do
        if [ "${memory[$j]}" -eq "${pages[$i]}" ]
        then
            found=1
            break
        fi
    done
 
    if [ $found -eq 1 ]
    then
        ((pageHitCount++))
    else
        memory[$memoryIndex]=${pages[$i]}
 
        ((memoryIndex++))
        ((pageFaultCount++))
 
        if [ $memoryIndex -eq $numberOfFrames ]
        then
            memoryIndex=0
        fi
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
 
echo ""
echo "The number of Page Faults using FIFO is: $pageFaultCount"
echo "The number of Page Hits using FIFO is: $pageHitCount"