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

const page_size = 1024

// absent marks a missing row, column or component id.
pub const absent = -1

@[heap]
pub struct SparseSet {
mut:
	pages [][]int
pub mut:
	entities []entity.Entity
	column   Column
}

// find returns the row of the entity, or absent.
pub fn (s &SparseSet) find(e entity.Entity) int {
	page := int(e.index / page_size)
	if page >= s.pages.len || s.pages[page].len == 0 {
		return absent
	}
	return s.pages[page][e.index % page_size]
}

// insert appends the value for an entity that is not in the set yet.
pub fn (mut s SparseSet) insert(e entity.Entity, value voidptr) {
	page := int(e.index / page_size)
	for s.pages.len <= page {
		s.pages << []int{}
	}
	if s.pages[page].len == 0 {
		s.pages[page] = []int{len: page_size, init: absent}
	}
	s.pages[page][e.index % page_size] = s.entities.len
	s.entities << e
	s.column.push(value)
}

// clear removes every entity and value from the set.
pub fn (mut s SparseSet) clear() {
	s.pages = [][]int{}
	s.entities.clear()
	s.column.clear()
}

// remove deletes the entity from the set and reports whether it was there.
pub fn (mut s SparseSet) remove(e entity.Entity) bool {
	row := s.find(e)
	if row == absent {
		return false
	}
	moved := s.entities.last()
	s.entities[row] = moved
	s.entities.delete_last()
	s.column.swap_remove(row)
	s.pages[moved.index / page_size][moved.index % page_size] = row
	s.pages[e.index / page_size][e.index % page_size] = absent
	return true
}
