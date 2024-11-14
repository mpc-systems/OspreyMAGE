#!/bin/bash

project_dir=$(realpath ..)
bin_dir=${project_dir}/mage/bin

lib_files=$(LD_LIBRARY_PATH=$($project_dir/mage/setup_osprey_library_path.sh) ldd $project_dir/mage/bin/ckks_utils | awk '{print $3}')
cp $lib_files $bin_dir/rootfs/usr/lib
