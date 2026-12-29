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

module vessel

import entity
import query
import storage

// Entity is a handle that stays unique after its index is reused.
pub type Entity = entity.Entity

@[heap]
pub struct World {
mut:
	pool          entity.Pool
	component_ids map[int]int
	stores        []storage.Store
	tables        []&storage.Table
	table_ids     map[string]int
	resources     map[int]&storage.Column
	plans         map[string]&query.Plan
	iterating     int
}

// new_world creates an empty world.
pub fn new_world() &World {
	mut w := &World{}
	w.find_or_create_table([]int{})
	return w
}

// len returns the number of alive entities.
pub fn (w &World) len() int {
	return w.pool.alive
}

// is_alive reports whether the entity exists and was not despawned.
pub fn (w &World) is_alive(e Entity) bool {
	return w.pool.is_alive(e)
}

// spawn creates an entity without components.
pub fn (mut w World) spawn() Entity {
	w.forbid_while_iterating('spawn')
	e := w.pool.acquire()
	w.place_in_root(e)
	return e
}

// despawn removes the entity with all its components and reports whether it was alive.
pub fn (mut w World) despawn(e Entity) bool {
	if !w.is_alive(e) {
		return false
	}
	w.forbid_while_iterating('despawn')
	for mut store in w.stores {
		if store.kind == .sparse {
			store.set.remove(e)
		}
	}
	slot := w.pool.slot(e)
	w.detach(slot.table, slot.row)
	w.pool.release(e)
	return true
}

// add attaches the component to the entity or overwrites its current value.
pub fn (mut w World) add[T](e Entity, value T) ! {
	if !w.is_alive(e) {
		return error('cannot add ${typeof[T]().name}: entity ${e.id()} is not alive')
	}
	w.attach(e, w.component_id[T](), &value)
}

// remove detaches the component and reports whether the entity had it.
pub fn (mut w World) remove[T](e Entity) bool {
	id := w.find_component[T]()
	return id != storage.absent && w.is_alive(e) && w.take_off(e, id)
}

// has reports whether the entity has the component.
pub fn (w &World) has[T](e Entity) bool {
	return w.cell_of[T](e) != unsafe { nil }
}

// get returns a copy of the component.
pub fn (w &World) get[T](e Entity) ?T {
	cell := w.cell_of[T](e)
	if cell == unsafe { nil } {
		return none
	}
	return unsafe { *(&T(cell)) }
}

// get_mut returns a reference to the component, valid until the next structural change.
pub fn (mut w World) get_mut[T](e Entity) ?&T {
	cell := w.cell_of[T](e)
	if cell == unsafe { nil } {
		return none
	}
	return unsafe { &T(cell) }
}

fn (mut w World) place_in_root(e Entity) {
	mut root := w.tables[0]
	w.pool.place(e, 0, root.entities.len)
	root.entities << e
}

fn (mut w World) attach(e Entity, id int, value voidptr) {
	cell := w.locate(id, e)
	if cell != unsafe { nil } {
		w.stores[id].set.column.overwrite(cell, value)
		return
	}
	w.forbid_while_iterating('add')
	if w.stores[id].kind == .sparse {
		w.stores[id].set.insert(e, value)
		return
	}
	target := w.table_with(w.pool.slot(e).table, id)
	w.move(e, target)
	mut table := w.tables[target]
	table.columns[table.column_index(id)].push(value)
}

fn (mut w World) take_off(e Entity, id int) bool {
	if w.locate(id, e) == unsafe { nil } {
		return false
	}
	w.forbid_while_iterating('remove')
	if w.stores[id].kind == .sparse {
		return w.stores[id].set.remove(e)
	}
	w.move(e, w.table_without(w.pool.slot(e).table, id))
	return true
}

fn (w &World) cell_of[T](e Entity) voidptr {
	id := w.find_component[T]()
	if id == storage.absent || !w.is_alive(e) {
		return unsafe { nil }
	}
	return w.locate(id, e)
}

fn (w &World) locate(id int, e Entity) voidptr {
	if w.stores[id].kind == .sparse {
		set := w.stores[id].set
		row := set.find(e)
		return if row == storage.absent { unsafe { nil } } else { set.column.at(row) }
	}
	slot := w.pool.slot(e)
	table := w.tables[slot.table]
	index := table.column_index(id)
	return if index == storage.absent { unsafe { nil } } else { table.columns[index].at(slot.row) }
}

fn (mut w World) move(e Entity, target int) {
	slot := w.pool.slot(e)
	mut table := w.tables[target]
	table.push_shared(w.tables[slot.table], slot.row)
	w.detach(slot.table, slot.row)
	w.pool.place(e, target, table.entities.len)
	table.entities << e
}

fn (mut w World) detach(table_id int, row int) {
	mut table := w.tables[table_id]
	table.swap_remove(row)
	if row < table.entities.len {
		w.pool.place(table.entities[row], table_id, row)
	}
}

fn (mut w World) table_with(from int, id int) int {
	mut table := w.tables[from]
	if target := table.with_edges[id] {
		return target
	}
	target := w.find_or_create_table(storage.ids_with(table.ids, id))
	table.with_edges[id] = target
	return target
}

fn (mut w World) table_without(from int, id int) int {
	mut table := w.tables[from]
	if target := table.without_edges[id] {
		return target
	}
	target := w.find_or_create_table(table.ids.filter(it != id))
	table.without_edges[id] = target
	return target
}

fn (mut w World) find_or_create_table(ids []int) int {
	key := ids.str()
	if id := w.table_ids[key] {
		return id
	}
	id := w.tables.len
	w.tables << storage.new_table(ids, w.stores)
	w.table_ids[key] = id
	return id
}

fn (w &World) forbid_while_iterating(operation string) {
	if w.iterating > 0 {
		panic('vessel: ${operation} is not allowed inside a query callback, record it with world.commands() instead')
	}
}
