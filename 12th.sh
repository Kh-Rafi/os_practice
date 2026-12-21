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
    freq[$i]=0
    arrival[$i]=0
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
            ((freq[$j]++))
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

        # খালি ফ্রেম না থাকলে সবচেয়ে কম ব্যবহৃত (Least Frequently Used) ফ্রেম খোঁজা
        if [ $replaceIndex -eq -1 ]
        then
            minFreq=${freq[0]}
            minArrival=${arrival[0]}
            replaceIndex=0

            for ((j=1; j<numberOfFrames; j++))
            do
                if [ ${freq[$j]} -lt $minFreq ]
                then
                    minFreq=${freq[$j]}
                    minArrival=${arrival[$j]}
                    replaceIndex=$j
                elif [ ${freq[$j]} -eq $minFreq ] && [ ${arrival[$j]} -lt $minArrival ]
                then
                    minArrival=${arrival[$j]}
                    replaceIndex=$j
                fi
            done
        fi

        memory[$replaceIndex]=${pages[$i]}
        freq[$replaceIndex]=1
        arrival[$replaceIndex]=$timer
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
echo "The number of Page Faults using LFU is: $pageFaultCount"
echo "The number of Page Hits using LFU is: $pageHitCount"
