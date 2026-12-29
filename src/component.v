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

import storage

// Storage selects how the values of a component are stored.
pub type Storage = storage.Kind

// Component is an attribute that configures how a struct is stored as a component.
@[attribute: 'struct']
pub struct Component {
pub:
	storage Storage
}

// Bundle is an attribute that marks a struct as a set of embedded components.
@[attribute: 'struct']
pub struct Bundle {}

// Immutable is an attribute that forbids in-place mutation of a component.
@[attribute: 'struct']
pub struct Immutable {}

// Disabled hides the entity from queries that do not explicitly request it.
pub struct Disabled {}

// Resource marks the entity that stores a world resource.
pub struct Resource {}

// ComponentHook reacts to a component value on one entity.
pub type ComponentHook[T] = fn (mut World, Entity, &T)

type RawHook = fn (mut World, Entity, voidptr)

enum HookKind {
	add
	insert
	remove
	despawn
}

struct HookList {
mut:
	on_add     []RawHook
	on_insert  []RawHook
	on_remove  []RawHook
	on_despawn []RawHook
}

// require makes adding T also add R with a default value when R is missing.
pub fn (mut w World) require[T, R]() {
	owner := w.component_id[T]()
	needed := w.component_id[R]()
	if needed !in w.required[owner] {
		w.required[owner] << needed
	}
	if owner !in w.dependents[needed] {
		w.dependents[needed] << owner
	}
	w.keep_default[R](needed)
}

// on_add registers a hook that runs when T is added to an entity.
pub fn (mut w World) on_add[T](hook ComponentHook[T]) {
	w.hooks[w.component_id[T]()].on_add << wrap_hook[T](hook)
}

// on_insert registers a hook that runs when T is added or overwritten.
pub fn (mut w World) on_insert[T](hook ComponentHook[T]) {
	w.hooks[w.component_id[T]()].on_insert << wrap_hook[T](hook)
}

// on_remove registers a hook that runs before T is removed from an entity.
pub fn (mut w World) on_remove[T](hook ComponentHook[T]) {
	w.hooks[w.component_id[T]()].on_remove << wrap_hook[T](hook)
}

// on_despawn registers a hook that runs when an entity with T is despawned.
pub fn (mut w World) on_despawn[T](hook ComponentHook[T]) {
	w.hooks[w.component_id[T]()].on_despawn << wrap_hook[T](hook)
}

// register_component defines a component by name and byte size and returns its id.
pub fn (mut w World) register_component(name string, size int) !int {
	if name == '' {
		return error('component name must not be empty')
	}
	if size < 0 {
		return error('component size must not be negative')
	}
	if name in w.runtime_ids {
		return error('component ${name} is already registered')
	}
	id := w.stores.len
	w.stores << storage.new_raw_store(size, .table)
	w.runtime_ids[name] = id
	$if inspect ? {
		w.component_names << name
	}
	w.grow_meta()
	return id
}

// add_component attaches a runtime component value to the entity.
pub fn (mut w World) add_component(e Entity, id int, value voidptr) ! {
	w.must_have_component(id)
	if !w.is_alive(e) {
		return error('cannot add component ${id}: entity ${e.id()} is not alive')
	}
	if w.stores[id].set.column.holds_tag() {
		w.attach_many(e, [Piece{
			id:    id
			value: unsafe { nil }
		}])
		return
	}
	if value == unsafe { nil } {
		return error('component ${id} value must not be nil')
	}
	w.attach_many(e, [Piece{
		id:    id
		value: value
	}])
}

// has_component reports whether the entity has the runtime component.
pub fn (w &World) has_component(e Entity, id int) bool {
	return w.valid_component(id) && w.is_alive(e) && w.locate(id, e) != unsafe { nil }
}

// get_component returns the address of the runtime component, valid until the next structural change.
pub fn (w &World) get_component(e Entity, id int) ?voidptr {
	if !w.has_component(e, id) {
		return none
	}
	return w.locate(id, e)
}

// remove_component detaches the runtime component and reports whether the entity had it.
pub fn (mut w World) remove_component(e Entity, id int) bool {
	return w.valid_component(id) && w.is_alive(e) && w.take_off(e, id)
}

// add_pair attaches one instance of T bound to the target entity.
pub fn (mut w World) add_pair[T](e Entity, target Entity, value T) ! {
	if !w.is_alive(e) {
		return error('cannot add pair ${typeof[T]().name}: entity ${e.id()} is not alive')
	}
	if !w.is_alive(target) {
		return error('cannot add pair ${typeof[T]().name}: target ${target.id()} is not alive')
	}
	if type_key[T]() == type_key[ChildOf]() {
		w.ensure_parent(e, target)!
	}
	w.attach_many(e, [Piece{
		id:    w.pair_id[T](target)
		value: voidptr(&value)
	}])
}

// has_pair reports whether the entity has the pair of T and the target.
pub fn (w &World) has_pair[T](e Entity, target Entity) bool {
	id := w.find_pair[T](target)
	return id != storage.absent && w.is_alive(e) && w.locate(id, e) != unsafe { nil }
}

// get_pair returns a copy of the pair value.
pub fn (w &World) get_pair[T](e Entity, target Entity) ?T {
	id := w.find_pair[T](target)
	if id == storage.absent || !w.is_alive(e) {
		return none
	}
	cell := w.locate(id, e)
	if cell == unsafe { nil } {
		return none
	}
	return unsafe { *(&T(cell)) }
}

// get_pair_mut returns a reference to the pair value, valid until the next structural change.
pub fn (mut w World) get_pair_mut[T](e Entity, target Entity) ?&T {
	reject_immutable[T]()
	id := w.find_pair[T](target)
	if id == storage.absent || !w.is_alive(e) {
		return none
	}
	cell := w.locate(id, e)
	if cell == unsafe { nil } {
		return none
	}
	return unsafe { &T(cell) }
}

// remove_pair detaches the pair and reports whether the entity had it.
pub fn (mut w World) remove_pair[T](e Entity, target Entity) bool {
	id := w.find_pair[T](target)
	return id != storage.absent && w.is_alive(e) && w.take_off(e, id)
}

fn (w &World) find_component[T]() int {
	return w.component_ids[type_key[T]()] or { storage.absent }
}

fn (mut w World) component_id[T]() int {
	id := w.find_component[T]()
	return if id == storage.absent { w.define_component[T]() } else { id }
}

fn (mut w World) define_component[T]() int {
	id := w.stores.len
	w.stores << storage.new_store[T](storage_of[T]())
	w.component_ids[type_key[T]()] = id
	$if inspect ? {
		w.component_names << typeof[T]().name
	}
	w.grow_meta()
	return id
}

fn (mut w World) grow_meta() {
	w.required << []int{}
	w.dependents << []int{}
	w.hooks << HookList{}
}

fn (mut w World) keep_default[T](id int) {
	if id in w.defaults {
		return
	}
	mut column := storage.new_column[T]()
	value := T{}
	column.push(&value)
	w.defaults[id] = &column
}

fn (mut w World) with_required(pieces []Piece) []Piece {
	return w.collect_required(pieces, false, Entity{})
}

fn (mut w World) with_required_on(e Entity, pieces []Piece) []Piece {
	return w.collect_required(pieces, true, e)
}

fn (mut w World) collect_required(pieces []Piece, on_entity bool, e Entity) []Piece {
	mut filled := pieces.clone()
	mut i := 0
	for i < filled.len {
		id := filled[i].id
		if id < w.required.len {
			for needed in w.required[id] {
				missing_piece := !piece_has(filled, needed)
				missing_on_entity := !on_entity || w.locate(needed, e) == unsafe { nil }
				if missing_piece && missing_on_entity {
					filled << Piece{
						id:    needed
						value: w.default_value(needed)
					}
				}
			}
		}
		i++
	}
	return filled
}

fn piece_has(pieces []Piece, id int) bool {
	for piece in pieces {
		if piece.id == id {
			return true
		}
	}
	return false
}

fn (w &World) default_value(id int) voidptr {
	column := w.defaults[id] or { panic('vessel: required component ${id} has no default value') }
	return column.at(0)
}

fn (w &World) dependent_ids(id int) []int {
	mut found := []int{}
	w.collect_dependents(id, mut found)
	return found
}

fn (w &World) collect_dependents(id int, mut found []int) {
	if id >= w.dependents.len {
		return
	}
	for dep in w.dependents[id] {
		if dep !in found {
			found << dep
			w.collect_dependents(dep, mut found)
		}
	}
}

fn wrap_hook[T](hook ComponentHook[T]) RawHook {
	return fn [hook] [T](mut w World, e Entity, cell voidptr) {
		hook(mut w, e, unsafe { &T(cell) })
	}
}

fn (mut w World) fire(e Entity, id int, kind HookKind) {
	if id >= w.hooks.len {
		return
	}
	cell := w.locate(id, e)
	if cell == unsafe { nil } {
		return
	}
	hooks := match kind {
		.add { w.hooks[id].on_add }
		.insert { w.hooks[id].on_insert }
		.remove { w.hooks[id].on_remove }
		.despawn { w.hooks[id].on_despawn }
	}
	if hooks.len == 0 {
		return
	}
	w.hooking++
	for hook in hooks {
		hook(mut w, e, cell)
	}
	w.hooking--
}

fn (mut w World) fire_added(e Entity, pieces []Piece) {
	mut seen := []int{}
	for piece in pieces {
		if piece.id in seen {
			continue
		}
		seen << piece.id
		w.fire(e, piece.id, .add)
		w.fire(e, piece.id, .insert)
	}
}

fn (w &World) components_of(e Entity) []int {
	mut ids := w.tables[w.pool.slot(e).table].ids.clone()
	for id, store in w.stores {
		if store.kind == .sparse && store.set.find(e) != storage.absent {
			ids << id
		}
	}
	return ids
}

fn (w &World) valid_component(id int) bool {
	return id >= 0 && id < w.stores.len
}

fn (w &World) must_have_component(id int) {
	if !w.valid_component(id) {
		panic('vessel: component ${id} is not registered')
	}
}

fn (w &World) find_pair[T](target Entity) int {
	return w.pair_ids[pair_key[T](target)] or { storage.absent }
}

fn (mut w World) pair_id[T](target Entity) int {
	id := w.find_pair[T](target)
	if id != storage.absent {
		return id
	}
	created := w.stores.len
	w.stores << storage.new_store[T](.sparse)
	w.pair_ids[pair_key[T](target)] = created
	w.pair_targets[created] = target
	w.pair_kinds[created] = type_key[T]()
	$if inspect ? {
		w.component_names << '${typeof[T]().name}(${target.id()})'
	}
	w.grow_meta()
	return created
}

fn pair_key[T](target Entity) string {
	return '${type_key[T]()}:${target.id()}'
}

fn reject_immutable[T]() {
	$for attr in T.attributes {
		$if attr is Immutable {
			$compile_error('immutable components cannot be mutated')
		}
	}
}

fn storage_of[T]() Storage {
	mut kind := Storage.table
	$for attr in T.attributes {
		$if attr is Component {
			kind = attr.storage
		}
	}
	return kind
}

fn type_key[T]() int {
	$if T !is $struct {
		$compile_error('components and resources must be structs')
	}
	return typeof[T]().idx
}
