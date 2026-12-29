// Copyright 2026 Timofey Brukhanchik
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

module query

import entity
import storage

@[heap]
pub struct Plan {
mut:
	required_columns []int
	excluded_columns []int
	required_sets    []&storage.SparseSet
	excluded_sets    []&storage.SparseSet
	matches          []bool
	tables           []int
}

// new_plan splits the filters by storage kind.
pub fn new_plan(required []int, excluded []int, stores []storage.Store) &Plan {
	mut p := &Plan{}
	for id in required {
		if stores[id].kind == .sparse {
			p.required_sets << stores[id].set
		} else {
			p.required_columns << id
		}
	}
	for id in excluded {
		if stores[id].kind == .sparse {
			p.excluded_sets << stores[id].set
		} else {
			p.excluded_columns << id
		}
	}
	return p
}

// extend matches the tables created since the previous call.
pub fn (mut p Plan) extend(tables []&storage.Table) {
	for id in p.matches.len .. tables.len {
		matched := p.accepts_table(tables[id])
		p.matches << matched
		if matched {
			p.tables << id
		}
	}
}

fn (p &Plan) accepts_table(table &storage.Table) bool {
	return p.required_columns.all(table.has(it)) && !p.excluded_columns.any(table.has(it))
}

fn (p &Plan) accepts_entity(e entity.Entity) bool {
	for set in p.required_sets {
		if set.find(e) == storage.absent {
			return false
		}
	}
	for set in p.excluded_sets {
		if set.find(e) != storage.absent {
			return false
		}
	}
	return true
}

fn (p &Plan) smallest_set() ?&storage.SparseSet {
	if p.required_sets.len == 0 {
		return none
	}
	mut smallest := p.required_sets[0]
	for set in p.required_sets {
		if set.entities.len < smallest.entities.len {
			smallest = set
		}
	}
	return smallest
}
