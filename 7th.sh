declare -a frag b f bf ff
lowest=0
allocated_count=0
total_frag=0
unused_blocks=0
 
read -p "Enter the number of blocks: " nb
read -p "Enter the number of files: " nf
 
echo
echo "Enter the size of the blocks: "
for (( i=0; i<nb; i++ ))
do
read -p "Block $((i+1)): " b[i]
bf[i]=0
done
 
echo
echo "Enter the size of the files: "
for (( i=0; i<nf; i++ ))
do
read -p "Files $((i+1)): " f[i]
done
 
for (( i=0; i<nf; i++ ))
do
lowest=999999
ff[i]=-1
frag[i]=-1
 
for (( j=0; j<nb; j++ ))
do
if [ ${bf[j]} -ne 1 ]
then
temp=$(( b[j] - f[i] ))
if [ $temp -ge 0 ]
then
if [ $lowest -gt $temp ]
then
ff[i]=$j
lowest=$temp
fi
fi
fi
done
 
if [ ${ff[i]} -ne -1 ]
then
frag[i]=$lowest
bf[${ff[i]}]=1
((allocated_count++))
total_frag=$(( total_frag + frag[i] ))
fi
done
 
echo
echo "Best fit----------"
echo -e "\nFile_no \t\tFilesize \t\tBlock_no \t\tFragment"
for (( i=0; i<nf; i++ ))
do
if [ ${ff[i]} -ne -1 ]
then
echo -e "$((i+1))\t\t\t${f[i]}\t\t\t$((ff[i]+1))\t\t\t${frag[i]}"
else
echo -e "$((i+1))\t\t\t${f[i]}\t\t\tNot Allocated\t\t-"
fi
done
 
for (( i=0; i<nb; i++ ))
do
if [ ${bf[i]} -eq 0 ]
then
((unused_blocks++))
fi
done
 
echo
echo "Total files allocated       : $allocated_count"
echo "Total internal fragmentation: $total_frag"
echo "Total unused blocks         : $unused_blocks"