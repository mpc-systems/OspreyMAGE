/*
 * Copyright (C) 2020 Sam Kumar <samkumar@cs.berkeley.edu>
 * Copyright (C) 2020 University of California, Berkeley
 * All rights reserved.
 *
 * This file is part of MAGE.
 *
 * MAGE is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * MAGE is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with MAGE.  If not, see <https://www.gnu.org/licenses/>.
 */

#include "dsl/array.hpp"
#include "dsl/integer.hpp"
#include "dsl/parallel.hpp"
#include "dsl/sort.hpp"
#include "programs/registry.hpp"
#include "programs/util.hpp"

using namespace mage::dsl;

namespace mage::programs::real_sum {
	void create_real_sum_circuit(const ProgramOptions& args) {
		int input_array_length = args.problem_size;
		int round_num = args.worker_config->get("round_num")->as_int();

		ClusterUtils utils;
		utils.self_id = args.worker_index;
		utils.num_proc = args.num_workers;

		char enc_label[5] = "enc";
		program_ptr->start_timer(*reinterpret_cast<std::uint32_t*>(enc_label));

		ShardedArray<LeveledBatch<0, true>> inputs(
			input_array_length, args.worker_index, args.num_workers, Layout::Blocked
		);
		inputs.for_each([=](std::size_t i, auto& input) {
			input.mark_input();
		});

		program_ptr->stop_timer(*reinterpret_cast<std::uint32_t*>(enc_label));

		char calc_label[5] = "calc";

		program_ptr->print_stats();
		program_ptr->start_timer(*reinterpret_cast<std::uint32_t*>(calc_label));

		std::vector<LeveledBatch<0, true>>& locals = inputs.get_locals();

		LeveledBatch<0, true> local_result;
		if (locals.size() == 0) {
			local_result = LeveledBatch<0, true>(0);
		} else {
			local_result = locals[0] + locals[0] - locals[0];

			for (std::size_t i = 0; i != round_num; i++) {
				for (std::size_t j = 0; j != locals.size(); j++) {
					local_result = local_result + locals[j];
				}
			}

			local_result = local_result - locals[0];
		}

		std::optional<LeveledBatch<0, true>> global_result = utils.reduce_aggregates<LeveledBatch<0, true>>(
			0, local_result,
			[](LeveledBatch<0, true>& a, LeveledBatch<0, true>& b) -> LeveledBatch<0, true> {
				return a + b;
			}
		);

		program_ptr->stop_timer(*reinterpret_cast<std::uint32_t*>(calc_label));
		program_ptr->print_stats();

		char dec_label[5] = "dec";
		program_ptr->start_timer(*reinterpret_cast<std::uint32_t*>(dec_label));

		if (args.worker_index == 0) {
			global_result->mark_output();
		}

		program_ptr->stop_timer(*reinterpret_cast<std::uint32_t*>(dec_label));
	}

	RegisterProgram real_sum(
		"real_sum", "Compute sum of array of real numbers (problem_size = number of elements)", create_real_sum_circuit
	);
}
