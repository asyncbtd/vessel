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

struct Likes {
mut:
	weight int
}

struct Pose {
	x int
}

struct Vitality {
	hp int
}

fn test_relationship_keeps_targets_and_sources() {
	mut w := new_world()
	hero := w.spawn()
	apple := w.spawn()
	bread := w.spawn()
	w.add_pair(hero, apple, Likes{ weight: 3 })!
	w.add_pair(hero, bread, Likes{ weight: 1 })!
	assert apple in w.targets[Likes](hero)
	assert bread in w.targets[Likes](hero)
	assert w.sources[Likes](apple) == [hero]
	assert w.remove_pair[Likes](hero, bread)
	assert w.targets[Likes](hero) == [apple]
	assert w.sources[Likes](bread).len == 0
	assert w.despawn(apple)
	assert !w.has_pair[Likes](hero, apple)
	assert w.sources[Likes](apple).len == 0
}

fn test_child_of_tracks_parent_and_children() {
	mut w := new_world()
	parent := w.spawn()
	other := w.spawn()
	child := w.spawn()
	w.set_parent(child, parent)!
	assert w.parent(child)? == parent
	assert w.children(parent) == [child]
	assert w.has[Children](parent)
	w.set_parent(child, other)!
	assert w.parent(child)? == other
	assert w.children(parent).len == 0
	assert !w.has[Children](parent)
	assert w.children(other) == [child]
	w.set_parent(other, child) or {
		assert err.msg().contains('cycle')
		assert w.remove_parent(child)
		assert w.parent(child) == none
		assert w.children(other).len == 0
		return
	}
	assert false
}

fn test_despawn_removes_descendants() {
	mut w := new_world()
	root := w.spawn()
	branch := w.spawn()
	leaf := w.spawn()
	w.set_parent(branch, root)!
	w.set_parent(leaf, branch)!
	assert w.despawn(root)
	assert !w.is_alive(root)
	assert !w.is_alive(branch)
	assert !w.is_alive(leaf)
}

fn test_query_walks_child_of() {
	mut w := new_world()
	parent := w.spawn()
	child := w.spawn()
	w.add(parent, Pose{ x: 9 })!
	w.set_parent(child, parent)!
	assert w.query().with_pair[ChildOf](parent).count() == 1
	assert w.query().with_up[ChildOf, Pose]().count() == 2
	mut rows := w.query().rows()
	mut found := false
	for rows.next() {
		if rows.entity() == child {
			assert rows.get_up[ChildOf, Pose]()?.x == 9
			found = true
		}
	}
	assert found
}

fn test_prefab_instantiate_copies_components_and_children() {
	mut w := new_world()
	prefab := w.spawn_prefab()
	w.add(prefab, Vitality{ hp: 7 })!
	limb := w.spawn()
	w.add(limb, Pose{ x: 4 })!
	w.set_parent(limb, prefab)!
	instance := w.instantiate(prefab)!
	assert w.get[Vitality](instance)?.hp == 7
	assert w.has_pair[IsA](instance, prefab)
	assert instance in w.sources[IsA](prefab)
	kids := w.children(instance)
	assert kids.len == 1
	assert w.get[Pose](kids[0])?.x == 4
	assert w.has_pair[IsA](kids[0], limb)
	assert w.query().without[Prefab]().with[Vitality]().count() == 1
	mut cmd := w.commands()
	cmd.set_parent(instance, prefab)
	cmd.flush()
	assert w.parent(instance)? == prefab
}
