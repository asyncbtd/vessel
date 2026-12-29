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

enum Action {
	spawn
	despawn
	add
	remove
	set_parent
}

struct Command {
	action    Action
	entity    Entity
	target    Entity
	component int
	value_row int
}

// CommandBuffer records changes that are applied to the world later by flush.
@[heap]
pub struct CommandBuffer {
mut:
	world    &World
	commands []Command
	values   map[int]&storage.Column
}

// commands returns an empty buffer that is safe to fill inside query callbacks.
pub fn (mut w World) commands() &CommandBuffer {
	return &CommandBuffer{
		world: w
	}
}

// len returns the number of recorded commands.
pub fn (b &CommandBuffer) len() int {
	return b.commands.len
}

// spawn returns the handle of an entity that becomes alive on flush.
pub fn (mut b CommandBuffer) spawn() Entity {
	e := b.world.pool.reserve()
	b.commands << Command{
		action: .spawn
		entity: e
	}
	return e
}

// despawn records the removal of the entity with all its components.
pub fn (mut b CommandBuffer) despawn(e Entity) {
	b.commands << Command{
		action: .despawn
		entity: e
	}
}

// add records attaching the component or bundle, or overwriting values already present.
pub fn (mut b CommandBuffer) add[T](e Entity, value T) {
	$for attr in T.attributes {
		$if attr is Bundle {
			$for field in T.fields {
				$if field.is_embed {
					b.add(e, value.$(field.name))
				} $else {
					$compile_error('bundle fields must be embedded components')
				}
			}
			return
		}
	}
	id := b.world.component_id[T]()
	if id !in b.values {
		mut created := storage.new_column[T]()
		b.values[id] = &created
	}
	mut column := b.values[id] or { return }
	b.commands << Command{
		action:    .add
		entity:    e
		component: id
		value_row: column.len()
	}
	column.push(&value)
}

// remove records detaching the component.
pub fn (mut b CommandBuffer) remove[T](e Entity) {
	b.commands << Command{
		action:    .remove
		entity:    e
		component: b.world.component_id[T]()
	}
}

// set_parent records making parent the exclusive ChildOf target of child.
pub fn (mut b CommandBuffer) set_parent(child Entity, parent Entity) {
	b.commands << Command{
		action: .set_parent
		entity: child
		target: parent
	}
}

// flush applies the commands in the recorded order, skips those for dead entities and empties the buffer.
pub fn (mut b CommandBuffer) flush() {
	b.world.forbid_while_iterating('flush')
	for command in b.commands {
		b.apply(command)
	}
	b.commands.clear()
	b.values.clear()
}

fn (mut b CommandBuffer) apply(command Command) {
	e := command.entity
	if command.action == .spawn {
		b.world.pool.activate(e)
		b.world.place_in_root(e)
		return
	}
	if !b.world.is_alive(e) {
		return
	}
	match command.action {
		.add {
			column := b.values[command.component] or { return }
			b.world.attach_many(e, [
				Piece{
					id:    command.component
					value: column.at(command.value_row)
				},
			])
		}
		.remove {
			b.world.take_off(e, command.component)
		}
		.set_parent {
			if b.world.is_alive(command.target) {
				b.world.set_parent(e, command.target) or {}
			}
		}
		else {
			b.world.despawn(e)
		}
	}
}
