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

// insert_resource stores a global value of type T, replacing the previous one.
pub fn (mut w World) insert_resource[T](value T) {
	e := w.ensure_resource_entity[T]()
	w.add(e, Resource{}) or {}
	w.add(e, value) or {}
	key := type_key[T]()
	if key !in w.resource_added_ticks {
		w.resource_added_ticks[key] = w.tick
	}
	w.resource_changed_ticks[key] = w.tick
}

// init_resource inserts T{} when the resource is missing.
pub fn (mut w World) init_resource[T]() {
	if !w.has_resource[T]() {
		w.insert_resource(T{})
	}
}

// get_resource_or_insert returns the resource, inserting value when it is missing.
pub fn (mut w World) get_resource_or_insert[T](value T) &T {
	if !w.has_resource[T]() {
		w.insert_resource(value)
	}
	return w.get_resource_mut[T]() or { panic('vessel: resource ${typeof[T]().name} is missing') }
}

// has_resource reports whether the resource is stored.
pub fn (w &World) has_resource[T]() bool {
	e := w.resource_entities[type_key[T]()] or { return false }
	return w.is_alive(e) && w.has[T](e)
}

// get_resource returns a copy of the resource.
pub fn (w &World) get_resource[T]() ?T {
	e := w.resource_entities[type_key[T]()] or { return none }
	return w.get[T](e)
}

// get_resource_mut returns a reference to the resource.
pub fn (mut w World) get_resource_mut[T]() ?&T {
	e := w.resource_entities[type_key[T]()] or { return none }
	w.resource_changed_ticks[type_key[T]()] = w.tick
	return w.get_mut[T](e)
}

// remove_resource deletes the resource and reports whether it was stored.
pub fn (mut w World) remove_resource[T]() bool {
	key := type_key[T]()
	e := w.resource_entities[key] or { return false }
	w.resource_entities.delete(key)
	w.resource_added_ticks.delete(key)
	w.resource_changed_ticks.delete(key)
	if w.is_alive(e) {
		w.despawn(e)
	}
	return true
}

// resource_entity returns the entity that stores the resource.
pub fn (w &World) resource_entity[T]() ?Entity {
	e := w.resource_entities[type_key[T]()] or { return none }
	if !w.is_alive(e) {
		return none
	}
	return e
}

// resource_added reports whether the resource was inserted on the current tick.
pub fn (w &World) resource_added[T]() bool {
	return w.resource_added_ticks[type_key[T]()] or { 0 } == w.tick && w.has_resource[T]()
}

// resource_changed reports whether the resource was inserted or mutated on the current tick.
pub fn (w &World) resource_changed[T]() bool {
	return w.resource_changed_ticks[type_key[T]()] or { 0 } == w.tick && w.has_resource[T]()
}

fn (mut w World) ensure_resource_entity[T]() Entity {
	key := type_key[T]()
	if e := w.resource_entities[key] {
		if w.is_alive(e) {
			return e
		}
	}
	e := w.pool.acquire()
	w.place_in_root(e)
	w.resource_entities[key] = e
	return e
}

fn (mut w World) drop_resource_entity(e Entity) {
	mut found := -1
	for key, entity in w.resource_entities {
		if entity == e {
			found = key
			break
		}
	}
	if found >= 0 {
		w.resource_entities.delete(found)
		w.resource_added_ticks.delete(found)
		w.resource_changed_ticks.delete(found)
	}
}
