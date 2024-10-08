#!/bin/bash

input_size=65536
batch_size=1024
use_osprey=
recompile=
osprey_method=
trace_file=
mem_limit=
compile_flags=

for flag in "$@"; do
	case $flag in
		--input_size=*)
			input_size=$(echo $flag | awk -F = '{print $2}')
			;;
		--batch_size=*)
			batch_size=$(echo $flag | awk -F = '{print $2}')
			;;
		--use_osprey=*)
			use_osprey=$(echo $flag | awk -F = '{print $2}')
			;;
		--programmed_only)
			run_method=--programmed-only
			;;
		--speculative_only)
			run_method=--speculative-only
			;;
		--mem_limit=*)
			mem_limit=$(echo $flag | awk -F = '{print $2}')
			;;
		--trace_file=*)
			trace_file=$(echo $flag | awk -F = '{print $2}')
			;;
		--recompile=*)
			recompile=$(echo $flag | awk -F = '{print $2}')
			;;
		--compile_flags=*)
			compile_flags=$(echo $flag | awk -F = '{print $2}')
			;;
		*)
            echo "Unknown command-line flag" $flag
	esac
done

if [ "${use_osprey}" != "" ]; then
	use_osprey="${use_osprey} ${run_method} --trace-file=${trace_file}"
fi

if [ "${mem_limit}" != "" ]; then
	sudo cgcreate -g memory:/osprey
	sudo cgset -r memory.max="${mem_limit}" osprey
	use_osprey="cgexec -g memory:osprey ${use_osprey}"
fi

if [ "${input_size}" == "" ]; then
	echo "Usage: ./real_statistics.sh --input_size=INPUT_SIZE --batch_size=batch_size --use_osprey=/path/to/use/osprey --recompile=[true|false]"
	exit
fi

if [ "${recompile}" == "true" ]; then
	make clean PROJECT_DIR=$(realpath $(pwd)/..)
	make $compile_flags PROJECT_DIR=$(realpath $(pwd)/..)
fi

pushd bin

./ckks_utils keygen
./example_input real_statistics ${input_size} 1

echo expected output is $(od -An -f real_statistics_${input_size}_0.expected)

./ckks_utils encrypt_file $batch_size 2 real_statistics_${input_size}_0_garbler.input
echo size is $(( input_size / batch_size ))
time $use_osprey ./ckks_utils real_statistics $(( input_size / batch_size )) real_statistics_${input_size}_0_garbler.input real_statistics_${input_size}_0_garbler.output
./ckks_utils decrypt_file 1 real_statistics_${input_size}_0_garbler.output

echo real output is $(od -An -f real_statistics_${input_size}_0_garbler.output)
popd

if [ "${mem_limit}" != "" ]; then
	sudo cgdelete memory:/osprey
fi

