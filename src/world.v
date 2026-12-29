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
	pool                   entity.Pool
	component_ids          map[int]int
	stores                 []storage.Store
	tables                 []&storage.Table
	table_ids              map[string]int
	plans                  map[string]&query.Plan
	names                  map[string]Entity
	paths                  map[u64]string
	iterating              int
	tick                   u32 = 1
	added_ticks            map[u64]map[int]u32
	changed_ticks          map[u64]map[int]u32
	resource_entities      map[int]Entity
	resource_added_ticks   map[int]u32
	resource_changed_ticks map[int]u32
	pair_targets           map[int]Entity
	pair_kinds             map[int]int
	hooking                int
	removing               []int
	required               [][]int
	dependents             [][]int
	defaults               map[int]&storage.Column
	hooks                  []HookList
	runtime_ids            map[string]int
	pair_ids               map[string]int
	message_queues         map[int]MessageQueue
	observers              map[int][]RawObserver
	removed_now            map[int][]Entity
	column_added_ticks     map[int]u32
	column_changed_ticks   map[int]u32
	pair_sources           map[int][]Entity
	component_names        []string
	docs                   map[u64]string
}

// new_world creates an empty world.
pub fn new_world() &World {
	mut w := &World{}
	w.find_or_create_table([]int{})
	w.component_id[Disabled]()
	w.component_id[Resource]()
	w.component_id[Children]()
	w.component_id[Prefab]()
	return w
}

// len returns the number of alive entities, excluding resource entities.
pub fn (w &World) len() int {
	return w.pool.alive - w.resource_entities.len
}

// advance starts the next change tick.
pub fn (mut w World) advance() {
	w.rotate_messages()
	w.removed_now.clear()
	w.tick++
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

// spawn_with creates an entity that already has the component or every component in the bundle.
pub fn (mut w World) spawn_with[T](value T) Entity {
	return w.spawn_from(w.pieces_from(&value))
}

// spawn_batch creates one entity for every component or bundle value.
pub fn (mut w World) spawn_batch[T](values []T) []Entity {
	w.forbid_while_iterating('spawn')
	mut spawned := []Entity{cap: values.len}
	for value in values {
		spawned << w.place_pieces(w.pieces_from(&value))
	}
	return spawned
}

// despawn removes the entity with all its components and reports whether it was alive.
pub fn (mut w World) despawn(e Entity) bool {
	if !w.is_alive(e) {
		return false
	}
	w.forbid_while_iterating('despawn')
	w.despawn_children(e)
	w.drop_incoming(e)
	w.unlink_pairs_of(e)
	ids := w.components_of(e)
	for id in ids {
		w.fire(e, id, .despawn)
		w.fire(e, id, .remove)
		w.note_removed(e, id)
	}
	for mut store in w.stores {
		if store.kind == .sparse {
			store.set.remove(e)
		}
	}
	slot := w.pool.slot(e)
	w.detach(slot.table, slot.row)
	w.drop_name(e)
	$if inspect ? {
		w.docs.delete(e.id())
	}
	w.drop_ticks(e)
	w.drop_resource_entity(e)
	w.pool.release(e)
	return true
}

// despawn_all removes every entity matched by the query and returns how many were alive.
pub fn (mut w World) despawn_all(q Query) int {
	w.forbid_while_iterating('despawn')
	matched := q.entities()
	mut removed := 0
	for e in matched {
		if w.despawn(e) {
			removed++
		}
	}
	return removed
}

// clear despawns every entity and keeps resources and component definitions.
pub fn (mut w World) clear() {
	w.forbid_while_iterating('clear')
	mut alive := []Entity{}
	for table in w.tables {
		for e in table.entities {
			if !w.has[Resource](e) {
				alive << e
			}
		}
	}
	for e in alive {
		w.despawn(e)
	}
	w.names.clear()
	w.paths.clear()
	$if inspect ? {
		w.docs.clear()
	}
}

// set_name assigns a unique name or path to the entity.
pub fn (mut w World) set_name(e Entity, name string) ! {
	if !w.is_alive(e) {
		return error('cannot name entity ${e.id()}: entity is not alive')
	}
	if name == '' {
		return error('entity name must not be empty')
	}
	if owner := w.names[name] {
		if owner != e && w.is_alive(owner) {
			return error('name ${name} is already used by entity ${owner.id()}')
		}
	}
	w.drop_name(e)
	w.names[name] = e
	w.paths[e.id()] = name
}

// get_name returns the name or path of the entity.
pub fn (w &World) get_name(e Entity) ?string {
	if !w.is_alive(e) {
		return none
	}
	return w.paths[e.id()] or { none }
}

// lookup returns the alive entity stored under the name or path.
pub fn (w &World) lookup(name string) ?Entity {
	e := w.names[name] or { return none }
	if !w.is_alive(e) {
		return none
	}
	return e
}

// add attaches the component or bundle to the entity and overwrites values already present.
pub fn (mut w World) add[T](e Entity, value T) ! {
	if !w.is_alive(e) {
		return error('cannot add ${typeof[T]().name}: entity ${e.id()} is not alive')
	}
	w.attach_many(e, w.pieces_from(&value))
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
	reject_immutable[T]()
	cell := w.cell_of[T](e)
	if cell == unsafe { nil } {
		return none
	}
	w.mark_changed(e, w.find_component[T]())
	return unsafe { &T(cell) }
}

struct Piece {
	id    int
	value voidptr
}

fn (mut w World) place_in_root(e Entity) {
	w.place_in_table(e, 0)
}

fn (mut w World) place_in_table(e Entity, table_id int) {
	mut table := w.tables[table_id]
	w.pool.place(e, table_id, table.entities.len)
	table.entities << e
}

fn (mut w World) pieces_from[T](value &T) []Piece {
	mut pieces := []Piece{}
	$for attr in T.attributes {
		$if attr is Bundle {
			$for field in T.fields {
				$if field.is_embed {
					pieces << w.piece_of(&value.$(field.name))
				} $else {
					$compile_error('bundle fields must be embedded components')
				}
			}
			return pieces
		}
	}
	pieces << w.piece_of(value)
	return pieces
}

fn (mut w World) piece_of[C](value &C) Piece {
	return Piece{
		id:    w.component_id[C]()
		value: voidptr(value)
	}
}

fn (mut w World) spawn_from(pieces []Piece) Entity {
	w.forbid_while_iterating('spawn')
	return w.place_pieces(pieces)
}

fn (mut w World) place_pieces(pieces []Piece) Entity {
	filled := w.with_required(pieces)
	e := w.pool.acquire()
	mut ids := []int{}
	for piece in filled {
		if w.stores[piece.id].kind == .table {
			ids = storage.ids_with(ids, piece.id)
		}
	}
	table_id := w.find_or_create_table(ids)
	w.place_in_table(e, table_id)
	mut table := w.tables[table_id]
	for i, id in table.ids {
		table.columns[i].push(w.last_value(filled, id))
	}
	for piece in filled {
		if w.stores[piece.id].kind == .sparse {
			w.put_sparse(e, piece)
		}
	}
	w.fire_added(e, filled)
	w.mark_added_pieces(e, filled)
	return e
}

fn (mut w World) drop_name(e Entity) {
	name := w.paths[e.id()] or { return }
	w.names.delete(name)
	w.paths.delete(e.id())
}

fn (mut w World) attach_many(e Entity, pieces []Piece) {
	filled := w.with_required_on(e, pieces)
	mut pending := []Piece{}
	mut overwritten := []int{}
	for piece in filled {
		cell := w.locate(piece.id, e)
		if cell != unsafe { nil } {
			w.stores[piece.id].set.column.overwrite(cell, piece.value)
			if piece.id !in overwritten {
				overwritten << piece.id
			}
			continue
		}
		pending << piece
	}
	if pending.len > 0 {
		w.forbid_while_iterating('add')
		current := w.tables[w.pool.slot(e).table].ids.clone()
		mut ids := current.clone()
		mut moved := false
		for piece in pending {
			if w.stores[piece.id].kind == .sparse {
				w.put_sparse(e, piece)
			} else if piece.id !in ids {
				ids = storage.ids_with(ids, piece.id)
				moved = true
			}
		}
		if moved {
			w.move(e, w.find_or_create_table(ids))
			mut table := w.tables[w.pool.slot(e).table]
			for id in ids {
				if id !in current {
					table.columns[table.column_index(id)].push(w.last_value(pending, id))
				}
			}
		}
	}
	for id in overwritten {
		w.mark_changed(e, id)
		w.fire(e, id, .insert)
	}
	w.fire_added(e, pending)
	w.mark_added_pieces(e, pending)
}

fn (mut w World) put_sparse(e Entity, piece Piece) {
	if w.stores[piece.id].set.find(e) == storage.absent {
		w.stores[piece.id].set.insert(e, piece.value)
		w.link_pair(e, piece.id)
		return
	}
	w.stores[piece.id].set.column.overwrite(w.locate(piece.id, e), piece.value)
}

fn (w &World) last_value(pieces []Piece, id int) voidptr {
	mut value := unsafe { nil }
	for piece in pieces {
		if piece.id == id {
			value = piece.value
		}
	}
	return value
}

fn (mut w World) take_off(e Entity, id int) bool {
	if w.locate(id, e) == unsafe { nil } {
		return false
	}
	w.forbid_while_iterating('remove')
	if id in w.removing {
		return true
	}
	w.removing << id
	for dep in w.dependent_ids(id) {
		if w.locate(dep, e) != unsafe { nil } {
			w.take_off(e, dep)
		}
	}
	if w.locate(id, e) != unsafe { nil } {
		w.fire(e, id, .remove)
		if w.stores[id].kind == .sparse {
			w.stores[id].set.remove(e)
		} else {
			w.move(e, w.table_without(w.pool.slot(e).table, id))
		}
		w.unlink_pair(e, id)
		w.drop_tick(e, id)
		w.note_removed(e, id)
	}
	w.removing.delete(w.removing.index(id))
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
	if w.hooking > 0 {
		panic('vessel: ${operation} is not allowed inside a component hook, record it with world.commands() instead')
	}
}

fn (mut w World) mark_added_pieces(e Entity, pieces []Piece) {
	for piece in pieces {
		w.mark_added(e, piece.id)
	}
}

fn (mut w World) mark_added(e Entity, id int) {
	w.set_tick(mut w.added_ticks, e, id)
	w.column_added_ticks[id] = w.tick
	w.mark_changed(e, id)
}

fn (mut w World) mark_changed(e Entity, id int) {
	if id == storage.absent {
		return
	}
	w.set_tick(mut w.changed_ticks, e, id)
	w.column_changed_ticks[id] = w.tick
}

fn (mut w World) set_tick(mut ticks map[u64]map[int]u32, e Entity, id int) {
	key := e.id()
	mut row := (ticks[key] or { map[int]u32{} }).clone()
	row[id] = w.tick
	ticks[key] = row.clone()
}

fn (w &World) tick_of(ticks map[u64]map[int]u32, e Entity, id int) u32 {
	row := (ticks[e.id()] or { return 0 }).clone()
	return row[id] or { 0 }
}

fn (w &World) was_added(e Entity, id int) bool {
	return w.tick_of(w.added_ticks, e, id) == w.tick
}

fn (w &World) was_changed(e Entity, id int) bool {
	return w.tick_of(w.changed_ticks, e, id) == w.tick
}

fn (mut w World) drop_tick(e Entity, id int) {
	key := e.id()
	if mut added := w.added_ticks[key] {
		added.delete(id)
		w.added_ticks[key] = added
	}
	if mut changed := w.changed_ticks[key] {
		changed.delete(id)
		w.changed_ticks[key] = changed
	}
}

fn (mut w World) drop_ticks(e Entity) {
	w.added_ticks.delete(e.id())
	w.changed_ticks.delete(e.id())
}

fn (w &World) pair_target[R](e Entity) ?Entity {
	kind := type_key[R]()
	for id, stored in w.pair_kinds {
		if stored == kind && w.locate(id, e) != unsafe { nil } {
			return w.pair_targets[id] or { continue }
		}
	}
	return none
}

fn (w &World) has_up(e Entity, pair_kind int, component int) bool {
	mut current := e
	mut seen := map[u64]bool{}
	for {
		if current.id() in seen {
			return false
		}
		seen[current.id()] = true
		if w.locate(component, current) != unsafe { nil } {
			return true
		}
		mut next := Entity{}
		mut found := false
		for id, stored in w.pair_kinds {
			if stored == pair_kind && w.locate(id, current) != unsafe { nil } {
				next = w.pair_targets[id] or { continue }
				found = true
				break
			}
		}
		if !found || !w.is_alive(next) {
			return false
		}
		current = next
	}
	return false
}
