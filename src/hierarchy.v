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

// ChildOf is an exclusive pair that points from a child to its parent.
pub struct ChildOf {}

// Children marks an entity that currently has at least one child.
pub struct Children {}

// Prefab marks a template entity used by instantiate.
pub struct Prefab {}

// IsA is a pair that points from an instance to its prefab.
pub struct IsA {}

// targets returns the entities that e reaches through relationship R.
pub fn (w &World) targets[R](e Entity) []Entity {
	return w.related_targets(type_key[R](), e)
}

// sources returns the entities that reach target through relationship R.
pub fn (w &World) sources[R](target Entity) []Entity {
	id := w.find_pair[R](target)
	if id == storage.absent {
		return []Entity{}
	}
	return w.pair_source_list(id)
}

// set_parent makes parent the exclusive ChildOf target of child.
pub fn (mut w World) set_parent(child Entity, parent Entity) ! {
	w.add_pair(child, parent, ChildOf{})!
}

// parent returns the ChildOf target of the entity.
pub fn (w &World) parent(e Entity) ?Entity {
	return w.pair_target[ChildOf](e)
}

// children returns the entities whose ChildOf target is e.
pub fn (w &World) children(e Entity) []Entity {
	return w.sources[ChildOf](e)
}

// remove_parent detaches ChildOf and reports whether the entity had a parent.
pub fn (mut w World) remove_parent(e Entity) bool {
	parent := w.parent(e) or { return false }
	return w.remove_pair[ChildOf](e, parent)
}

// spawn_prefab creates a template entity tagged with Prefab.
pub fn (mut w World) spawn_prefab() Entity {
	e := w.spawn()
	w.add(e, Prefab{}) or { panic('vessel: cannot tag prefab ${e.id()}') }
	return e
}

// instantiate copies the entity, its pairs and its descendants, and marks each copy as IsA of the source.
pub fn (mut w World) instantiate(prefab Entity) !Entity {
	if !w.is_alive(prefab) {
		return error('cannot instantiate entity ${prefab.id()}: entity is not alive')
	}
	return w.clone_tree(prefab)
}

fn (w &World) related_targets(kind int, e Entity) []Entity {
	mut found := []Entity{}
	if !w.is_alive(e) {
		return found
	}
	for id in w.components_of(e) {
		stored := w.pair_kinds[id] or { continue }
		if stored == kind {
			found << w.pair_targets[id] or { continue }
		}
	}
	return found
}

fn (mut w World) ensure_parent(child Entity, parent Entity) ! {
	if child.id() == parent.id() {
		return error('cannot parent entity ${child.id()} to itself: cycle')
	}
	mut current := parent
	mut seen := map[u64]bool{}
	for {
		if current.id() == child.id() {
			return error('cannot parent entity ${child.id()} to ${parent.id()}: cycle')
		}
		if current.id() in seen {
			return error('cannot parent entity ${child.id()} to ${parent.id()}: cycle')
		}
		seen[current.id()] = true
		current = w.parent(current) or { break }
	}
	w.clear_other_parents(child, parent)
}

fn (mut w World) clear_other_parents(child Entity, parent Entity) {
	kind := type_key[ChildOf]()
	mut stale := []int{}
	for id, stored in w.pair_kinds {
		if stored != kind || w.locate(id, child) == unsafe { nil } {
			continue
		}
		target := w.pair_targets[id] or { continue }
		if target.id() != parent.id() {
			stale << id
		}
	}
	for id in stale {
		w.take_off(child, id)
	}
}

fn (w &World) pair_source_list(id int) []Entity {
	mut found := []Entity{}
	if id !in w.pair_sources {
		return found
	}
	for _, source in w.pair_sources[id] {
		found << source
	}
	return found
}

fn (w &World) pair_source_count(id int) int {
	if id !in w.pair_sources {
		return 0
	}
	return w.pair_sources[id].len
}

fn (mut w World) link_pair(e Entity, id int) {
	if id !in w.pair_kinds {
		return
	}
	if id !in w.pair_sources {
		w.pair_sources[id] = map[u64]Entity{}
	}
	w.pair_sources[id][e.id()] = e
	w.sync_children_of_pair(id)
}

fn (mut w World) unlink_pair(e Entity, id int) {
	if id !in w.pair_kinds {
		return
	}
	if id in w.pair_sources {
		w.pair_sources[id].delete(e.id())
	}
	w.sync_children_of_pair(id)
}

fn (mut w World) unlink_pairs_of(e Entity) {
	for id in w.components_of(e) {
		w.unlink_pair(e, id)
	}
}

struct IncomingPair {
	source Entity
	pair   int
}

fn (mut w World) drop_incoming(e Entity) {
	mut incoming := []IncomingPair{}
	for id, target in w.pair_targets {
		if target.id() != e.id() {
			continue
		}
		for source in w.pair_source_list(id) {
			incoming << IncomingPair{
				source: source
				pair:   id
			}
		}
	}
	for edge in incoming {
		if w.is_alive(edge.source) {
			w.take_off(edge.source, edge.pair)
		}
	}
}

fn (mut w World) despawn_children(e Entity) {
	for kid in w.children(e).clone() {
		w.despawn(kid)
	}
}

fn (mut w World) sync_children_of_pair(id int) {
	kind := w.pair_kinds[id] or { return }
	if kind != type_key[ChildOf]() {
		return
	}
	parent := w.pair_targets[id] or { return }
	w.sync_children(parent)
}

fn (mut w World) sync_children(parent Entity) {
	if !w.is_alive(parent) {
		return
	}
	id := w.find_pair[ChildOf](parent)
	has_kids := id != storage.absent && w.pair_source_count(id) > 0
	marked := w.has[Children](parent)
	if has_kids && !marked {
		w.add(parent, Children{}) or {}
	} else if !has_kids && marked {
		w.remove[Children](parent)
	}
}

fn (mut w World) clone_tree(src Entity) Entity {
	dst := w.spawn()
	w.copy_components(src, dst)
	w.add_pair(dst, src, IsA{}) or { panic('vessel: cannot mark instance ${dst.id()} as IsA') }
	for kid in w.children(src) {
		cloned := w.clone_tree(kid)
		w.set_parent(cloned, dst) or { panic('vessel: cannot parent instance ${cloned.id()}') }
	}
	return dst
}

fn (mut w World) copy_components(src Entity, dst Entity) {
	prefab := w.component_id[Prefab]()
	children := w.component_id[Children]()
	resource := w.component_id[Resource]()
	child_of := type_key[ChildOf]()
	isa := type_key[IsA]()
	for id in w.components_of(src) {
		if id == prefab || id == children || id == resource {
			continue
		}
		kind := w.pair_kinds[id] or { storage.absent }
		if kind == child_of || kind == isa {
			continue
		}
		w.attach_many(dst, [Piece{
			id:    id
			value: w.locate(id, src)
		}])
	}
}
