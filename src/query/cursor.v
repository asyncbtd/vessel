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

struct Fetch {
	id        int
	is_sparse bool
	set       &storage.SparseSet
mut:
	column &storage.Column
}

pub struct Cursor {
	tables     []&storage.Table
	pool       &entity.Pool
	plan       &Plan
	set_driven bool
mut:
	fetches    []Fetch
	entities   []entity.Entity
	position   int = -1
	next_table int
	table      int = storage.absent
	row        int
pub mut:
	entity entity.Entity
}

// new_cursor prepares iteration over the plan that reads the given component ids.
pub fn new_cursor(tables []&storage.Table, pool &entity.Pool, stores []storage.Store, plan &Plan, ids []int) Cursor {
	mut fetches := []Fetch{cap: ids.len}
	for id in ids {
		store := stores[id]
		fetches << Fetch{
			id:        id
			is_sparse: store.kind == .sparse
			set:       store.set
			column:    &store.set.column
		}
	}
	if set := plan.smallest_set() {
		return Cursor{
			tables:     unsafe { tables }
			pool:       pool
			plan:       plan
			set_driven: true
			fetches:    fetches
			entities:   unsafe { set.entities }
		}
	}
	return Cursor{
		tables:  unsafe { tables }
		pool:    pool
		plan:    plan
		fetches: fetches
	}
}

// next moves to the next matching entity and reports whether there is one.
pub fn (mut c Cursor) next() bool {
	for {
		c.position++
		if c.position >= c.entities.len {
			if !c.advance_table() {
				return false
			}
			continue
		}
		e := c.entities[c.position]
		if c.settle(e) && c.plan.accepts_entity(e) {
			c.entity = e
			return true
		}
	}
	return false
}

fn (mut c Cursor) advance_table() bool {
	if c.set_driven || c.next_table >= c.plan.tables.len {
		return false
	}
	id := c.plan.tables[c.next_table]
	c.next_table++
	c.enter(id)
	c.entities = unsafe { c.tables[id].entities }
	c.position = -1
	return true
}

@[inline]
fn (mut c Cursor) settle(e entity.Entity) bool {
	if !c.set_driven {
		c.row = c.position
		return true
	}
	slot := c.pool.slot(e)
	if !c.plan.matches[slot.table] {
		return false
	}
	c.enter(slot.table)
	c.row = slot.row
	return true
}

fn (mut c Cursor) enter(id int) {
	if c.table == id {
		return
	}
	c.table = id
	table := c.tables[id]
	for mut fetch in c.fetches {
		if !fetch.is_sparse {
			fetch.column = unsafe { &table.columns[table.column_index(fetch.id)] }
		}
	}
}

// cell returns the address of the current value of the component with the given position in ids.
@[inline]
pub fn (c &Cursor) cell(index int) voidptr {
	fetch := unsafe { &c.fetches[index] }
	if fetch.is_sparse {
		return fetch.set.column.at(fetch.set.find(c.entity))
	}
	return fetch.column.at(c.row)
}
