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

module storage

import entity

@[heap]
pub struct Table {
pub:
	ids            []int
	column_indexes []int
pub mut:
	columns       []Column
	entities      []entity.Entity
	with_edges    map[int]int
	without_edges map[int]int
}

// new_table creates an empty table with a column for each component id.
pub fn new_table(ids []int, stores []Store) &Table {
	mut column_indexes := []int{len: stores.len, init: absent}
	mut columns := []Column{cap: ids.len}
	for i, id in ids {
		column_indexes[id] = i
		columns << stores[id].set.column
	}
	return &Table{
		ids:            ids
		column_indexes: column_indexes
		columns:        columns
	}
}

// column_index returns the position of the component column, or absent.
pub fn (t &Table) column_index(id int) int {
	return if id < t.column_indexes.len { t.column_indexes[id] } else { absent }
}

// has reports whether the table stores the component.
pub fn (t &Table) has(id int) bool {
	return t.column_index(id) != absent
}

// push_shared copies the row values of the components both tables have.
pub fn (mut t Table) push_shared(source &Table, row int) {
	for i, id in t.ids {
		from := source.column_index(id)
		if from != absent {
			t.columns[i].push(source.columns[from].at(row))
		}
	}
}

// clear removes every entity and component value from the table.
pub fn (mut t Table) clear() {
	for mut column in t.columns {
		column.clear()
	}
	t.entities.clear()
}

// swap_remove removes the row by moving the last row into its place.
pub fn (mut t Table) swap_remove(row int) {
	for mut column in t.columns {
		column.swap_remove(row)
	}
	t.entities[row] = t.entities.last()
	t.entities.delete_last()
}

// ids_with returns the sorted ids including the given one.
pub fn ids_with(ids []int, id int) []int {
	if id in ids {
		return ids
	}
	mut result := ids.clone()
	result << id
	result.sort()
	return result
}
