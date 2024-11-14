#!/bin/bash

project_dir=$(realpath ..)

mkdir -p $project_dir/mage/bin/rootfs/usr/lib
for executable in "$@"; do
	lib_files=$(LD_LIBRARY_PATH=$($project_dir/mage/setup_osprey_library_path.sh) ldd $executable | awk '{print $3}')
	cp $lib_files $project_dir/mage/bin/rootfs/usr/lib
done
