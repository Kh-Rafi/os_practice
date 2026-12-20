

pageFaultCount=0
pageHitCount=0
timer=0

echo "Enter number of pages:"
read numberOfPages

echo "Enter the pages:"
read -a pages

echo "Enter number of frames:"
read numberOfFrames

for ((i=0; i<numberOfFrames; i++))
do
    memory[$i]=-1
    lastUsed[$i]=0
done

echo ""
echo "The Page Replacement Process is --->"

for ((i=0; i<numberOfPages; i++))
do
    found=0
    ((timer++))

    # মেমোরিতে পেজটি আছে কি না তা খোঁজা
    for ((j=0; j<numberOfFrames; j++))
    do
        if [ "${memory[$j]}" -eq "${pages[$i]}" ]
        then
            found=1
            lastUsed[$j]=$timer
            break
        fi
    done

    if [ $found -eq 1 ]
    then
        ((pageHitCount++))
    else
        ((pageFaultCount++))
        replaceIndex=-1

        # প্রথমে খালি ফ্রেম (-1) আছে কি না তা চেক করা
        for ((j=0; j<numberOfFrames; j++))
        do
            if [ "${memory[$j]}" -eq -1 ]
            then
                replaceIndex=$j
                break
            fi
        done

        # খালি ফ্রেম না থাকলে সবচেয়ে পুরনো ব্যবহৃত (Least Recently Used) ফ্রেম খোঁজা
        if [ $replaceIndex -eq -1 ]
        then
            minTime=${lastUsed[0]}
            replaceIndex=0

            for ((j=1; j<numberOfFrames; j++))
            do
                if [ ${lastUsed[$j]} -lt $minTime ]
                then
                    minTime=${lastUsed[$j]}
                    replaceIndex=$j
                fi
            done
        fi

        memory[$replaceIndex]=${pages[$i]}
        lastUsed[$replaceIndex]=$timer
    fi

    # বর্তমান ফ্রেমের অবস্থা প্রিন্ট করা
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
echo "The number of Page Faults using LRU is: $pageFaultCount"
echo "The number of Page Hits using LRU is: $pageHitCount"
