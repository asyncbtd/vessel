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

struct Transform {
mut:
	x int
	y int
}

struct Visibility {}

struct Sprite {
	id int
}

struct Mesh {
	id int
}

@[Bundle]
struct Drawn {
	Sprite
	Visibility
}

@[Immutable]
struct ChildOf {
	parent Entity
}

struct Likes {
mut:
	weight int
}

struct Buff {
	power int
}

@[heap]
struct Trace {
mut:
	events []string
}

fn test_require_adds_missing_components_with_defaults() {
	mut w := new_world()
	w.require[Sprite, Transform]()
	w.require[Sprite, Visibility]()
	w.require[Visibility, Transform]()

	alone := w.spawn()
	w.add(alone, Sprite{ id: 1 })!
	assert w.get[Sprite](alone)?.id == 1
	assert w.has[Visibility](alone)
	assert w.get[Transform](alone)? == Transform{}

	kept := w.spawn()
	w.add(kept, Transform{ x: 4, y: 5 })!
	w.add(kept, Sprite{ id: 2 })!
	assert w.get[Transform](kept)? == Transform{4, 5}

	spawned := w.spawn_with(Sprite{ id: 3 })
	assert w.has[Visibility](spawned)
	assert w.has[Transform](spawned)

	bundled := w.spawn()
	w.add(bundled, Drawn{
		Sprite:     Sprite{ id: 4 }
		Visibility: Visibility{}
	})!
	assert w.has[Transform](bundled)

	mut cmd := w.commands()
	queued := cmd.spawn()
	cmd.add(queued, Sprite{ id: 5 })
	cmd.flush()
	assert w.get[Sprite](queued)?.id == 5
	assert w.has[Transform](queued)
}

fn test_removing_required_component_removes_dependents() {
	mut w := new_world()
	w.require[Sprite, Transform]()
	w.require[Mesh, Transform]()
	e := w.spawn()
	w.add(e, Sprite{ id: 1 })!
	w.add(e, Mesh{ id: 2 })!
	assert w.remove[Sprite](e)
	assert w.has[Transform](e)
	assert w.has[Mesh](e)
	assert w.remove[Transform](e)
	assert !w.has[Mesh](e)
	assert !w.has[Transform](e)
}

fn test_lifecycle_hooks_follow_add_insert_remove_and_despawn() {
	mut w := new_world()
	mut trace := &Trace{}
	w.on_add[Sprite](fn [mut trace] (mut w World, e Entity, sprite &Sprite) {
		trace.events << 'add:${sprite.id}'
		_ = w
		_ = e
	})
	w.on_insert[Sprite](fn [mut trace] (mut w World, e Entity, sprite &Sprite) {
		trace.events << 'insert:${sprite.id}'
		_ = w
		_ = e
	})
	w.on_remove[Sprite](fn [mut trace] (mut w World, e Entity, sprite &Sprite) {
		trace.events << 'remove:${sprite.id}'
		_ = w
		_ = e
	})
	w.on_despawn[Sprite](fn [mut trace] (mut w World, e Entity, sprite &Sprite) {
		trace.events << 'despawn:${sprite.id}'
		_ = w
		_ = e
	})

	e := w.spawn()
	w.add(e, Sprite{ id: 1 })!
	w.add(e, Sprite{ id: 2 })!
	assert w.remove[Sprite](e)
	w.add(e, Sprite{ id: 3 })!
	assert w.despawn(e)
	assert trace.events == [
		'add:1',
		'insert:1',
		'insert:2',
		'remove:2',
		'add:3',
		'insert:3',
		'despawn:3',
		'remove:3',
	]
}

fn test_hooks_run_for_spawn_with_commands_and_clear() {
	mut w := new_world()
	mut trace := &Trace{}
	w.on_add[Transform](fn [mut trace] (mut w World, e Entity, transform &Transform) {
		trace.events << 'add:${transform.x}'
		_ = w
		_ = e
	})
	w.on_despawn[Transform](fn [mut trace] (mut w World, e Entity, transform &Transform) {
		trace.events << 'despawn:${transform.x}'
		_ = w
		_ = e
	})

	spawned := w.spawn_with(Transform{ x: 1 })
	mut cmd := w.commands()
	queued := cmd.spawn()
	cmd.add(queued, Transform{ x: 2 })
	cmd.flush()
	w.clear()
	assert !w.is_alive(spawned) && !w.is_alive(queued)
	assert trace.events == ['add:1', 'add:2', 'despawn:1', 'despawn:2']
}

fn test_immutable_components_can_be_replaced_and_read() {
	mut w := new_world()
	parent := w.spawn()
	child := w.spawn()
	w.add(child, ChildOf{ parent: parent })!
	assert w.get[ChildOf](child)?.parent == parent
	other := w.spawn()
	w.add(child, ChildOf{ parent: other })!
	assert w.get[ChildOf](child)?.parent == other
	assert w.query().with[ChildOf]().count() == 1
	assert w.remove[ChildOf](child)
}

fn test_runtime_components_store_untyped_values() {
	mut w := new_world()
	health := w.register_component('Health', int(sizeof(Transform)))!
	tag := w.register_component('EditorTag', 0)!
	w.register_component('Health', 8) or {
		assert err.msg().contains('already')
		e := w.spawn()
		value := Transform{ x: 7, y: 8 }
		w.add_component(e, health, voidptr(&value))!
		assert w.has_component(e, health)
		got := w.get_component(e, health)?
		assert unsafe { (*(&Transform(got))).x } == 7
		assert w.query().with_component(health).count() == 1

		w.add_component(e, tag, unsafe { nil })!
		assert w.has_component(e, tag)
		assert w.query().with_component(tag).count() == 1
		assert w.remove_component(e, health)
		assert !w.has_component(e, health)
		assert w.query().with_component(health).count() == 0
		assert w.remove_component(e, tag)
		return
	}
	assert false
}

fn test_pairs_keep_several_instances_of_one_type() {
	mut w := new_world()
	hero := w.spawn()
	apple := w.spawn()
	bread := w.spawn()
	w.add_pair(hero, apple, Likes{ weight: 3 })!
	w.add_pair(hero, bread, Likes{ weight: 1 })!
	w.add_pair(hero, apple, Buff{ power: 4 })!
	assert w.get_pair[Likes](hero, apple)?.weight == 3
	assert w.get_pair[Likes](hero, bread)?.weight == 1
	assert w.get_pair[Buff](hero, apple)?.power == 4
	assert w.query().with_pair[Likes](apple).count() == 1
	assert w.query().with_pair[Likes](bread).count() == 1
	assert w.query().with_pair[Buff](apple).count() == 1

	mut likes := w.get_pair_mut[Likes](hero, apple)?
	likes.weight = 9
	assert w.get_pair[Likes](hero, apple)?.weight == 9
	assert w.remove_pair[Likes](hero, bread)
	assert !w.has_pair[Likes](hero, bread)
	assert w.has_pair[Likes](hero, apple)
	assert w.despawn(hero)
	assert w.query().with_pair[Likes](apple).count() == 0
}
