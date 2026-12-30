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

// ObserverFn reacts to a message as soon as it is sent.
pub type ObserverFn[T] = fn (mut World, T)

type RawObserver = fn (mut World, voidptr)

struct MessageQueue {
mut:
	current       storage.Column
	previous      storage.Column
	current_tags  int
	previous_tags int
}

// send writes a message and immediately notifies observers of T.
pub fn (mut w World) send[T](message T) {
	key := type_key[T]()
	w.ensure_queue[T](key)
	mut queue := w.messages_of(key)
	if queue.current.holds_tag() {
		queue.current_tags++
	} else {
		queue.current.push(&message)
	}
	w.store_queue(key, queue)
	w.fire_observers[T](key, message)
}

// messages returns messages sent on the current and previous tick.
pub fn (w &World) messages[T]() []T {
	key := type_key[T]()
	queue := w.message_queues[key] or { return []T{} }
	if queue.current.holds_tag() {
		return []T{len: queue.previous_tags + queue.current_tags}
	}
	mut found := []T{}
	found << column_values[T](queue.previous)
	found << column_values[T](queue.current)
	return found
}

// observe registers a callback that runs immediately when a message of type T is sent.
pub fn (mut w World) observe[T](observer ObserverFn[T]) {
	key := type_key[T]()
	mut list := w.observers[key] or { []RawObserver{} }
	list << wrap_observer[T](observer)
	w.observers[key] = list
}

// removed returns the entities that lost T since the last advance.
pub fn (w &World) removed[T]() []Entity {
	id := w.find_component[T]()
	if id == storage.absent {
		return []Entity{}
	}
	return w.removed_now[id] or { []Entity{} }
}

// column_added reports whether T was added to any entity on the current tick.
pub fn (w &World) column_added[T]() bool {
	id := w.find_component[T]()
	return id != storage.absent && (w.column_added_ticks[id] or { 0 }) == w.tick
}

// column_changed reports whether T was added or mutated on any entity on the current tick.
pub fn (w &World) column_changed[T]() bool {
	id := w.find_component[T]()
	return id != storage.absent && (w.column_changed_ticks[id] or { 0 }) == w.tick
}

fn wrap_observer[T](observer ObserverFn[T]) RawObserver {
	return fn [observer] [T](mut w World, cell voidptr) {
		observer(mut w, unsafe { *(&T(cell)) })
	}
}

fn column_values[T](column storage.Column) []T {
	if column.holds_tag() {
		return []T{}
	}
	return column.view[T]()
}

fn (mut w World) ensure_queue[T](key int) {
	if key in w.message_queues {
		return
	}
	w.message_queues[key] = MessageQueue{
		current:  storage.new_column[T]()
		previous: storage.new_column[T]()
	}
}

fn (w &World) messages_of(key int) MessageQueue {
	return w.message_queues[key] or { MessageQueue{} }
}

fn (mut w World) store_queue(key int, queue MessageQueue) {
	w.message_queues[key] = queue
}

fn (mut w World) fire_observers[T](key int, message T) {
	list := w.observers[key] or { return }
	for observer in list {
		observer(mut w, voidptr(&message))
	}
}

fn (mut w World) rotate_messages() {
	for key, queue in w.message_queues {
		mut next := queue
		next.previous.clear()
		swapped := next.previous
		next.previous = next.current
		next.current = swapped
		next.previous_tags = next.current_tags
		next.current_tags = 0
		w.message_queues[key] = next
	}
}

fn (mut w World) note_removed(e Entity, id int) {
	if id !in w.removed_seen {
		w.removed_seen[id] = map[u64]bool{}
	}
	if e.id() in w.removed_seen[id] {
		return
	}
	w.removed_seen[id][e.id()] = true
	if id !in w.removed_now {
		w.removed_now[id] = []Entity{}
	}
	w.removed_now[id] << e
}
